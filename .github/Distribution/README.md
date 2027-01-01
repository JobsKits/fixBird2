# 啄木鸟维修平台｜服务端分发与验收

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、本机体验](#local)
- [二、源码与发布验收](#checks)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：33（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

每个服务端包包含本机可执行程序、对应公开静态资源和本说明。下载后先用同版 `SHA256SUMS` 核对摘要，完整解压到新目录，保留原有相对路径。

## 一、<span id="local">本机体验</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 平台 | 压缩包 | CI 运行环境 |
| --- | --- | --- |
| Linux x86-64 | `RepairWorkbench-linux-amd64.tar.gz` | `ubuntu-24.04` |
| Linux ARM64 | `RepairWorkbench-linux-arm64.tar.gz` | `ubuntu-24.04-arm` |
| macOS Intel | `RepairWorkbench-darwin-amd64.tar.gz` | `macos-15-intel` |
| macOS Apple 芯片 | `RepairWorkbench-darwin-arm64.tar.gz` | `macos-15` |
| Windows x86-64 | `RepairWorkbench-windows-amd64.zip` | `windows-2025` |

以上是工作流目标，成功以对应提交的实际运行结果为准。Linux 在 Ubuntu runner 上验证，其他发行版、Windows ARM64、移动安装包、签名与公证均未覆盖。

服务端同时提供维修工作台、Web 管理端和项目官网。必须保留 `项目代码/` 资源树。解压到新目录后，在无其他部署配置的新终端中进入该目录。以下仅用于回环测试，`runtime` 目录内会生成本地数据和密钥，切勿分发。线上 PostgreSQL 部署请使用仓库的部署入口。

macOS 或 Linux

```shell
WB_PROJECT_ROOT="$PWD" WB_RUNTIME_DIR="$PWD/runtime" WB_STORAGE_MODE=file WB_ADDR=127.0.0.1:8098 ./workbench
```

Windows PowerShell

```powershell
$env:WB_PROJECT_ROOT = $PWD.Path
$env:WB_RUNTIME_DIR = Join-Path $PWD.Path 'runtime'
$env:WB_STORAGE_MODE = 'file'
$env:WB_ADDR = '127.0.0.1:8098'
.\workbench.exe
```

访问 `http://127.0.0.1:8098/`，管理端入口为 `/admin/`，项目官网为 `/website/`，健康检查为 `/api/v38/healthz`。按 Ctrl+C 停止。

## 二、<span id="checks">源码与发布验收</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在干净源码根目录使用 Go 1.27.5 和支持 `node --test` 的 Node.js。以下命令只读源码，下载锁定模块到工具缓存，在系统临时目录构建并验证。加 `-out 新目录名` 可保留验证通过的压缩包，目标父目录须已存在且与临时目录同卷。

```shell
go test -count=1 .github/Distribution/build.go .github/Distribution/build_test.go
node --test .github/Distribution/release.test.mjs
go run .github/Distribution/build.go
```

本次归档包含 Web 管理端、内部日志平台的查询与授权模块及公开契约、字体和多语言资源。Flutter 客户端和 Flutter 管理端的独立构建不在本次分发范围。

1. 普通分支推送、拉取请求和手动运行仅做检查。每个平台运行 `go mod verify`、`go vet` 和 `go test -count=1`，通过临时 overlay 将外置测试映射到原包。新增、删除或重命名测试时一并复核 `.github/Distribution/tests.json`。
2. 33 份测试涵盖 127 个顶层用例。离线文件模式不连接外部数据库，独立 TiDB 用例按条件跳过。
3. 只允许明列文件入包。逐项解包比对字节后启动解出的程序，核验页面、脚本及健康响应，再用 8 个并发客户端完成 256 次健康检查。该项仅验证短时回环请求，无生产容量或浏览器交互结论。
4. Release 调用 CI 时，每个目标仅在本次验收通过后上传成品。Release 等所有目标通过，再核对 `.github/Distribution/assets.json` 并处理校验和与草稿。普通 CI 不上传发布资产。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
