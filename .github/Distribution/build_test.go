package main

import (
	"encoding/json"
	"os"
	"path/filepath"
	"runtime"
	"slices"
	"testing"
)

func TestReleaseInputs(t *testing.T) {
	_, file, _, ok := runtime.Caller(0)
	if !ok {
		t.Fatal("无法定位构建测试")
	}
	t.Chdir(filepath.Join(filepath.Dir(file), "../.."))
	if _, err := testFiles(); err != nil {
		t.Fatal(err)
	}
	files := publicFiles()
	for _, rel := range files {
		if _, err := source(".", rel); err != nil {
			t.Fatal(err)
		}
	}
	var got []string
	data, err := os.ReadFile(".github/Distribution/assets.json")
	if err != nil {
		t.Fatal(err)
	}
	if err = json.Unmarshal(data, &got); err != nil {
		t.Fatal(err)
	}
	want := []string{product + "-linux-amd64.tar.gz", product + "-linux-arm64.tar.gz",
		product + "-darwin-amd64.tar.gz", product + "-darwin-arm64.tar.gz", product + "-windows-amd64.zip"}
	slices.Sort(want)
	slices.Sort(got)
	if !slices.Equal(got, want) {
		t.Fatalf("分发清单不匹配 %v", got)
	}
}

func TestMissingDuplicateAndSkippedResults(t *testing.T) {
	passed := []byte(`{"Test":"TestA","Action":"pass"}`)
	skipped := []byte(`{"Test":"TestA","Action":"skip"}`)
	for _, result := range [][]byte{nil, append(slices.Clone(passed), passed...), skipped} {
		if verifyResult(result, map[string]bool{"TestA": true}, nil) == nil {
			t.Fatalf("错误地接受了 %s", result)
		}
	}
	if err := verifyResult(passed, map[string]bool{"TestA": true}, nil); err != nil {
		t.Fatal(err)
	}
}

func TestDistributionBoundary(t *testing.T) {
	root := t.TempDir()
	file := filepath.Join(root, "public")
	if err := os.WriteFile(file, []byte("fixture"), 0644); err != nil {
		t.Fatal(err)
	}
	if err := os.Symlink(file, filepath.Join(root, "link")); err != nil {
		t.Fatal(err)
	}
	for _, rel := range []string{"link", "missing", "../public", "/private"} {
		if _, err := source(root, rel); err == nil {
			t.Fatalf("不应接受 %s", rel)
		}
	}
	for _, ext := range []string{".zip", ".tar.gz"} {
		path := filepath.Join(root, "package"+ext)
		files := map[string]string{"公开/入口": file}
		if err := archive(path, files, ""); err != nil {
			t.Fatal(err)
		}
		if err := unpack(path, t.TempDir(), files); err != nil {
			t.Fatal(err)
		}
		if err := unpack(path, t.TempDir(), map[string]string{}); err == nil {
			t.Fatal("未拦截额外文件")
		}
		files["missing"] = file
		if err := unpack(path, t.TempDir(), files); err == nil {
			t.Fatal("未拦截缺失文件")
		}
		if err := archive(path+"-bad"+ext, map[string]string{"../escape": file}, ""); err == nil {
			t.Fatal("未拦截路径逃逸")
		}
	}
}
