# 啄木鸟维修平台 · 项目官网

![Platform Web](https://img.shields.io/badge/platform-Web-2563eb) ![Type Website](https://img.shields.io/badge/type-Website-475569)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、楼宇剖面与设备操作](#cutaway)
- [二、部署](#jobs-toc-heading-3)
- [三、项目内部架构](#architecture)
- [四、部署图表](#deployment-diagrams)
- [五、数据库与版本](#databases)

</details>
<!-- jobs-toc:end -->

## 🔥 <span id="前言">前言</span>

> 当前总行数：46（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

官网说明物业设备维修流程与项目内部架构，并链接到同一部署的维修工作台和管理后台。

## 一、<span id="cutaway">楼宇剖面与设备操作</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

首屏用 [**Three.js**](https://threejs.org/) 展示物业楼宇剖面，露出泵房、配电柜和管线。左右拖动可旋转楼宇，选择屋顶通风设备、楼宇管线或现场维修车，分别查看报修、维修和验收说明。选中设备后，屋顶机组抬起、管线标出流向或维修车上方出现验收标记。说明只在当前页面展示，实际工单仍在工作台办理。

键盘聚焦模型后可按左右键转动、按 Home 复位。通过 Tab 选择设备按钮，按 Esc 关闭说明。场景离屏或浏览器标签页隐藏时暂停绘制。开启减少动态效果后，切换设备时直接定位。

首页顶栏按正文顺序列出四节标题。顶栏始终置顶，组名滚到顶栏下沿后保持可见，随本组末尾移出。窄屏点开菜单后选取章节，菜单随即收起。可从[部署流程页](./diagrams.html)返回[项目内部架构](./index.html#architecture)。首页和部署流程页的按钮都固定在右下角，点击立即到达页首或页尾。页首只显示向下的「到底部」，页中同时显示两个方向，页尾只显示向上的「回到顶部」。页面无需滚动时隐藏这组按钮。[跳转逻辑](./page-jump.js) · [位置与样式](./page-jump.css)

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、部署 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

可直接打开 [index.html](./index.html) 预览。通过本地文件浏览时，选择维修工作台或管理后台会显示离线提示。登录和工单办理需要连接已部署的服务。修改[楼宇模型](./Src/building.js)或[交互逻辑](./Src/scene.js)后，在本目录执行以下命令，由[构建脚本](./build.mjs)生成同目录的 `scene.js`。

```sh
npm ci
npm run build
```

通过[平台部署入口](../部署/README.md#deployment-shortcuts)启动 Go 服务。服务启动时读取官网列明的 HTML、CSS、三维场景脚本、配图和图表资源，并在同源的 `/website/` 发布。本地测试通过本轮 HTTPS 地址访问，正式部署使用配置好的 HTTPS 代理域名。每次重新部署会加载本次源码。页面无需外部脚本，管理后台继续由原服务鉴权。[浏览器证书信任](../部署/README.md#local-debug-tls)

WebGL 2 不可用或上下文丢失时，首屏显示本项目生成的[维修现场示意照片](./technician.jpg)，仍可查看正文、跳转入口和图表。页面无需下载外链图片。[现行需求](../.需求/项目需求与开发评审/项目需求与开发评审.md#website-3d) · [资产与验证范围](../.项目相关报告/README.md#website-3d)

## 三、<span id="architecture">项目内部架构</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

[交互架构图](./index.html#architecture)支持双指捏合、滚轮缩放、拖动平移及键盘复位。本地克隆后可在浏览器中直接打开网页。

```mermaid
flowchart LR
    Workbench["维修工作台 · Web／桌面"]
    Mobile["移动客户端 · iOS／Android／鸿蒙／Flutter／微信小程序"]
    Admin["管理后台 · Web／Flutter"]
    API["Go HTTP API · /api/v38"]
    Domain["维修业务 · 工单、配件、签署与审计"]
    PostgreSQL[("PostgreSQL 19 · 加密快照")]
    Media["私有运行目录 · 分块加密原件"]
    Workbench --> API
    Mobile --> API
    Admin --> API
    API --> Domain
    Domain --> PostgreSQL
    Domain --> Media
```

图表依据[客户端导航](../项目代码/README.md#unit-code-maps)与[后端 API 和持久化说明](../项目代码/服务端代码/README.md#api-contract)。官网同源提供只读内容，业务入口按原服务鉴权。

## 四、<span id="deployment-diagrams">部署图表</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

[交互部署流程](./diagrams.html)支持 MacOS、Windows、Ubuntu、Debian、Rocky Linux 和 Alibaba Cloud Linux。流程源保留在各系统 README，交互视图使用由同一源生成的本地 SVG 数据。网址片段保存当前系统，图表缩放和平移随重新打开或切换系统复位。[各系统部署入口](../部署/README.md#deployment-shortcuts)

更新 Mermaid 源后，用 Node.js 从项目根运行下方命令。参数依次是已安装的 Mermaid 12.4.1 包目录、Playwright 包目录和 Chrome 可执行文件。只在开发时使用渲染器，访问官网无需安装它们。

```sh
node '.官网/生成图表.mjs' '<mermaid 包目录>' '<playwright 包目录>' '<Chrome 可执行文件>'
```

## 五、<span id="databases">数据库与版本</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

[官网报告](./index.html#databases)随首页发布，访问 `/website/#databases` 可直接阅读。报告展示本项目的版本要求和锁定依赖，具体实例的小版本以部署环境为准。

常规部署使用 [**PostgreSQL 19.x**](../部署/README.md#postgresql19) 保存加密的工单、库存、签署及审计快照，原件分块加密后单独保存。[启动检查](../项目代码/服务端代码/后端代码/internal/workbench/storage_postgres.go)读取 `server_version_num` 并要求主版本为 19。[Go 模块](../项目代码/服务端代码/后端代码/go.mod)锁定 pgx/v5 驱动 5.13.0。[存储模式](../项目代码/服务端代码/后端代码/cmd/workbench/database_storage.go)另支持文件快照，旧版 TiDB 仅用于迁移和离线维护。

各客户端通过 API 读写业务数据，未建立独立本地业务库。下面列出持久化设置及核对位置。系统、浏览器和小程序接口随宿主更新，普通文件无引擎版本。

| 客户端与源码 | 本地存储 | 用途及版本依据 |
| --- | --- | --- |
| [Web／H5 工作台](../项目代码/大前端代码/PC／Web端代码/Web/维修工作台/app.js)、[Web 管理后台](../项目代码/大前端代码/后台管理端/Web/app.mjs) | `localStorage` | 浏览器保存语言、主题和连接设置 |
| [iOS](../项目代码/大前端代码/移动端代码/iOS/App/UI/WBTheme/WBTheme.swift)、[MacOS](../项目代码/大前端代码/PC／Web端代码/MacOS/Sources/DesktopModel.swift) | `UserDefaults` | 系统保存外观偏好 |
| [Android](../项目代码/大前端代码/移动端代码/Android/app/src/main/java/com/jobs/repair/MainActivity.kt) | `SharedPreferences` | 系统保存语言和外观偏好 |
| [鸿蒙](../项目代码/大前端代码/移动端代码/鸿蒙/entry/src/main/ets/pages/Index.ets) | `ArkData Preferences` | 系统保存语言、外观和连接设置 |
| [微信小程序](../项目代码/大前端代码/微信小程序/pages/workbench/index.js) | `wx.setStorageSync` | 微信本地缓存保存语言、外观和连接设置 |
| [Windows](../项目代码/大前端代码/PC／Web端代码/WindowsOS/Sources/MainWindow.cs) | `preferences.json` | 本地文件保存语言、主题和连接设置 |
| [Flutter 共享组件](../项目代码/大前端代码/共享组件/Flutter/lib/src/store.dart) | `shared_preferences` | [移动端](../项目代码/大前端代码/移动端代码/Flutter/pubspec.lock)与[管理端](../项目代码/大前端代码/后台管理端/Flutter/pubspec.lock)均锁定插件 2.5.6，保存主题和连接设置 |

站点本身不保存访客数据。从项目根运行 `node --test .测试/前端/项目官网/databases.test.mjs` 可检查报告入口和版本一致性。[浏览器验收](../.测试/测试与分级验收/测试与分级验收.md#website-databases)

<a id="🔚" href="#前言">返回前言</a>
