// Created by Jobs on 2026年12月10日，星期四.
package main

import (
	"crypto/sha256"
	"encoding/hex"
	"errors"
	"io"
	"os"
	"path/filepath"
	"runtime"
	"strings"

	"repair-platform/internal/workbench"
)

type workbenchStore interface {
	workbench.Persistence
	Close() error
}

func readPostgresDSN(path, expectedSHA256 string) (string, error) {
	if !filepath.IsAbs(path) {
		return "", errors.New("PostgreSQL 连接配置须使用绝对文件路径")
	}
	info, err := os.Lstat(path)
	if err != nil || !info.Mode().IsRegular() || (runtime.GOOS != "windows" && info.Mode().Perm()&0077 != 0) {
		return "", errors.New("缺少私有 PostgreSQL 连接配置；请准备 postgres.dsn 普通文件（Unix 权限 0600）")
	}
	file, err := os.Open(path)
	if err != nil {
		return "", errors.New("无法读取 PostgreSQL 连接配置")
	}
	defer file.Close()
	opened, err := file.Stat()
	if err != nil || !os.SameFile(info, opened) {
		return "", errors.New("PostgreSQL 连接配置文件发生变化")
	}
	raw, err := io.ReadAll(io.LimitReader(file, 4097))
	if err != nil || len(raw) > 4096 {
		return "", errors.New("PostgreSQL 连接配置不可读取或超出上限")
	}
	if expectedSHA256 != "" {
		digest := sha256.Sum256(raw)
		if !strings.EqualFold(hex.EncodeToString(digest[:]), expectedSHA256) {
			return "", errors.New("PostgreSQL 连接配置与本轮确认的摘要不符，未连接数据库")
		}
	}
	dsn := strings.TrimSpace(string(raw))
	if dsn == "" || strings.ContainsAny(dsn, "\x00\r\n") {
		return "", errors.New("PostgreSQL 连接配置仅允许一行连接网址")
	}
	return dsn, nil
}

func openWorkbenchStore(mode, runtimeDir, dataDir, keyFile, expectedPostgresDSNSHA256 string, startService bool) (workbenchStore, error) {
	switch mode {
	case "postgres":
		if os.Getenv("WB_TIDB_DSN") != "" {
			return nil, errors.New("检测到 TiDB 配置，须显式迁移并为 PostgreSQL 使用独立运行目录")
		}
		dsn, err := readPostgresDSN(env("WB_POSTGRES_DSN_FILE", filepath.Join(runtimeDir, "postgres.dsn")), expectedPostgresDSNSHA256)
		if err != nil {
			return nil, err
		}
		return workbench.NewPostgresPersistence(dsn, dataDir, keyFile, startService)
	case "file":
		if startService {
			return workbench.NewFilePersistence(dataDir, keyFile)
		}
		return workbench.OpenFilePersistenceForReset(dataDir, keyFile)
	case "tidb":
		if startService {
			return nil, errors.New("常规部署使用 PostgreSQL 19.x；TiDB 仅保留迁移和离线维护")
		}
		return workbench.OpenTiDBMigrationSource(os.Getenv("WB_TIDB_DSN"), keyFile, os.Getenv("WB_REQUIRE_DB_TLS") == "true")
	default:
		return nil, errors.New("未知存储模式")
	}
}

func migrateToPostgres(sourceMode, sourceRuntime, sourceData, sourceKey, backupPath string) error {
	if sourceMode != "file" && sourceMode != "tidb" {
		return errors.New("迁移来源须明确选择 file 或 tidb")
	}
	if sourceMode == "file" && os.Getenv("WB_TIDB_DSN") != "" {
		return errors.New("当前仍有 TiDB 配置，请确认迁移来源")
	}
	target := os.Getenv("WB_POSTGRES_TARGET_RUNTIME_DIR")
	if !filepath.IsAbs(target) || !filepath.IsAbs(backupPath) {
		return errors.New("迁移须为 WB_POSTGRES_TARGET_RUNTIME_DIR 和 -migration-backup 指定绝对路径")
	}
	targetReal, err := filepath.EvalSymlinks(target)
	if err != nil {
		return errors.New("请先在独立目标运行目录准备 postgres.dsn")
	}
	backupParent, err := filepath.EvalSymlinks(filepath.Dir(backupPath))
	if err != nil {
		return errors.New("请先创建独立的迁移备份目录")
	}
	backupPath = filepath.Join(backupParent, filepath.Base(backupPath))
	for _, source := range []string{sourceRuntime, sourceData, filepath.Dir(sourceKey)} {
		absolute, err := filepath.Abs(source)
		if err != nil {
			return err
		}
		if resolved, err := filepath.EvalSymlinks(absolute); err == nil {
			absolute = resolved
		}
		if pathInside(absolute, targetReal) || pathInside(targetReal, absolute) {
			return errors.New("迁移目标不能覆盖旧实例或位于其目录内")
		}
		if pathInside(absolute, backupPath) {
			return errors.New("迁移备份须位于旧实例运行目录之外")
		}
	}
	for _, name := range []string{"data", "keys"} {
		info, err := os.Lstat(filepath.Join(targetReal, name))
		if !errors.Is(err, os.ErrNotExist) && (err != nil || !info.IsDir()) {
			return errors.New("迁移目标的数据和密钥目录不能为链接或非目录")
		}
	}
	if pathInside(targetReal, backupPath) {
		return errors.New("迁移备份须位于独立目标运行目录之外")
	}
	dsn, err := readPostgresDSN(filepath.Join(targetReal, "postgres.dsn"), "")
	if err != nil {
		return err
	}
	source, err := openWorkbenchStore(sourceMode, sourceRuntime, sourceData, sourceKey, "", false)
	if err != nil {
		return err
	}
	defer source.Close()
	destination, err := workbench.NewPostgresPersistence(dsn, filepath.Join(targetReal, "data"), sourceKey, false)
	if err != nil {
		return err
	}
	defer destination.Close()
	return workbench.ImportPostgresSnapshot(source, destination, sourceKey, filepath.Join(targetReal, "keys", "storage.key"), backupPath)
}

func pathInside(parent, child string) bool {
	relative, err := filepath.Rel(parent, child)
	return err == nil && relative != ".." && !strings.HasPrefix(relative, ".."+string(filepath.Separator))
}

func restoreWorkbenchStorage(mode, runtimeDir, dataDir, keyFile, backup, target string) error {
	switch mode {
	case "postgres":
		p, err := openWorkbenchStore(mode, runtimeDir, dataDir, keyFile, "", false)
		if err != nil {
			return err
		}
		defer p.Close()
		return workbench.RestorePostgresBackup(p.(*workbench.PostgresPersistence), backup, keyFile, dataDir, target)
	case "file":
		return workbench.RestoreBackup(backup, keyFile, dataDir, target)
	default:
		return errors.New("TiDB 请先迁移为独立 PostgreSQL 19 实例，再执行隔离恢复")
	}
}

func clearWorkbenchStorage(p workbenchStore, backup string) error {
	switch database := p.(type) {
	case *workbench.PostgresPersistence:
		return database.ClearApplicationSnapshot(backup)
	case *workbench.FilePersistence:
		return database.ClearApplicationSnapshot(backup)
	case *workbench.TiDBPersistence:
		if backup != "" {
			return database.ClearApplicationSnapshotFromBackup(backup)
		}
		return database.ClearApplicationSnapshot()
	default:
		return errors.New("清零目标不受支持")
	}
}
