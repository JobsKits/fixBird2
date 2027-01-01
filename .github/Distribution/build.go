// 在仓库根目录运行 go run .github/Distribution/build.go。只依赖 Go 标准库。
package main

import (
	"archive/tar"
	"archive/zip"
	"bytes"
	"compress/gzip"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"go/ast"
	"go/build"
	"go/parser"
	"go/token"
	"io"
	"io/fs"
	"maps"
	"net"
	"net/http"
	"os"
	"os/exec"
	"path/filepath"
	"runtime"
	"slices"
	"strings"
	"time"
)

const backend = "项目代码/服务端代码/后端代码"

const (
	product = "RepairWorkbench"
	entry   = "workbench"
	tests   = ".测试/后端/单元"
	health  = "/api/v38/healthz"
)

func mapTest(rel string) string { return rel }

const front = "项目代码/大前端代码/"
const pc = front + "PC／Web端代码/Web/维修工作台/"
const admin = front + "后台管理端/Web/"
const shared = front + "共享组件/Flutter/assets/"
const contract = front + "后台管理端/共享契约/"
const site = ".官网/"

func publicFiles() map[string]string {
	files := map[string]string{}
	for dir, names := range map[string]string{
		pc:       "app.js appearance.js assets/RepairLogo.png data.js index.html localization.js navigation-sound.js personal.js styles.css",
		admin:    "app.mjs assets/RepairLogo.png core.mjs index.html localization.js styles.css support-logs.mjs support-logs.css workbench-i18n.mjs workbench.css workbench.mjs",
		contract: "admin-ui.json",
		shared:   "NotoSansCJK-OFL.txt NotoSansCJKsc-Regular.otf NotoSansSC-OFL.txt NotoSansSC.ttf NotoSerifTibetan-OFL.txt NotoSerifTibetan.ttf ui-l10n.json",
		site:     "index.html diagrams.html styles.css scene.js technician.jpg diagram-architecture.js diagram-assets.js diagram-viewport.js diagrams.js page-jump.css page-jump.js",
	} {
		for _, name := range strings.Fields(names) {
			files[dir+name] = dir + name
		}
	}
	return files
}

func serverEnv(addr, base, tmp string) []string {
	return []string{"WB_ADDR=" + addr, "WB_RUNTIME_DIR=" + tmp, "WB_PROJECT_ROOT=" + base, "WB_STORAGE_MODE=file"}
}

func probes() map[string]string {
	return map[string]string{"/": "", "/app.js": pc + "app.js", "/admin/": admin + "index.html",
		"/admin/app.mjs": admin + "app.mjs", "/admin-contract/admin-ui.json": contract + "admin-ui.json",
		"/admin/support-logs.mjs": admin + "support-logs.mjs", "/admin/support-logs.css": admin + "support-logs.css",
		"/admin-font/ui-l10n.json": shared + "ui-l10n.json", "/website/": "", "/website/scene.js": site + "scene.js"}
}

func goCmd(args ...string) *exec.Cmd {
	c := exec.Command("go", args...)
	c.Dir = backend
	c.Env = append(os.Environ(), "GOWORK=off", "CGO_ENABLED=0", "GOFLAGS=",
		"WB_TEST_TIDB_DSN=", "WB_TEST_WRITER_LOCK_CHILD=")
	c.Stderr = os.Stderr
	return c
}

func runGo(args ...string) error {
	fmt.Println("go", strings.Join(args, " "))
	c := goCmd(args...)
	c.Stdout = os.Stdout
	return c.Run()
}

type inventory struct {
	Files    map[string][]string
	Optional []string
}

