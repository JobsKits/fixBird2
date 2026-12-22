# [**MacOS**](https://www.apple.com/macos/) 维修工作台启动入口

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、运行方式与行为](#script-use)
- [二、依赖与配置](#script-dependencies)
  - [2.1、最低支持的机器配置](#minimum-machine)
- [三、日志、风险与验证](#script-logs)
- [四、本地部署＋内网穿透](#local-tunnel)

</details>
<!-- jobs-toc:end -->

---

**部署快捷入口：** 可在本系统目录直接双击 [【MacOS】双击部署（快捷入口）.command](../../【MacOS】双击部署（快捷入口）.command)；它调用本目录下的规范部署实现，复用同一自述、确认与参数，不另存部署逻辑。

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 <font id=前言>前言</font></span><!-- jobs-toc:heading-end -->

> 当前总行数：112（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

`./【MacOS】启动维修工作台.command` 通过 fzf 选择访问范围，负责构建 [**Go**](https://go.dev/) 新工作台并在本机回环地址运行。双击本系统快捷入口也进入同一流程。本地部署的回环访问统一为 HTTPS，局域网模式额外绑定实际 Wi-Fi IP 的同端口 HTTPS。服务器部署使用回环 HTTP，供部署方接正式 TLS。[本地调试证书信任](../../../README.md#local-debug-tls)

## 一、<span id="script-use">运行方式与行为</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

**扫码入口：** 启动后保留各端完整 URL，可对已就绪的工作台 `/`、管理端 `/admin/` 和项目官网 `/website/` 生成对应的离线二维码。宽度足够且支持颜色时直接在终端扫码；否则用“打开网页”菜单中的“打开扫码页面”打开本次 HTML，页面内嵌 SVG，并保留 PNG／SVG 文件。回环地址只可直接打开；扫码项使用本轮实际已核验的 LAN HTTPS 或公网地址，扫码后继续执行现有业务登录和权限校验，无隧道邮箱验证。二维码工具复用已有 Go 和锁定依赖，失败只告警并保留 URL／服务；产物位于本次 Runtime 会话。隧道地址变化会使旧页面失效并生成新码，退出也标记失效；已另存的图片不能撤销，重新部署必须使用新码。来源及参数见[二维码工具](../../../公共组件/地址二维码/README.md)。

[部署流程图](#deployment-flow)

双击脚本，先阅读内置自述并按回车，再用 [**fzf**](https://github.com/junegunn/fzf) 的 `↑`／`↓` 选择模式，回车确认，`Esc` 取消。局域网和公网模式分别再次确认本轮实际访问范围，取消保留旧实例。确认后先核验并停止所选运行目录中身份匹配的旧部署，再准备依赖与构建，检查本轮健康后显示对应访问地址和扫码入口。

网页菜单按 `Esc` 或选择「返回部署结果」，服务继续运行。回车再次打开菜单。`Ctrl+C` 或关窗停止本次菜单、后端和隧道，保留数据、密钥、配置与首轮原点。独立会话守护监测入口或终端父进程异常结束，核验身份后完成本轮回收、二维码失效与解锁，再次双击可部署。浏览器打开失败时提示后仍可重选；系统接受打开请求不代表公网访问已验收。菜单等待期间持续监控本次服务，后端或隧道退出会结束菜单并执行本次清理。

| 部署方式 | 访问者需要做什么 | 适用场景 |
| --- | --- | --- |
| 本地部署（仅本机） | 打开本机回环地址 | 默认，本机开发 |
| 局域网真机联调 | Mac 和手机同一 Wi-Fi，安装本轮 CA 后填写终端的实际 HTTPS 基址 | [手机连接设置与证书](../../README.md#lan-debug)，无需穿透 |
| 本地部署＋内网穿透 | 部署者按回车确认公开；访问者直接打开本轮 HTTPS 链接，继续按现有业务流程登录 | 浏览器公开演示或原生 App／API 联调，仅用合成数据 |
| 线上模式 | 默认只提供本机入口；正式域名、TLS 与访问控制另行配置和验收 | 只运行后端，不自动建立隧道 |

**只有选择穿透时才会创建本轮公网入口。**任何取得链接的人都能到达服务入口，仅使用合成资料。自述、模式及访问范围确认取消或只读检查均保留旧实例。确认重启后若后续失败，停止新流程，不承诺恢复旧进程。发现未知归属、PID 身份变化或反部署作业时保留并报告。

终端运行：

```zsh
/bin/zsh './【MacOS】启动维修工作台.command'
/bin/zsh './【MacOS】启动维修工作台.command' --plan --mode lan
```

带 `--plan --mode lan` 只读显示真机联调的计划运行目录。

入口按自身真实位置定位项目，支持中文、空格及目录迁移。脚本位于部署目录独立包内，解析软链接后逐级定位含Go源码的项目根。确认前只展示说明；确认后按模式准备机器环境工具，构建成功才替换本项目 Runtime 内的 `workbench`，本次health通过后才允许穿透。

模式选择前的 `prepare_fzf` 只读复用健康选择器。缺失时按锁清单校验并下载到系统临时目录中的本次选择会话。确认后才确定本次运行目录并建立部署会话。

**<span id="deployment-flow">部署流程图</span>**

在部署前的归零询问中，直接回车跳过。需要归零时，先核对实例，默认先备份。

```mermaid
flowchart TD
    Entry["MacOS · Zsh 部署脚本"] --> Start{"调用方式"}
    Start -->|--check 或 --plan| Plan["只读审阅后退出"]
    Start -->|交互执行| Mode{"阅读自述并回车，选择模式"}
    Mode -->|取消| Quit["结束本轮"]
    Mode -->|线上模式| Http["仅监听回环 HTTP"]
    Mode -->|调试模式| Choice{"选择访问范围"}
    Choice -->|仅本机| Local["使用回环 HTTPS"]
    Choice -->|同一 Wi-Fi| LAN["确认私有 IPv4 与同网范围"]
    Choice -->|Tunnel| Consent{"按回车确认公开合成演示"}
    Consent -->|取消| Quit
    Consent -->|确认| Store
    Http --> Store["核对 PostgreSQL 19 连接配置"]
    Local --> Store
    LAN --> Store
    Store --> Reset{"部署前归零？"}
    Reset -->|输入字符后回车| Existing{"已登记实例？"}
    Existing -->|是| Clear["选择备份后归零或以 YES 确认不备份"]
    Existing -->|否| Handoff
    Clear -->|完成| Handoff
    Clear -->|失败| Abort["停止，按诊断核对配置和备份"]
    Reset -->|直接回车| Handoff["核验并接管同项目旧实例，记录部署原点"]
    Handoff --> Prep["准备 Go 和 fzf，核对业务依赖"]
    Prep --> Update["可选升级后端依赖，回归失败沿用原锁"]
    Update --> Build{"编译、启动、接口和网页检查通过？"}
    Build -->|失败| Log["查看本轮日志，不发布入口"]
    Build -->|未选隧道且通过| Menu["通过菜单打开已验证的访问地址"]
    Build -->|选了隧道且通过| Tunnel{"公网 HTTPS 与入口验证通过？"}
    Tunnel -->|是| Public["显示本轮公网地址"]
    Tunnel -->|失败或超时| Private["撤下公网入口，保留本机 HTTPS"]
    Public --> Menu
    Private --> Menu
    Menu -->|Esc 收起| Run["服务继续运行"]
    Run -->|回车| Menu
    Menu -->|Ctrl+C 或关窗| Exit["回收本轮进程，保留数据和密钥"]
```

## 二、<span id="script-dependencies">依赖与配置</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 配置 | 行为 |
| --- | --- |
| `GO_BIN` | 显式指定已有 Go，须达到 1.26 并通过功能检查。低于官方稳定目标但可用时可继续采用。相对路径按项目根解析 |
| `PATH` | 未设 GO_BIN 时，结合已核验缓存检查现有 Go |
| 机器公共环境 `Go/go版本/MacOS-架构/go/bin/go` | 与 PATH 及本项目缓存一起按实际版本核对，优先复用已达官方目标的健康版本 |
| `GOPROXY`、Go 用户配置 | 显式配置（包括空值、`off`）原样保留；未配置且使用官方默认时，仅本次构建按出口地区和实测速率选择公共模块源，最后回退 `direct` |
| `../../../../代码/项目代码/后端/后端代码` | 当前 Go 源码与 `cmd/workbench` 构建入口 |
| `WB_ADDR` | 默认 `127.0.0.1:8098`，仅允许回环主机与有效端口 |
| `WB_RUNTIME_DIR` | 显式指定运行目录的绝对路径。真机联调默认使用按项目实际路径区分的 `Runtime-LAN-<项目路径校验值>`，可指定新的独立目录 |
| `WB_DATA_DIR`、`WB_KEY_FILE` | 常规模式可覆盖数据与密钥，相对路径按项目根解析。真机联调固定使用其运行目录内的 `data/` 和 `keys/storage.key` |
| `WB_WEB_DIR` | 默认使用项目内 `代码/项目代码/前端/PC端/Web/维修工作台`，相对配置按项目根解析 |
| `WB_POSTGRES_DSN_FILE` | [**PostgreSQL**](https://www.postgresql.org/docs/19/) 19 私有连接文件的绝对路径。独立调试实例使用本实例运行目录的 `postgres.dsn` |
| `WB_BACKUP_DIR`、`WB_BACKUP_INTERVAL_MINUTES` | 常规模式可启用定时备份，相对备份路径按项目根目录解析，间隔默认 1440 分钟。真机联调的备份通过配对反部署执行 |
| `WB_DEPENDENCY_CHECK_TIMEOUT_SECONDS` | 每模块更新检查超时，默认30秒，可设置1—300秒；超时不自动升级业务库 |
| `NO_COLOR` | 改用纯文本展示 |

Go、fzf 和 cloudflared 按官方稳定目标核对。健康旧版可直接回车沿用。输入任意字符后回车才尝试升级，缺少健康工具时按官方摘要准备。选择后端依赖升级只采用报告中的稳定版，临时锁通过校验和外置 Go 单测后才写入源码锁。新工具进入项目专属缓存，系统和显式路径的工具继续保留。后端使用专用演示存储。[项目说明](../../../../README.md) · [工具与依赖策略](../../../README.md#tool-updates)

构建依赖链为引导Go → 官方稳定版本解析器 → 版本与功能达标的最终Go → 业务依赖更新报告 → 可选后端升级及隔离回归 → 本轮模块锁副本与校验 → 新二进制 → 本机健康检查 → 所选隧道。未自定义下载源时，按公网出口地区对公共模块源测速。大陆优先使用 [Goproxy.cn](https://goproxy.cn/)，境外和地区未知时只测 [Go 官方模块代理](https://proxy.golang.org/)，失败时可直接获取源码。下载 Go 归档时，大陆优先使用[阿里云镜像](https://mirrors.aliyun.com/golang/)，境外和地区未知时仅使用官方地址。连续 20 秒低于 32 KiB/s 或网络中断时，切换到地区允许的地址并校验官方 SHA-256。[Go 官方模块协议](https://go.dev/ref/mod#goproxy-protocol)规定 `|` 会在超时等错误后回退，默认配置的逗号只在 404／410 后回退。启动器不会执行 `go env -w`，不修改系统代理、Shell 配置、`GOSUMDB` 或私库策略；本次构建结束即撤回下载源设置。仍按 `go.sum` 校验，`-mod=readonly` 防止构建改写依赖清单。

### 2.1、<span id="minimum-machine">最低支持的机器配置</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

本入口每次从源码构建，最低资源预算为 2 个可分配逻辑核、项目可用内存 4 GiB、20 GiB 可用 SSD；MacOS 整机至少 8 GiB RAM，且扣除系统、浏览器等占用后仍须满足 4 GiB。随附 Go 1.27.2 按 MacOS 13 或以上、Apple Silicon 64 位准备；Intel Mac由入口按需准备匹配工具并构建，仍须单独验收。工具链系统门槛依据 [Go 官方最低要求](https://go.dev/wiki/MinimumRequirements)。

仅直接运行已有二进制＋文件存储时可按 2 核、项目可用内存 2 GiB、10 GiB 可用 SSD 准备，不能把此档用于本脚本。同机运行 TiDB unistore 演示按 4 核、16 GiB 整机 RAM（项目可用 8 GiB）、40 GiB 可用 SSD 准备；容器软件、虚拟化与系统要求另行满足。默认 API 仅回环 8098，无公网带宽下限；首次构建获取依赖需联网，无需独立显卡。

这些数值是少量合成数据的工程预算，未做最低资源或并发压测，正式生产尚无已验收最低值；磁盘另留数据、备份与恢复副本空间。完整条件见[总部署文档的最低配置](../../../README.md#minimum-machine)。

## 三、<span id="script-logs">日志、风险与验证</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

主日志位于系统临时目录中的 `维修部署-进程号.log`，确认后初始化，构建输出同步显示在终端并写入日志，后端输出也写入其中；隧道日志在本项目 Runtime 内本次 `deploy-session.*` 中，实际位置由终端提示。默认保留既有业务数据。只有本项目的新工作台进程由此入口启动；停止不会删除数据。

出现 `proxy.golang.org ... i/o timeout` 表示依赖下载失败，尚未完成源码构建。默认下载源已包含网络错误回退；若终端显示“沿用显式／用户配置 GOPROXY”，先核对自己指定的源和网络策略。完整错误直接显示在终端，失败保留原退出码，不替换或启动旧二进制；不通过关闭校验解决网络故障。

本机健康检查请求 `/api/v38/healthz`；裸路径 `/healthz` 不属于当前工作台接口。手工检查时使用相同 API 路径，首页能打开不能代替健康检查。

默认账号供合成数据演示。本地模式使用项目运行目录内的调试 CA 签发本轮证书，并在终端显示公开 CA 文件。MacOS 网页菜单可打开公开 CA，由使用者在登录钥匙串中完成 SSL 信任设置。真实资料须先落实正式可信加密连接、最小授权、独立密钥保管与独立备份恢复。

静态检查：

```zsh
/bin/zsh -n './【MacOS】启动维修工作台.command'
```

隔离回归入口见[构建验证说明](../../../../测试/部署/MacOS/【MacOS】验证工作台构建.command/README.md)，覆盖下载源配置保留、构建失败、旧产物保护和进程回收。MacOS ARM64 已通过真实依赖下载与编译，并在独立合成数据目录完成服务器模式的健康、工作台及管理端访问；公网临时隧道未据此验收。业务验证范围见 [实现范围](../../../../需求/技术方案与实现范围/技术方案与实现范围.md#verified)。本项目旧实例按身份完成退出后仍有其他服务占用端口时，更换回环端口，不停止该服务。

停止本入口自己运行的前台服务使用 `Ctrl+C`，保留业务数据；完整反部署按原点清单恢复环境并通过fzf选择备份默认／清零，详见 [停止与反部署说明](../../反部署/README.md)。

新增客户端启动后访问 `/admin/`（Web管理）、`/admin-flutter/`（Flutter管理）、`/client-flutter/`（Flutter用户）；Flutter入口需先按各端README构建。`WB_ADMIN_DIR`、`WB_ADMIN_FLUTTER_DIR`、`WB_CLIENT_FLUTTER_DIR`、`WB_ADMIN_CONTRACT_DIR` 的相对值和默认值均按项目根解析，和当前启动目录无关。

## 四、<span id="local-tunnel">本地部署＋内网穿透</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

需要公网演示时，正常运行先回车确认项目内准备，再通过 [**fzf**](https://github.com/junegunn/fzf) 选择“本地部署＋内网穿透”。仅手机与 Mac 同网联调时，使用[局域网模式](../../README.md#lan-debug)。

在终端进入本文所在目录后执行下面的本系统入口；脚本从自身位置定位项目，支持中文／空格及项目迁移，不依赖调用时的工作目录。可从本系统目录双击 `【MacOS】双击部署（快捷入口）.command`，或在终端使用 zsh 运行包内脚本。

```zsh
/bin/zsh './【MacOS】启动维修工作台.command'
```

- 选择“本地部署＋内网穿透”：模式确认后先核对 Go 和 fzf，完成依赖、构建与本机 HTTPS 体检。仅 Tunnel 模式再查询 cloudflared 官方稳定版。MacOS 缺少可用版本时校验官方摘要、版本和运行能力后准备。三项工具发现健康旧版时都可回车沿用，输入任意字符后回车才尝试更新。cloudflared 更新失败后复检旧工具，仍不可用则保留本机 HTTPS。构建成功且本次回环 HTTPS 通过严格健康检查后才连接免费 Cloudflare Quick Tunnel，无需注册账号、购买域名或云主机。穿透客户端使用本次会话配置和公开 CA 验证 HTTPS 源站，清除继承的 `TUNNEL_*` 后启动。首次下载和 Go 依赖需要网络。Go 与 fzf 的临时网络失败按既有规则重试，Ctrl+C 可取消。Tunnel 查询或下载失败则保留本机入口；来源、摘要或参数出错时停用本次 Tunnel。系统还需自带基础下载／解压／校验工具（Shell需要curl、tar与shasum或sha256sum）；不会自动执行sudo、brew、apt、dnf或全局安装。来源清单见[锁定文件](../../../deploy-tools.lock.tsv)。

- 本地模式直接采用公开演示／App 联调：选择模式后说明公开范围，按回车继续，其他输入或输入结束取消；不再选择“外网访问方式”、填写邮箱或输入 `PUBLIC`，也不使用继承的 `WB_TUNNEL_ALLOWED_MAIL` 加回邮箱门禁。取得链接的人都能到达服务入口，业务登录和权限继续按现有实现执行；仅使用合成资料，固定演示身份与随机网址不能充当私人认证，不接入真实客户数据。

- 选择“线上模式”：仅准备Go／fzf、构建并前台运行，保留 `127.0.0.1:8098` 和原有数据／密钥语义，不建立隧道，不购买机器，不自动配置反向代理、TLS、服务注册或防火墙。需要固定cpolar地址时先用该模式运行本机服务，再按本文可选cpolar步骤配置，避免同时建立两套公网入口。

- fzf 使用 `↑`／`↓` 与回车选择，`Esc`／空选取消；自述、模式选择及本地公开确认取消均保留旧实例，不构建或启动新业务，已经校验好的 fzf 缓存和本次诊断日志可保留。确认重启后才按登记身份接管本项目旧实例；后续失败不承诺自动恢复旧实例。初始说明前没有业务写入；Go 路径可用 `GO_BIN` 指定，fzf／cloudflared 可用 `WB_FZF_BIN`／`WB_CLOUDFLARED_BIN` 指向本人已核验工具，不需要修改全局 PATH。准备私有 [**PostgreSQL**](https://www.postgresql.org/docs/19/) 19 连接配置 `postgres.dsn`。原先配置过 `WB_TIDB_DSN` 时须先迁移数据。

只读审阅（不会下载、写缓存／配置／日志、构建、启动后端或连接公网）：

```zsh
/bin/zsh './【MacOS】启动维修工作台.command' --check
/bin/zsh './【MacOS】启动维修工作台.command' --plan --mode local
```

`--check`／`--plan`（PowerShell为 `-Check`／`-Plan`）是结构和计划检查，不能代替实机部署验收；模式参数只供计划审阅，正常入口不能用它跳过fzf。

- 取得本次公网地址后自动显示“打开网页”fzf菜单；选择公网或本机地址并回车，即交给默认浏览器打开，随后回到菜单继续选择。终端和服务保持运行；按 `Esc` 或选「返回部署结果」可回看结果并保持服务，回车重新显示菜单。服务器模式列本机地址及扫码页面，回环地址仅本机可用，网页菜单不提供回环扫码。Quick Tunnel每个项目获得自己的随机HTTPS地址；维修8098与学术8080分别用各自部署入口启动，不共用一个服务端口。终端核对公信 HTTPS 后发布入口；使用邮箱门禁时，真实登录和业务操作仍需在浏览器完成验收。Quick官方没有可用性保证，最多200个在途请求且不支持SSE；中国大陆不同运营商可达性另行实测。固定地址可选择下方cpolar或自有域名命名Tunnel，不能把Quick地址写成长期生产入口。[Quick限制](https://developers.cloudflare.com/tunnel/get-started/quick-tunnels/)

- `Ctrl+C`、关窗及任一子进程异常时回收本次后端和隧道，保留数据。独立守护处理入口或终端父进程异常退出；再次部署只接管身份可核验的本项目旧实例，其他服务占用端口时停止并报告。不会使用 `killall` 或按名字、端口批量结束进程。隧道取得地址默认限45秒，可在本次进程设置 `WB_TUNNEL_START_TIMEOUT=90`（1..600）；应用构建耗时不计入此地址等待。日志位置在终端显示：主日志位于系统临时目录，本次后端日志写入其中，隧道日志位于本项目独立 Runtime 下的 `deploy-session.*`。日志可能含公网地址，分享前脱敏，不把令牌或数据密钥写进 README 或提交仓库。

维修工作台使用独立的 [**PostgreSQL**](https://www.postgresql.org/docs/19/) 19 数据库和密钥，与学术服务平台分开管理；网页、API和文件下载各自整站同源，保留公网Host，不加Host rewrite，不把API填成手机自己的127.0.0.1。两个项目的API失败会回退本地演示，必须在移动网络验证公网health、登录、新建合成记录→刷新重读、附件上传／权限拒绝，页面打开或假数据能操作不能算成功。

需要国内固定地址时可选[**cpolar**](https://www.cpolar.com/pricing)：当前公开免费档1Mbps／随机地址，基础99元年2Mbps／3个保留子域名，专业149元年3Mbps且支持自有域名；实际资格和价格以官网为准。一个客户端进程可显式启动repair和academic两条HTTP隧道，先读[详细平台教程](../../README.md#local-tunnel)中的完整YAML、固定子域名／地区和Host要求，再执行；不使用启动全部SSH／远程桌面样例的命令，已有GUI／服务不再重复开一个客户端。

电脑睡眠、合盖、重启或断网会中断访问；可由使用者选择保持接电唤醒，不执行全局电源策略。停止后用全新公网health／API请求确认撤回，旧页面仍可能显示缓存／本地演示；固定域名预留、DNS、订阅和自行注册的后台常驻项另行撤销，保留数据／密钥／附件／备份。平台工具、完整可选双隧道命令、外网验收和故障排查见[本系统详细教程](../../README.md#local-tunnel)。

真实依赖安装、公网连接和本系统业务穿透需在目标环境完成验收。

确认部署选项后、启动服务前，终端只提示一次“关闭此运行终端，服务将结束”。支持颜色时用红色加粗，本轮日志保留一条纯文本提醒。按 `Ctrl+C` 正常停止，业务数据和匹配密钥保留。

工具准备、编译、健康检查和隧道等待期间，交互终端在原行更新已用时间和可取得的下载进度，行尾依次轮换 `| / - \`。窗口过窄时缩短文案。显示普通消息、完成、失败或取消时清除动态行。`NO_COLOR`、`TERM=dumb` 或输出重定向时只显示静态消息。日志中不记录动画帧和光标控制码。



首次部署在 Runtime 的 `deploy-state/` 保存原程序及项目专属环境原件、指纹与进程身份；重复部署不覆盖首轮原点。已有共享工具仅在版本与功能达标时复用，新工具、下载与Go缓存写入机器环境 `Projects/RepairWorkbench/<项目标识>/` 下的 `Tools/`、`Downloads/`、`GoCache/`，以便按归属完整撤回。配套[反部署入口](../../反部署/README.md)恢复原件并处理数据；未记录原点的旧部署不会推测删除共享SDK。

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>

当前公共工具与运行资料寻址见 [环境说明](../../../README.md#machine-environment)；入口与生命周期见 [本系统部署说明](../../README.md)。
