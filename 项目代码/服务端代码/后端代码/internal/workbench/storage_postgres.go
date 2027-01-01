// Created by Jobs on 2026年12月10日，星期四.
package workbench

import (
	"bytes"
	"context"
	"encoding/json"
	"errors"
	"fmt"
	"net"
	"net/url"
	"os"
	"path/filepath"
	"strconv"
	"strings"
	"sync"
	"time"

	"github.com/jackc/pgx/v5"
)

const postgresSnapshotTable = "public.v38_workbench_snapshot"

type PostgresPersistence struct {
	mu       sync.Mutex
	conn     *pgx.Conn
	key      []byte
	revision int64
	mediaDir string
}

// Keep one session and an application-specific advisory lock. A lost session
// must fail writes until the service restarts and reads the committed revision.
func NewPostgresPersistence(dsn, dataDir, keyFile string, startService bool) (*PostgresPersistence, error) {
	config, err := postgresConnectionConfig(dsn)
	if err != nil {
		return nil, err
	}
	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()
	conn, err := pgx.ConnectConfig(ctx, config)
	if err != nil {
		return nil, errors.New("无法连接 PostgreSQL，请检查地址、访问权限和 TLS 配置")
	}
	var complete bool
	defer func() {
		if !complete {
			_ = conn.Close(context.Background())
		}
	}()

	var version string
	if err := conn.QueryRow(ctx, "SHOW server_version_num").Scan(&version); err != nil {
		return nil, errors.New("无法核对 PostgreSQL 服务版本")
	}
	number, err := strconv.Atoi(version)
	if err != nil || number/10000 != 19 {
		return nil, fmt.Errorf("维修工作台只支持 PostgreSQL 19.x，服务端版本号为 %q", version)
	}
	var acquired bool
	if err := conn.QueryRow(ctx, "SELECT pg_try_advisory_lock(1380991569, 38)").Scan(&acquired); err != nil || !acquired {
		return nil, errors.New("同一 PostgreSQL 数据库已有维修工作台或迁移进程，停止后才能继续")
	}

	const create = "CREATE TABLE IF NOT EXISTS " + postgresSnapshotTable + ` (
		id smallint PRIMARY KEY CHECK (id = 1),
		revision bigint NOT NULL CHECK (revision > 0),
		payload bytea,
		updated_at timestamptz NOT NULL DEFAULT now()
	)`
	if _, err := conn.Exec(ctx, create); err != nil {
		return nil, errors.New("无法准备维修工作台快照表，请检查数据库专用角色的表权限")
	}
	var revision int64
	var cleared bool
	err = conn.QueryRow(ctx, "SELECT revision,payload IS NULL FROM "+postgresSnapshotTable+" WHERE id=1").Scan(&revision, &cleared)
	if err != nil && !errors.Is(err, pgx.ErrNoRows) {
		return nil, errors.New("无法读取维修工作台快照表")
	}
	if startService && revision == 0 {
		for _, candidate := range []string{filepath.Join(dataDir, "snapshot.enc"), filepath.Join(dataDir, postgresImportReceipt), keyFile} {
			if _, err := os.Lstat(candidate); !errors.Is(err, os.ErrNotExist) {
				return nil, errors.New("发现旧快照、既有密钥或不可核对的存储状态，但目标 PostgreSQL 未初始化；请核对目标并执行显式迁移")
			}
		}
	}
	key, err := loadKey(keyFile, startService && (revision == 0 || cleared))
	if err != nil {
		return nil, err
	}
	complete = true
	return &PostgresPersistence{
		conn: conn, key: key, revision: revision,
		mediaDir: filepath.Join(dataDir, "postgres-order-media"),
	}, nil
}