func testFiles() (inventory, error) {
	var inv inventory
	raw, err := os.ReadFile(".github/Distribution/tests.json")
	if err != nil {
		return inv, err
	}
	if err := json.Unmarshal(raw, &inv); err != nil {
		return inv, err
	}
	var count int
	err = filepath.WalkDir(tests, func(path string, d fs.DirEntry, err error) error {
		if err != nil {
			return err
		}
		if d.IsDir() || !strings.HasSuffix(path, "_test.go") {
			return nil
		}
		rel, err := filepath.Rel(tests, path)
		if err != nil {
			return err
		}
		want, ok := inv.Files[filepath.ToSlash(rel)]
		if !ok || !d.Type().IsRegular() {
			return fmt.Errorf("未声明或异常测试文件 %s", rel)
		}
		tree, err := parser.ParseFile(token.NewFileSet(), path, nil, parser.SkipObjectResolution)
		if err != nil {
			return err
		}
		var got []string
		for _, decl := range tree.Decls {
			fn, ok := decl.(*ast.FuncDecl)
			if ok && fn.Recv == nil && strings.HasPrefix(fn.Name.Name, "Test") {
				got = append(got, fn.Name.Name)
			}
		}
		slices.Sort(got)
		if !slices.Equal(got, want) {
			return fmt.Errorf("%s 的测试名称与 tests.json 不一致", rel)
		}
		count++
		return nil
	})
	if err != nil {
		return inv, err
	}
	if count == 0 || count != len(inv.Files) {
		return inv, fmt.Errorf("预期 %d 份测试，找到 %d", len(inv.Files), count)
	}
	return inv, nil
}

func verifyResult(output []byte, want map[string]bool, optional []string) error {
	dec := json.NewDecoder(bytes.NewReader(output))
	passed := 0
	for {
		var event struct{ Action, Test string }
		err := dec.Decode(&event)
		if err == io.EOF {
			break
		}
		if err != nil {
			return err
		}
		if event.Test == "" || strings.Contains(event.Test, "/") || (event.Action != "pass" && event.Action != "skip") {
			continue
		}
		if !want[event.Test] {
			return fmt.Errorf("未登记或重复的用例 %s", event.Test)
		}
		delete(want, event.Test)
		if event.Action == "skip" {
			if !slices.Contains(optional, event.Test) {
				return fmt.Errorf("意外跳过 %s", event.Test)
			}
			fmt.Println("条件不满足，跳过", event.Test)
		} else {
			passed++
		}
	}
	if passed == 0 || len(want) != 0 {
		return fmt.Errorf("回归结果不完整，通过 %d，缺失 %v", passed, slices.Sorted(maps.Keys(want)))
	}
	fmt.Println("实际通过顶层测试", passed)
	return nil
}

// 后端测试与源码分开维护。使用临时 overlay，避免直接 go test 得到零条通过。
func testBackend(tmp string) error {
	mod, err := goCmd("env", "GOMOD").Output()
	if err != nil {
		return err
	}
	dir := filepath.Dir(strings.TrimSpace(string(mod)))
	src, err := filepath.Abs(tests)
	if err != nil {
		return err
	}
	inv, err := testFiles()
	if err != nil {
		return err
	}
	want := map[string]bool{}
	replace := map[string]string{}
	var active []string
	err = filepath.WalkDir(src, func(path string, d fs.DirEntry, err error) error {
		if err != nil {
			return err
		}
		if d.IsDir() || !strings.HasSuffix(path, "_test.go") {
			return nil
		}
		if !d.Type().IsRegular() {
			return fmt.Errorf("测试文件类型异常 %s", path)
		}
		rel, err := filepath.Rel(src, path)
		if err != nil {
			return err
		}
		dest := filepath.Join(dir, mapTest(rel))
		replace[dest] = path
		match, err := build.Default.MatchFile(filepath.Dir(path), d.Name())
		if err != nil {
			return err
		}
		if match {
			active = append(active, dest)
			for _, name := range inv.Files[filepath.ToSlash(rel)] {
				if want[name] {
					return fmt.Errorf("重复的用例 %s", name)
				}
				want[name] = true
			}
		}
		return nil
	})
	if err != nil {
		return err
	}
	if len(replace) != len(inv.Files) || len(active) == 0 {
		return fmt.Errorf("测试文件不完整，找到 %d 份", len(replace))
	}
	data, err := json.Marshal(map[string]any{"Replace": replace})
	if err != nil {
		return err
	}
	overlay := filepath.Join(tmp, "overlay.json")
	if err := os.WriteFile(overlay, data, 0600); err != nil {
		return err
	}
	opt := "-overlay=" + overlay
	listed, err := goCmd("list", "-mod=readonly", opt, "-f", "{{range .TestGoFiles}}{{$.Dir}}/{{.}}{{println}}{{end}}{{range .XTestGoFiles}}{{$.Dir}}/{{.}}{{println}}{{end}}", "./...").Output()
	if err != nil {
		return err
	}
	found := map[string]bool{}
	for _, file := range strings.Split(strings.TrimSpace(string(listed)), "\n") {
		found[filepath.Clean(strings.TrimSpace(file))] = true
	}
	for _, name := range active {
		if !found[name] {
			return fmt.Errorf("Go 未加载 %s", name)
		}
	}
	fmt.Printf("Go 已加载 %d/%d 份测试文件（按操作系统筛选）\n", len(active), len(replace))
	if err := runGo("vet", "-mod=readonly", opt, "./..."); err != nil {
		return err
	}
	output, err := goCmd("test", "-mod=readonly", opt, "-count=1", "-timeout=8m", "-json", "./...").Output()
	if err != nil {
		_, _ = os.Stderr.Write(output)
		return err
	}
	return verifyResult(output, want, inv.Optional)
}

