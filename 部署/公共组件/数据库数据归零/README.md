# 数据库数据归零公共组件

## 🔥 <span id="前言">前言</span>

> 当前总行数：7（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

[部署指南](../../README.md#database-reset)提供六个平台的运行入口、备份路径和确认方式。各系统的部署维护入口载入本目录的 Shell 或 PowerShell 文件，在交互终端展示实例范围后启动 fzf。↑／↓ 选择，回车确认，Esc 取消，子层 ← 返回。归零方式默认备份，备份位置默认系统桌面。自定义目录可输入或拖入，跳过备份须另行输入精确的全大写 `YES`。fzf 不可用时停止，保留服务和数据。

## 一、<span id="归零入口与部署锁">归零入口与部署锁</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

部署和反部署调用这里的归零菜单和锁内执行方法。确认部署模式后直接回车跳过，输入任意字符后回车执行。反部署确认恢复范围后直接回车执行，输入任意字符后回车跳过。跳过归零时保留业务数据及密钥。独立归零完成后服务保持停止，按常规部署流程重新启动。

部署锁保护实例配置，PostgreSQL 19 后端使用数据库会话锁和版本校验清零应用快照。旧文件和 TiDB 实例按现有登记维护。当前业务内容与备份不符时终止归零。私有备份目录保存数据备份，匹配密钥另行保护。MacOS 成功迁移后的本机 Runtime 由同目录 `postgres-profile.sh` 解析私有登记，部署与配对反部署共用该规则。

## 二、<span id="旧部署与系统差异">旧部署与系统差异</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

文件存储的旧部署在确认后，从当前源码编译临时归零工具，同时保留登记程序及原点清单。优先复用可用的 [**Go**](https://go.dev/)，找不到时按项目清单下载并核验发行包。备份与清零共用本次工具。构建或能力核对失败时保留业务快照。

Windows 确实缺少 Go 时，通过 [Cloudflare](https://www.cloudflare.com/cdn-cgi/trace) 查询出口地区，比较清单固定的官方 ZIP 与[阿里云 Go 镜像](https://mirrors.aliyun.com/golang/)的同名归档。仅大陆出口优先镜像。境外和地区未知时只在官方线路之间选择，低速时不探测大陆镜像。失败可换线，仍以项目锁定的 SHA-256 为准。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
