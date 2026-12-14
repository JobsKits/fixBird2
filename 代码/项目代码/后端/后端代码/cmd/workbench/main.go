// Created by Jobs on 2026年10月13日，星期二.
package main

import (
	"context"
	"crypto/tls"
	"crypto/x509"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"log"
	"net"
	"net/http"
	"os"
	"os/signal"
	"path/filepath"
	"runtime"
	"strconv"
	"strings"
	"sync"
	"syscall"
	"time"

	"repair-platform/internal/workbench"
)

func env(key, fallback string) string {
	if value := strings.TrimSpace(os.Getenv(key)); value != "" {
		return value
	}
	return fallback
}

func main() {
	if err := run(); err != nil {
		log.Print(err)
		os.Exit(1)
	}
}

func run() error {
	backup := flag.String("backup", "", "写入新的独立加密备份文件，不包括密钥")
	restore := flag.String("restore", "", "读取加密备份，必须同时提供 -restore-target 新目录")
	restoreTarget := flag.String("restore-target", "", "全新的隔离恢复目录，禁止覆盖现有目录")
	clearStorage := flag.Bool("clear-storage", false, "停止服务后清零当前数据库中的本应用快照")
	resetFileStorage := flag.Bool("reset-file-storage", false, "停止服务后清零本应用的本地加密快照")
	confirmClear := flag.Bool("confirm-clear-storage", false, "明确确认已停止写入且同意清零本应用数据")
	clearBackup := flag.String("clear-storage-backup", "", "备份后清零时引用已验证备份，拒绝删除备份之后的新写入")
	lanCertificateDir := flag.String("prepare-lan-tls", "", "在新的会话目录生成本地调试证书")
	lanCertificateIP := flag.String("lan-ip", "", "额外纳入证书的局域网私有IPv4")
	localCADir := flag.String("local-ca-dir", "", "保存并复用本地调试CA的绝对目录")
	migratePostgres := flag.String("migrate-postgres-from", "", "将已停止的 file 或 tidb 实例迁移到独立 PostgreSQL 19 目标")
	migrationBackup := flag.String("migration-backup", "", "迁移前写入的加密备份绝对路径；中断后使用原路径重试")
	verifyPostgresDSN := flag.Bool("verify-postgres-dsn", false, "用本次私有部署登记核对 PostgreSQL 连接配置")
	flag.Parse()
	migrating := *migratePostgres != "" || *migrationBackup != ""
	if *lanCertificateDir != "" || *lanCertificateIP != "" || *localCADir != "" {
		if migrating || *clearStorage || *resetFileStorage || *confirmClear || *clearBackup != "" || *backup != "" || *restore != "" || *restoreTarget != "" || *verifyPostgresDSN {
			return errors.New("生成调试证书不能与存储操作混用")
		}
		return prepareLANTLS(*lanCertificateDir, *lanCertificateIP, *localCADir)
	}
	if *verifyPostgresDSN && (migrating || *restore != "" || *restoreTarget != "") {
		return errors.New("部署连接摘要不能与迁移或隔离恢复参数混用")
	}
	clearing := *clearStorage || *resetFileStorage || *confirmClear || *clearBackup != ""
	if clearing && (migrating || *clearStorage == *resetFileStorage || !*confirmClear || *backup != "" || *restore != "" || *restoreTarget != "") {
		return errors.New("清零须选择一种存储并提供-confirm-clear-storage，不能与备份或恢复参数混用")
	}
	runtimeDir, pathErr := configuredRuntimeDir()
	if pathErr != nil {
		return pathErr
	}
	dataDir := env("WB_DATA_DIR", filepath.Join(runtimeDir, "data"))
	keyFile := env("WB_KEY_FILE", filepath.Join(filepath.Dir(dataDir), "keys", "storage.key"))
	if migrating {
		if *backup != "" || *restore != "" || *restoreTarget != "" {
			return errors.New("PostgreSQL 迁移不能与其它存储操作混用")
		}
		if err := migrateToPostgres(*migratePostgres, runtimeDir, dataDir, keyFile, *migrationBackup); err != nil {
			return err
		}
		log.Print("已向独立 PostgreSQL 19 目标写入并保留源快照、原件和加密备份")
		return nil
	}
	storageMode := env("WB_STORAGE_MODE", "postgres")
	if *resetFileStorage {
		if os.Getenv("WB_TIDB_DSN") != "" || env("WB_STORAGE_MODE", "file") != "file" {
			return errors.New("文件清零与实际存储模式不一致")
		}
		storageMode = "file"
	}
	if *clearStorage && storageMode == "file" {
		return errors.New("数据库清零与实际存储模式不一致")
	}
	if *restore != "" {
		if err := restoreWorkbenchStorage(storageMode, runtimeDir, dataDir, keyFile, *restore, *restoreTarget); err != nil {
			return err
		}
		log.Print("隔离恢复完成；已合并最新账号及工单授权、证据删除与审计记录，旧会话不会复用")
		return nil
	}
	if *verifyPostgresDSN && storageMode != "postgres" {
		return errors.New("部署连接摘要只能用于 PostgreSQL")
	}
	expectedPostgresDSNSHA256 := ""
	if *verifyPostgresDSN {
		expectedPostgresDSNSHA256 = os.Getenv("WB_EXPECTED_POSTGRES_DSN_SHA256")
		if len(expectedPostgresDSNSHA256) != 64 {
			return errors.New("缺少有效的 PostgreSQL 连接登记摘要")
		}
	}
	p, err := openWorkbenchStore(storageMode, runtimeDir, dataDir, keyFile, expectedPostgresDSNSHA256, !clearing && *backup == "")
	if err != nil {
		return err
	}
	defer p.Close()
	if clearing {
		if err := clearWorkbenchStorage(p, *clearBackup); err != nil {
			return err
		}
		log.Print("本应用聚合快照已清零。数据库、权限及其它记录保留")
		return nil
	}
	if *backup != "" {
		_, err = workbench.WriteBackup(p, keyFile, *backup)
		if err != nil {
			return err
		}
		log.Print("完整加密备份与摘要清单已写入；密钥须另行安全保管")
		return nil
	}
	projectDir, pathErr := configuredProjectDir()
	if pathErr != nil {
		return pathErr
	}
	website, err := loadWebsite(filepath.Join(projectDir, "代码", "项目官网"))
	if err != nil {
		return fmt.Errorf("项目官网资源未就绪：%w", err)
	}
	address := env("WB_ADDR", "127.0.0.1:8098")
	host, _, err := net.SplitHostPort(address)
	ip := net.ParseIP(host)
	if err != nil || (host != "localhost" && (ip == nil || !ip.IsLoopback())) {
		return errors.New("WB_ADDR须为本机回环地址，局域网联调使用独立HTTPS监听")
	}
	svc, err := workbench.New(p)
	if err != nil {
		return err
	}
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	go func() {
		ticker := time.NewTicker(time.Minute)
		defer ticker.Stop()
		for {
			if taskErr := svc.RunScheduledTasks(ctx); taskErr != nil && ctx.Err() == nil {
				log.Print("自动验收扫描失败，请核对存储与待办")
			}
			select {
			case <-ctx.Done():
				return
			case <-ticker.C:
			}
		}
	}()
	monitor := &backupMonitor{Configured: env("WB_BACKUP_DIR", "") != ""}
	if monitor.Configured {
		minutes, parseErr := strconv.Atoi(env("WB_BACKUP_INTERVAL_MINUTES", "1440"))
		if parseErr != nil || minutes < 1 {
			return errors.New("WB_BACKUP_INTERVAL_MINUTES必须是正整数")
		}
		go monitor.run(ctx, p, keyFile, env("WB_BACKUP_DIR", ""), time.Duration(minutes)*time.Minute)
	}
	business := clientHandler(
		svc.Handler(env("WB_WEB_DIR", filepath.Join(projectDir, "代码/项目代码/前端/PC端/Web/维修工作台"))),
		env("WB_ADMIN_DIR", filepath.Join(projectDir, "代码/项目代码/前端/后台管理端/Web")),
		env("WB_ADMIN_FLUTTER_DIR", filepath.Join(projectDir, "代码/项目代码/前端/后台管理端/Flutter/Dist/Web")),
		env("WB_CLIENT_FLUTTER_DIR", filepath.Join(projectDir, "代码/项目代码/前端/移动端/Flutter/Dist/Web")),
		env("WB_ADMIN_CONTRACT_DIR", filepath.Join(projectDir, "代码/项目代码/前端/后台管理端/共享契约")),
		website,
	)
	handler := http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		if r.Method == http.MethodGet && r.URL.Path == "/securityz" {
			w.Header().Set("Content-Type", "application/json")
			w.Header().Set("Cache-Control", "no-store")
			monitor.mu.Lock()
			defer monitor.mu.Unlock()
			_ = json.NewEncoder(w).Encode(map[string]any{"demoOnly": true, "configured": monitor.Configured, "lastAttempt": monitor.LastAttempt, "lastSuccess": monitor.LastSuccess, "error": monitor.Error, "storage": map[string]string{"postgres": "PostgreSQL 19 encrypted snapshot", "file": "local encrypted snapshot"}[storageMode]})
			return
		}
		business.ServeHTTP(w, r)
	})
	localTLS := tlsFiles{cert: env("WB_LOCAL_TLS_CERT", ""), key: env("WB_LOCAL_TLS_KEY", "")}
	lanTLS := tlsFiles{cert: env("WB_LAN_TLS_CERT", ""), key: env("WB_LAN_TLS_KEY", "")}
	return serveWorkbench(ctx, handler, address, localTLS, env("WB_LAN_ADDR", ""), lanTLS)
}