func source(root, rel string) (string, error) {
	if !fs.ValidPath(rel) || strings.Contains(rel, "\\") {
		return "", fmt.Errorf("路径异常 %q", rel)
	}
	path := root
	var info fs.FileInfo
	for _, part := range strings.Split(rel, "/") {
		path = filepath.Join(path, part)
		var err error
		info, err = os.Lstat(path)
		if err != nil {
			return "", err
		}
		if info.Mode()&os.ModeSymlink != 0 {
			return "", fmt.Errorf("禁止分发链接 %s", path)
		}
	}
	if !info.Mode().IsRegular() || info.Size() == 0 {
		return "", fmt.Errorf("文件无效 %s", path)
	}
	return path, nil
}

// 只写入明确列出的公开资源。解包后逐项核对文件和内容，再启动解出的服务。
func archive(name string, files map[string]string, binary string) error {
	f, err := os.OpenFile(name, os.O_CREATE|os.O_WRONLY|os.O_EXCL, 0600)
	if err != nil {
		return err
	}
	defer f.Close()
	var put func(string, fs.FileMode, []byte) error
	var finish func() error
	if strings.HasSuffix(name, ".zip") {
		z := zip.NewWriter(f)
		put = func(path string, mode fs.FileMode, data []byte) error {
			h := zip.FileHeader{Name: path, Method: zip.Deflate}
			h.SetMode(mode)
			w, err := z.CreateHeader(&h)
			if err != nil {
				return err
			}
			_, err = w.Write(data)
			return err
		}
		finish = z.Close
	} else {
		g := gzip.NewWriter(f)
		t := tar.NewWriter(g)
		put = func(path string, mode fs.FileMode, data []byte) error {
			if err := t.WriteHeader(&tar.Header{Name: path, Mode: int64(mode), Size: int64(len(data))}); err != nil {
				return err
			}
			_, err := t.Write(data)
			return err
		}
		finish = func() error { return errors.Join(t.Close(), g.Close()) }
	}
	for _, key := range slices.Sorted(maps.Keys(files)) {
		if !fs.ValidPath(key) || strings.Contains(key, "\\") {
			return fmt.Errorf("非法归档名称 %q", key)
		}
		data, err := os.ReadFile(files[key])
		if err != nil {
			return err
		}
		if len(data) == 0 {
			return fmt.Errorf("分发文件为空 %s", key)
		}
		mode := fs.FileMode(0644)
		if key == binary {
			mode = 0755
		}
		if err := put(key, mode, data); err != nil {
			return err
		}
	}
	if err := finish(); err != nil {
		return err
	}
	return f.Close()
}

