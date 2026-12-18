// Created by Jobs.
package workbench

import (
	"context"
	"crypto/tls"
	"crypto/x509"
	"encoding/json"
	"io"
	"net/http"
	"net/url"
	"os"
	"path/filepath"
	"runtime"
	"strings"
	"time"
)

// 只转发约定的监控字段。浏览器不能指定上游地址或取得服务间凭据。
type monitorService struct {
	Role      string `json:"role"`
	Status    string `json:"status"`
	Stage     string `json:"stage"`
	LatencyMS *int   `json:"latencyMs"`
}

type monitorSnapshot struct {
	CheckedAt time.Time        `json:"checkedAt,omitzero"`
	Status    string           `json:"status"`
	Services  []monitorService `json:"services,omitempty"`
}

func (s *Service) jobsIMMonitor(w http.ResponseWriter, r *http.Request, actor Actor) {
	if actor.Role != "admin" {
		writeFailure(w, fail(403, "forbidden", "仅管理员可查看服务监控"))
		return
	}
	snapshot := readJobsIMMonitor(r.Context())
	// 外部请求期间不占用业务锁，完成后重新检查会话。
	current, err := s.authenticate(bearer(r))
	if err != nil {
		writeFailure(w, err)
		return
	}
	if current.ID != actor.ID || current.Role != "admin" {
		writeFailure(w, fail(403, "forbidden", "管理权限已变更"))
		return
	}
	writeJSON(w, 200, snapshot)
}

func monitorToken(path string) string {
	if !filepath.IsAbs(path) {
		return ""
	}
	info, err := os.Lstat(path)
	if err != nil || !info.Mode().IsRegular() || info.Size() > 258 || runtime.GOOS != "windows" && info.Mode().Perm()&0077 != 0 {
		return ""
	}
	file, err := os.Open(path)
	if err != nil {
		return ""
	}
	defer file.Close()
	opened, err := file.Stat()
	if err != nil || !os.SameFile(info, opened) {
		return ""
	}
	data, err := io.ReadAll(io.LimitReader(file, 259))
	if err != nil || len(data) > 258 {
		return ""
	}
	value := strings.TrimSuffix(string(data), "\n")
	if len(value) < len(data) {
		value = strings.TrimSuffix(value, "\r")
	}
	if len(value) < 32 || len(value) > 256 || strings.IndexFunc(value, func(r rune) bool { return r < 33 || r > 126 }) != -1 {
		return ""
	}
	return value
}

func readJobsIMMonitor(ctx context.Context) monitorSnapshot {
	origin, file := os.Getenv("WB_JOBSIM_URL"), os.Getenv("WB_JOBSIM_MONITOR_TOKEN_FILE")
	if origin == "" && file == "" {
		return monitorSnapshot{Status: "unconfigured"}
	}
	invalid := monitorSnapshot{Status: "configuration"}
	endpoint, err := url.Parse(origin)
	if err != nil || endpoint.Scheme != "https" || endpoint.Hostname() == "" || endpoint.User != nil || endpoint.RawQuery != "" || endpoint.ForceQuery || endpoint.Fragment != "" || !oneOf(endpoint.EscapedPath(), "", "/") {
		return invalid
	}
	token := monitorToken(file)
	if token == "" {
		return invalid
	}
	endpoint.Path = "/api/host/monitor"
	transport := &http.Transport{DisableKeepAlives: true}
	if path := os.Getenv("WB_JOBSIM_CA_FILE"); path != "" {
		if !filepath.IsAbs(path) {
			return invalid
		}
		pem, err := os.ReadFile(path)
		pool := x509.NewCertPool()
		if err != nil || !pool.AppendCertsFromPEM(pem) {
			return invalid
		}
		transport.TLSClientConfig = &tls.Config{RootCAs: pool, MinVersion: tls.VersionTLS12}
	}
	// JobsIM 探针限时两秒，留出传输余量以便收到各角色的超时状态。
	client := &http.Client{Transport: transport, Timeout: 2250 * time.Millisecond, CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
	req, err := http.NewRequestWithContext(ctx, "GET", endpoint.String(), nil)
	if err != nil {
		return invalid
	}
	req.Header.Set("Authorization", "Bearer "+token)
	offline := monitorSnapshot{Status: "unavailable"}
	response, err := client.Do(req)
	if err != nil {
		return offline
	}
	defer response.Body.Close()
	if response.StatusCode == 401 || response.StatusCode == 403 {
		return monitorSnapshot{Status: "denied"}
	}
	if response.StatusCode != 200 {
		return offline
	}
	var result monitorSnapshot
	raw, err := io.ReadAll(io.LimitReader(response.Body, 32769))
	if err != nil || len(raw) > 32768 || json.Unmarshal(raw, &result) != nil || !result.valid() {
		return offline
	}
	if age := time.Since(result.CheckedAt); age > 15*time.Second || age < -5*time.Second {
		return monitorSnapshot{Status: "stale"}
	}
	return result
}

func (data monitorSnapshot) valid() bool {
	roles := []string{"gateway", "identity", "directory", "conversation", "message", "media", "control", "journal", "governance", "sync"}
	if len(data.Services) != len(roles) || data.CheckedAt.IsZero() {
		return false
	}
	seen := map[string]bool{}
	worst := "healthy"
	for _, row := range data.Services {
		if seen[row.Role] || !oneOf(row.Role, roles...) || row.LatencyMS == nil || *row.LatencyMS < 0 || !oneOf(row.Status, "healthy", "overloaded", "failed") || !oneOf(row.Stage, "ok", "http", "timeout", "database", "pool", "jetstream", "latency") {
			return false
		}
		seen[row.Role] = true
		if row.Status == "failed" || row.Status == "overloaded" && worst == "healthy" {
			worst = row.Status
		}
	}
	return data.Status == worst
}
