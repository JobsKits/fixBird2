# 啄木鸟维修平台

![Product Repair Services](https://img.shields.io/badge/product-Repair%20Services-0369a1)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、工单流程与管理工作台](#product-capabilities)
  - [1.1、内部日志平台](#support-logs)
- [二、前端架构](#directory)
- [三、后端架构](#backend)
- [四、技术栈与版本](#technology)
- [五、各系统部署流程](#deployment)
  - [5.1、MacOS](#jobs-toc-heading-8)
  - [5.2、Windows](#jobs-toc-heading-9)
  - [5.3、Ubuntu](#jobs-toc-heading-10)
  - [5.4、Debian](#jobs-toc-heading-11)
  - [5.5、Rocky Linux](#jobs-toc-heading-12)
  - [5.6、Alibaba Cloud Linux](#jobs-toc-heading-13)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：140（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

<img src="./项目代码/大前端代码/PC／Web端代码/Web/维修工作台/assets/RepairLogo.png" width="72" alt="啄木鸟维修平台">

客户、调度、工程师、仓库、质检和财务围绕同一工单协作。[产品需求](./.需求/项目需求与开发评审/项目需求与开发评审.md)

**支持平台**　工作台覆盖 Web、MacOS、Windows、iOS／iPadOS、Android、鸿蒙和微信小程序。鸿蒙真机验收和小程序发布待完成，服务端有六套系统部署入口。交互选择在当前终端单独全屏显示，退出菜单后恢复先前输出。

## 一、<span id="product-capabilities">工单流程与管理工作台</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- **支持平台** 维修工作台提供桌面和手机网页版，以及 [**MacOS**](https://www.apple.com/macos/) 和 [**Windows**](https://www.microsoft.com/windows/) 原生客户端。
- **移动端** 提供 [**iOS**](https://developer.apple.com/ios/)／[**iPadOS**](https://developer.apple.com/ipados/)、[**Android**](https://developer.android.com/)、[**鸿蒙**](https://developer.huawei.com/consumer/cn/)原生工程和[**微信小程序**](https://developers.weixin.qq.com/miniprogram/dev/framework/)。[鸿蒙端](./项目代码/大前端代码/移动端代码/鸿蒙/README.md)已构建未签名 HAP，真机验收和小程序发布仍待完成。
- **管理端** 提供独立 Web 工作台。另有 [**Flutter**](https://flutter.dev/) 版[用户端和管理端](./项目代码/README.md#unit-code-maps)，均面向 Web、iOS／iPadOS 和 Android。
- **服务端** [部署脚本](#deployment)覆盖 MacOS、Windows、[**Ubuntu**](https://ubuntu.com/)、[**Debian**](https://www.debian.org/)、[**Rocky Linux**](https://rockylinux.org/) 和 [**Alibaba Cloud Linux**](https://www.aliyun.com/product/alinux)。

- 覆盖报修、派工、检测、报价签署、配件借还、维修、质检、交付、验收与返修。[业务说明](./项目代码/README.md#usage-guide)
- [Web 管理工作台](./项目代码/大前端代码/后台管理端/Web/README.md#admin-workbench)可查工单、看待办、按时间查看工单状态分布。管理员在项目列表维护整单计划，提前一天预警，逾期标红。可选接入 [JobsIM 服务监控](./项目代码/服务端代码/README.md#jobsim-monitor)。
- 网页、原生桌面、移动客户端和管理后台共用同一 Go API。业务状态使用 PostgreSQL 19 加密快照，流式原件独立加密存放。
- [官网](./.官网/README.md)通过三维楼宇展示物业设备维修场景。拖动调整视角，点击通风设备、管线或维修车查看报修、维修与验收说明，也可以进入工作台、管理后台和[部署流程图](./.官网/diagrams.html)。[验证范围](./.项目相关报告/README.md#website-3d)

[接入指南](./.接入示例/README.md)与[网页指南](./.接入示例/index.html)逐端介绍如何连接工作台、确认服务模式和登录。查参数与示例数据可直接打开[接口参考](./.接入示例/api.html)。[构建与发布](./.github/Distribution/README.md)按五种系统与架构组合打包工作台服务、PC 网页、管理网页和官网。 `.发布包/` 留给本地编译、调试和离线部署，整个目录由 Git 忽略。版本发布默认创建草稿。

### 1.1、<span id="support-logs">内部日志平台</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

1. 公司管理员登录在线 [Web 管理端](./项目代码/大前端代码/后台管理端/Web/README.md#support-logs) `/admin/`，打开「内部日志平台 → 客服账号与授权」。创建独立技术客服账号，填写视图标识、名称和服务范围。例如将 `orders` 和 `inventory` 授给「工单与库存」。不预置客服密码。
2. 客服登录 [Web](./项目代码/大前端代码/后台管理端/Web/README.md#support-logs) 或 [Flutter](./项目代码/大前端代码/后台管理端/Flutter/README.md) 管理端后，点「登录失败」「工单异常」「库存异常」或「采购异常」直接查询。也能粘贴排查码、输入状态码或点选更多条件。点击故障汇总或服务排行可缩小范围，展开一条记录查看请求时间线、客户端耗时（有回传时）和建议回复。
3. 默认近 15 分钟，最长 24 小时。可对比上一时段、临时收藏条件或启用 30／60 秒刷新。服务监控显示本实例近 5 分钟的 5xx，点击服务可查对应异常。管理员能按用户查找、创建和解决诊断单、配置并确认告警。客服只读，无维修工单、个人工作日志、附件、导出或系统设置权限。
4. 仅保留当前进程最近 4,096 条脱敏接口异常，重启和容量覆盖会产生缺口。点「AI 辅助分析」才尝试本机模型，默认显示规则建议。管理员可撤销视图或停用账号。[权限与日志契约](./项目代码/服务端代码/README.md#support-logs) · [验收范围](./.项目相关报告/README.md#support-logs)

## 二、<span id="directory">前端架构</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

```mermaid
flowchart LR
    Workbench["维修工作台 · HTML／CSS／JavaScript"]
    Desktop["桌面端 · MacOS SwiftUI／Windows WPF"]
    Mobile["移动端 · iOS／Android／鸿蒙／Flutter／微信小程序"]
    AdminWeb["后台管理 · Web"]
    AdminFlutter["后台管理 · Flutter"]
    Contract["管理界面共享 JSON 契约"]
    API["维修平台 Go API · /api/v38"]
    Contract --> AdminWeb
    Contract --> AdminFlutter
    Workbench --> API
    Desktop --> API
    Mobile --> API
    AdminWeb --> API
    AdminFlutter --> API
```

| 前端 | 实现 |
| --- | --- |
| [维修工作台 Web](./项目代码/大前端代码/PC／Web端代码/Web/README.md) | 桌面与手机浏览器。在线读取工单和可办动作，独立离线演示使用合成副本。 |
| [MacOS](./项目代码/大前端代码/PC／Web端代码/MacOS/README.md)／[Windows](./项目代码/大前端代码/PC／Web端代码/WindowsOS/README.md) | SwiftUI 原生桌面与 C#／WPF，连接同一服务。 |
| [移动端](./项目代码/README.md#unit-code-maps) | Swift iOS、Kotlin Android、ArkTS 鸿蒙、Flutter 和官方原生微信小程序。 |
| [管理后台 Web](./项目代码/大前端代码/后台管理端/Web/README.md)／[Flutter](./项目代码/大前端代码/后台管理端/Flutter/README.md) | 两套实现复用导航、字段与动作契约。 |

## 三、<span id="backend">后端架构</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

```mermaid
flowchart LR
    Clients["各端与同源网页"]
    Gateway["Go HTTP 服务 · /api/v38"]
    Domain["业务校验、角色权限与审计"]
    Store["快照版本校验与 AES-GCM"]
    DB[("PostgreSQL 19.x · 加密聚合快照")]
    Media["运行目录 · 加密流式原件"]
    Backup["独立加密备份及摘要清单"]
    Clients --> Gateway --> Domain --> Store --> DB
    Domain --> Media
    DB --> Backup
    Media --> Backup
```

工单、角色、库存、签署、审计和幂等记录在同一应用快照内提交。原件由独立分块加密存储保护，访问按工单权限核对。会话、版本冲突和跨企业隔离由服务端处理。[后端 API 约定](./项目代码/服务端代码/README.md#api-contract) · [PostgreSQL 配置与迁移](./部署/README.md#postgresql19)

## 四、<span id="technology">技术栈与版本</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

<span id="databases">[官网 · 数据库与版本](./.官网/index.html#databases)</span> 列出常规部署的业务库及各端本地存储。各端通过 API 读写工单，本机保存偏好设置，无独立业务库。[客户端和服务端版本依据](./.官网/README.md#databases)

| 层 | 声明或锁定基线 |
| --- | --- |
| 服务端 | Go 最低 1.26.0，部署锁定基线 1.27.3，Go 1.27.4 已通过隔离构建。PostgreSQL 要求 19.x，隔离验收使用 19.0。驱动 pgx/v5 5.13.0，旧 TiDB 迁移驱动 go-sql-driver/mysql 1.8.1。[Go 模块](./项目代码/服务端代码/后端代码/go.mod) |
| 部署工具 | fzf 0.74.5、Cloudflare cloudflared 2026.10.7 为仓库锁定基线，部署按官方稳定版自检。[单系统拷贝与内嵌工具清单](./部署/README.md#portable-platform) |
| 原生桌面 | MacOS SwiftUI 最低 MacOS 13。Windows WPF 目标框架为 net10.0-windows。 |
| 原生移动端 | iOS 最低 15.0，Swift 5 语言模式。Android 使用 Kotlin 2.2.20、AGP 8.9.1、Gradle 8.14、Android SDK 35、JVM 17。鸿蒙兼容和目标 SDK 均为 5.0.0、API 12。 |
| Flutter 与图表 | Flutter 双端声明 Dart >=3.10.0、<4.0.0。官网图表由 [**Mermaid**](https://mermaid.js.org/) 12.4.1 生成。 |
| 官网三维场景 | [**Three.js**](https://threejs.org/) 0.180.0 通过 [**esbuild**](https://esbuild.github.io/) 0.25.12 打包，由同源服务提供。[构建依赖](./.官网/package.json) · [锁文件](./.官网/package-lock.json) |

## 五、<span id="deployment">各系统部署流程</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

[交互流程图](./.官网/diagrams.html)支持缩放和平移。[部署说明](./部署/README.md)集中维护 HTTPS、备份、归零和停机边界。

### <span id="jobs-toc-heading-8" data-jobs-toc="v2">5.1、MacOS</span><!-- jobs-toc:heading-end -->

[部署说明](./部署/MacOS/README.md#deployment-flow)

部署结果集中显示已核验的入口和扫码方式。可从运行菜单打开网页，或返回部署结果继续查看并保持服务运行。[MacOS 浏览器菜单与本机演示登录](./部署/MacOS/README.md#runtime-result)

<details>
<summary>展开流程图</summary>

```mermaid
flowchart LR
    A["MacOS .command"] --> B{"选择部署范围"}
    B -->|"本机或同一 Wi-Fi"| C["准备调试 HTTPS"]
    B -->|"公开演示"| D["确认公网范围"]
    B -->|"服务器"| E["准备正式 HTTPS 上游"]
    C --> F["读 PostgreSQL 19 配置、核对依赖和构建"]
    D --> F
    E --> F
    F --> G["检查 API 和网页"]
    G --> H["发布已校验的入口与适用二维码"]
```

</details>

### <span id="jobs-toc-heading-9" data-jobs-toc="v2">5.2、Windows</span><!-- jobs-toc:heading-end -->

[部署说明](./部署/Windows/README.md#deployment-flow)

<details>
<summary>展开流程图</summary>

```mermaid
flowchart LR
    A["Windows .cmd → PowerShell"] --> B{"选择部署范围"}
    B -->|"本地／同一 Wi-Fi"| C["准备调试 HTTPS"]
    B -->|"网页穿透"| D["邮箱门禁或确认公开演示"]
    B -->|"服务器"| E["准备正式代理的回环上游"]
    C --> F["核对私有 PostgreSQL 19 配置和部署原点"]
    D --> F
    E --> F
    F --> G["构建服务并核对 HTTPS 入口"]
```

</details>

### <span id="jobs-toc-heading-10" data-jobs-toc="v2">5.3、Ubuntu</span><!-- jobs-toc:heading-end -->

[部署说明](./部署/Ubuntu/README.md#deployment-flow)

<details>
<summary>展开流程图</summary>

```mermaid
flowchart LR
    A["Ubuntu Bash 部署入口"] --> B["核对原点及 PostgreSQL 19 配置"]
    B --> C["Go 依锁构建并启动"]
    C --> D{"API 和网页健康通过"}
    D -->|"局域网或本机"| E["输出调试 HTTPS"]
    D -->|"穿透已确认"| F["验证临时公网 HTTPS"]
    D -->|"服务器"| G["交付回环上游给正式代理"]
```

</details>

### <span id="jobs-toc-heading-11" data-jobs-toc="v2">5.4、Debian</span><!-- jobs-toc:heading-end -->

[部署说明](./部署/Debian/README.md#deployment-flow)

<details>
<summary>展开流程图</summary>

```mermaid
flowchart LR
    A["Debian Bash 部署入口"] --> B{"选择本地调试或正式服务器"}
    B --> C["核对 PostgreSQL 19 配置及 Go 依赖"]
    C --> D["按源码锁构建"]
    D --> E{"后端和网页均通过检查"}
    E -->|"通过"| F["显示当前可用入口"]
    E -->|"失败"| G["查看本轮诊断"]
```

</details>

### <span id="jobs-toc-heading-12" data-jobs-toc="v2">5.5、Rocky Linux</span><!-- jobs-toc:heading-end -->

[部署说明](./部署/RockyLinux/README.md#deployment-flow)

<details>
<summary>展开流程图</summary>

```mermaid
flowchart LR
    A["Rocky Linux Bash 部署入口"] --> B["选择本地 HTTPS 或正式代理"]
    B --> C["核对 PostgreSQL 19 和工具链"]
    C --> D["构建并启动服务"]
    D --> E{"连接与页面检查"}
    E -->|"公开调试健康通过"| F["发布公网二维码"]
    E -->|"本地模式"| G["显示本机或同网 HTTPS"]
    E -->|"服务器模式"| H["使用正式 HTTPS 代理"]
```

</details>

### <span id="jobs-toc-heading-13" data-jobs-toc="v2">5.6、Alibaba Cloud Linux</span><!-- jobs-toc:heading-end -->

[部署说明](./部署/AlibabaCloudLinux/README.md#deployment-flow)

<details>
<summary>展开流程图</summary>

```mermaid
flowchart LR
    A["Alibaba Cloud Linux Bash 部署入口"] --> B["选择运行范围"]
    B --> C["核对 PostgreSQL 19 和 Go 工具链"]
    C --> D["构建应用并检查访问入口"]
    D --> E{"本轮访问方式"}
    E -->|"服务器"| F["回环服务接入正式 HTTPS 代理"]
    E -->|"本地"| G["提供调试 HTTPS"]
    E -->|"确认穿透"| H["公网检查通过后公布地址"]
```

</details>

<a id="🔚" href="#前言">回到前言</a>