func unpack(name, base string, files map[string]string) error {
	remaining := maps.Clone(files)
	save := func(key string, mode fs.FileMode, r io.Reader) error {
		original, ok := remaining[key]
		if !ok || !mode.IsRegular() {
			return fmt.Errorf("异常归档项 %q", key)
		}
		want, err := os.ReadFile(original)
		if err != nil {
			return err
		}
		got, err := io.ReadAll(io.LimitReader(r, int64(len(want))+1))
		if err != nil {
			return err
		}
		if !bytes.Equal(got, want) {
			return fmt.Errorf("归档内容不一致 %q", key)
		}
		path := filepath.Join(base, filepath.FromSlash(key))
		if err := os.MkdirAll(filepath.Dir(path), 0755); err != nil {
			return err
		}
		delete(remaining, key)
		return os.WriteFile(path, got, mode.Perm())
	}
	if strings.HasSuffix(name, ".zip") {
		z, err := zip.OpenReader(name)
		if err != nil {
			return err
		}
		defer z.Close()
		for _, item := range z.File {
			r, err := item.Open()
			if err != nil {
				return err
			}
			err = save(item.Name, item.Mode(), r)
			r.Close()
			if err != nil {
				return err
			}
		}
	} else {
		f, err := os.Open(name)
		if err != nil {
			return err
		}
		defer f.Close()
		g, err := gzip.NewReader(f)
		if err != nil {
			return err
		}
		defer g.Close()
		t := tar.NewReader(g)
		for {
			h, err := t.Next()
			if err == io.EOF {
				break
			}
			if err != nil {
				return err
			}
			if err := save(h.Name, h.FileInfo().Mode(), t); err != nil {
				return err
			}
		}
		if _, err := io.Copy(io.Discard, g); err != nil {
			return err
		}
	}
	if len(remaining) != 0 {
		return fmt.Errorf("归档遗漏 %d 项", len(remaining))
	}
	return nil
}

// 服务仅监听 IPv4 回环，使用全新运行目录，不继承仓库凭据或数据库连接。
func smoke(base, binary, tmp string, checks map[string]string) error {
	l, err := net.Listen("tcp4", "127.0.0.1:0")
	if err != nil {
		return err
	}
	addr := l.Addr().String()
	c := exec.Command(filepath.Join(base, binary))
	c.Dir = base
	c.Env = append(serverEnv(addr, base, tmp), "HOME="+tmp, "USERPROFILE="+tmp, "TMPDIR="+tmp, "TEMP="+tmp, "TMP="+tmp)
	if err := l.Close(); err != nil {
		return err
	}
	if err := c.Start(); err != nil {
		return err
	}
	defer func() { _ = c.Process.Kill(); _ = c.Wait() }()
	client := http.Client{Transport: &http.Transport{MaxIdleConnsPerHost: 8}, Timeout: 4 * time.Second, CheckRedirect: func(*http.Request, []*http.Request) error { return http.ErrUseLastResponse }}
	defer client.CloseIdleConnections()
	probe := func(route, file string) error {
		resp, err := client.Get("http://" + addr + route)
		if err != nil {
			return err
		}
		defer resp.Body.Close()
		body, err := io.ReadAll(io.LimitReader(resp.Body, 32<<20))
		if err != nil {
			return err
		}
		if resp.StatusCode != 200 || len(body) == 0 {
			return fmt.Errorf("%s 返回 %s 或空内容", route, resp.Status)
		}
		if route == health {
			var state struct{ Status string }
			if json.Unmarshal(body, &state) != nil || state.Status != "ok" {
				return errors.New("健康检查未通过")
			}
		} else if file != "" {
			want, err := os.ReadFile(filepath.Join(base, file))
			if err != nil {
				return err
			}
			if !bytes.Equal(want, body) {
				return fmt.Errorf("静态响应不匹配 %s", route)
			}
		} else if !bytes.Contains(bytes.ToLower(body), []byte("<html")) {
			return fmt.Errorf("页面无效 %s", route)
		}
		return nil
	}
	deadline := time.Now().Add(30 * time.Second)
	for {
		err = probe(health, "")
		if err == nil {
			break
		}
		if time.Now().After(deadline) {
			return fmt.Errorf("启动超时 %w", err)
		}
		time.Sleep(150 * time.Millisecond)
	}
	for route, file := range checks {
		if err := probe(route, file); err != nil {
			return err
		}
	}
	start := time.Now()
	done := make(chan error, 8)
	for range 8 {
		go func() {
			for range 32 {
				if err := probe(health, ""); err != nil {
					done <- err
					return
				}
			}
			done <- nil
		}()
	}
	for range 8 {
		if err := <-done; err != nil {
			return err
		}
	}
	fmt.Printf("%d 个静态入口验证通过。8 并发，256 次健康检查成功，耗时 %s\n", len(checks), time.Since(start))
	return nil
}

