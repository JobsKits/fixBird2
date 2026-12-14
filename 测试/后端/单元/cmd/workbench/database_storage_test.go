// Created by Jobs on 2026年12月12日，星期六.
package main

import (
	"crypto/sha256"
	"encoding/hex"
	"os"
	"path/filepath"
	"testing"
)

func TestReadPostgresDSNMatchesRecordedBytes(t *testing.T) {
	path := filepath.Join(t.TempDir(), "postgres.dsn")
	original := "postgresql://127.0.0.1/fixture_original"
	digest := sha256.Sum256([]byte(original + "\n"))
	expected := hex.EncodeToString(digest[:])
	if err := os.WriteFile(path, []byte(original+"\n"), 0600); err != nil {
		t.Fatal(err)
	}
	if dsn, err := readPostgresDSN(path, expected); err != nil || dsn != original {
		t.Fatalf("matched configuration was not returned: %v", err)
	}
	replacement := "postgresql://127.0.0.1/fixture_replacement"
	if err := os.WriteFile(path, []byte(replacement+"\n"), 0600); err != nil {
		t.Fatal(err)
	}
	if dsn, err := readPostgresDSN(path, expected); err == nil || dsn != "" {
		t.Fatal("accepted a different configuration at the same file path")
	}
	if dsn, err := readPostgresDSN(path, ""); err != nil || dsn != replacement {
		t.Fatalf("unbound read was not preserved: %v", err)
	}
}
