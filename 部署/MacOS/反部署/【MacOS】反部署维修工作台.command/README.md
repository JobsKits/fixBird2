# <span id="前言">MacOS 配对反部署</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、入口与交互](#run)
- [二、业务数据处理](#data-policy)
- [三、原点、冲突与日志](#ownership)
- [四、验证与边界](#verification)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：60（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

> 配对反部署从首次部署保存的原点清单核验归属。已登记的后端、隧道与菜单按PID、启动时间及完整命令匹配后停止；本项目新增的程序、SDK、依赖和构建缓存撤回，原有程序／专属环境恢复原件。复用的共享SDK与其它项目始终保留。

## 一、<span id="run">入口与交互</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[反部署流程图](#undeployment-flow)

在本目录打开终端执行：

```zsh
/bin/zsh './【MacOS】反部署维修工作台.command'
/bin/zsh './【MacOS】反部署维修工作台.command' --plan
/bin/zsh './【MacOS】反部署维修工作台.command' --check
/bin/zsh './【MacOS】反部署维修工作台.command' --lan --check
```

- 反部署真机联调实例使用 `/bin/zsh './【MacOS】反部署维修工作台.command' --lan`，可一并传入 `--check` 或 `--plan`。曾显式指定 `WB_RUNTIME_DIR` 或 `WB_ENV_ROOT` 时，使用与部署一致的值。
- 回车后用 fzf 核对恢复范围，默认取消。确认执行后再次提示是否归零，此时回车进入归零菜单，输入任意字符后回车跳过。跳过保留业务数据及匹配密钥。Esc、空选与选择器异常停止操作。
- 反部署复用已有fzf，按 `WB_FZF_BIN`、PATH、本项目专属工具及既有共享缓存发现；不会为了删除再安装SDK。缺少选择器时停止并说明如何指定现有工具。
- `--check`／`--plan` 不下载、不创建缓存或日志、不停止进程、不读写数据库；没有原点清单时明确显示保留旧环境。

**<span id="undeployment-flow">反部署流程图</span>**

首次反部署时，在归零询问中直接回车进入归零菜单。输入任意字符后回车可保留数据。选择不备份归零须输入大写 `YES`，本轮不会生成可恢复的备份。

```mermaid
flowchart TD
    Entry["MacOS · 核对常规实例或 --lan 调试实例"] --> Mode{"调用方式"}
    Mode -->|--check 或 --plan| Plan["只读审阅后退出"]
    Mode -->|交互执行| Read{"回车确认并核验原点"}
    Read -->|取消或原点无效| Cancel["退出，不执行清理"]
    Read -->|通过| Old{"有未完成的反部署记录？"}
    Old -->|有| Retry["核对原策略，按记录续办"]
    Old -->|没有| Confirm{"核对恢复范围与目标目录"}
    Confirm -->|默认取消或 Esc| Cancel
    Confirm -->|执行| Reset{"反部署前归零？"}
    Reset -->|输入字符后回车| Keep["保留数据和密钥"]
    Reset -->|直接回车| Policy{"选择归零方式"}
    Policy -->|默认备份| Path["选择桌面或自定义备份目录"]
    Policy -->|不备份| Yes{"输入全大写 YES？"}
    Yes -->|未通过，取消| Cancel
    Yes -->|是| Lock
    Path --> Lock
    Keep --> Lock
    Retry -->|取消| Cancel
    Retry -->|再次确认执行| Lock["取得交接锁，复核实例与存储"]
    Lock -->|匹配| Stop["仅停止身份匹配的进程，检查资源指纹"]
    Lock -->|不匹配| Fail["停止，保留记录供核查"]
    Stop -->|冲突| Fail
    Stop -->|检查通过| Action{"本轮数据策略"}
    Action -->|备份后清理| Copy{"备份校验通过？"}
    Copy -->|否| Fail
    Copy -->|是| Clear["执行已确认的数据清理"]
    Action -->|已确认不备份| Clear
    Action -->|保留或已处理| Restore["撤回本项目新增资源，恢复并校验原件"]
    Clear -->|完成| Restore
    Clear -->|失败| Fail
    Restore -->|失败| Fail
    Restore -->|通过| Done["记录完成结果，保留共享资源"]
```

## 二、<span id="data-policy">业务数据处理</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

归零备份包含文件快照、匹配密钥及恢复所需附件。原程序生成并校验加密聚合备份及 SHA256 清单后，才清除当前业务快照。归零备份目标默认桌面，可在 fzf 中更改。已开始的旧反部署按数据检查点续跑，沿用原备份目录与既定策略。

TiDB 使用原程序的 `-backup` 生成加密应用聚合备份及摘要清单，校验SHA256并配对保存原密钥；成功后通过 `-clear-storage -confirm-clear-storage` 清零本应用 `v38_workbench_snapshot` 的 `id=1`。备份模式同时传入 `-clear-storage-backup` 绑定已验证备份；备份后出现新业务内容时拒绝清零，保留新数据。清零使用事务行锁、解密与版本条件；不删除数据库、表结构、权限、其它行或其它服务。应用聚合备份不能代替数据库完整灾备。数据库连接、备份、摘要或清零失败时停止后续移除。

“清零”模式不创建当前业务数据备份，明确确认后清理同一应用范围。两种模式均保留部署前原程序／专属依赖恢复副本；备份模式先归档当前业务数据，清零模式按明确选择舍弃当前业务数据。不能把清零当成恢复旧业务数据或自动重置外部数据库服务。

## 三、<span id="ownership">原点、冲突与日志</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

首次原点清单保存在项目独立 Runtime 的 `deploy-state/`，记录原程序／专属环境副本、当前指纹、数据与密钥位置、进程身份及私有数据库连接配置；权限只面向当前用户，不写入普通日志。重复部署复用首轮原点，配置变化时拒绝覆盖旧清单。部署与反部署通过同一个操作锁串行化。

缺失清单的旧部署、PID复用、权限不明、运行中的写入者、软链接、超出项目范围的目标、原件备份损坏、部署后人工修改、未封存会话摘要或未知新增内容均会保留现场并停止。旧部署没有记录安装前状态时，脚本不会推测哪些共享SDK可以删除；应先核对旧资料与环境归属。当前操作锁残留时先核对原运行终端及状态，不删除锁强行绕过。

备份／审计根默认是本项目 Runtime 同级的 `UndeploymentBackups/`，每次使用独立 `repair-undeploy.*` 目录。备份根与显式外置数据、密钥也必须互不包含，防止复制进待删范围或递归自复制。可通过 `WB_UNDEPLOY_BACKUP_DIR` 指定位于Runtime、专属环境和项目源码之外的绝对路径。`WB_RUNTIME_DIR`／`WB_ENV_ROOT` 必须与原部署一致；日志在独立操作目录的 `operation.log`。失败保留状态、原件及已完成备份，不输出恢复成功。部署前不存在的父目录有独立清单，只尝试回收这些当前为空的目录；原有空目录、用户后来新增内容及已生成的外置备份／审计目录保留。数据阶段、外置操作目录与逐项原件恢复均有检查点；已核验恢复原点的对象续跑时跳过，中途恢复失败可在相同数据选择下重试，不重复备份已处理的数据或重新清零。

## 四、<span id="verification">验证与边界</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

[隔离回归](../../../../.测试/部署/反部署/验证反部署.mjs/README.md)覆盖原件恢复、新增依赖撤回、数据及密钥备份、清零、指纹冲突、备份失败、PID复用、软链接、取消和并发锁；只在临时目录执行。真实目标系统、TiDB、断电、公网、用户自建服务和付费订阅分别验收。

本入口不撤销用户自行配置的DNS、域名预留、订阅或系统服务；原部署未安装这些对象。手工隧道撤回及常驻项处理仍见[本系统停止说明](../README.md#local-tunnel)。

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
