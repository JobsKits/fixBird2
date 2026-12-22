# <span id="前言">Windows 网页菜单隔离验证</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、运行方式](#jobs-toc-heading-2)
- [二、验证范围](#jobs-toc-heading-3)
- [三、结果与日志](#jobs-toc-heading-4)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：22（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、运行方式 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

在本目录的 PowerShell 终端执行：

```powershell
& '.\【Windows】验证网页菜单.ps1'
```

阅读绿色自述后按回车继续，误输入时重新等待。自动化须显式传 `-Run`：

```powershell
& '.\【Windows】验证网页菜单.ps1' -Run
```

入口从自身位置定位[真实部署脚本](../../../../部署/Windows/部署/【Windows】部署.ps1/【Windows】部署.ps1)。支持 Windows PowerShell 5.1；也可用现有 PowerShell 7 在其他系统进行隔离检查。先解析并编译进程管理器类型，再点载真实函数；点载不会执行部署入口。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、验证范围 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

- 实际公网地址和本机地址映射、连续选择，以及服务器模式只列本机地址。
- 默认浏览器打开失败后仍可继续选择，服务状态不变。
- Esc、空选、收起项、非法结果和选择器错误均不打开网页，保留服务并进入可恢复的收起状态。
- 菜单等待期间后端或隧道退出，保留原退出状态并清理本次菜单与服务；Ctrl+C的明确取消结果进入清理。
- PowerShell AST解析和内置C#进程管理器编译；测试不实例化Windows Job Object。

假会话、假fzf结果和假浏览器只在系统临时目录写夹具，不下载、不联网、不打开真实浏览器，也不启动后端／隧道。服务和菜单进程均为状态替身；不能据此声称 Windows 实机的控制台、Job Object、ACL、浏览器或公网已验收。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、结果与日志 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

开始时显示本次临时夹具目录，各组通过后输出 `PASS`。成功清理本次夹具；失败保留目录、`deployment.log`、菜单选项及结果文件供排查。没有清理项目数据或公共工具缓存的行为。



<!-- JOBS_TERMINAL_STYLE_V1:BEGIN -->

> Windows 终端配色保护：支持完整颜色查询的交互控制台会先保存当前会话默认前景、背景与16色色表，再临时使用黑底白字和统一强调色；正常结束、业务失败及可捕获中断后恢复。用户运行中自行改动的颜色保留并提示，不修改用户主题、共享 Profile、注册表或全局策略。快照不包含进入前任意叠加的临时文字样式。非控制台、重定向、`NO_COLOR`、Sourcetree 及无法可靠保存／恢复颜色的环境保持原状态或降级为纯文本。

> 强制结束进程或终端崩溃无法保证自动恢复。恢复失败时保留并提示本轮 `%TEMP%\JobsTerminalStyle-<PID>-*.ps1` 恢复脚本，需在原控制台核对后运行；不要通过重置用户配置恢复。`-ExecutionPolicy Bypass` 如被入口使用，仅作用于本次子进程，不持久修改策略。

> 验证范围：已完成 PowerShell 语法、参数／退出与隔离生命周期核验；Windows 原生控制台的显示、按键与 `Ctrl+C` 实机验证尚未完成。

<!-- JOBS_TERMINAL_STYLE_V1:END -->

<a id="🔚" href="#前言">返回前言</a>
