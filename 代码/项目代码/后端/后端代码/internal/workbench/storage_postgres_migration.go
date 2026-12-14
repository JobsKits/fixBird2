// Created by Jobs on 2026年12月10日，星期四.
package workbench

import (
	"bytes"
	"crypto/sha256"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"runtime"
)

const postgresImportReceipt = ".postgres-import.json"

type postgresImportCheckpoint struct {
	Backup       string `json:"backup"`
	BackupSHA256 string `json:"backup_sha256"`
	Destination  string `json:"destination"`
}

// ImportPostgresSnapshot copies an explicitly stopped legacy application into
// an empty PostgreSQL target. It leaves the legacy database and media intact.
func ImportPostgresSnapshot(source Persistence, target *PostgresPersistence, sourceKey, targetKey, backupFile string) error {
	parent := filepath.Dir(target.mediaDir)
	if err := os.MkdirAll(parent, 0700); err != nil {
		return err
	}
	writer, guard, err := acquireWriterLock(parent)
	if err != nil {
		return err
	}
	locked := &FilePersistence{dir: parent, lock: writer, lockGuard: guard}
	defer locked.Close()

	receiptFile := filepath.Join(parent, postgresImportReceipt)
	receipt, exists, err := readPostgresImportCheckpoint(receiptFile)
	if err != nil {
		return err
	}
	config := target.conn.Config()
	identity := fmt.Sprintf("%s:%d/%s/%s", config.Host, config.Port, config.Database, config.User)
	destination := fmt.Sprintf("%x", sha256.Sum256([]byte(identity)))

	var manifest BackupManifest
	if exists {
		if receipt.Backup != backupFile || receipt.Destination != destination {
			return errors.New("上次迁移登记与指定的备份或目标数据库不同；请核对原目标后使用同一备份重试")
		}
		manifestRaw, err := os.ReadFile(backupFile + ".manifest.json")
		if err != nil || json.Unmarshal(manifestRaw, &manifest) != nil || manifest.SHA256 != receipt.BackupSHA256 {
			return errors.New("上次迁移的备份或摘要发生变化，保留原件")
		}
	} else {
		if target.revision != 0 {
			return errors.New("目标 PostgreSQL 已有维修工作台资料或归零记录，拒绝覆盖")
		}
		for _, path := range []string{target.mediaDir, targetKey} {
			if _, err := os.Lstat(path); !errors.Is(err, os.ErrNotExist) {
				return errors.New("目标密钥或原件目录已存在且缺少迁移登记，拒绝覆盖")
			}
		}
		manifest, err = WriteBackup(source, sourceKey, backupFile)
		if err != nil {
			return err
		}
	}
	raw, err := loadVerifiedClearBackup(backupFile, target.key)
	if err != nil {
		return err
	}
	var state State
	if err := json.Unmarshal(raw, &state); err != nil || state.Schema != 38 {
		return errors.New("源快照不是可迁移的工作台 V3.8 数据")
	}
	normalizeLegacyAudit(&state)
	compactRequests(&state)
	if err := validateState(state); err != nil {
		return err
	}
	// File sources retain their writer lock. TiDB sources must be offline.
	current, err := source.Load()
	if err != nil || !bytes.Equal(raw, current) {
		return errors.New("源快照在迁移期间改变，目标未写入；请停止旧服务并核对原备份")
	}
	if target.revision != 0 {
		current, err := target.Load()
		if err != nil || target.revision != 1 || !bytes.Equal(raw, current) {
			return errors.New("目标数据库已有不同资料或版本，拒绝覆盖")
		}
		if err := verifyPostgresImportKey(targetKey, target.key); err != nil {
			return err
		}
		return verifyPostgresImportMedia(raw, manifest, target.mediaDir, target.key)
	}

	if !exists {
		checkpoint, err := json.Marshal(postgresImportCheckpoint{
			Backup: backupFile, BackupSHA256: manifest.SHA256, Destination: destination,
		})
		if err != nil {
			return err
		}
		if err := atomicWrite(receiptFile, checkpoint); err != nil {
			return err
		}
	}
	if err := preparePostgresImportFiles(raw, manifest, backupFile, parent, target.mediaDir, targetKey, target.key); err != nil {
		return err
	}
	current, err = source.Load()
	if err != nil || !bytes.Equal(raw, current) {
		return errors.New("源快照在迁移期间改变，目标未写入；请停止旧服务并核对原备份")
	}
	if err := target.Save(raw); err != nil {
		return fmt.Errorf("写入 PostgreSQL 未确认；保留原件，核对后请用同一参数重试: %w", err)
	}
	committed, err := target.Load()
	if err != nil || !bytes.Equal(raw, committed) {
		return errors.New("PostgreSQL 写入回读未确认；核对后请用同一参数重试")
	}
	return nil
}

