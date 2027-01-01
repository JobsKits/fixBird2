# 啄木鸟维修平台 · 接入指南

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、Go 工作台服务端](#server)
- [二、PC Web 用户与工程师端](#web)
- [三、Web 后台管理端](#admin-web)
- [四、MacOS 桌面端](#mac)
- [五、WindowsOS 桌面端](#windows)
- [六、iOS 原生端](#ios)
- [七、Android 原生端](#android)
- [八、鸿蒙原生端](#harmony)
- [九、微信小程序](#mini)
- [十、Flutter 共享组件](#shared)
- [十一、Flutter 用户与工程师端](#client-flutter)
- [十二、Flutter 后台管理端](#admin-flutter)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：105（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本页和[网页指南](./index.html)提供相同的接入步骤。[接口参考](./api.html)可按路径、方法和字段搜索，含示意请求、响应与错误说明。打开文档不会请求业务服务。

先启动一套工作台服务。各客户端配置受信任的 HTTPS 根地址，例如 `https://repair.example.invalid`，不要重复追加 `/api/v38`。正式服务的 `mode` 为 `production`，合成演示为 `synthetic_demo`。离线演示只能检查界面，真实联调还要核对会话和服务端返回的工单。

[业务接口](../项目代码/服务端代码/README.md#api-contract)使用版本前缀 `/api/v38`。登录后由客户端携带当前会话的 Bearer 令牌。业务写入应生成独立的 `Idempotency-Key`，同一次操作重试复用原值。金额按整数分处理。

除非另有说明，每组命令均从[本工程根目录](../README.md)单独执行。请将 `example.invalid` 域名替换为实际的受信任服务地址。只使用联调环境和测试账号。

## 一、<span id="server">Go 工作台服务端</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

按[部署说明](../部署/README.md)选择本机或服务器模式，配置隔离的数据目录、实例和证书。源码可按[服务端说明](../项目代码/服务端代码/后端代码/README.md)构建。用部署入口启动实例，待终端打印实际地址后执行以下检查。应返回 `status=ok` 和 `version=3.8`，再核对模式。

<details><summary>Go 工作台服务端 示例</summary>

```sh
origin=https://repair.example.invalid
curl --fail --silent --show-error "$origin/api/v38/healthz"
```

</details>

## 二、<span id="web">PC Web 用户与工程师端</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

由 Go 服务提供[维修工作台](../项目代码/大前端代码/PC／Web端代码/Web/README.md)。浏览器打开服务根地址，在同源控制台执行示例。用授权测试账号登录，按工单号搜索并打开详情，确认当前身份和工单编号。若进入独立演示，先检查证书和服务连通性。

<details><summary>PC Web 用户与工程师端 示例</summary>

```javascript
const response = await fetch('/api/v38/healthz', { cache: 'no-store' })
if (!response.ok) throw new Error(String(response.status))
const service = await response.json()
if (service.version !== '3.8' || service.status !== 'ok') throw new Error('服务不匹配')
console.log(service.mode)
```

</details>

## 三、<span id="admin-web">Web 后台管理端</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在部署终端打开 `/admin/`，使用[管理端 Web](../项目代码/大前端代码/后台管理端/Web/README.md)与共享界面契约。用授权管理员账号核对工作台、库存和账号菜单。专用客服账号进入日志查询后，只应看到获授权视图。点「登录失败」或「工单异常」即可查询。Web 与 Flutter 复用[快速查询](./api.html#ref-5593fe93430f)、[诊断处置](./api.html#ref-repair-ops)及[客户端耗时](./api.html#ref-repair-client)。若下方命令无法取得页面，先核对管理端静态资源及代理转发。

<details><summary>Web 后台管理端 示例</summary>

```sh
curl --fail --silent --show-error --output /dev/null https://repair.example.invalid/admin/
```

</details>

## 四、<span id="mac">MacOS 桌面端</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

准备 macOS 13 以上系统与 Xcode 命令行工具。运行[构建入口](../项目代码/大前端代码/PC／Web端代码/MacOS/Scripts/【MacOS】构建桌面端.command/README.md)，从 Dist 打开 App。在设置中将调试默认地址改为受信的服务根地址。登录后检查工单列表与详情，再调整超时验证设置保存。

<details><summary>MacOS 桌面端 示例</summary>

```sh
cd 项目代码/大前端代码/PC／Web端代码/MacOS
open Scripts/【MacOS】构建桌面端.command/【MacOS】构建桌面端.command
```

</details>

## 五、<span id="windows">WindowsOS 桌面端</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

准备 .NET 10 以上 SDK。从 PowerShell 启动 [Windows 工程](../项目代码/大前端代码/PC／Web端代码/WindowsOS/RepairDesktop.csproj)，在设置中保存部署地址。用同一测试账号比对两端的工单编号和最近版本。切换服务时重新登录。

<details><summary>WindowsOS 桌面端 示例</summary>

```powershell
dotnet run --project "项目代码/大前端代码/PC／Web端代码/WindowsOS/RepairDesktop.csproj"
```

</details>

## 六、<span id="ios">iOS 原生端</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

按[iOS 工程说明](../项目代码/大前端代码/移动端代码/iOS/README.md)准备本地 Pods 和签名，打开工作区并选择目标设备。使用设备信任的 HTTPS 地址，核对登录、工单刷新和退出后资料清理。若需要在自己的 Swift 客户端核对服务，可在异步方法中先做以下只读检查。

<details><summary>iOS 原生端 示例</summary>

```sh
open 项目代码/大前端代码/移动端代码/iOS/RepairWorkbench.xcworkspace
```

</details>

<details><summary>Swift 检查工作台服务 示例</summary>

```swift
import Foundation

struct ServiceInfo: Decodable {
    let status: String
    let version: String
    let mode: String
}

func serviceMode(_ origin: URL) async throws -> String {
    let endpoint = origin.appendingPathComponent("api/v38/healthz")
    let (data, response) = try await URLSession.shared.data(from: endpoint)
    guard (response as? HTTPURLResponse)?.statusCode == 200 else {
        throw URLError(.badServerResponse)
    }
    let info = try JSONDecoder().decode(ServiceInfo.self, from: data)
    guard info.status == "ok", info.version == "3.8" else {
        throw URLError(.cannotParseResponse)
    }
    return info.mode
}
```

</details>

## 七、<span id="android">Android 原生端</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

从 [Android 工程](../项目代码/大前端代码/移动端代码/Android/README.md)同步 Gradle 与 Android SDK。运行 app 调试目标后，将连接地址改为设备可达的服务。模拟器和真机上的回环地址指向设备自身。打开工单详情并与浏览器中的版本核对。

<details><summary>Android 原生端 示例</summary>

```sh
cd 项目代码/大前端代码/移动端代码/Android
./gradlew assembleDebug lintDebug
```

</details>

## 八、<span id="harmony">鸿蒙原生端</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

用 DevEco Studio 打开[鸿蒙工程](../项目代码/大前端代码/移动端代码/鸿蒙/README.md)，完成 API 12 以上 SDK 与插件同步。选择 entry，构建并签名。若工具链拒绝中文路径，先按工程说明在英文路径的副本构建。安装后进入「连接设置」，保存 HTTPS 根地址，重新登录并刷新工单。

<details><summary>鸿蒙原生端 示例</summary>

```sh
cd 项目代码/大前端代码/移动端代码/鸿蒙
hvigorw --mode module -p product=default -p module=entry@default -p buildMode=debug assembleHap --no-daemon
```

</details>

## 九、<span id="mini">微信小程序</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在[微信开发者工具](https://developers.weixin.qq.com/miniprogram/dev/devtools/download.html)导入[小程序目录](../项目代码/大前端代码/微信小程序/)，填写自有 AppID，并配置 request 和 downloadFile 合法域名。编译后在「我的」中保存服务根地址，再登录核对真实工单。下方代码可在开发者工具控制台读取环境。

<details><summary>微信小程序 示例</summary>

```javascript
wx.request({
  url: 'https://repair.example.invalid/api/v38/healthz',
  method: 'GET',
  success({ statusCode, data }) {
    if (statusCode !== 200 || data.status !== 'ok' || data.version !== '3.8') {
      throw new Error('服务不匹配')
    }
    console.log(data.mode)
  },
  fail(error) { console.error(error.errMsg) }
})
```

</details>

## 十、<span id="shared">Flutter 共享组件</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[repair_shared](../项目代码/大前端代码/共享组件/Flutter/README.md)由移动端和管理端的 pubspec 通过相对路径引入。保留包内契约、语言和字体资源。配置相同的路径依赖并在宿主执行 `flutter pub get`，即可选择入口。成功时加载当前环境配置并显示相应工作台。

<details><summary>Flutter 共享组件 示例</summary>

```yaml
dependencies:
  repair_shared:
    path: ../../共享组件/Flutter
```

</details>

<details><summary>Flutter 用户端入口，管理端将 admin 设为 true 示例</summary>

```dart
import 'package:repair_shared/repair_shared.dart';

Future<void> main() => launchWorkbench(admin: false);
```

</details>

## 十一、<span id="client-flutter">Flutter 用户与工程师端</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在[Flutter 用户与工程师端](../项目代码/大前端代码/移动端代码/Flutter/README.md)恢复共享包依赖。原生调试可选择 iOS 或 Android 设备执行 `flutter run`。保存服务地址后登录，查看工单列表并核对详情。如按下方命令构建网页版，将 Dist/Web 交给工作台服务后打开 `/client-flutter/`，确认页面、字体和契约均可加载。

<details><summary>Flutter 用户与工程师端 示例</summary>

```sh
cd 项目代码/大前端代码/移动端代码/Flutter
flutter pub get
flutter build web --base-href /client-flutter/ --no-web-resources-cdn --no-wasm-dry-run --output Dist/Web
```

</details>

## 十二、<span id="admin-flutter">Flutter 后台管理端</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在[Flutter 后台管理端](../项目代码/大前端代码/后台管理端/Flutter/README.md)恢复共享包依赖。用授权的管理账号登录，核对工作台和日志可见范围。如按下方命令构建网页版，将 Dist/Web 交给工作台服务后打开 `/admin-flutter/`，确认页面、字体和契约均可加载。

<details><summary>Flutter 后台管理端 示例</summary>

```sh
cd 项目代码/大前端代码/后台管理端/Flutter
flutter pub get
flutter build web --base-href /admin-flutter/ --no-web-resources-cdn --no-wasm-dry-run --output Dist/Web
```

</details>

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
