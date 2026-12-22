# 啄木鸟维修平台 · 接入示例

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、先验证服务](#quick)
- [二、各平台入口](#examples)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：22（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

以下示例使用[维修平台后端](../项目代码/后端/后端代码/README.md)的公开 `GET /api/v38/healthz` 接口。`origin` 填写受信任的 HTTPS 根地址，不附加 `/api/v38`。服务返回 `version`、`status` 和 `mode`，其中 `synthetic_demo` 表示演示环境，`production` 表示正式环境。环境标签不授予任何角色权限。

## 一、<span id="quick">先验证服务</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

按[部署说明](../../部署/README.md)启动服务。在本目录运行 `go run ./后端/Go/main.go "$ORIGIN"`，其中 `ORIGIN` 为上述根地址。服务就绪且版本为 3.8 时输出环境标识，版本或响应不匹配时返回非零退出码。

## 二、<span id="examples">各平台入口</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 平台 | 源文件 | 调用与返回 |
| --- | --- | --- |
| 后端 Go | [main.go](./后端/Go/main.go) | 读取版本、状态与环境标识 |
| PC Web | [serviceMode.mjs](./PC端/Web/serviceMode.mjs) | 作为 ES 模块导入，`await serviceMode()` 默认同源 |
| 后台 Web | [environment.mjs](./后台管理端/Web/environment.mjs) | 保持与 PC Web 示例的相对路径，`await environmentLabel()` 获取中文环境标签 |
| MacOS | [ServiceMode.swift](./PC端/MacOS/ServiceMode.swift) | `try await ServiceMode.read(origin: url)` 返回模式枚举 |
| WindowsOS | [ServiceMode.cs](./PC端/WindowsOS/ServiceMode.cs) | `await ServiceMode.ReadAsync(client, origin)`，由宿主管理 `HttpClient` |
| iOS | [DemoGate.swift](./iOS/DemoGate.swift) | 与上方 `ServiceMode.swift` 一同加入 iOS 15 及以上目标，`await allowDemo(origin: url)` 在请求失败时返回 `false` |
| Android | [ServiceMode.kt](./移动端/Android/ServiceMode.kt) | 配置网络权限后在工作线程调用 `serviceMode(origin)` |
| 鸿蒙 | [ServiceMode.ets](./移动端/鸿蒙/ServiceMode.ets) | 在有网络权限的 ArkTS 工程中调用 `await serviceMode(origin)` |
| 微信小程序 | [serviceMode.js](./微信小程序/serviceMode.js) | 配置 request 合法域名，`require` 该文件后调用 `await serviceMode(origin)` |
| 共享 Flutter | [service_mode.dart](./共享组件/Flutter/service_mode.dart) | `await serviceMode(store)` 复用 `WorkbenchStore` 并校验版本 |
| 移动 Flutter | [environment.dart](./移动端/Flutter/environment.dart) | `await allowDemo(store)` 检查是否提供演示入口，失败时保留登录流程 |
| 后台 Flutter | [environment.dart](./后台管理端/Flutter/environment.dart) | `await allowAdminDemo(origin)` 加载工作台契约，创建独立会话并释放，参数为 `Uri` |

Flutter 示例放入依赖 [repair_shared](../项目代码/前端/共享组件/Flutter/README.md) 的宿主，工程需保留契约资源。[iOS 网络请求](./iOS/JobsNetworking/Usage.swift)另行演示 JobsNetworking 的缓存观察和异步任务串联，其中 `/profile` 需由示例宿主提供。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