type tlsFiles struct {
	cert string
	key  string
}

func (files tlsFiles) config(host, label string) (*tls.Config, error) {
	if files.cert == "" || files.key == "" {
		return nil, fmt.Errorf("%sHTTPS须同时提供证书与私钥", label)
	}
	certificate, err := tls.LoadX509KeyPair(files.cert, files.key)
	if err != nil {
		return nil, fmt.Errorf("无法加载%sTLS材料：%w", label, err)
	}
	leaf, err := x509.ParseCertificate(certificate.Certificate[0])
	if err != nil {
		return nil, fmt.Errorf("无法解析%s服务证书：%w", label, err)
	}
	if err := leaf.VerifyHostname(host); err != nil {
		return nil, fmt.Errorf("%s证书与监听地址不匹配：%w", label, err)
	}
	return &tls.Config{Certificates: []tls.Certificate{certificate}, MinVersion: tls.VersionTLS12}, nil
}

func serveWorkbench(ctx context.Context, handler http.Handler, loopbackAddr string, loopbackTLS tlsFiles, lanAddr string, lanTLS tlsFiles) error {
	newServer := func(address string) *http.Server {
		return &http.Server{Addr: address, Handler: handler, ReadHeaderTimeout: 5 * time.Second, ReadTimeout: 30 * time.Second, WriteTimeout: 30 * time.Second, IdleTimeout: 60 * time.Second}
	}
	loopback := newServer(loopbackAddr)
	if loopbackTLS != (tlsFiles{}) {
		host, _, err := net.SplitHostPort(loopbackAddr)
		if err != nil {
			return err
		}
		loopback.TLSConfig, err = loopbackTLS.config(host, "本机")
		if err != nil {
			return err
		}
	}
	servers := []*http.Server{loopback}
	listeners := make([]net.Listener, 0, 2)
	defer func() {
		for _, listener := range listeners {
			_ = listener.Close()
		}
	}()
	local, err := net.Listen("tcp", loopbackAddr)
	if err != nil {
		return err
	}
	listeners = append(listeners, local)
	if lanAddr != "" || lanTLS != (tlsFiles{}) {
		host, _, err := net.SplitHostPort(lanAddr)
		ip := net.ParseIP(host)
		if err != nil || ip.To4() == nil || !ip.IsPrivate() {
			return errors.New("局域网联调须绑定指定的私有IPv4")
		}
		lan := newServer(lanAddr)
		lan.TLSConfig, err = lanTLS.config(host, "局域网")
		if err != nil {
			return err
		}
		lanListener, err := net.Listen("tcp4", lanAddr)
		if err != nil {
			return err
		}
		servers = append(servers, lan)
		listeners = append(listeners, lanListener)
	}
	results := make(chan error, len(servers))
	for index, server := range servers {
		listener := listeners[index]
		if server.TLSConfig != nil {
			label := "本机调试"
			if index != 0 {
				label = "局域网真机联调"
			}
			log.Printf("啄木鸟维修平台 · %s · https://%s/", label, server.Addr)
			go func() { results <- server.ServeTLS(listener, "", "") }()
		} else {
			log.Printf("啄木鸟维修平台 · 合成演示 · http://%s/", server.Addr)
			go func() { results <- server.Serve(listener) }()
		}
	}
	var serveErr error
	select {
	case <-ctx.Done():
	case serveErr = <-results:
	}
	shutdown, cancel := context.WithTimeout(context.Background(), 5*time.Second)
	defer cancel()
	for _, server := range servers {
		if err := server.Shutdown(shutdown); err != nil {
			_ = server.Close()
		}
	}
	if !errors.Is(serveErr, http.ErrServerClosed) {
		return serveErr
	}
	return nil
}

