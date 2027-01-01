# [**Alibaba Cloud Linux**](https://www.alibabacloud.com/product/alinux) 部署入口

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

**部署快捷入口：** 可在本系统目录直接双击 [双击部署（快捷入口）.desktop](../双击部署（快捷入口）.desktop)；它调用本目录下的规范部署实现，复用同一自述、确认与参数，不另存部署逻辑。桌面快捷文件需图形会话、终端模拟器及文件管理器允许启动；无桌面时继续使用下方 Bash 命令。

## 🔥 <span id="前言">前言</span>

> 当前总行数：54（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本地部署可选仅本机、同网或临时隧道。服务器部署使用回环 HTTP。首次运行按需准备工具，目标系统与外网验收仍须单独完成。

## 一、<span id="entries">入口与范围</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

当前入口：[【Linux】部署维修工作台.sh](【Linux】部署维修工作台.sh/【Linux】部署维修工作台.sh)；[同名包README](【Linux】部署维修工作台.sh/README.md)。正常运行必须通过fzf选择，不能用计划参数绕过；详见本页下方执行顺序。

返回 [本系统部署文档](../README.md)，或查看 [配对反部署](../反部署/README.md)。

**<span id="deployment-flow">部署流程图</span>**

[查看本系统完整部署流程](../README.md#deployment-flow) · [查看脚本执行细节](./【Linux】部署维修工作台.sh/README.md#deployment-flow)

```mermaid
flowchart TD
    Open["打开 Alibaba Cloud Linux 部署入口"] --> Read{"确认部署范围？"}
    Read -->|取消| Quit["结束本轮，不启动服务"]
    Read -->|回车| Mode{"选择部署模式"}
    Mode -->|Esc| Quit
    Mode -->|服务器部署| Server["回环 HTTP，正式域名和 TLS 另配"]
    Mode -->|本地部署| Local["选择本机、同网或隧道访问"]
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
| 本机从源码构建并运行 | 2 核，项目可用内存 4 GiB，20 GiB 可用 SSD；总部署文档的手工构建按此档准备 |
| 同机 TiDB unistore 演示 | 4 核，项目可用内存 8 GiB，40 GiB 可用 SSD；整机 RAM 至少 16 GiB |

无桌面整机至少 4 GiB，项目可用至少 2 GiB；源码构建按整机至少 8 GiB、项目可用至少 4 GiB 准备。64 位发行版，内核与系统库满足所选 Go；Go 1.24 及以上要求 Linux 内核 3.2 或以上；x86_64／linux-amd64；ARM64 须另行构建与验证。网络仅本机回环，无公网带宽下限；首次获取依赖需联网，无需独立显卡。上述为少量合成数据的工程预算，未做最低资源或并发压测，不代表正式生产支持；备份、容器额外开销与本系统验收边界见[本系统最低配置](../README.md#minimum-machine)。

## 二、<span id="local-tunnel">本地部署＋内网穿透</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

入口先选择本地或服务器。本地部署默认仅本机，回环使用 HTTPS。另可选择同一 Wi-Fi 真机或公网穿透。服务器部署使用回环 HTTP，正式 TLS 由部署方配置。[调试证书与浏览器信任](../../README.md#local-debug-tls)

在终端进入本文所在目录后执行下面的本系统入口；脚本从自身位置定位项目，支持中文／空格及项目迁移，不依赖调用时的工作目录。请用Bash运行对应发行版入口；没有桌面也能在交互TTY使用fzf。

```bash
/bin/bash './【Linux】部署维修工作台.sh/【Linux】部署维修工作台.sh'
```

1、选择“本地部署＋内网穿透”：模式确认后查询Go／fzf／本地模式cloudflared的官方最新稳定版；已有工具仅在实际版本不低于目标且功能健康时复用，否则按官方摘要校验下载到项目专属机器缓存，不覆盖系统或显式路径文件。构建成功且本次回环 HTTPS 通过严格健康检查后才连接免费 Cloudflare Quick Tunnel，无需注册账号、购买域名或云主机。穿透客户端使用本次会话配置和公开 CA 验证 HTTPS 源站，清除继承的 `TUNNEL_*` 后启动。首次下载和Go依赖需要网络；临时网络故障持续退避重试，Ctrl+C可取消；来源、摘要或参数错误明确停止，不跳过校验。系统还需自带基础下载／解压／校验工具（Shell需要curl、tar与shasum或sha256sum）；不会自动执行sudo、brew、apt、dnf或全局安装。来源清单见[内嵌工具清单](./【Linux】部署维修工作台.sh/【Linux】部署维修工作台.sh)。

2、本地模式的“外网访问方式”默认选择“浏览器访问（指定邮箱收验证码）”。部署者先填本人或受邀者的邮箱（多个用逗号分隔），也可由当前进程的 `WB_TUNNEL_ALLOWED_MAIL` 提供。访问者打开脚本显示的HTTPS公网链接，输入允许的邮箱，再收取并填写一次性验证码才能进入。邮箱只验证公网访问者身份，与维修业务无关；脚本不会在状态提示或日志中回显邮箱。原生App／普通API客户端无法完成浏览器验证码；联调时选择“公开演示／App联调（隧道不验证邮箱）”，再输入 `PUBLIC`。公开后任何取得链接的人都能到达服务入口，仅允许合成资料；固定演示身份不是私人认证，随机网址也不能充当密码，不接入真实客户数据。

3、选择“服务器部署”：仅准备Go／fzf、构建并前台运行，保留 `127.0.0.1:8098` 和原有数据／密钥语义，不建立隧道，不购买机器，不自动配置反向代理、TLS、服务注册或防火墙。需要固定cpolar地址时先用该模式运行本机服务，再按本文可选cpolar步骤配置，避免同时建立两套公网入口。

4、Esc／空选取消，“外网访问方式”子菜单按←返回部署模式；选择阶段取消不会构建或启动业务，已经校验好的fzf缓存和本次诊断日志可保留。初始说明前没有写入；确认后才允许机器公共环境缓存、构建和日志。Go路径可用 `GO_BIN` 指定，fzf／cloudflared可用 `WB_FZF_BIN`／`WB_CLOUDFLARED_BIN` 指向本人已核验工具；不需要修改全局PATH。准备私有 [**PostgreSQL**](https://www.postgresql.org/docs/19/) 19 连接配置 `postgres.dsn`。原先配置过 `WB_TIDB_DSN` 时须先迁移数据。

只读审阅（不会下载、写缓存／配置／日志、构建、启动后端或连接公网）：

```bash
/bin/bash './【Linux】部署维修工作台.sh/【Linux】部署维修工作台.sh' --check
/bin/bash './【Linux】部署维修工作台.sh/【Linux】部署维修工作台.sh' --plan --mode local
```

`--check`／`--plan`（PowerShell为 `-Check`／`-Plan`）是结构和计划检查，不能代替实机部署验收；模式参数只供计划审阅，正常入口不能用它跳过fzf。

5、取得本次公网地址后自动显示“打开网页”fzf菜单；选择公网或本机地址并回车，交给系统默认浏览器打开，随后回到菜单继续选择。服务器模式只列本机地址。Esc或“收起菜单”仅收起菜单，回到原终端按回车可重新显示；终端及服务保持运行。Linux需要已有桌面会话和 `xdg-open`，无桌面、工具缺失或打开失败会明确提示，仍可重选且服务继续运行；不会安装桌面依赖。终端保持运行，Quick Tunnel每个项目获得自己的随机HTTPS地址；维修8098与学术8080分别用各自部署入口启动，不共用一个服务端口。URL仅表示取得入口，必须完成本节外网验收。Quick官方没有可用性保证，最多200个在途请求且不支持SSE；中国大陆不同运营商可达性另行实测。固定地址可选择下方cpolar或自有域名命名Tunnel，不能把Quick地址写成长期生产入口。[Quick限制](https://developers.cloudflare.com/tunnel/get-started/quick-tunnels/)

6、Ctrl+C停止本次后端和本次隧道；后端退出时回收本轮隧道。隧道退出或未能及时取得公网地址时撤销公网入口和旧二维码，保留本机服务与网页菜单。查看本次隧道日志后可重新部署以重试。重新部署时只接管已核验的本项目旧实例，保留其他监听进程。Shell取得地址默认限45秒，可在本次进程设置 `WB_TUNNEL_START_TIMEOUT=90`（1..600）；应用构建耗时不计入此地址等待。日志位置在终端显示：Shell主日志位于系统临时目录，本次后端日志写入其中，隧道日志位于本项目独立 Runtime 下的 `deploy-session.*`；Windows路径以其入口提示为准。日志可能含公网地址，分享前脱敏；不把邮箱、令牌、数据密钥写进README或提交仓库。

维修工作台使用独立的 [**PostgreSQL**](https://www.postgresql.org/docs/19/) 19 数据库和密钥，与学术服务平台分开管理；网页、API和文件下载各自整站同源，保留公网Host，不加Host rewrite，不把API填成手机自己的127.0.0.1。两个项目的API失败会回退本地演示，必须在移动网络验证公网health、登录、新建合成记录→刷新重读、附件上传／权限拒绝，页面打开或假数据能操作不能算成功。

需要国内固定地址时可选[**cpolar**](https://www.cpolar.com/pricing)：当前公开免费档1Mbps／随机地址，基础99元年2Mbps／3个保留子域名，专业149元年3Mbps且支持自有域名；实际资格和价格以官网为准。一个客户端进程可显式启动repair和academic两条HTTP隧道，先读[详细平台教程](../README.md#local-tunnel)中的完整YAML、固定子域名／地区和Host要求，再执行；不使用启动全部SSH／远程桌面样例的命令，已有GUI／服务不再重复开一个客户端。

电脑睡眠、合盖、重启或断网会中断访问；可由使用者选择保持接电唤醒，不执行全局电源策略。停止后用全新公网health／API请求确认撤回，旧页面仍可能显示缓存／本地演示；固定域名预留、DNS、订阅和自行注册的后台常驻项另行撤销，保留数据／密钥／附件／备份。平台工具、完整可选双隧道命令、外网验收和故障排查见[本系统详细教程](../README.md#local-tunnel)。

真实依赖安装、公网连接和本系统业务穿透需在目标环境完成验收。



首次部署在 Runtime 的 `deploy-state/` 保存原程序及项目专属环境原件、指纹与进程身份；重复部署不覆盖首轮原点。已有共享工具仅在版本与功能达标时复用，新工具、下载与Go缓存写入机器环境 `Projects/RepairWorkbench/<项目标识>/` 下的 `Tools/`、`Downloads/`、`GoCache/`，以便按归属完整撤回。配套[反部署入口](../反部署/README.md)恢复原件并处理数据；未记录原点的旧部署不会推测删除共享SDK。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>


当前公共工具与运行资料寻址见 [环境说明](../../README.md#machine-environment)；入口与生命周期见 [本系统部署说明](../README.md)。
