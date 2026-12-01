# 啄木鸟维修平台 · 客户端资产盘点

![啄木鸟维修平台](../icon.png)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、工程文档与产品名称](#documents)
- [二、Web 手机竖屏](#web-portrait)
- [三、原生桌面](#native-desktop)
- [四、部署维护](#deployment-operations)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

本页集中维护本项目文档入口、PC 原生桌面与 Web 手机竖屏的当前实现及验证边界。源码具备、构建成功、目标系统运行和生产验收分别登记。

## 一、<span id="documents">工程文档与产品名称</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 资产 | 当前入口／行为 | 核对结果 |
| --- | --- | --- |
| iOS 工程说明 | [iOS README](../代码/项目代码/前端/移动端/iOS/README.md) 集中运行、工程职责、私库版本、代码地图与外置测试 | 三份子目录文档合并，旧目录移除；160 个本地文件及锚点引用、标题唯一性、目录转换往返已核对 |
| iOS 共用导航 | 工单、签署、库存与设置等通过 `jobsSetupGKNav` 使用默认返回。iOS 26 起，默认返回与共用主题项使用无共享玻璃背景的按钮，保留产品传入的自定义项。配置随导航项创建生效，无新增持久化 | [JobsByUIKit 本地副本](../代码/项目代码/前端/移动端/iOS/JobsByPods/JobsByUIKit@Pods/iOS.SDK/UIViewController/UIViewController+GKNavigationBarSwift.swift)。源码与 Pod 依赖路径已核，JobsByUIKit 模拟器目标构建通过，产品实际界面待验 |
| 单元定位 | [开发单元导航](../代码/项目代码/README.md#unit-code-maps) 进入各工程；iOS 直接进入合并文档的代码地图章节 | 工程、测试与交付引用同步 |
| 项目官网与部署访问入口 | [官网](../代码/项目官网/README.md)随 Go 服务在 `/website/` 发布，启动时读取明列资源，停止即关闭访问。官网不记录帐号或本地偏好。同源工作台为 `/`，原管理端为 `/admin/`。MacOS、Windows 和四个 Linux 部署入口在通过网页检查后列出三地址，终端以方向键和回车打开 | 独立 Go 服务三地址及资源通过严格本机 HTTPS 验证，390／1440 宽 Chrome 实际渲染无横向溢出。MacOS 构建与菜单隔离测试 24 组通过。Windows 原生启动、Linux 现场部署及实际公网域名未在本轮运行。[部署说明](../部署/README.md#deployment-shortcuts) |
| 产品显示名 | 工作台页面标题与本地品牌为“啄木鸟维修平台”；管理端保留职责说明 | 本次涉及的 Web 与桌面按此名称组织；其它平台当前配置沿用各端说明，不外推本次重新构建 |

## 二、<span id="web-portrait">Web 手机竖屏</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 资产 | 入口、默认值与生命周期 | 代码位置／验证 |
| --- | --- | --- |
| 手机导航 | 600px 及以下改顶部可横向滑动导航，六个入口完整保留；桌面仍用侧栏 | [样式](../代码/项目代码/前端/PC端/Web/维修工作台/styles.css)，手机页不再压缩成六个底部窄按钮 |
| 工单与表单 | 手机工单为双列字段卡片，详情全屏、表单单列；输入字号16px，关闭控件44px；安全区随设备计算 | [页面](../代码/项目代码/前端/PC端/Web/维修工作台/index.html) 开启 `viewport-fit=cover`；详情标题与标签自然滚动，避免长翻译标题覆盖标签 |
| 日志与提醒 | 窄屏编辑器和日历单列；提醒在安全区上方显示；内存草稿随账户生命周期清理 | 现有 `personal.js` 行为保留；本次只调整布局 |
| 语言与主题 | 十语言；默认跟随系统，支持白天／黑夜；既有本地偏好键保留 | 不改变业务值或真实数据保存范围 |
| 数据来源 | 页面及重载照常请求 API，失败显示独立合成样例，成功后采用服务端响应 | 本机离线预览只提供静态页面，不读取业务数据；空态保留重新加载 |
| 本地 HTTPS 与真机联调 | 六个平台本地子菜单默认仅本机／模拟器，各本地模式均提供回环 HTTPS。真机联调另外发布选定私有 IP 的 HTTPS、工作台／管理端二维码和公开 CA，公网穿透验证 HTTPS 源站。浏览器首次信任由用户确认，CA 在同运行目录复用，结束时回收监听和会话私钥 | MacOS 实际快捷入口的回环及 Wi-Fi HTTPS 均严格验证通过，两端页面及健康接口返回 HTTP 200，明文请求被拒绝，重启复用 CA。仅回环后端也在 MacOS 验证。同网隔离用例覆盖登录、新建后重读和二维码解码。Windows/Linux 目标主机原生部署、浏览器信任及实体手机读写待验。[部署说明](../部署/README.md#local-debug-tls) |
| MacOS 联调运行资料 | 双击部署选“本地部署 → 局域网真机联调”。默认使用按源码路径区分的 `Runtime-LAN-<项目路径校验值>` 和独立缓存，首次初始化合成样例，退出保留联调数据及密钥。配对反部署使用 `--lan` 核对联调原点 | 联调原点经反部署只读检查，旧默认原点登记于其他源码位置时三个本地计划均解析到独立目录。MacOS 配对反部署隔离回归通过。[MacOS 部署代码地图](../部署/MacOS/代码地图/README.md) |
| Windows 联调运行资料 | 默认仍为仅本机／模拟器。局域网模式确认后使用按工程路径区分的 `Runtime-LAN-<校验值>`、独立缓存和本地资料。退出保留该实例数据及密钥。配对反部署及数据库归零传 `-Lan` | 本机 PowerShell 隔离核对计划、配置、原点及拒绝外部存储。Windows 原生控制台和真机 HTTPS 待验。[Windows 部署代码地图](../部署/Windows/代码地图/README.md) |
| Windows 再次部署、归零与反部署 | 只读或取消保留旧会话。选定模式后同项目同 Runtime 由私有会话身份和账户专用信号接管，退出旧子进程并释放锁后继续。独立归零仍用 fzf，默认备份后归零，精确 YES 才可无备份。 | 19 条交接夹具断言涵盖正确接管、取消、PID 复用／未知锁／反部署阻断；104 条反部署断言与 8 条归零菜单分支通过。Windows 原生控制台关窗、事件 ACL、双终端接管与真实存储仍待验。[Windows 部署代码地图](../部署/Windows/代码地图/README.md) |

已用本机 [**Chromium**](https://www.chromium.org/) 完成80组验证：320／390／430／768／1440宽度的六个业务页，以及320px下十语言、三主题、新建及详情弹窗；均无整页横向溢出。合成触控将顶部导航实际滑动341px；空态重载与本地新建可操作，页面无未捕获异常。既有 Web 测试191项通过，样式检测无发现。浏览器模拟不等于真实手机、Safari软键盘、触控签名或公网业务验收。

![手机工单](./Assets/Web手机竖屏.png)

![手机日志](./Assets/Web手机工作日志.png)

![德语黑夜](./Assets/Web德语黑夜竖屏.png)

## 三、<span id="native-desktop">原生桌面</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

原生桌面按平台独立实现，直接请求现有 API。工程、构建入口、最终产物和业务覆盖以 [MacOS 说明](../代码/项目代码/前端/PC端/MacOS/README.md)、[WindowsOS 说明](../代码/项目代码/前端/PC端/WindowsOS/README.md)及其资产表为准；后端部署入口与客户端入口分别维护。

[原生桌面资产盘点](./PC原生桌面资产盘点.md)集中列出功能覆盖、默认值、持久化、生命周期及验证。Mac通用架构App与Windows自包含EXE已构建；两端真实HTTP客户端合同测试通过，Mac限定辅助功能流程已实测，Windows图形运行未验。

## 四、<span id="deployment-operations">部署维护</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 资产 | 入口、默认值、持久化与生命周期 | 源码与验证 |
| --- | --- | --- |
| 终端反馈与穿透降级 | 六端部署阶段成功用绿色粗体显示，来源及访问地址显示绿色下划线。隧道失败收起公网项和旧二维码，本机服务继续运行。四个 Linux 发行版使用交接锁及独立进程监护，编排前核对项目、配置及进程归属。 | macOS 反部署与生命周期隔离回归 89 项、Windows 网页菜单隔离回归 12 组通过；Linux Bash 夹具核对匹配进程交接和主入口消失后回收。Windows 原生控制台、四个 Linux 发行版的真实锁竞争和终端关窗及公网均待目标机验收。[部署说明](../部署/README.md) |
| 数据库数据归零 | 六系统独立入口。fzf 方向键选择方式及目录，默认桌面备份，直接归零须精确输入 `YES`。部署默认跳过，反部署默认进入归零菜单。旧文件实例确认后由临时编译的同一程序备份和归零，保留登记程序与密钥并回收临时工具。独立归零完成后服务保持停止。 | MacOS 已验证官方 Go 引导，以及真实后端对隔离加密快照的备份、归零与密钥保留。Shell 部署／反部署隔离回归 365 项、媒体备份 36 项、PowerShell 反部署隔离回归 119 项通过。历史真实 fzf 隔离交互 39 项通过。Windows、四个 Linux 发行版实机及真实 TiDB 待验。[目录与操作](../部署/README.md#database-reset) · [公共组件](../部署/公共组件/数据库数据归零/README.md) |

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