type backupMonitor struct {
	mu          sync.Mutex
	Configured  bool
	LastAttempt time.Time
	LastSuccess time.Time
	Error       string
}

func (m *backupMonitor) run(ctx context.Context, p workbench.Persistence, keyFile, dir string, interval time.Duration) {
	ticker := time.NewTicker(interval)
	defer ticker.Stop()
	for {
		now := time.Now().UTC()
		m.mu.Lock()
		m.LastAttempt = now
		m.mu.Unlock()
		manifest, err := workbench.WriteBackup(p, keyFile, filepath.Join(dir, fmt.Sprintf("workbench-%s.wbbak", now.Format("20060102T150405.000000000Z"))))
		m.mu.Lock()
		if err != nil {
			m.Error = "备份失败，请检查独立目标和密钥"
			log.Print(m.Error)
		} else {
			m.Error = ""
			m.LastSuccess = manifest.CreatedAt
		}
		m.mu.Unlock()
		select {
		case <-ctx.Done():
			return
		case <-ticker.C:
		}
	}
}

// 运行资料从当前用户环境解析，与公共SDK及项目源码分别保存。
func configuredRuntimeDir() (string, error) {
	if value := strings.TrimSpace(os.Getenv("WB_RUNTIME_DIR")); value != "" {
		return filepath.Abs(value)
	}
	home, err := os.UserHomeDir()
	if err != nil {
		return "", err
	}
	var base string
	switch runtime.GOOS {
	case "darwin":
		base = filepath.Join(home, "Library", "Application Support")
	case "windows":
		base = env("LOCALAPPDATA", filepath.Join(home, "AppData", "Local"))
	default:
		base = env("XDG_STATE_HOME", filepath.Join(home, ".local", "state"))
	}
	return filepath.Join(base, "JobsSoftwareProjects", "RepairWorkbench", "Runtime"), nil
}

// 分发二进制可随完整工程定位；机器运行目录启动时由入口明确传入项目位置。
func configuredProjectDir() (string, error) {
	if value := strings.TrimSpace(os.Getenv("WB_PROJECT_ROOT")); value != "" {
		return filepath.Abs(value)
	}
	executable, err := os.Executable()
	if err != nil {
		return "", err
	}
	for current := filepath.Dir(executable); ; current = filepath.Dir(current) {
		if info, err := os.Stat(filepath.Join(current, "代码", "项目代码", "后端", "后端代码", "go.mod")); err == nil && !info.IsDir() {
			return current, nil
		}
		if parent := filepath.Dir(current); parent == current {
			break
		}
	}
	return "", errors.New("找不到项目资料；请通过部署入口启动，或用WB_PROJECT_ROOT指定完整项目根目录")
}
