# [**MacOS**](https://www.apple.com/macos/) 部署入口

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、入口与范围](#entries)
  - [1.1、最低支持的机器配置](#minimum-machine)
- [二、本地部署＋内网穿透](#local-tunnel)

</details>
<!-- jobs-toc:end -->

---

**部署快捷入口：** 可在本系统目录直接双击 [【MacOS】双击部署（快捷入口）.command](../【MacOS】双击部署（快捷入口）.command)；它调用本目录下的规范部署实现，复用同一自述、确认与参数，不另存部署逻辑。

## 🔥 <span id="前言">前言</span>

> 当前总行数：55（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

这里保留现有本机启动脚本。它构建项目内服务并以前台进程运行，不负责系统服务安装或生产发布。

## 一、<span id="entries">入口与范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

现有入口：[启动工作台](【MacOS】启动维修工作台.command/【MacOS】启动维修工作台.command)；参数、交互、日志及风险见 [脚本 README](【MacOS】启动维修工作台.command/README.md)。运行数据保留在本项目独立 Runtime，不放入部署目录；路径规则见[机器环境与运行资料](../../README.md#machine-environment)。

返回 [本系统部署文档](../README.md)，或查看 [配对反部署](../反部署/README.md)。

**<span id="deployment-flow">部署流程图</span>**

[查看本系统完整部署流程](../README.md#deployment-flow) · [查看脚本执行细节](./【MacOS】启动维修工作台.command/README.md#deployment-flow)

```mermaid
flowchart TD
    Open["打开 MacOS 部署入口"] --> Read{"确认部署范围？"}
    Read -->|取消| Quit["结束本轮，不启动服务"]
    Read -->|回车| Mode{"选择部署模式"}
    Mode -->|Esc| Quit
    Mode -->|线上模式| Server["回环 HTTP，正式域名和 TLS 另配"]
    Mode -->|调试模式| Local["选择本机、同网或隧道访问"]
    Server --> Reset{"部署前归零？"}
    Local --> Reset
    Reset -->|回车跳过| Build["核对依赖，编译并启动后端"]
    Reset -->|输入字符后回车| Data["已登记实例选择归零方式，首次部署跳过"]
    Data -->|完成或跳过| Build
    Build -->|启动成功| Test{"接口和网页检查通过？"}
    Data -->|失败| Stop["停止部署，查看诊断"]
    Build -->|编译或启动失败| Stop
    Test -->|否| Stop
    Test -->|是| Show["列出可用地址，隧道未通过验证时保留本机访问"]
    Show -->|Ctrl+C 或关窗| Close["停止本轮进程，保留运行资料"]
```

### 1.1、<span id="minimum-machine">最低支持的机器配置</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 场景 | 最低资源预算 |
| --- | --- |
| 已构建服务＋文件存储 | 2 核，项目可用内存 2 GiB，10 GiB 可用 SSD |
| 本机从源码构建并运行 | 2 核，项目可用内存 4 GiB，20 GiB 可用 SSD；当前脚本每次构建，必须按此档准备 |
| 同机 TiDB unistore 演示 | 4 核，项目可用内存 8 GiB，40 GiB 可用 SSD；整机 RAM 至少 16 GiB |

整机至少 8 GiB；只运行时项目可用至少 2 GiB，脚本构建时至少 4 GiB。MacOS 13 或以上（随附 Go 1.27.2 的工具链门槛）；Apple Silicon 64 位；Intel Mac可由入口按需准备darwin-amd64工具并构建，尚未实机验收。网络仅本机回环，无公网带宽下限；首次获取依赖需联网，无需独立显卡。上述为少量合成数据的工程预算，未做最低资源或并发压测，不代表正式生产支持；备份、容器额外开销与本系统验收边界见[本系统最低配置](../README.md#minimum-machine)。

## 二、<span id="local-tunnel">本地部署＋内网穿透</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

调试模式可选回环 HTTPS、同网真机或临时公网。公网演示须另行确认公开范围。只需手机与 Mac 同网联调时，使用[局域网真机联调](../README.md#lan-debug)。

模式选择前只读复用健康 fzf；缺失时按锁清单校验并下载到本次会话的 `RUN_DIR/bootstrap-environment`，不改动旧部署的项目专属工具缓存。临时选择器随本次会话登记原点与资源清单；取消可保留本次记录，旧实例继续运行。

在终端进入本文所在目录后执行下面的本系统入口；脚本从自身位置定位项目，支持中文／空格及项目迁移，不依赖调用时的工作目录。可从本系统目录双击 `【MacOS】双击部署（快捷入口）.command`，或在终端使用 zsh 运行包内脚本。

```zsh
/bin/zsh './【MacOS】启动维修工作台.command/【MacOS】启动维修工作台.command'
```

- 模式确认后核对 Go、fzf 和业务依赖。仅在回环 HTTPS 健康后检查 cloudflared。三项工具有健康旧版时可回车沿用，输入任意字符后回车才尝试升级。缺少可用版本时验证官方资产后准备。cloudflared 仍不可用时继续提供已验证的本机入口。后端依赖候选单独确认，临时锁经核验和单测通过后才写入源码锁。[工具更新与业务依赖检查](../../README.md#tool-updates)

- 本地模式直接采用公开演示／App 联调：选择模式后说明公开范围，按回车继续，其他输入或输入结束取消；不再选择“外网访问方式”、填写邮箱或输入 `PUBLIC`，也不使用继承的 `WB_TUNNEL_ALLOWED_MAIL` 加回邮箱门禁。取得链接的人都能到达服务入口，业务登录和权限继续按现有实现执行；仅使用合成资料，固定演示身份与随机网址不能充当私人认证，不接入真实客户数据。此简化仅适用于 MacOS，其他系统仍按各自文档操作。

- 选择“线上模式”：仅准备Go／fzf、构建并前台运行，保留 `127.0.0.1:8098` 和原有数据／密钥语义，不建立隧道，不购买机器，不自动配置反向代理、TLS、服务注册或防火墙。需要固定cpolar地址时先用该模式运行本机服务，再按本文可选cpolar步骤配置，避免同时建立两套公网入口。

- fzf 使用 `↑`／`↓` 与回车选择，`Esc`／空选取消；自述、模式选择及本地公开确认取消均保留旧实例，不构建或启动新业务，已经校验好的 fzf 缓存和本次诊断日志可保留。确认重启后才按登记身份接管本项目旧实例；后续失败不承诺自动恢复旧实例。初始说明前没有业务写入；Go 路径可用 `GO_BIN` 指定，fzf／cloudflared 可用 `WB_FZF_BIN`／`WB_CLOUDFLARED_BIN` 指向本人已核验工具，不需要修改全局 PATH。准备私有 [**PostgreSQL**](https://www.postgresql.org/docs/19/) 19 连接配置 `postgres.dsn`。原先配置过 `WB_TIDB_DSN` 时须先迁移数据。

只读审阅（不会下载、写缓存／配置／日志、构建、启动后端或连接公网）：

```zsh
/bin/zsh './【MacOS】启动维修工作台.command/【MacOS】启动维修工作台.command' --check
/bin/zsh './【MacOS】启动维修工作台.command/【MacOS】启动维修工作台.command' --plan --mode local
```

`--check`／`--plan`（PowerShell为 `-Check`／`-Plan`）是结构和计划检查，不能代替实机部署验收；模式参数只供计划审阅，正常入口不能用它跳过fzf。

- 通过健康检查后发布部署结果。网页菜单可打开工作台、管理端、官网或可用的本地扫码页，按 `Esc` 或选「返回部署结果」回看，按回车重新打开，服务保持运行。Quick Tunnel 为本轮随机 HTTPS 地址，各项目使用各自的服务和端口。公网业务及不同运营商可达性另行验证。固定地址使用单独配置的 cpolar 或命名 Tunnel。[运行菜单和登录](../README.md#runtime-result) · [Quick 限制](https://developers.cloudflare.com/tunnel/get-started/quick-tunnels/)

- `Ctrl+C`、关窗及任一子进程异常时回收本次后端和隧道，保留数据、密钥、配置及首轮原点。独立守护处理入口或终端父进程异常退出；再次部署只接管身份可核验的本项目旧实例，等待退出、封存及解锁后再启动，未知归属或正在反部署时保留并报告，其他服务占用端口时停止并报告。不会使用 `killall` 或按名字、端口批量结束进程。隧道取得地址默认限45秒，可在本次进程设置 `WB_TUNNEL_START_TIMEOUT=90`（1..600）；应用构建耗时不计入此地址等待。日志位置在终端显示：主日志位于系统临时目录，本次后端日志写入其中，隧道日志位于本项目独立 Runtime 下的 `deploy-session.*`。日志可能含公网地址，分享前脱敏，不把令牌或数据密钥写进 README 或提交仓库。

维修工作台使用独立的 [**PostgreSQL**](https://www.postgresql.org/docs/19/) 19 数据库和密钥，与学术服务平台分开管理；网页、API和文件下载各自整站同源，保留公网Host，不加Host rewrite，不把API填成手机自己的127.0.0.1。两个项目的API失败会回退本地演示，必须在移动网络验证公网health、登录、新建合成记录→刷新重读、附件上传／权限拒绝，页面打开或假数据能操作不能算成功。

需要国内固定地址时可选[**cpolar**](https://www.cpolar.com/pricing)：当前公开免费档1Mbps／随机地址，基础99元年2Mbps／3个保留子域名，专业149元年3Mbps且支持自有域名；实际资格和价格以官网为准。一个客户端进程可显式启动repair和academic两条HTTP隧道，先读[详细平台教程](../README.md#local-tunnel)中的完整YAML、固定子域名／地区和Host要求，再执行；不使用启动全部SSH／远程桌面样例的命令，已有GUI／服务不再重复开一个客户端。

电脑睡眠、合盖、重启或断网会中断访问；可由使用者选择保持接电唤醒，不执行全局电源策略。停止后用全新公网health／API请求确认撤回，旧页面仍可能显示缓存／本地演示；固定域名预留、DNS、订阅和自行注册的后台常驻项另行撤销，保留数据／密钥／附件／备份。平台工具、完整可选双隧道命令、外网验收和故障排查见[本系统详细教程](../README.md#local-tunnel)。

真实依赖安装、公网连接和本系统业务穿透需在目标环境完成验收。



首次部署在 Runtime 的 `deploy-state/` 保存原程序及项目专属环境原件、指纹与进程身份；重复部署不覆盖首轮原点。已有共享工具仅在版本与功能达标时复用，新工具、下载与Go缓存写入机器环境 `Projects/RepairWorkbench/<项目标识>/` 下的 `Tools/`、`Downloads/`、`GoCache/`，以便按归属完整撤回。配套[反部署入口](../反部署/README.md)恢复原件并处理数据；未记录原点的旧部署不会推测删除共享SDK。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>


当前公共工具与运行资料寻址见 [环境说明](../../README.md#machine-environment)；入口与生命周期见 [本系统部署说明](../README.md)。