func readPostgresImportCheckpoint(path string) (postgresImportCheckpoint, bool, error) {
	var receipt postgresImportCheckpoint
	info, err := os.Lstat(path)
	if errors.Is(err, os.ErrNotExist) {
		return receipt, false, nil
	}
	if err != nil || !info.Mode().IsRegular() || !privatePostgresImportFile(info) || info.Size() > 8192 {
		return receipt, false, errors.New("迁移登记不是有效的私有文件")
	}
	raw, err := os.ReadFile(path)
	if err != nil || json.Unmarshal(raw, &receipt) != nil ||
		!filepath.IsAbs(receipt.Backup) || len(receipt.BackupSHA256) != 64 || len(receipt.Destination) != 64 {
		return receipt, false, errors.New("迁移登记无法校验，保留原件")
	}
	return receipt, true, nil
}

func preparePostgresImportFiles(raw []byte, manifest BackupManifest, backupFile, parent, mediaDir, keyFile string, key []byte) error {
	if _, err := os.Lstat(keyFile); errors.Is(err, os.ErrNotExist) {
		if err := atomicWrite(keyFile, key); err != nil {
			return err
		}
	} else if err := verifyPostgresImportKey(keyFile, key); err != nil {
		return err
	}
	if _, err := os.Lstat(mediaDir); !errors.Is(err, os.ErrNotExist) {
		return verifyPostgresImportMedia(raw, manifest, mediaDir, key)
	}
	stage, err := os.MkdirTemp(parent, ".postgres-import-*")
	if err != nil {
		return err
	}
	defer os.RemoveAll(stage)
	attachments := filepath.Join(stage, "order-media")
	if err := os.Mkdir(attachments, 0700); err != nil {
		return err
	}
	if err := restoreOrderMedia(raw, manifest, backupFile, stage, key); err != nil {
		return err
	}
	return os.Rename(attachments, mediaDir)
}

func verifyPostgresImportKey(path string, key []byte) error {
	info, err := os.Lstat(path)
	if err != nil || !info.Mode().IsRegular() || !privatePostgresImportFile(info) {
		return errors.New("迁移目标密钥不是可核验的私有文件，保留原件")
	}
	found, err := loadKey(path, false)
	if err != nil || !bytes.Equal(found, key) {
		return errors.New("迁移目标密钥与原备份不符，保留原件")
	}
	return nil
}

func verifyPostgresImportMedia(raw []byte, manifest BackupManifest, dir string, key []byte) error {
	info, err := os.Lstat(dir)
	if err != nil || !info.IsDir() || !privatePostgresImportFile(info) {
		return errors.New("迁移目标原件不是可核验的私有目录")
	}
	entries, err := os.ReadDir(dir)
	if err != nil || len(entries) != len(manifest.Media) {
		return errors.New("迁移目标原件与原备份不符，保留原件")
	}
	for _, entry := range entries {
		if !entry.Type().IsRegular() {
			return errors.New("迁移目标原件出现链接或未知资料，保留原件")
		}
	}
	return verifyOrderMediaDirectory(raw, manifest, dir, key)
}

func privatePostgresImportFile(info os.FileInfo) bool {
	return runtime.GOOS == "windows" || info.Mode().Perm()&0077 == 0
}
