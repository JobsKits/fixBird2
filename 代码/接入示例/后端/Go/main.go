package main

import (
	"encoding/json"
	"fmt"
	"net/http"
	"os"
	"strings"
	"time"
)

func run(origin string) error {
	client := http.Client{Timeout: 5 * time.Second}
	response, err := client.Get(strings.TrimRight(origin, "/") + "/api/v38/healthz")
	if err != nil {
		return err
	}
	defer response.Body.Close()
	if response.StatusCode != http.StatusOK {
		return fmt.Errorf("HTTP %s", response.Status)
	}
	var body struct {
		Status, Version, Mode string
	}
	if err := json.NewDecoder(response.Body).Decode(&body); err != nil {
		return err
	}
	if body.Status != "ok" || body.Version != "3.8" || (body.Mode != "production" && body.Mode != "synthetic_demo") {
		return fmt.Errorf("服务未就绪或版本不匹配")
	}
	fmt.Println(body.Mode)
	return nil
}

func main() {
	if len(os.Args) != 2 {
		fmt.Fprintln(os.Stderr, "用法 Go 示例需要一个服务根地址")
		os.Exit(2)
	}
	if err := run(os.Args[1]); err != nil {
		fmt.Fprintln(os.Stderr, err)
		os.Exit(1)
	}
}