func run() error {
	target := flag.String("target", runtime.GOOS+"-"+runtime.GOARCH, "预期的本机平台")
	output := flag.String("out", "", "新建的成品输出目录，省略时仅验收")

	flag.Parse()
	if flag.NArg() != 0 || *target != runtime.GOOS+"-"+runtime.GOARCH {
		return errors.New("请使用本机目标参数")
	}
	binary := entry
	ext := ".tar.gz"
	if runtime.GOOS == "windows" {
		binary += ".exe"
		ext = ".zip"
	}
	name := product + "-" + *target + ext
	data, err := os.ReadFile(".github/Distribution/assets.json")
	if err != nil {
		return err
	}
	var expected []string
	if err := json.Unmarshal(data, &expected); err != nil {
		return err
	}
	if !slices.Contains(expected, name) {
		return fmt.Errorf("不支持 %s", name)
	}
	temp, err := os.MkdirTemp("", "distribution-*")
	if err != nil {
		return err
	}
	defer os.RemoveAll(temp)
	temp, err = filepath.Abs(temp)
	if err != nil {
		return err
	}
	if err := runGo("mod", "download"); err != nil {
		return err
	}
	if err := runGo("mod", "verify"); err != nil {
		return err
	}
	if err := testBackend(temp); err != nil {
		return err
	}
	files := publicFiles()
	for name, rel := range files {
		file, err := source(".", rel)
		if err != nil {
			return err
		}
		files[name] = file
	}
	executable := filepath.Join(temp, binary)
	if err := runGo("build", "-mod=readonly", "-trimpath", "-buildvcs=false", "-o", executable, "./cmd/"+entry); err != nil {
		return err
	}
	files[binary] = executable
	readme, err := source(".", ".github/Distribution/README.md")
	if err != nil {
		return err
	}
	files["README.md"] = readme
	path := filepath.Join(temp, name)
	if err := archive(path, files, binary); err != nil {
		return err
	}
	base := filepath.Join(temp, "unpacked")
	if err := unpack(path, base, files); err != nil {
		return err
	}
	checks := probes()
	ready := []string{name}

	scratch := filepath.Join(temp, "runtime")
	if err := os.Mkdir(scratch, 0700); err != nil {
		return err
	}
	if err := smoke(base, binary, scratch, checks); err != nil {
		return err
	}
	if *output != "" {
		if err := os.Mkdir(*output, 0700); err != nil {
			return err
		}
		for _, file := range ready {
			if err := os.Rename(filepath.Join(temp, file), filepath.Join(*output, file)); err != nil {
				return err
			}
		}
	}
	fmt.Println("验收通过", ready)
	return nil
}

func main() {
	if err := run(); err != nil {
		fmt.Fprintln(os.Stderr, "验收失败", err)
		os.Exit(1)
	}
}
