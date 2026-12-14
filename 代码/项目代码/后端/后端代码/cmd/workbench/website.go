// Created by Jobs on 2026年11月29日，星期日.
package main

import (
	"bytes"
	"fmt"
	"io"
	"net/http"
	"os"
	"time"
)

func loadWebsite(directory string) (http.Handler, error) {
	root, err := os.OpenRoot(directory)
	if err != nil {
		return nil, err
	}
	defer root.Close()

	mux := http.NewServeMux()
	for _, asset := range []struct {
		pattern, filename, contentType string
	}{
		{"GET /website/{$}", "index.html", "text/html; charset=utf-8"},
		{"GET /website/index.html", "index.html", "text/html; charset=utf-8"},
		{"GET /website/diagrams.html", "diagrams.html", "text/html; charset=utf-8"},
		{"GET /website/styles.css", "styles.css", "text/css; charset=utf-8"},
		{"GET /website/scene.js", "scene.js", "text/javascript; charset=utf-8"},
		{"GET /website/technician.jpg", "technician.jpg", "image/jpeg"},
		{"GET /website/diagram-architecture.js", "diagram-architecture.js", "text/javascript; charset=utf-8"},
		{"GET /website/diagram-assets.js", "diagram-assets.js", "text/javascript; charset=utf-8"},
		{"GET /website/diagram-viewport.js", "diagram-viewport.js", "text/javascript; charset=utf-8"},
		{"GET /website/diagrams.js", "diagrams.js", "text/javascript; charset=utf-8"},
		{"GET /website/page-jump.css", "page-jump.css", "text/css; charset=utf-8"},
		{"GET /website/page-jump.js", "page-jump.js", "text/javascript; charset=utf-8"},
	} {
		content, err := readWebsiteAsset(root, asset.filename)
		if err != nil {
			return nil, fmt.Errorf("%s: %w", asset.filename, err)
		}
		mux.HandleFunc(asset.pattern, func(w http.ResponseWriter, r *http.Request) {
			w.Header().Set("Content-Type", asset.contentType)
			w.Header().Set("Content-Security-Policy", "default-src 'none'; script-src 'self'; img-src 'self'; style-src 'self'; base-uri 'none'; frame-ancestors 'none'; form-action 'none'")
			http.ServeContent(w, r, asset.filename, time.Time{}, bytes.NewReader(content))
		})
	}
	return mux, nil
}

func readWebsiteAsset(root *os.Root, filename string) ([]byte, error) {
	file, err := root.Open(filename)
	if err != nil {
		return nil, err
	}
	defer file.Close()
	info, err := file.Stat()
	if err != nil {
		return nil, err
	}
	if !info.Mode().IsRegular() || info.Size() == 0 {
		return nil, fmt.Errorf("项目官网资源须为非空文件")
	}
	return io.ReadAll(file)
}
