# [**Windows**](https://www.microsoft.com/windows) 部署

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、目录与入口](#layout)
  - [1.1、最低支持的机器配置](#minimum-machine)
  - [1.2、部署流程图](#deployment-flow)
- [二、待实施的部署能力](#pending)
  - [同一 Wi-Fi 真机联调与部署耗时](#lan-debug)
- [三、停止、反部署与数据保留](#stop)
- [四、验证状态](#verification)
- [五、本地部署＋内网穿透](#local-tunnel)
  - [5.1、运行结构、资源和费用](#jobs-toc-heading-10)
  - [5.2、Windows 准备工具](#jobs-toc-heading-11)
  - [5.3、先启动本机应用并检查](#jobs-toc-heading-12)
  - [5.4、可选cpolar：用一个客户端映射两个项目](#jobs-toc-heading-13)
  - [5.5、保留固定HTTPS地址与同源设置](#jobs-toc-heading-14)
  - [5.6、Cloudflare手工诊断与固定域名](#jobs-toc-heading-15)
  - [5.7、从手机外网验收真实请求](#jobs-toc-heading-16)
  - [5.8、日志、在线时间与停止](#jobs-toc-heading-17)
  - [5.9、常见故障与验证边界](#jobs-toc-heading-18)

</details>
<!-- jobs-toc:end -->

---

## 🔥 <span id="前言">前言</span>

> 当前总行数：169（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

只部署 Windows 时，请保留干净的 `项目代码/` 与完整的 `部署/Windows/`，保持相对层级。其他操作系统的目录、部署根的说明和旧机器的运行文件都无需复制。

本目录保存本系统部署入口、停止说明与操作资料，提供本系统原生的双模式部署入口：本地部署与服务器部署。本地部署优先提供 Web 调试 Tunnel，可单独选择仅本机或同一 Wi-Fi 真机联调。配套反部署脚本按部署原点撤回本项目程序及专属依赖，是否归零由反部署确认决定，跳过时保留业务数据；已完成的静态与隔离验证不能代替本系统实机和公网验收。

## 一、<span id="layout">目录与入口</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**双击部署：** 在本系统目录打开 [【Windows】双击部署（快捷入口）.cmd](./【Windows】双击部署（快捷入口）.cmd)。快捷 CMD 从 `部署/` 内定位唯一同名 PowerShell 脚本包，保留参数与退出码，复用内层自述和确认；缺失或多候选时停止。完整反部署使用同目录独立的 [【Windows】双击反部署（快捷入口）.cmd](./【Windows】双击反部署（快捷入口）.cmd)，只转交 `反部署/` 内配对实现，保留原有自述、数据备份默认／清零选择和危险确认；操作前先看 [反部署说明](./反部署/README.md)。两个快捷入口按名称区分用途。

本系统部署同时提供各端完整 URL、终端二维码及 fzf“打开扫码页面”；回环地址只供本机打开，二维码只对应实际就绪的同网 HTTPS 或公网地址。窄终端用本地 HTML／SVG／PNG，二维码失败不停止服务；退出或地址变化使旧页面失效。共同行为与验证见[访问二维码说明](../README.md#access-qr)。

局域网地址和部署前归零提示按 `←` 返回本轮上一配置页，随后可重新确认部署。

[数据库数据归零](./数据库数据归零.ps1)用于清空当前项目已登记的业务快照，在 PowerShell 中运行 `& '.\数据库数据归零.ps1'`。用 fzf 的 ↑／↓ 和回车选择归零方式及备份位置，Esc 取消。默认桌面备份，跳过备份须输入全大写 `YES`。[操作与恢复说明](../README.md#database-reset)

如果旧后端缺少文件快照归零功能，确认后使用满足项目最低版本的 Windows 原生 Go，在私有临时目录构建当前源码的归零工具。没有可复用的 Go 时按工具锁从官方下载并校验 SHA-256，显式 `GO_BIN` 不可用时直接报错。备份与归零使用同一临时程序，完成后清理临时产物，保留已登记后端；构建或能力检查失败时保留业务快照。

部署提示默认跳过归零，反部署提示默认进入归零菜单。跳过时按原计划继续并保留业务数据。

| 位置 | 当前用途 |
| --- | --- |
| [部署脚本](./部署/README.md) | 已有交互双模式部署入口 |
| [反部署与停止](./反部署/README.md) | 配对脚本、可选归零及保留数据、原点恢复与停止说明 |
| [项目部署文档](../README.md) | 既有运行方式、数据、安全和备份约束 |
| [实现范围](../../.需求/技术方案与实现范围/技术方案与实现范围.md) | 业务能力及已验证／未验证边界 |
| [环境说明](../README.md#machine-environment) | 公共 SDK、依赖缓存与本项目运行资料的机器目录 |

### 1.1、<span id="minimum-machine">最低支持的机器配置</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

以下为当前单实例、少量合成数据演示的最低资源预算（工程估算，未做最低资源或并发压测），正式生产尚无已验收最低值。

| 项目 | 本系统要求 |
| --- | --- |
| 系统 | Windows 10 或 Windows Server 2016 及以上（[**Go**](https://go.dev/) 官方兼容边界，系统维护状态另行核对） |
| CPU／架构 | 至少 2 个可分配逻辑核／vCPU；64 位 x86_64／windows-amd64；ARM64 须另行构建与验证 |
| 内存 | 整机至少 8 GiB；只运行时项目可用至少 2 GiB，源码构建时至少 4 GiB |
| 磁盘 | 只运行已构建服务至少 10 GiB 可用 SSD；从源码构建并运行至少 20 GiB；另留业务数据、备份与恢复副本空间，保持至少 20% 空闲 |
| 同机 PostgreSQL 19 调试 | 数据库另计缓存、WAL、私有原件及备份空间。详见[总部署指南](../README.md#postgresql19) |
| 网络／图形 | API 默认本机回环 8098，本机 PostgreSQL 仅供回环或 socket 访问，无公网带宽下限；首次获取依赖需联网，无需独立显卡 |

当前只有 AMD64 交叉构建记录，未完成 Windows 原生部署、ACL 与最低资源档验收。 只运行档不含编译器、Flutter／原生 SDK、模拟器和容器虚拟机开销；执行总部署文档中的手工构建时须满足构建档。已备齐依赖与构建产物后，本机 PostgreSQL 准备完成后可断开外网演示。

系统兼容边界依据 [Go 官方最低要求](https://go.dev/wiki/MinimumRequirements)，选用仍获厂商维护的系统；容量增长、PostgreSQL 的独立配置及正式部署边界见[总部署文档的最低配置](../README.md#minimum-machine)。

### 1.2、<span id="deployment-flow">部署流程图</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[打开交互部署流程图](../../.官网/diagrams.html#windows)。本地克隆后可直接在浏览器打开，支持双指捏合、滚轮缩放和拖动平移。运行中的官网也提供同一交互入口。

```mermaid
flowchart TD
    Start["从 Windows 双击 .cmd 启动 PowerShell"]
    Start --> Intro{"阅读运行范围并确认部署"}
    Intro -->|"取消"| Cancel["结束本轮"]
    Intro -->|"确认"| Mode{"fzf 选择部署模式"}
    Mode -->|"Esc"| Cancel
    Mode -->|"服务器部署"| Server["准备回环 HTTP 运行配置"]
    Mode -->|"本地部署"| Access{"fzf 选择本地访问方式"}
    Access -->|"仅本机或模拟器"| Private["准备回环 HTTPS"]
    Access -->|"同一 Wi-Fi"| Lan["确认私有 IPv4 和同网访问范围"]
    Access -->|"Web 调试 Tunnel"| TunnelScope{"fzf 选择外网访问方式"}
    TunnelScope -->|"受限浏览器演示"| Mail["输入或沿用允许接收验证码的邮箱"]
    TunnelScope -->|"公开演示或 App 联调"| Public["输入 PUBLIC 确认仅使用合成数据"]
    Mail -->|"确认"| Reset
    Public -->|"确认"| Reset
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
`-Check` 和 `-Plan` 用于只读审阅。桌面会话中，公网入口校验通过后会尝试自动打开项目官网。直接打开本机 HTTPS 前，脚本会用系统默认信任链检查网页。


## 二、<span id="pending">待实施的部署能力</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

本系统入口复用项目内 [**Go**](https://go.dev/) 源码，提供交互模式选择、机器公共环境缓存内依赖准备、本机健康检查和本次子进程管理；不安装系统服务、不修改防火墙。详细操作见下方本地部署章节；必须使用本系统入口而不是跨系统执行脚本。

具体部署前应结合 [项目部署文档](../README.md) 核对专用数据目录、密钥、附件、数据库连接、可信访问入口与恢复方法；已有工具或源码不等于已经部署完成。

### <span id="lan-debug">同一 Wi-Fi 真机联调与部署耗时</span>

- 双击本平台现有部署入口，选择 **本地部署 → 局域网真机联调**。使用活动 Wi-Fi 的私有 IPv4。只有一个地址时直接显示核对，有多个时用 fzf 选择，再回车确认。同时提供回环 HTTPS。局域网联调使用独立加密合成资料，同网 HTTPS 无隧道、不修改系统防火墙。局域网健康检查使用系统 `curl.exe`。
- 确认后才创建 `Runtime-LAN-<工程路径校验值>` 及该实例专属缓存。设置 `WB_RUNTIME_DIR` 时用其作为基准并追加同一后缀。LAN 只用该实例内的 `data` 和 `keys/storage.key`，不沿用环境中的数据库、数据、密钥或备份路径。
- 未设置 `WB_RUNTIME_DIR` 时，如果默认运行目录已登记给另一个源码路径，本机或穿透调试也使用当前源码的独立合成资料。原目录保留；反部署或归零使用 `-Lan` 选中这个独立实例。
- 终端健康后高亮手机实际 HTTPS 基址，例如 `https://192.168.1.20:8098`，填写本轮输出而非示例。将该联调实例的公开 `root-ca.cer` 安装并信任后，在 iPhone Debug 版 **登录页右上角齿轮 → 服务地址 → 保存连接设置** 填入完整基址再登录。证书与手机设置见 [完整说明](../MacOS/README.md#lan-debug)。
- “仅本机／模拟器”提供回环 HTTPS 地址及打开网页选项。首次在本机浏览器访问前导入并核对本项目公开 CA，回环地址不生成二维码。服务器模式提供回环 HTTP 供部署方接正式 TLS。手机模式可扫实际同网工作台或管理端链接。依赖、编译和健康等待显示当前阶段与已用时间，可按 Ctrl+C 取消。保留终端以继续运行服务。[证书与浏览器信任](../README.md#local-debug-tls)

## 三、<span id="stop">停止、反部署与数据保留</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[配套反部署脚本](./反部署/【Windows】反部署.ps1/README.md)读取部署前原点并核对目标范围。用 fzf 确认执行并按空格复核后，可回车进入归零菜单或输入任意字符后回车跳过。跳过保留业务数据及密钥。

局域网实例使用 `-Lan` 明确选择。先以 `【Windows】反部署.ps1 -Lan -Plan` 核对原点与范围，再运行 `【Windows】反部署.ps1 -Lan`。仅清理当前局域网调试数据时运行 `数据库数据归零.ps1 -Lan`。部署时若设置 `WB_RUNTIME_DIR` 或 `WB_ENV_ROOT`，复用同一基准配置。旧版 Windows LAN 可能沿用正常部署目录，传 `-Lan` 只定位独立实例。

在本文所在目录运行：

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File ".\反部署\【Windows】反部署.ps1\【Windows】反部署.ps1"
```

备份包含当前业务、附件、匹配密钥、恢复配置与应用聚合 `.wbbak`，保存于 Runtime 外 `UndeploymentBackups` 或显式 `WB_UNDEPLOY_BACKUP_DIR`，先逐文件及应用摘要核验再清理源。外部 PostgreSQL 仅处理本应用快照，不删除数据库、权限或其它业务。程序、专属SDK／依赖缓存按原点恢复；原有共享工具和用户后续修改保留并报告冲突。普通 `Ctrl+C` 只停止会话并保留业务，和完整反部署分别使用，详见[停止与反部署](./反部署/README.md)及[公共生命周期约定](../README.md#undeployment)。

## 四、<span id="verification">验证状态</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

目标环境的依赖安装、业务启动、公网隧道和反部署需分别验证。 实际部署按约定系统、版本、架构和业务用例单独验收。

## 五、<span id="local-tunnel">本地部署＋内网穿透</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

回车确认后先选择本地或服务器。需要公网演示时在“本地部署”下选择“公网穿透”；手机与电脑同网时选择“局域网真机联调”。

在终端进入本文所在目录后执行下面的本系统入口；脚本从自身位置定位项目，支持中文／空格及项目迁移，不依赖调用时的工作目录。请在PowerShell运行PS1，不用Mac .command或Linux脚本。Windows ARM64若当次官方未提供cloudflared原生成品，本地模式只接受显式WB_CLOUDFLARED_BIN指定、实际版本不低于官方目标且能力合格的原生客户端，否则停止，不混用x64仿真包。服务器模式可用匹配ARM64 Go。

```powershell
& './部署/【Windows】部署.ps1/【Windows】部署.ps1'
```

- 在本地部署中选择“公网穿透”：模式确认后先核对 Go 和 fzf，完成依赖、构建与本机 HTTPS 体检。仅 Tunnel 模式再查询 cloudflared 官方稳定版。缺失或 PATH 版本较旧时下载到项目专属机器缓存，校验官方摘要、版本和必要能力；已达目标且健康的安装直接复用。查询、下载或复检失败时保留现有工具和已健康的本机服务。构建成功且本次回环 HTTPS 通过严格健康检查后才连接免费 Cloudflare Quick Tunnel，无需注册账号、购买域名或云主机。穿透客户端使用本次会话配置和公开 CA 验证 HTTPS 源站，清除继承的 `TUNNEL_*` 后启动。首次下载和 Go 依赖需要网络。Go 与 fzf 的临时网络失败按既有规则重试，Ctrl+C 可取消。Tunnel 查询或下载失败则保留本机入口；来源、摘要或参数出错时停用本次 Tunnel。系统还需自带基础下载／解压／校验工具（Shell需要curl、tar与shasum或sha256sum）；不会自动执行sudo、brew、apt、dnf或全局安装。来源清单见[内嵌工具清单](./部署/【Windows】部署.ps1/【Windows】部署.ps1)。

- 本地模式的“外网访问方式”默认选择“浏览器访问（指定邮箱收验证码）”。部署者先填本人或受邀者的邮箱（多个用逗号分隔），也可由当前进程的 `WB_TUNNEL_ALLOWED_MAIL` 提供。访问者打开脚本显示的HTTPS公网链接，输入允许的邮箱，再收取并填写一次性验证码才能进入。邮箱只验证公网访问者身份，与维修业务无关；脚本不会在状态提示或日志中回显邮箱。原生App／普通API客户端无法完成浏览器验证码；联调时选择“公开演示／App联调（隧道不验证邮箱）”，再输入 `PUBLIC`。公开后任何取得链接的人都能到达服务入口，仅允许合成资料；固定演示身份不是私人认证，随机网址也不能充当密码，不接入真实客户数据。

- 选择“服务器部署”：仅准备Go／fzf、构建并前台运行，保留 `127.0.0.1:8098` 和原有数据／密钥语义，不建立隧道，不购买机器，不自动配置反向代理、TLS、服务注册或防火墙。需要固定cpolar地址时先用该模式运行本机服务，再按本文可选cpolar步骤配置，避免同时建立两套公网入口。

- Esc／空选取消，访问范围子菜单按←返回部署模式；选择阶段取消不会构建或启动业务，已经校验好的fzf缓存和本次诊断日志可保留。初始说明前没有写入；确认后才允许机器公共环境缓存、构建和日志。Go路径可用 `GO_BIN` 指定，fzf／cloudflared可用 `WB_FZF_BIN`／`WB_CLOUDFLARED_BIN` 指向本人已核验工具；不需要修改全局PATH。部署前按[总部署指南](../README.md#postgresql19)准备专用 PostgreSQL 19 配置。旧文件或 TiDB 实例先迁移。

只读审阅（不会下载、写缓存／配置／日志、构建、启动后端或连接公网）：

```powershell
& './部署/【Windows】部署.ps1/【Windows】部署.ps1' -Check
& './部署/【Windows】部署.ps1/【Windows】部署.ps1' -Plan -Mode local
```

`--check`／`--plan`（PowerShell为 `-Check`／`-Plan`）是结构和计划检查，不能代替实机部署验收；模式参数只供计划审阅，正常入口不能用它跳过fzf。

- 取得本次公网地址后自动显示“打开网页”fzf菜单；选择公网或本机地址并回车，即交给默认浏览器打开，随后回到菜单继续选择。终端和服务保持运行；Esc或“收起菜单”仅收起菜单，回到原终端按回车可重新显示。服务器与仅本机模式只列本机地址。Quick Tunnel每个项目获得自己的随机HTTPS地址；维修8098与学术8080分别用各自部署入口启动，不共用一个服务端口。终端核对公信 HTTPS 后发布入口；使用邮箱门禁时，真实登录和业务操作仍需在浏览器完成验收。Quick官方没有可用性保证，最多200个在途请求且不支持SSE；中国大陆不同运营商可达性另行实测。固定地址可选择下方cpolar或自有域名命名Tunnel，不能把Quick地址写成长期生产入口。[Quick限制](https://developers.cloudflare.com/tunnel/get-started/quick-tunnels/)

- Ctrl+C停止本次后端和本次隧道；后端退出时回收本轮隧道。隧道退出或未能及时取得公网地址时撤销公网入口和旧二维码，保留本机服务与网页菜单。查看本次隧道日志后可重新部署以重试。确认运行模式后，新入口核对同一 Runtime 的项目与旧入口身份，通过当前用户专用信号请求旧入口退出，等待旧子进程及操作锁释放后再启动。端口由其它程序占用、旧版缺少会话记录或归属无法确认时停止，保留原现场。Windows取得地址默认限45秒，可在本次PowerShell进程设置 `$env:WB_TUNNEL_START_TIMEOUT_SECONDS = '90'`（5..300）；应用构建耗时不计入此地址等待。日志位置在终端显示：Shell主日志位于系统临时目录，本次后端日志写入其中，隧道日志位于本项目独立 Runtime 下的 `deploy-session.*`；Windows路径以其入口提示为准。日志可能含公网地址，分享前脱敏；不把邮箱、令牌、数据密钥写进README或提交仓库。
- 已停止旧部署后，本轮取消或失败会保留资料。两种实例使用相同端口时，各自的运行目录与身份仍独立。临时预览及选择取消保持旧服务运行。强制退出时 Windows Job Object 回收子进程；若部署原点未能封存，保留记录以便核对。

本路线复用已有电脑，面向前期低访问量、少量合成数据的远程演示；无需先采购云主机。本系统已有交互部署与配对反部署入口；静态及隔离回归不代表 Windows 原生 ACL、Job Object、真实数据库或公网读写已验收。

### <span id="jobs-toc-heading-10" data-jobs-toc="v2">5.1、运行结构、资源和费用 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

维修后端使用本机 `127.0.0.1:8098`，陈泉羽项目使用 `127.0.0.1:8080`；各自保留数据目录，不合并数据库或复制正在写入的状态。内网穿透客户端与后端运行在同一台机器，直接转发回环地址；不需要把 `WB_ADDR` 改为 `0.0.0.0`，也不需要路由器转发入站端口。浏览器使用两个独立 HTTPS 地址，访问者无需安装穿透客户端。

本机资源仍按本文最低配置留出可用内存；两项目同机运行需合计系统、后台服务与编译峰值，错峰构建，不把单项目预算当成双项目并发保证。维修与学术分别连接各自的 PostgreSQL 19 数据库，独立保管运行资料与连接配置。

以下是2026-11-02核对的[**cpolar**](https://www.cpolar.com/)公开套餐，实际价格、资格、地区和连接限制以[官方价目](https://www.cpolar.com/pricing)为准，不在文档中承诺续费价格永久不变：

| 路线 | 费用／带宽 | 两项目使用条件 |
| --- | --- | --- |
| 免费临时验证 | 0元，1Mbps | 随机域名会变化；1个在线客户端进程、4条隧道，适合先验证链路 |
| 基础固定地址 | 99元／年，2Mbps | 3个保留子域名、1进程、8隧道，同机两项目可共用一份套餐额度 |
| 专业自有域名 | 149元／年，3Mbps | 支持自定义域名、2进程、12隧道，域名注册续费另算 |

普通HTTP隧道也会生成公网HTTPS地址，专业版“端到端HTTPS”不等于基础版没有公网HTTPS。套餐流量不限不代表带宽、连接速率或请求大小无限；两条隧道不能据此推断有双倍带宽。已有电脑、宽带之外还需考虑电费、附件增长和备份存储。

### <span id="jobs-toc-heading-11" data-jobs-toc="v2">5.2、Windows 准备工具 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

从[cpolar官方下载页](https://www.cpolar.com/download)选择Windows对应的真实客户端，保存在仓库之外的私人目录；不把令牌、隧道配置或第三方二进制混入本项目源码。先核对来源、包的CPU架构和可执行版本。

使用官网下载Windows 64-bit安装器或其实际安装后的 `cpolar.exe`；32位包不适用于本文64位Go部署基线，未确认Windows ARM64原生cpolar包，ARM机器须先核对当前厂商包与兼容运行情况。不要运行Mac随附Go或Linux客户端。安装器可能自动安装并启动Cpolar服务；在“服务”中查看真实状态，选择已有服务的本地9200管理界面或前台CLI其中一种，不能同时占用基础版的两个在线进程。

```powershell
$env:PROCESSOR_ARCHITECTURE
Get-Command go
Get-Command cpolar -ErrorAction SilentlyContinue
Get-Service | Where-Object { $_.DisplayName -like '*cpolar*' }
```

这些是本机只读定位；找到实际安装目录后，在对应目录使用 `& '.\cpolar.exe' version`。Windows只使用本系统原生PowerShell命令，不执行Linux的安装／systemctl命令。

### <span id="jobs-toc-heading-12" data-jobs-toc="v2">5.3、先启动本机应用并检查 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

使用上方本平台交互入口，选择本地模式会自动先检查本次后端health再连Quick；采用下方cpolar方案时选择服务器模式，只保持本地服务。不要同时运行同一项目两个入口；另一个项目在另一终端按自己的脚本启动。可另开终端检查：

```powershell
curl.exe --fail --show-error http://127.0.0.1:8098/api/v38/healthz
curl.exe --fail --show-error http://127.0.0.1:8080/healthz
```

第二项只用于已启动学术服务的情况。维修8099是离线预览，不是真实API；Flutter页面尚未构建时先用原Web工作台与 /admin/ 验证。启动前核对 PostgreSQL 专用数据库、密钥和备份。已有文件或 TiDB 资料按[迁移流程](../README.md#postgresql-migration)导入。

### <span id="jobs-toc-heading-13" data-jobs-toc="v2">5.4、可选cpolar：用一个客户端映射两个项目 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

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

```powershell
# 以下命令在私人客户端目录运行
& '.\cpolar.exe' version
& '.\cpolar.exe' start '-config=.\cpolar.yml' repair academic
```

前台界面应列出两个指向不同回环端口的公网HTTPS地址。只运行维修时将最后的 `repair academic` 改为 `repair`。不要用 `start-all` 启动未经审查的其它隧道，安装器可能带有SSH或远程桌面样例；只保留需要公开的应用入口。

Windows若客户端由安装器装在其它位置，先在安装目录或 `Get-Command cpolar` 返回位置核对实际 `cpolar.exe`，以上相对路径须指向该真实文件；不要把不存在的解压目录当成已安装。已选择Windows服务模式时，在本地 `http://127.0.0.1:9200` 的管理界面分别创建HTTP隧道，名称为repair／academic、本地地址为8098／8080，先停用无关样例，不再运行上面的第二个前台进程。CLI检查界面可能使用4040，以本次终端显示为准；这些管理端口均不对外映射。

### <span id="jobs-toc-heading-14" data-jobs-toc="v2">5.5、保留固定HTTPS地址与同源设置 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 免费随机地址只用于初次测试。需要固定地址时，先核对套餐，再到cpolar控制台“预留→保留二级子域名”为两个项目分别保留不同前缀，并记录保留时选择的地区。

- 在各自配置下增加 `subdomain`，填实际已保留前缀；原来的 `region: cn` 必须与保留地区一致。如果使用GUI，则编辑对应隧道，将域名类型改为“二级子域名”，填同一前缀并保存。重新连接后从在线状态复制完整HTTPS地址，不猜测域名后缀。

- 自有域名属于另一条路线：先核对专业版权限、域名所有权和所选地区的域名／备案要求，按控制台给出的目标配置DNS，再填写 `hostname`。本指南不提供购买域名或修改DNS的自动命令，也不承诺任意域名免备案。

- 每个项目“网页、API、下载”共用自己的一个HTTPS域名，整站转发到其端口；维修连接页的API地址留空表示当前网页同源，不填本机127.0.0.1，也不把网页和API拆成两个随机域名。客户端设置填写实际公网HTTPS基址，随机域名变化后需同步更新；手机上的127.0.0.1指手机自身。

- 保留原始公网Host，不添加 `-host-header=rewrite` 或把Host改成localhost。学术服务校验Origin与Host，错误重写会导致首页可开、提交被拒；确需单独网页来源时仅按该项目实际支持的 `CORS_ORIGINS` 精确列入可信HTTPS来源，不用通配符绕过保护。维修自身的同源限制继续保留。

### <span id="jobs-toc-heading-15" data-jobs-toc="v2">5.6、Cloudflare手工诊断与固定域名 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

[**Cloudflare Tunnel**](https://developers.cloudflare.com/tunnel/get-started/)已用于上方本地默认路线；以下仅用于排查现有客户端或另行配置固定域名，避免与入口重复启动隧道。按[官方下载](https://developers.cloudflare.com/tunnel/downloads/)准备对应系统／CPU的 `cloudflared`，不要拿Mac构建包用于Windows或Linux。Quick Tunnel无需账号和域名，仅适合临时验证；默认受限浏览器方案需要支持 `--allowed-mail` 的版本（静态引导锁基线为2026.10.7，正常部署另查当次官方稳定版并核对必需能力）。以下在cloudflared实际文件目录运行，示例邮箱必须改成本人允许名单；另一个项目需在另一终端将端口改为8080。手工命令同样只使用合成数据；原生API不能绕过邮箱交互。

手工 Quick 调试时，先选「仅本机／模拟器」并确认回环 HTTPS 健康，再使用终端所示公开 CA 同目录的 `root-ca.pem` 及实际端口。若同时调试其他项目，使用其独立的 HTTPS 地址和 CA。

```powershell
& '.\cloudflared.exe' tunnel --origin-ca-pool 'C:\本轮公开CA目录\root-ca.pem' --url https://127.0.0.1:8098 --allowed-mail tester@example.invalid
```

如果使用包管理器安装并已加入PATH，则使用 `cloudflared` 而非上述相对文件路径。不要将示例邮箱直接当成有效授权。复制本次打印的 `https://…trycloudflare.com` 地址；停止进程后失效，每次创建可能变化。官方明确Quick Tunnel无可用性保证、每条最多200个在途请求、无SSE支持，不能把它作为发布客户端的固定地址。[Quick Tunnel限制](https://developers.cloudflare.com/tunnel/get-started/quick-tunnels/)

需要固定Cloudflare地址时，使用本人账号和托管于Cloudflare的自有域名创建命名Tunnel，再把两个公网主机名各自绑定到正式部署方案内已配置的源站，代理保留原始 Host。服务器模式的内侧回环协议由部署方选择。域名费用、账号权限和当前免费额度单独核对；连接令牌只存本机私人位置。免费全球网络不等于免费中国大陆加速，需用目标访问者实际运营商网络测试，不保证国内链路稳定。

### <span id="jobs-toc-heading-16" data-jobs-toc="v2">5.7、从手机外网验收真实请求 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 先停留在本机验证正常状态，再让指定测试者关闭Wi-Fi、使用移动网络打开两个实际HTTPS地址；浏览器访问无需安装客户端，原生App需分别设置公网API基址。

- 分别检查维修公网 `/api/v38/healthz` 与学术公网 `/healthz`，再验证各自真实登录及受保护 API 响应。在维修创建一条可识别的合成工单，刷新并重新登录重读，确认后端确实保存；学术按自己的测试账号完成一条合成需求的同样检查。两个项目都有API失败回退本地演示能力，页面出现、样例能操作或仅HTTP首页200均不能证明穿透成功。

- 上传符合当前限制的小测试附件，再以有权账号下载；未登录或无权限账号必须被拒。维修请求体上限12 MiB；学术当前单文件8 MB且上传请求体9 MiB，低带宽、JSON/Base64膨胀与代理请求限制仍可能提前失败。“不限流量”不等于允许无限大文件。

- 退出、切换身份、重复刷新和断网重连，核对真实／演示来源提示、写入未知结果与权限边界。不重放资金或业务写请求来排查隧道。维修仍有既有待修问题与固定演示身份，公网联调先使用合成资料和受控访问，不能直接承载真实客户资料。

### <span id="jobs-toc-heading-17" data-jobs-toc="v2">5.8、日志、在线时间与停止 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

双模式入口由同一终端管理本次后端和Quick，Ctrl+C统一停止；只有下面的手工cpolar路线才将应用终端与穿透终端分开保留。Mac根启动器的日志在系统临时目录，启动时显示位置；手工运行的Go日志输出到该终端。上述cpolar专用配置将连接日志写入私人客户端目录的 `cpolar.log`，不要启用请求体调试或把登录、文件、令牌日志公开；分享排查信息前脱敏。

电脑睡眠、合盖、系统重启、宽带断开或客户端停止都会使外网访问中断。MacOS可在系统设置按需保持接电唤醒；Windows可按需调整接电睡眠；无桌面Linux需保持前台会话。先以前台方式验证；之后如确需无人值守，再分别核对MacOS launchd、Windows服务／任务计划、Linux systemd的实际账户、工作目录、配置文件、失败重启与撤销方式。本仓目前没有自动安装这些常驻项，不执行全局电源命令，也不把终端关闭后的持续在线当成已实现。

双模式Quick入口直接在入口终端Ctrl+C停止本次两进程；手工路线的停止顺序：先在穿透终端按 `Ctrl+C` 或在本人客户端管理界面停用相应隧道，再从外部网络发起新请求确认失败；最后在对应Go应用终端按 `Ctrl+C`。一个cpolar进程同时托管两个项目，退出该进程会同时断开两站；只停止维修时可在GUI只停repair，或明确接受短暂重连后以同一配置仅启动academic，不删除另一项目数据。停止不等于取消域名预留或续费，固定地址需在控制台按实际需求解除映射／预留；自有域名DNS和后台自启项也分别撤回。

停止后旧页面仍可能展示缓存或自动回退演示，必须以新的公网健康／API请求失败确认撤回。备份保留维修数据、对应密钥、附件、配置及必要备份；跨Mac／Windows迁移先停写再备份，不让两台电脑同时写同一份文件快照。

### <span id="jobs-toc-heading-18" data-jobs-toc="v2">5.9、常见故障与验证边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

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