func postgresConnectionConfig(dsn string) (*pgx.ConnConfig, error) {
	address, err := url.Parse(dsn)
	if err != nil || (address.Scheme != "postgresql" && address.Scheme != "postgres") ||
		address.Hostname() == "" || len(strings.Trim(address.Path, "/")) == 0 || address.Fragment != "" {
		return nil, errors.New("需配置含主机和专用数据库名的 PostgreSQL 连接网址")
	}
	// Connection identity is explicit. Do not let URI query settings select a
	// different service file, database or server from the one shown to the operator.
	query, err := url.ParseQuery(address.RawQuery)
	for _, key := range []string{"host", "hostaddr", "port", "dbname", "service", "servicefile"} {
		if query.Has(key) {
			return nil, errors.New("PostgreSQL 连接参数须在网址的主机、端口和路径中指定")
		}
	}
	if err != nil {
		return nil, errors.New("PostgreSQL 连接参数无效")
	}
	if !postgresLoopback(address.Hostname()) && query.Get("sslmode") != "verify-full" {
		return nil, errors.New("非回环 PostgreSQL 必须使用 sslmode=verify-full")
	}
	config, err := pgx.ParseConfig(dsn)
	if err != nil || config.Host != address.Hostname() {
		return nil, errors.New("无法解析 PostgreSQL 连接配置")
	}
	for _, fallback := range config.Fallbacks {
		if fallback.Host != config.Host {
			return nil, errors.New("维修工作台拒绝未明确指定的 PostgreSQL 后备主机")
		}
	}
	return config, nil
}

func postgresLoopback(host string) bool {
	ip := net.ParseIP(host)
	return strings.EqualFold(host, "localhost") || (ip != nil && ip.IsLoopback())
}

func (p *PostgresPersistence) Load() ([]byte, error) {
	p.mu.Lock()
	defer p.mu.Unlock()
	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()
	return p.load(ctx)
}

func (p *PostgresPersistence) load(ctx context.Context) ([]byte, error) {
	var revision int64
	var encrypted []byte
	err := p.conn.QueryRow(ctx, "SELECT revision,payload FROM "+postgresSnapshotTable+" WHERE id=1").Scan(&revision, &encrypted)
	if errors.Is(err, pgx.ErrNoRows) && p.revision == 0 {
		return nil, nil
	}
	if err != nil || revision != p.revision {
		return nil, errors.New("PostgreSQL 快照版本已变化或不可读取；请停止并重新核对")
	}
	if encrypted == nil {
		return nil, nil
	}
	return unseal(p.key, encrypted)
}

func (p *PostgresPersistence) Save(raw []byte) error {
	if !json.Valid(raw) {
		return errors.New("业务快照不是合法 JSON")
	}
	encrypted, err := seal(p.key, raw)
	if err != nil {
		return err
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()
	return p.save(ctx, encrypted)
}

func (p *PostgresPersistence) save(ctx context.Context, encrypted []byte) error {
	if p.revision == 0 {
		tag, err := p.conn.Exec(ctx, "INSERT INTO "+postgresSnapshotTable+"(id,revision,payload) VALUES(1,1,$1) ON CONFLICT DO NOTHING", encrypted)
		if err != nil || tag.RowsAffected() != 1 {
			return errors.New("未能写入新 PostgreSQL 快照，目标已有数据或连接中断")
		}
	} else {
		tag, err := p.conn.Exec(ctx, "UPDATE "+postgresSnapshotTable+" SET revision=revision+1,payload=$1,updated_at=now() WHERE id=1 AND revision=$2", encrypted, p.revision)
		if err != nil || tag.RowsAffected() != 1 {
			return errors.New("未能写入 PostgreSQL 快照，原快照版本已变化或连接中断")
		}
	}
	p.revision++
	return nil
}

func (p *PostgresPersistence) Close() error {
	p.mu.Lock()
	defer p.mu.Unlock()
	ctx, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	return p.conn.Close(ctx)
}

// A cleared snapshot retains its revision, so stale writers cannot recreate a
// previously deleted row and a fresh SQL endpoint cannot be mistaken for it.
func (p *PostgresPersistence) ClearApplicationSnapshot(backupFile string) error {
	var backedUp []byte
	if backupFile != "" {
		backup, err := loadVerifiedClearBackup(backupFile, p.key)
		if err != nil {
			return err
		}
		backedUp = backup
	}
	p.mu.Lock()
	defer p.mu.Unlock()
	ctx, cancel := context.WithTimeout(context.Background(), 10*time.Second)
	defer cancel()
	if p.revision == 0 {
		return errors.New("当前 PostgreSQL 尚无已登记的维修平台实例")
	}
	current, err := p.load(ctx)
	if err != nil || current == nil {
		return err
	}
	if backupFile != "" && !bytes.Equal(current, backedUp) {
		return errors.New("PostgreSQL 含尚未备份的业务数据，拒绝清零")
	}
	return p.save(ctx, nil)
}
