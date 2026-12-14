# <span id="前言">后端启动单元代码地图</span>

![Jobs出品，必属精品](../../../../../../../icon.png)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [一、入口与职责](#jobs-toc-heading-1)
- [二、配置寻址](#jobs-toc-heading-2)

</details>
<!-- jobs-toc:end -->

---

> 只覆盖当前 cmd/workbench 实现及其配置路径。


本目录定位所属开发单元的源码、配置与测试，跨单元通过相对链接协作。

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">一、入口与职责 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 文件 | 职责 | 关键符号／验证 |
| --- | --- | --- |
| [启动入口](../main.go) | 选择存储、CLI 备份／恢复、回环 HTTP 或本机调试 HTTPS、显式局域网 HTTPS、定时任务与 `/securityz` | `run`、`serveWorkbench`、`backupMonitor.run` |
| [调试证书](../lan_tls.go) | 签发短期回环／局域网服务证书，按部署配置复用专属调试 CA | `prepareLANTLS`、`debugRoot` |
| [web.go](../web.go) | admin、admin-flutter、client-flutter、admin-contract 静态路由 | `clientHandler`，外置测试核对路由隔离与未构建 503 |
| [website.go](../website.go) | 同源官网、三维场景、交互图表和公开资源白名单 | `loadWebsite` 只发布明列文件，`scene.js` 与图表脚本受同源 CSP 限制。见[官网构建说明](../../../../../../项目官网/README.md) |

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">二、配置寻址 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

`configuredRuntimeDir` 解析 `WB_RUNTIME_DIR` 或当前用户系统目录。`configuredProjectDir` 解析 `WB_PROJECT_ROOT` 或二进制所在完整项目树。静态默认路径指向项目代码内的前端实际工程及各端 `Dist/Web`。`loadWebsite` 在启动时读取同仓 `代码/项目官网/` 的显式资源，并挂载到同一服务的 `/website/`。

回环监听配置 `WB_LOCAL_TLS_CERT` 和 `WB_LOCAL_TLS_KEY` 后使用 HTTPS，缺省使用 HTTP。局域网 HTTPS 另用 `WB_LAN_ADDR`、`WB_LAN_TLS_CERT` 和 `WB_LAN_TLS_KEY`。`-prepare-lan-tls` 签发覆盖 `localhost`、`127.0.0.1` 和 `::1` 的会话证书。传入 `-lan-ip` 时同时覆盖该私有 IPv4，传入 `-local-ca-dir` 时复用该目录的调试 CA。

原路由测试已移到 [外置测试](../../../../../../../测试/后端/单元/cmd/workbench/web_test.go)，通过 [overlay入口](../../../../../../../测试/后端/运行测试.py/README.md)执行。

本地图对应的索引位于 `../../../.codegraph/`，配置为 [codegraph.json](../../../codegraph.json)。查询的 `projectPath` 指向该代码单元，源码变更后只同步这个单元；项目根不维护混合索引。索引排除第三方、手工私库、生成产物、缓存及文档，地图本身继续保留外置测试和跨端入口。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
