# <span id="前言">MacOS 部署代码地图</span>

![Jobs出品，必属精品](../../../icon.png)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [一、真实入口](#jobs-toc-heading-1)
- [二、生命周期与边界](#jobs-toc-heading-2)

</details>
<!-- jobs-toc:end -->

---

> 按当前系统入口定位，不复制其它系统业务实现。

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">一、真实入口 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 文件 | 定位符号与职责 |
| --- | --- |
| [数据库数据归零.command](../数据库数据归零.command) | 绑定当前登记实例，转交 [公共组件](../../公共组件/数据库数据归零/README.md)的 `run_database_reset`，默认备份后清零业务快照 |
| [【MacOS】双击部署（快捷入口）.command](<../【MacOS】双击部署（快捷入口）.command>) | 本系统唯一部署快捷入口；只定位并调用 部署 内规范实现，复用自述与确认 |
| [【MacOS】双击反部署（快捷入口）.command](<../【MacOS】双击反部署（快捷入口）.command>) | 独立反部署快捷入口；只定位并调用 反部署 内配对实现，保留原点核验、备份默认／清零选择与确认 |
| [【MacOS】启动维修工作台.command](<../部署/【MacOS】启动维修工作台.command/【MacOS】启动维修工作台.command>) | main、resolve_machine_paths、install_cached_tool、configure_paths、configure_go_module_source、build_workbench；deploy_state_begin_selected、deploy_state_acquire_handoff、deploy_state_handoff_previous、deploy_state_start_guardian 负责停旧接管与会话守护；run_session_child、wait_session_child_ready 负责子会话身份登记、启动屏障及回收；prepare_access_qr、show_access_qr、expire_access_qr、start_browser_menu、handle_browser_menu_result、monitor_processes 负责访问、扫码与持续监测 |
| [【MacOS】反部署维修工作台.command](<../反部署/【MacOS】反部署维修工作台.command/【MacOS】反部署维修工作台.command>) | 原点清单、PID身份、备份／清零、资源指纹与原件恢复，`--lan` 定位真机联调的独立原点 |

`prepare_dependency_resolver`、`resolve_latest_asset` 和 `resolve_latest_tool` 核对官方稳定版、缓存和 Go、fzf、cloudflared 的可选升级。`download_verified` 对临时网络错误退避，`run_dependency_command`、`dependency_command_worker` 和 `cleanup_dependency_commands` 管理本轮短作业及取消回收。`prepare_module_copy`、`check_business_dependencies` 和 `check_module_updates` 用外部模块锁报告更新。`offer_backend_dependency_update` 处理明确确认，由解析器按候选版本验证并回归，通过后发布源码锁。`configure_go_module_source` 保留显式模块源与私库策略。

调试模式子菜单首项为 Web 调试 Tunnel，本机／模拟器与同网真机各有独立选项，三个本地模式均使用运行目录中的调试 CA 签发回环 HTTPS 证书。局域网模式额外使用确认的私有 IPv4；公网穿透客户端验证回环 HTTPS 源站。终端公布经严格健康检查的手机基址，扫码页只收录局域网或公网地址。服务器模式用回环 HTTP 作为正式 HTTPS 代理的内部上游。`open_deployment_website` 在部署机默认信任链验证通过后自动打开 HTTPS 官网，首次使用调试 CA 时保留手动入口。退出时回收会话进程与服务密钥。

`start_deploy_stage_timer` 在终端原行刷新用时和进度，`deploy_stage_output` 合并归档采样，`stop_deploy_stage_timer` 清行并回收计时进程。关窗提醒每轮只显示一次。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">二、生命周期与边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

平台目录分别提供“部署”和“反部署”两种独立快捷入口，分别转交 `部署/` 和 `反部署/` 的规范实现。反部署复用原点核验、数据备份默认／清零选择及危险确认。部署入口先展示自述和回车确认，再用 [**fzf**](https://github.com/junegunn/fzf) 的 `↑`／`↓` 与回车选择本地或服务器模式，`Esc` 取消。本地子菜单选择仅本机、局域网或公网，扩大访问范围时再按回车确认。取消在接管前保留旧实例。只读检查／计划验证路径及配置。菜单和解析器可按静态锁引导。选定模式后通过官方稳定发行版元数据核对平台、版本和摘要，版本达标且功能健康才复用。公共 SDK 与 Go 缓存位于机器环境，业务运行资料位于本项目独立用户目录。

`configure_lan_access` 发现 Wi-Fi 私有 IPv4 并在旧部署接管前确认。`configure_lan_runtime` 为真机联调配置独立的 PostgreSQL 19 运行目录。本机或同网模式通过 `repair_select_migrated_postgres_profile` 读取当前源码已登记的私有迁移 Runtime。`deploy_project_cache` 为独立目录选择专属缓存。`prepare_local_tls` 从所选运行目录复用调试 CA 并签发当前服务证书，`loopback_url` 解析本次回环入口，`start_and_check_backend` 严格验证本次 HTTPS。两路监听使用同一后端进程，退出时回收监听及会话私钥。[手机使用说明](../README.md#lan-debug)

构建子进程在未自定义 GOPROXY 时仅在大陆出口优先尝试大陆镜像。境外和地区未知时只用官方模块源及源码直取。显式环境及 Go 用户配置保留，校验策略不变。构建输出同步终端与日志，失败不替换旧产物且停止启动。对应[隔离构建回归](../../../测试/部署/MacOS/【MacOS】验证工作台构建.command/README.md)不连接公网或业务实例。

`initialize_deploy_selection` 准备临时选择会话，`prepare_fzf` 只读复用健康工具或在该会话引导已校验选择器。模式及访问范围确认后，`initialize_runtime` 才创建所选目录的部署会话。`deploy_state_acquire_handoff`／`deploy_state_release_handoff` 串行化接管，`deploy_state_handoff_previous` 通过 `deploy_state_same_process`／`deploy_state_stop_identity` 核对并停止原点内身份匹配的旧实例，`deploy_state_begin_selected` 编排交接，`deploy_state_start_guardian` 建立独立会话守护。

`run_session_child` 在实际后端、隧道和菜单启动前由监督子进程自行登记身份，`wait_session_child_ready` 等待与本轮 PID 匹配的启动屏障；父入口在登记间隙退出时，独立守护仍能按记录找到监督子进程并回收其直接子进程。

`show_deployment_result` 集中展示本次已核验的入口，`show_access_qr` 按可用地址更新扫码页。后台 fzf 选择后调用默认浏览器，再次显示菜单。按 `Esc` 或选「返回部署结果」回看，回车重新进入，`Ctrl+C` 或后端退出回收本次子进程。Tunnel 失败时撤回公网地址并保留已验证的本机服务。`handle_browser_menu_result` 只对部署机本机菜单打开的合成演示回环 HTTPS 管理端附加预填标记，用户在 Web 表单普通提交。[运行菜单](../README.md#runtime-result)

回环健康检查与后端合同一致，使用 `/api/v38/healthz`。模式及本地公开确认完成后，先核对登记的项目归属、PID、启动时间与命令行，再停止本项目旧部署，等待退出封存、解锁及端口释放后启动新一轮；反部署作业、未知归属或身份冲突保留并报告，不按名称或端口停止其他服务。退出清理与独立会话守护覆盖 `HUP`、入口或终端父进程异常结束，按本轮身份回收后端、隧道和菜单，标记二维码失效并释放本轮锁，保留数据、密钥、配置及首轮原点；只读检查与接管前取消保留旧实例，接管后的失败不承诺恢复旧进程。

`反部署/` 提供与部署配对的反部署脚本，按原点清单核验资源。配对反部署复用首次原点；本项目专属依赖可撤回，已有共享 SDK 保留。反部署确认范围后可选归零或保留业务数据；冲突和失败保留现场。正式隔离入口见[反部署回归](../../../测试/部署/反部署/验证反部署.mjs/README.md)。

`backup_manifest_sha256` 按JSON层级提取唯一顶层摘要；`backup_business_data` 为每次聚合备份建立独立候选目录，`database_backup_path` 核对已验证引用，失败候选与旧媒体旁件保留。带媒体清单、失败续跑及旧备份兼容由[媒体备份隔离专项](../../../测试/部署/反部署/验证反部署.mjs/README.md)验证。

旧版文件快照的兼容性由公共组件的 `prepare_database_reset_binary` 判定。`build_database_reset_tool` 使用临时 Go 缓存构建维护程序，`backup_business_data` 和 `execute_database_reset` 使用同一程序，退出时回收临时目录。部署正式编译仍由 `build_workbench` 管理。

完整版本策略见[工具更新与业务依赖检查](../../README.md#tool-updates)。

入口与操作见 [系统说明](../README.md)，通用路径见 [环境说明](../../README.md#machine-environment)。


访问地址由[共用离线二维码工具](../../公共组件/地址二维码/README.md)生成，已就绪的局域网或公网工作台 `/`、管理端 `/admin/` 和项目官网 `/website/` 分别按实际 URL 编码。终端不足宽度时菜单打开 HTML；回环明确仅本机。地址变化与退出先使旧页失效；产物属于本次 session，按原点清单封存并由配对反部署回收。


<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
