# [**MacOS**](https://www.apple.com/macos/) 部署

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、目录与入口](#layout)
  - [1.1、最低支持的机器配置](#minimum-machine)
  - [1.2、部署流程图](#deployment-flow)
- [二、现有启动方式](#run)
  - [2.1、同一 Wi-Fi 真机联调](#lan-debug)
  - [2.2、部署结果、运行菜单与管理端](#runtime-result)
- [三、停止、反部署与数据保留](#stop)
- [四、验证状态](#verification)
- [五、本地部署＋内网穿透](#local-tunnel)
  - [5.1、运行结构、资源和费用](#jobs-toc-heading-11)
  - [5.2、MacOS 准备工具](#jobs-toc-heading-12)
  - [5.3、先启动本机应用并检查](#jobs-toc-heading-13)
  - [5.4、可选cpolar：用一个客户端映射两个项目](#jobs-toc-heading-14)
  - [5.5、保留固定HTTPS地址与同源设置](#jobs-toc-heading-15)
  - [5.6、Cloudflare手工诊断与固定域名](#jobs-toc-heading-16)
  - [5.7、从手机外网验收真实请求](#jobs-toc-heading-17)
  - [5.8、日志、在线时间与停止](#jobs-toc-heading-18)
  - [5.9、常见故障与验证边界](#jobs-toc-heading-19)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：173（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

只部署 MacOS 时，请保留干净的 `项目代码/` 与完整的 `部署/MacOS/`，保持相对层级。其他操作系统的目录、部署根的说明和旧机器的运行文件都无需复制。

本目录提供前台部署与停止说明。本地部署优先提供 Web 调试 Tunnel，可单独选择仅本机或同一 Wi-Fi 真机联调。配对反部署支持原点恢复和数据备份／清零选择。

## 一、<span id="layout">目录与入口</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**双击部署**可在本系统目录打开 [【MacOS】双击部署（快捷入口）.command](./【MacOS】双击部署（快捷入口）.command)。快捷文件按自身位置转交 `部署/` 内的规范 zsh 脚本，保留参数与退出码，复用内层自述和确认。常规实例的完整反部署使用同目录独立的 [【MacOS】双击反部署（快捷入口）.command](./【MacOS】双击反部署（快捷入口）.command)。真机联调实例的完整反部署通过终端传入 `--lan`，沿用数据备份默认／清零选择和危险确认。[反部署说明](./反部署/README.md#paired-undeployment)

部署结果列出已就绪的工作台 `/`、管理端 `/admin/` 和项目官网 `/website/`。局域网及公网可扫码。窄终端可从网页菜单打开本地扫码页，生成失败仍保留完整 URL。地址变化或退出时旧扫码页失效。[运行菜单](#runtime-result) · [访问二维码](../README.md#access-qr)

本地部署范围、局域网或穿透确认、可选的部署前归零，在后续页面可按提示用 `←` 返回。

[数据库数据归零](./数据库数据归零.command)用于清空当前项目已登记的业务快照，双击脚本或在终端运行，局域网调试及已登记的仅本机 PostgreSQL 调试实例在终端追加 `--lan`。双击归零入口使用常规实例。用 fzf 的 ↑／↓ 和回车选择归零方式及备份位置，Esc 取消。默认桌面备份，跳过备份须输入全大写 `YES`。[操作与恢复说明](../README.md#database-reset)

部署提示默认跳过归零，反部署提示默认进入归零菜单。跳过时按原计划继续并保留业务数据。确认归零后，如果登记的后端缺少本地文件归零能力，入口从当前源码临时编译维护程序，再备份或清零。

| 位置 | 当前用途 |
| --- | --- |
| [部署脚本](./部署/README.md) | 现有本机启动入口及其说明 |
| [停止说明](./反部署/README.md) | 配对反部署、备份默认／清零选择及停止说明 |
| [项目部署文档](../README.md) | 既有运行方式、数据、安全和备份约束 |
| [实现范围](../../.需求/技术方案与实现范围/技术方案与实现范围.md) | 业务能力及已验证／未验证边界 |
| [环境说明](../README.md#machine-environment) | 公共 SDK、依赖缓存与本项目运行资料的机器目录 |

### 1.1、<span id="minimum-machine">最低支持的机器配置</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

以下为当前单实例、少量合成数据演示的最低资源预算（工程估算，未做最低资源或并发压测），正式生产尚无已验收最低值。

| 项目 | 本系统要求 |
| --- | --- |
| 系统 | MacOS 13 或以上（随附 [**Go**](https://go.dev/) 1.27.2 的工具链门槛） |
| CPU／架构 | 至少 2 个可分配逻辑核／vCPU；Apple Silicon 64 位；Intel Mac可由入口按需准备darwin-amd64工具并构建，尚未实机验收 |
| 内存 | 整机至少 8 GiB；只运行时项目可用至少 2 GiB，脚本构建时至少 4 GiB |
| 磁盘 | 只运行已构建服务至少 10 GiB 可用 SSD；从源码构建并运行至少 20 GiB；另留业务数据、备份与恢复副本空间，保持至少 20% 空闲 |
| 同机 PostgreSQL 19 调试 | 数据库另计缓存、WAL、私有原件及备份空间。详见[总部署指南](../README.md#postgresql19) |
| 网络／图形 | API 默认本机回环 8098，本机 PostgreSQL 仅供回环或 socket 访问，无公网带宽下限；首次获取依赖需联网，无需独立显卡 |

当前启动器每次先构建再运行，须按构建档准备。已有 Apple Silicon 本机验证不等于最低资源档已压测。 只运行档不含编译器、Flutter／原生 SDK、模拟器和容器虚拟机开销；执行总部署文档中的手工构建时须满足构建档。已备齐依赖与构建产物后，本机 PostgreSQL 准备完成后可断开外网演示。

系统兼容边界依据 [Go 官方最低要求](https://go.dev/wiki/MinimumRequirements)，选用仍获厂商维护的系统；容量增长、PostgreSQL 的独立配置及正式部署边界见[总部署文档的最低配置](../README.md#minimum-machine)。

### 1.2、<span id="deployment-flow">部署流程图</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[打开交互部署流程图](../../.官网/diagrams.html#macos)。本地克隆后可直接在浏览器打开，支持双指捏合、滚轮缩放和拖动平移。运行中的官网也提供同一交互入口。

```mermaid
flowchart TD
    Start["从 MacOS 双击快捷入口启动 .command"]
    Start --> Intro{"阅读运行范围并确认部署"}
    Intro -->|"取消"| Cancel["结束本轮"]
    Intro -->|"确认"| Mode{"fzf 选择部署模式"}
    Mode -->|"Esc"| Cancel
    Mode -->|"线上模式"| Server["准备回环 HTTP 运行配置"]
    Mode -->|"调试模式"| Access{"fzf 选择本地访问方式"}
    Access -->|"仅本机或模拟器"| Private["准备回环 HTTPS"]
    Access -->|"同一 Wi-Fi"| Lan["确认私有 IPv4 和同网访问范围"]
    Access -->|"Web 调试 Tunnel"| TunnelConsent["按回车确认公开合成演示"]
    TunnelConsent -->|"确认"| Reset
    TunnelConsent -->|"取消"| Cancel
    Server --> Reset{"部署前是否归零？"}
    Private --> Reset
    Lan --> Reset
    Reset -->|"直接回车"| Tools["核对 PostgreSQL 19 配置、Go 与 fzf，按源码锁构建"]
    Reset -->|"输入字符后回车"| ResetFlow["已登记实例进入归零流程，首次部署无资料可清"]
    ResetFlow -->|"完成或跳过"| Tools
    ResetFlow -->|"失败"| Logs["停止部署，查看本轮诊断日志"]
    Tools -->|"构建成功"| Health["按模式准备证书、启动后端并检查 API 和网页"]
    Tools -->|"构建失败"| Logs
    Health -->|"检查失败"| Logs
    Health -->|"服务器通过"| ServerEntry["保持回环 HTTP，正式 HTTPS 由部署方配置"]
    Health -->|"仅本机通过"| LocalEntry["显示回环 HTTPS 和调试 CA 信息"]
    Health -->|"局域网通过"| LanEntry["发布同网 HTTPS 和调试 CA，尝试生成入口二维码"]
    Health -->|"Tunnel 回环检查通过"| Tunnel["启动 Quick Tunnel，等待公信 HTTPS 和入口校验"]
    Tunnel -->|"通过"| PublicEntry["发布公网入口，尝试生成二维码"]
    Tunnel -->|"启动失败、超时或退出"| Fallback["保留回环 HTTPS，提示查看 tunnel.log"]
    ServerEntry --> Runtime["通过 fzf 查看和打开当前可用地址"]
    LocalEntry --> Runtime
    LanEntry --> Runtime
    PublicEntry --> Runtime
    Fallback --> Runtime
    Runtime -->|"Ctrl+C 或关闭终端"| Stop["回收本轮进程并保留资料"]
```
`--check` 和 `--plan` 用于只读审阅。桌面会话中，公网入口校验通过后会尝试自动打开项目官网。直接打开本机 HTTPS 前，脚本会用系统默认信任链检查网页。


## 二、<span id="run">现有启动方式</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

双击 [启动工作台](./部署/【MacOS】启动维修工作台.command/【MacOS】启动维修工作台.command)。先阅读内置自述并按回车，再用 fzf 的 `↑`／`↓` 选择访问范围，回车确认，`Esc` 取消。本地菜单首项是 Web 调试 Tunnel。选择局域网或公网时会再次显示本轮范围，确认后才按归属停止本项目旧实例并启动新版。只有“本地部署＋内网穿透”在本机健康检查后建立 Quick Tunnel。其他系统按各自文档操作。

模式选择前只读复用健康 fzf；缺失时按锁清单校验并下载到本次会话的 `RUN_DIR/bootstrap-environment`，不改动旧部署的项目专属工具缓存。临时选择器随本次会话登记原点与资源清单；因此取消可能留下本次会话及工具记录，旧实例和原数据保持运行状态。

本地部署默认访问回环 `https://127.0.0.1:8098`。首次使用，在网页菜单选“在钥匙串中打开本机调试 CA”，核对公开 CA 后按需在当前用户的登录钥匙串配置 SSL 信任。服务器部署的回环入口为 HTTP，正式 TLS 由部署方配置。常规模式的数据为本项目独立 Runtime 下的 `data/`，匹配密钥为同级 `keys/storage.key`，可通过 `WB_RUNTIME_DIR`、`WB_DATA_DIR` 与 `WB_KEY_FILE` 显式覆盖。端口已被使用时核对对应服务或另设 `WB_ADDR`。[本地调试证书](../README.md#local-debug-tls) · [机器环境与运行资料](../README.md#machine-environment) · [脚本参数及日志](./部署/【MacOS】启动维修工作台.command/README.md)

### 2.1、<span id="lan-debug">同一 Wi-Fi 真机联调</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- Mac 和手机接入同一可信 Wi-Fi。双击部署快捷入口，选择 **调试模式 → 局域网真机联调（同一 Wi-Fi，无穿透）**，确认显示的本机 Wi-Fi 地址。后端提供回环 HTTPS，并在该 Wi-Fi IPv4 的同端口开启 HTTPS。联调使用专用合成资料。
- 启动成功后，按终端显示的路径将公开 `root-ca.cer` 安装到测试机，例如用隔空投送传给 iPhone。iPhone 安装描述文件后，打开 **设置 → 通用 → 关于本机 → 证书信任设置**，为该联调实例的 CA 开启完全信任。相同的联调运行目录在 CA 有效期内复用已有信任。App 请求本地网络权限时允许访问。[Apple 证书信任说明](https://support.apple.com/en-us/102390)
- **iPhone Debug App → 登录页右上角齿轮 → 服务地址 → 保存连接设置**。填写终端 **“手机调试设置 → 服务地址”** 后面的完整 HTTPS 基址，保留协议和端口，例如 `https://192.168.1.20:8098`。保存后重新登录。手机浏览器扫工作台 `/` 或管理端 `/admin/` 二维码，通过实际登录、新建和刷新重读合成记录核对联通。

编译、依赖准备和健康等待期间，终端显示当前阶段、已用时间与取消方式，服务就绪后会显示本轮总用时。「仅本机／模拟器」从网页菜单打开回环地址。

真机联调在用户 Library/Application Support 内使用按当前源码路径区分的 `Runtime-LAN-<项目路径校验值>`，首次初始化合成数据，退出保留所产生的测试记录。默认 `Runtime` 登记为其他源码位置时，其余本地模式也选用这个合成资料目录，原部署资料保留。通过 `WB_RUNTIME_DIR` 可显式选择新的独立联调目录，启动器使用该目录的 `data/` 和 `keys/storage.key`。配对反部署用 `--lan` 选择该独立目录，也适用于其余本地模式使用同一合成资料目录的情况。[联调实例反部署](./反部署/README.md#paired-undeployment)

手机连不上时，先确认两台设备在同一允许设备互访的 Wi-Fi、终端仍开着，以及实际地址和 CA 信任均已生效。服务证书有效期为一天，重启后自动签发。真机联调直接通过本轮 Wi-Fi HTTPS 接入，防火墙由本机系统管理。[需求与验收](../../.需求/项目需求与开发评审/项目需求与开发评审.md#macos-lan-debug)

### 2.2、<span id="runtime-result">部署结果、运行菜单与管理端</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 「部署结果」用红色粗体标题，集中显示主机、部署时间、模式、Tunnel 状态和通过校验的访问地址。每条 URL 在当次结果中显示一次，有二维码时跟在对应地址下方。支持样式的终端使用绿色下划线。穿透失败时切回已就绪的本机地址，旧公网二维码失效。
- 菜单按 `↑`／`↓` 选择并回车打开网页。按 `Esc` 或选「返回部署结果」收起菜单并保持服务运行，再按回车可继续选择。`Ctrl+C` 停止本轮服务。
- 调试健康检查确认是合成演示后，默认管理员资料显示在部署交互终端，并另存到该会话私有目录的 `本轮调试凭据.txt`（权限 `0600`）。普通日志只记录文件路径，扫码页只包含访问入口。正式部署无此输出。
- 操作者从部署机本地菜单打开合成演示的回环 HTTPS 管理端时，页面可预填演示账号和密码，仍须点击登录。直接访问、同网、Tunnel 和正式环境使用普通登录表单。

## 三、<span id="stop">停止、反部署与数据保留</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

在启动服务的原终端按 `Ctrl+C` 或关闭终端，只停止本轮登记的后端、隧道与菜单，保留数据、密钥、配置和首轮部署原点。独立会话守护监测入口及其终端父进程异常结束，核对进程身份后完成本轮回收、二维码失效与解锁；再次双击可启动新一轮。同一运行目录的旧实例仍运行时，在访问范围确认后核验身份，等待旧实例退出封存再启动。确认前取消、`--check` 或 `--plan` 保留旧实例。未知归属、PID 身份不符或正在反部署时保留现场并报告。完整反部署仍需选择备份归档或清零，并核对范围。

完整移除与环境恢复使用[配对反部署](./反部署/README.md#paired-undeployment)：确认恢复范围后可进入归零菜单或保留业务数据和密钥，原有程序与依赖按首轮清单恢复。没有原点清单的旧部署保留环境，不推测SDK归属。

## 四、<span id="verification">验证状态</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

已在 MacOS ARM64 通过部署快捷入口运行真机联调。回环和 Wi-Fi 地址均用本轮 CA 严格校验 HTTPS，工作台、管理端和健康接口均返回 HTTP 200。向 HTTPS 端口请求明文 HTTP 返回 400，同运行目录重启复用 CA。浏览器钥匙串信任和实体手机扫码、登录及写入重读待实机验收。

## 五、<span id="local-tunnel">本地部署＋内网穿透</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

需要公网演示时，正常运行先展示影响范围，回车确认项目内准备，再通过[**fzf**](https://github.com/junegunn/fzf)在本地部署中选择“公网穿透”。同网手机联调可直接使用[局域网模式](#lan-debug)。

在终端进入本文所在目录后执行下面的本系统入口；脚本从自身位置定位项目，支持中文／空格及项目迁移，不依赖调用时的工作目录。可从本系统目录双击 `【MacOS】双击部署（快捷入口）.command`，或在终端使用 zsh 运行包内脚本。

```zsh
/bin/zsh './部署/【MacOS】启动维修工作台.command/【MacOS】启动维修工作台.command'
```

- 模式确认后先核对 Go 和 fzf。仅 Tunnel 模式在回环 HTTPS 就绪后查询 cloudflared。三项工具有健康旧版时，直接回车沿用，输入任意字符后回车才尝试升级。缺少可用版本时校验来源、SHA-256、版本及必要参数后准备。Go 或 fzf 无法完成必要复检时停止部署。cloudflared 更新失败后复检可用旧工具，仍无可用版本则保留本机 HTTPS。穿透客户端使用本次会话配置和公开 CA 验证源站，清除继承的 `TUNNEL_*` 后启动。[工具与依赖策略](../README.md#tool-updates) · [内嵌工具清单](./部署/【MacOS】启动维修工作台.command/【MacOS】启动维修工作台.command)

- 有后端稳定版候选时，直接回车升级，输入任意字符后回车或结束输入则跳过。只有临时锁通过下载、校验和 Go 单元回归才更新源码锁。二维码业务库仅报告候选。[工具与依赖策略](../README.md#tool-updates)

- 穿透模式直接采用公开演示／App 联调：选择模式后说明公开范围，按回车继续，其他输入或输入结束取消；无需填写邮箱或输入 `PUBLIC`。取得链接的人都能到达服务入口，业务登录和权限继续按现有实现执行；仅使用合成资料。

- 选择“线上模式”：仅准备Go／fzf、构建并前台运行，保留 `127.0.0.1:8098` 和原有数据／密钥语义，不建立隧道，不购买机器，不自动配置反向代理、TLS、服务注册或防火墙。需要固定cpolar地址时先用该模式运行本机服务，再按本文可选cpolar步骤配置，避免同时建立两套公网入口。

- fzf 使用 `↑`／`↓` 与回车选择，`Esc`／空选取消；自述、模式选择及本地公开确认取消均保留旧实例，不构建或启动新业务，已经校验好的 fzf 缓存和本次诊断日志可保留。确认重启后才按登记身份接管本项目旧实例；后续失败不承诺自动恢复旧实例。初始说明前没有业务写入；Go 路径可用 `GO_BIN` 指定，fzf／cloudflared 可用 `WB_FZF_BIN`／`WB_CLOUDFLARED_BIN` 指向本人已核验工具，不需要修改全局 PATH。部署前按[总部署指南](../README.md#postgresql19)准备专用 PostgreSQL 19 配置。旧文件或 TiDB 实例先迁移。

只读审阅（不会下载、写缓存／配置／日志、构建、启动后端或连接公网）：

```zsh
/bin/zsh './部署/【MacOS】启动维修工作台.command/【MacOS】启动维修工作台.command' --check
/bin/zsh './部署/【MacOS】启动维修工作台.command/【MacOS】启动维修工作台.command' --plan --mode local
```

`--check`／`--plan`（PowerShell为 `-Check`／`-Plan`）是结构和计划检查，不能代替实机部署验收；模式参数只供计划审阅，正常入口不能用它跳过fzf。

- 取得本次公网地址后自动显示“打开网页”fzf菜单；选择公网或本机地址并回车，即交给默认浏览器打开，随后回到菜单继续选择。终端和服务保持运行；按 `Esc` 或选「返回部署结果」可回看结果并保持服务，回车重新显示菜单。服务器与仅本机模式只列本机地址。Quick Tunnel每个项目获得自己的随机HTTPS地址；维修8098与学术8080分别用各自部署入口启动，不共用一个服务端口。终端核对公信 HTTPS 后发布入口；使用邮箱门禁时，真实登录和业务操作仍需在浏览器完成验收。Quick官方没有可用性保证，最多200个在途请求且不支持SSE；中国大陆不同运营商可达性另行实测。固定地址可选择下方cpolar或自有域名命名Tunnel，不能把Quick地址写成长期生产入口。[Quick限制](https://developers.cloudflare.com/tunnel/get-started/quick-tunnels/)

- `Ctrl+C`、关窗及任一子进程异常时回收本次后端和隧道，保留数据。独立守护处理入口或终端父进程异常退出；再次部署只接管身份可核验的本项目旧实例，其他服务占用端口时停止并报告。不会使用 `killall` 或按名字、端口批量结束进程。隧道取得地址默认限45秒，可在本次进程设置 `WB_TUNNEL_START_TIMEOUT=90`（1..600）；应用构建耗时不计入此地址等待。日志位置在终端显示：主日志位于系统临时目录，本次后端日志写入其中，隧道日志位于本项目独立 Runtime 下的 `deploy-session.*`。日志可能含公网地址，分享前脱敏，不把令牌或数据密钥写进 README 或提交仓库。

本路线复用已有电脑，面向前期低访问量、少量合成数据的远程演示；无需先采购云主机。现有本机启动验证不等于已完成穿透或公网业务验收。

### <span id="jobs-toc-heading-11" data-jobs-toc="v2">5.1、运行结构、资源和费用 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

维修后端使用本机 `127.0.0.1:8098`，陈泉羽项目使用 `127.0.0.1:8080`；各自保留数据目录，不合并数据库或复制正在写入的状态。内网穿透客户端与后端运行在同一台机器，直接转发回环地址；不需要把 `WB_ADDR` 改为 `0.0.0.0`，也不需要路由器转发入站端口。浏览器使用两个独立 HTTPS 地址，访问者无需安装穿透客户端。

本机资源仍按本文最低配置留出可用内存；两项目同机运行需合计系统、后台服务与编译峰值，错峰构建，不把单项目预算当成双项目并发保证。维修与学术分别连接各自的 PostgreSQL 19 数据库，独立保管运行资料与连接配置。

以下是2026-11-02核对的[**cpolar**](https://www.cpolar.com/)公开套餐，实际价格、资格、地区和连接限制以[官方价目](https://www.cpolar.com/pricing)为准，不在文档中承诺续费价格永久不变：

| 路线 | 费用／带宽 | 两项目使用条件 |
| --- | --- | --- |
| 免费临时验证 | 0元，1Mbps | 随机域名会变化；1个在线客户端进程、4条隧道，适合先验证链路 |
| 基础固定地址 | 99元／年，2Mbps | 3个保留子域名、1进程、8隧道，同机两项目可共用一份套餐额度 |
| 专业自有域名 | 149元／年，3Mbps | 支持自定义域名、2进程、12隧道，域名注册续费另算 |

普通HTTP隧道也会生成公网HTTPS地址，专业版“端到端HTTPS”不等于基础版没有公网HTTPS。套餐流量不限不代表带宽、连接速率或请求大小无限；两条隧道不能据此推断有双倍带宽。已有电脑、宽带之外还需考虑电费、附件增长和备份存储。

### <span id="jobs-toc-heading-12" data-jobs-toc="v2">5.2、MacOS 准备工具 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

从[cpolar官方下载页](https://www.cpolar.com/download)选择MacOS对应的真实客户端，保存在仓库之外的私人目录；不把令牌、隧道配置或第三方二进制混入本项目源码。先核对来源、包的CPU架构和可执行版本。

Apple Silicon选择页面的M1／darwin-arm64包，Intel选择Mac 64-bit／darwin-amd64包；M1标签对应ARM64架构，不代表只限M1芯片。下载解压后在文件所在目录运行 `./cpolar version`。如已使用 [**Homebrew**](https://brew.sh/)，[官方安装说明](https://www.cpolar.com/docs)给出的可选命令如下；这会新增第三方tap并安装工具，阅读来源后自行选择，已有健康客户端无需再安装：

```zsh
brew tap probezy/core
brew install cpolar
cpolar version
```

Homebrew安装后命令在PATH中，后文 `./cpolar` 相应改为 `cpolar`。本文不要求安装Mac系统服务；手动下载的程序若被系统阻止，先核对官方来源和本机安全提示，不使用批量解除隔离命令。

### <span id="jobs-toc-heading-13" data-jobs-toc="v2">5.3、先启动本机应用并检查 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

使用上方本平台交互入口，选中穿透模式会自动先检查本次后端 health 再连 Quick；采用下方 cpolar 方案时选择服务器模式，只保持本地服务。不同项目使用各自的部署入口及端口。可另开终端检查：

```shell
curl --fail --show-error http://127.0.0.1:8098/api/v38/healthz
curl --fail --show-error http://127.0.0.1:8080/healthz
```

第二项只用于已启动学术服务的情况。维修8099是离线预览，不是真实API；Flutter页面尚未构建时先用原Web工作台与 /admin/ 验证。启动前核对 PostgreSQL 专用数据库、密钥和备份。已有文件或 TiDB 资料按[迁移流程](../README.md#postgresql-migration)导入。

### <span id="jobs-toc-heading-14" data-jobs-toc="v2">5.4、可选cpolar：用一个客户端映射两个项目 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

cpolar隧道默认网址可被知晓地址者访问，先落实应用权限或额外访问控制，仅用合成资料。不要因cpolar账号令牌存在就认为访客已被认证。在仓库外建立本机私人客户端目录，将实际客户端和专用 `cpolar.yml` 放入该目录。使用本机编辑器写入下例；令牌从本人cpolar控制台取得，替换占位文字后才能运行，不放进仓库、截图、共享压缩包或命令历史。配置文件含凭据，应只允许当前账户读取；MacOS／Linux可用 `chmod 600 ./cpolar.yml`，Windows在“属性→安全”核对当前账户权限。

```yaml
authtoken: "只在本机私人配置中填入实际令牌"
log: ./cpolar.log
log_level: info
tunnels:
  repair:
    proto: http
    addr: 127.0.0.1:8098
    region: cn
    inspect: false
  academic:
    proto: http
    addr: 127.0.0.1:8080
    region: cn
    inspect: false
```

仅测试维修时删除或暂不启动 `academic` 配置；两项目都运行时，在同一个cpolar客户端进程中启动这两个名称。不要为了第二个端口再开第二个cpolar进程，基础／免费套餐只有1个在线进程额度；Windows安装器或既有GUI服务可能已占用该额度，先识别并选择“现有服务管理”或“前台专用进程”其中一种。

```zsh
# 以下命令在私人客户端目录运行
./cpolar version
chmod 600 ./cpolar.yml
./cpolar start \
  -config=./cpolar.yml \
  repair academic
```

前台界面应列出两个指向不同回环端口的公网HTTPS地址。只运行维修时将最后的 `repair academic` 改为 `repair`。不要用 `start-all` 启动未经审查的其它隧道，安装器可能带有SSH或远程桌面样例；只保留需要公开的应用入口。

Windows若客户端由安装器装在其它位置，先在安装目录或 `Get-Command cpolar` 返回位置核对实际 `cpolar.exe`，以上相对路径须指向该真实文件；不要把不存在的解压目录当成已安装。已选择Windows服务模式时，在本地 `http://127.0.0.1:9200` 的管理界面分别创建HTTP隧道，名称为repair／academic、本地地址为8098／8080，先停用无关样例，不再运行上面的第二个前台进程。CLI检查界面可能使用4040，以本次终端显示为准；这些管理端口均不对外映射。

### <span id="jobs-toc-heading-15" data-jobs-toc="v2">5.5、保留固定HTTPS地址与同源设置 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 免费随机地址只用于初次测试。需要固定地址时，先核对套餐，再到cpolar控制台“预留→保留二级子域名”为两个项目分别保留不同前缀，并记录保留时选择的地区。

- 在各自配置下增加 `subdomain`，填实际已保留前缀；原来的 `region: cn` 必须与保留地区一致。如果使用GUI，则编辑对应隧道，将域名类型改为“二级子域名”，填同一前缀并保存。重新连接后从在线状态复制完整HTTPS地址，不猜测域名后缀。

- 自有域名属于另一条路线：先核对专业版权限、域名所有权和所选地区的域名／备案要求，按控制台给出的目标配置DNS，再填写 `hostname`。本指南不提供购买域名或修改DNS的自动命令，也不承诺任意域名免备案。

- 每个项目“网页、API、下载”共用自己的一个HTTPS域名，整站转发到其端口；维修连接页的API地址留空表示当前网页同源，不填本机127.0.0.1，也不把网页和API拆成两个随机域名。客户端设置填写实际公网HTTPS基址，随机域名变化后需同步更新；手机上的127.0.0.1指手机自身。

- 保留原始公网Host，不添加 `-host-header=rewrite` 或把Host改成localhost。学术服务校验Origin与Host，错误重写会导致首页可开、提交被拒；确需单独网页来源时仅按该项目实际支持的 `CORS_ORIGINS` 精确列入可信HTTPS来源，不用通配符绕过保护。维修自身的同源限制继续保留。

### <span id="jobs-toc-heading-16" data-jobs-toc="v2">5.6、Cloudflare手工诊断与固定域名 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

[**Cloudflare Tunnel**](https://developers.cloudflare.com/tunnel/get-started/)已用于上方本地公开演示路线；以下仅用于排查现有客户端或另行配置固定域名，避免与入口重复启动隧道。按[官方下载](https://developers.cloudflare.com/tunnel/downloads/)准备对应系统／CPU的 `cloudflared`，不要拿 Mac 构建包用于 Windows 或 Linux。Quick Tunnel 无需账号和域名，仅适合临时验证；以下命令与 MacOS 自动入口一样不设邮箱门禁，任何取得链接的人均可到达服务入口，只使用合成数据。命令在 cloudflared 实际文件目录运行；另一个项目需在另一终端将端口改为8080。

手工 Quick 调试时，先选「仅本机／模拟器」并确认回环 HTTPS 健康，再使用终端所示公开 CA 同目录的 `root-ca.pem` 及实际端口。若同时调试其他项目，使用其独立的 HTTPS 地址和 CA。

```shell
./cloudflared tunnel \
  --origin-ca-pool "/本轮公开CA目录/root-ca.pem" \
  --url https://127.0.0.1:8098
```

如果使用包管理器安装并已加入 PATH，则使用 `cloudflared` 而非上述相对文件路径。复制本次打印的 `https://…trycloudflare.com` 地址；停止进程后失效，每次创建可能变化。官方明确 Quick Tunnel 无可用性保证、每条最多200个在途请求、无 SSE 支持，不能把它作为发布客户端的固定地址。[Quick Tunnel限制](https://developers.cloudflare.com/tunnel/get-started/quick-tunnels/)

需要固定Cloudflare地址时，使用本人账号和托管于Cloudflare的自有域名创建命名Tunnel，再把两个公网主机名各自绑定到正式部署方案内已配置的源站，代理保留原始 Host。服务器模式的内侧回环协议由部署方选择。域名费用、账号权限和当前免费额度单独核对；连接令牌只存本机私人位置。免费全球网络不等于免费中国大陆加速，需用目标访问者实际运营商网络测试，不保证国内链路稳定。

### <span id="jobs-toc-heading-17" data-jobs-toc="v2">5.7、从手机外网验收真实请求 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 先停留在本机验证正常状态，再让指定测试者关闭Wi-Fi、使用移动网络打开两个实际HTTPS地址；浏览器访问无需安装客户端，原生App需分别设置公网API基址。

- 分别检查维修公网 `/api/v38/healthz` 与学术公网 `/healthz`，再验证各自真实登录及受保护 API 响应。在维修创建一条可识别的合成工单，刷新并重新登录重读，确认后端确实保存；学术按自己的测试账号完成一条合成需求的同样检查。两个项目都有API失败回退本地演示能力，页面出现、样例能操作或仅HTTP首页200均不能证明穿透成功。

- 上传符合当前限制的小测试附件，再以有权账号下载；未登录或无权限账号必须被拒。维修请求体上限12 MiB；学术当前单文件8 MB且上传请求体9 MiB，低带宽、JSON/Base64膨胀与代理请求限制仍可能提前失败。“不限流量”不等于允许无限大文件。

- 退出、切换身份、重复刷新和断网重连，核对真实／演示来源提示、写入未知结果与权限边界。不重放资金或业务写请求来排查隧道。维修仍有既有待修问题与固定演示身份，公网联调先使用合成资料和受控访问，不能直接承载真实客户资料。

### <span id="jobs-toc-heading-18" data-jobs-toc="v2">5.8、日志、在线时间与停止 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

双模式入口由同一终端管理本次后端和Quick，Ctrl+C统一停止；只有下面的手工cpolar路线才将应用终端与穿透终端分开保留。Mac根启动器的日志在系统临时目录，启动时显示位置；手工运行的Go日志输出到该终端。上述cpolar专用配置将连接日志写入私人客户端目录的 `cpolar.log`，不要启用请求体调试或把登录、文件、令牌日志公开；分享排查信息前脱敏。

电脑睡眠、合盖、系统重启、宽带断开或客户端停止都会使外网访问中断。MacOS可在系统设置按需保持接电唤醒；Windows可按需调整接电睡眠；无桌面Linux需保持前台会话。先以前台方式验证；之后如确需无人值守，再分别核对MacOS launchd、Windows服务／任务计划、Linux systemd的实际账户、工作目录、配置文件、失败重启与撤销方式。本仓目前没有自动安装这些常驻项，不执行全局电源命令，也不把终端关闭后的持续在线当成已实现。

双模式Quick入口直接在入口终端Ctrl+C停止本次两进程；手工路线的停止顺序：先在穿透终端按 `Ctrl+C` 或在本人客户端管理界面停用相应隧道，再从外部网络发起新请求确认失败；最后在对应Go应用终端按 `Ctrl+C`。一个cpolar进程同时托管两个项目，退出该进程会同时断开两站；只停止维修时可在GUI只停repair，或明确接受短暂重连后以同一配置仅启动academic，不删除另一项目数据。停止不等于取消域名预留或续费，固定地址需在控制台按实际需求解除映射／预留；自有域名DNS和后台自启项也分别撤回。

停止后旧页面仍可能展示缓存或自动回退演示，必须以新的公网健康／API请求失败确认撤回。备份保留维修数据、对应密钥、附件、配置及必要备份；跨Mac／Windows迁移先停写再备份，不让两台电脑同时写同一份文件快照。

### <span id="jobs-toc-heading-19" data-jobs-toc="v2">5.9、常见故障与验证边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 现象 | 检查顺序 |
| --- | --- |
| 本机health失败 | 确认Go构建成功、端口未冲突、使用8098而不是离线8099，查看应用终端 |
| 客户端连不上／进程超限 | 核对匹配平台和架构、出站网络、本人令牌；检查服务与前台是否重复登录 |
| 公网502／404 | 核对隧道目标端口与本机服务；Flutter入口缺构建时先测原Web入口 |
| 首页正常、提交被拒 | 核对浏览器Origin、公网Host、同源API配置与实际后端错误，不关闭鉴权保护 |
| 看似操作成功但后端无记录 | 检查是否已回退演示，查看真实API状态并刷新重读 |
| 附件超时／413／429 | 检查套餐带宽、应用请求体上限、代理大小／连接限制；不要自动重放写请求 |
| 隔天地址失效／手机仍旧地址 | 免费随机地址可能变化；固定地址核对预留地区、在线状态与App配置 |
| 停止后页面仍可看 | 发起全新health/API请求，排除缓存与本地演示回退 |

本节依据项目源码、当前双模式脚本与[cpolar官方文档](https://www.cpolar.com/docs)编写并做文档静态核对；未在本系统安装穿透工具、建立公网隧道或完成外部读写／并发／断电恢复实测。正式开放前完成上述外网验收及现有项目的身份、权限、备份恢复验证；不能把本文步骤存在写成已部署成功。

确认部署选项后、启动服务前，终端只提示一次“关闭此运行终端，服务将结束”。支持颜色时用红色加粗，本轮日志保留一条纯文本提醒。按 `Ctrl+C` 正常停止，业务数据和匹配密钥保留。

工具准备、编译、健康检查和隧道等待期间，交互终端在原行更新已用时间和可取得的下载进度，行尾依次轮换 `| / - \`。窗口过窄时缩短文案。显示普通消息、完成、失败或取消时清除动态行。`NO_COLOR`、`TERM=dumb` 或输出重定向时只显示静态消息。日志中不记录动画帧和光标控制码。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
