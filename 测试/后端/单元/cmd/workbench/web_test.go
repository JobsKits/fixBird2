package main

import (
	"bytes"
	"io"
	"net/http"
	"net/http/httptest"
	"os"
	"path/filepath"
	"testing"
)

func TestClientRoutes(t *testing.T) {
	admin := t.TempDir()
	if err := os.WriteFile(filepath.Join(admin, "index.html"), []byte("new-admin"), 0600); err != nil {
		t.Fatal(err)
	}
	site := t.TempDir()
	for _, name := range []string{
		"index.html", "diagrams.html", "styles.css", "scene.js", "technician.jpg",
		"diagram-architecture.js", "diagram-assets.js", "diagram-viewport.js", "diagrams.js",
		"page-jump.css", "page-jump.js", "README.md", "生成图表.mjs", "build.mjs", "package.json",
	} {
		if err := os.WriteFile(filepath.Join(site, name), []byte(name), 0600); err != nil {
			t.Fatal(err)
		}
	}
	website, err := loadWebsite(site)
	if err != nil {
		t.Fatal(err)
	}
	h := clientHandler(http.HandlerFunc(func(w http.ResponseWriter, r *http.Request) {
		w.WriteHeader(418)
	}), admin, t.TempDir(), t.TempDir(), t.TempDir(), website)
	for _, tc := range []struct {
		path   string
		status int
	}{
		{"/admin/", 200}, {"/admin", http.StatusTemporaryRedirect}, {"/api/v38/orders", 418},
		{"/admin/secret.key", 404}, {"/admin-contract/storage.key", 404},
		{"/admin-flutter/", 503}, {"/client-flutter/", 503},
		{"/website/", 200}, {"/website/styles.css", 200}, {"/website/technician.jpg", 200},
		{"/website/index.html", 200}, {"/website/diagrams.html", 200},
		{"/website/diagram-architecture.js", 200}, {"/website/diagram-assets.js", 200}, {"/website/diagram-viewport.js", 200}, {"/website/diagrams.js", 200},
		{"/website/page-jump.css", 200}, {"/website/page-jump.js", 200},
		{"/website/scene.js", 200}, {"/website/build.mjs", 404}, {"/website/package.json", 404},
		{"/website/README.md", 404}, {"/website/%2e%2e/README.md", 404}, {"/website/生成图表.mjs", 404},
	} {
		r := httptest.NewRecorder()
		h.ServeHTTP(r, httptest.NewRequest("GET", tc.path, nil))
		if r.Code != tc.status {
			t.Errorf("%s: got %d, want %d", tc.path, r.Code, tc.status)
		}
		if r.Header().Get("X-Content-Type-Options") != "nosniff" {
			t.Fatal("missing content protection")
		}
	}
}

func TestWebsiteHome(t *testing.T) {
	// Overlay 测试的工作目录是 Go 包目录，直接核对实际发布页面和脚本。
	website, err := loadWebsite(filepath.Join("..", "..", "..", "..", "..", "..", "官网"))
	if err != nil {
		t.Fatal(err)
	}
	for path, contentType := range map[string]string{
		"/website/":         "text/html; charset=utf-8",
		"/website/scene.js": "text/javascript; charset=utf-8",
	} {
		response := httptest.NewRecorder()
		website.ServeHTTP(response, httptest.NewRequest(http.MethodGet, path, nil))
		if response.Code != http.StatusOK || response.Header().Get("Content-Type") != contentType || response.Body.Len() == 0 {
			t.Fatalf("%s: status=%d type=%q bytes=%d", path, response.Code, response.Header().Get("Content-Type"), response.Body.Len())
		}
		if path == "/website/" {
			for _, text := range []string{"从现场报修", "验收交付", "项目内部架构", `src="scene.js"`} {
				if !bytes.Contains(response.Body.Bytes(), []byte(text)) {
					t.Errorf("官网缺少 %q", text)
				}
			}
		}
	}
}

func TestPublicUIResources(t *testing.T) {
	root := t.TempDir()
	admin := filepath.Join(root, "后台管理端", "Web")
	assets := filepath.Join(root, "共享组件", "Flutter", "assets")
	resources := []struct {
		name        string
		contentType string
		body        []byte
	}{
		{"NotoSansSC.ttf", "font/ttf", []byte("bundled simplified Chinese font")},
		{"NotoSansCJKsc-Regular.otf", "font/otf", []byte("bundled CJK font")},
		{"NotoSerifTibetan.ttf", "font/ttf", []byte("bundled Tibetan font")},
		{"ui-l10n.json", "application/json; charset=utf-8", []byte(`{"保存":["Save"]}`)},
	}
	for _, dir := range []string{admin, assets, filepath.Join(root, "共享组件", "Flutter", "lib")} {
		if err := os.MkdirAll(dir, 0700); err != nil {
			t.Fatal(err)
		}
	}
	for _, resource := range resources {
		if err := os.WriteFile(filepath.Join(assets, resource.name), resource.body, 0600); err != nil {
			t.Fatal(err)
		}
	}
	private := []byte("shared source must stay private")
	for _, path := range []string{
		filepath.Join(assets, "private.txt"),
		filepath.Join(root, "共享组件", "Flutter", "lib", "source.dart"),
	} {
		if err := os.WriteFile(path, private, 0600); err != nil {
			t.Fatal(err)
		}
	}
	server := httptest.NewServer(clientHandler(http.NotFoundHandler(), admin, t.TempDir(), t.TempDir(), t.TempDir(), http.NotFoundHandler()))
	t.Cleanup(server.Close)
	for _, resource := range resources {
		t.Run(resource.name, func(t *testing.T) {
			response, err := server.Client().Get(server.URL + "/admin-font/" + resource.name)
			if err != nil {
				t.Fatal(err)
			}
			defer response.Body.Close()
			body, err := io.ReadAll(response.Body)
			if err != nil {
				t.Fatal(err)
			}
			if response.StatusCode != http.StatusOK {
				t.Fatalf("status: got %d, want %d", response.StatusCode, http.StatusOK)
			}
			if got := response.Header.Get("Content-Type"); got != resource.contentType {
				t.Errorf("MIME: got %q, want %q", got, resource.contentType)
			}
			if !bytes.Equal(body, resource.body) {
				t.Error("served content differs from the bundled resource")
			}
			if response.Header.Get("X-Content-Type-Options") != "nosniff" {
				t.Error("missing content protection")
			}
		})
	}
	for _, path := range []string{
		"/admin-font/",
		"/admin-font/private.txt",
		"/admin-font/lib/source.dart",
		"/admin-font/../共享组件/Flutter/lib/source.dart",
		"/admin-font/%2e%2e/共享组件/Flutter/lib/source.dart",
		"/admin-font/NotoSansSC.ttf/../private.txt",
	} {
		t.Run(path, func(t *testing.T) {
			response, err := server.Client().Get(server.URL + path)
			if err != nil {
				t.Fatal(err)
			}
			defer response.Body.Close()
			body, err := io.ReadAll(response.Body)
			if err != nil {
				t.Fatal(err)
			}
			if response.StatusCode != http.StatusNotFound {
				t.Errorf("status: got %d, want %d", response.StatusCode, http.StatusNotFound)
			}
			if bytes.Contains(body, private) {
				t.Error("shared source or an unlisted asset was exposed")
			}
		})
	}
}
