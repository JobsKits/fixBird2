# <span id="前言">Web 管理工作台</span>

![Platform Web](https://img.shields.io/badge/platform-Web-2563eb)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、启动](#jobs-toc-heading-2)
- [二、能力](#jobs-toc-heading-3)
  - [2.1、内部日志平台](#support-logs)
- [三、验证与源码](#jobs-toc-heading-5)

</details>
<!-- jobs-toc:end -->

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：29（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

使用浏览器原生 [**JavaScript、HTML、CSS**](https://developer.mozilla.org/en-US/docs/Web) 实现，直接读取 [共享界面规范](../共享契约/admin-ui.json)。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、启动 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

运行 [MacOS 部署入口](../../../../部署/MacOS/部署/【MacOS】启动维修工作台.command/【MacOS】启动维修工作台.command)，选择“本地部署 → 仅本机／模拟器”。网页直接由后端提供。配置浏览器信任公开 CA，打开终端显示的管理端 HTTPS 地址，默认是 `https://127.0.0.1:8098/admin/`。[本地调试证书](../../../../部署/README.md#local-debug-tls) · [演示账号与使用步骤](../../../README.md#usage-guide)

独立离线预览在项目根执行：

```sh
node './项目代码/大前端代码/PC／Web端代码/Web/离线预览.mjs'
```

然后访问 http://127.0.0.1:8099/admin/。不能直接双击 HTML，因为共享规范通过 HTTP 读取。

后台进入登录表单后须由操作者提交。MacOS 部署机的本地桌面菜单打开回环 HTTPS 管理端，且健康接口确认是同源合成演示时，可为当次表单预填演示账号和密码。页面消费本次打开的标记后从地址栏清除。直接访问、同网、Tunnel、正式部署及离线预览使用普通登录表单。停用账号和拒绝登录仍由对应服务状态处理。[MacOS 部署菜单](../../../../部署/MacOS/README.md#runtime-result)

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、能力 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

<span id="admin-workbench"></span>普通业务账号登录后默认进入左侧首项「工作台」，桌面可在左下收起菜单，窄屏顶部横向导航。管理员从快捷入口打开工单、库存借还、采购、账号管理和审计。顶部搜索按单号、客户、项目或设备查询。右侧刷新会重读业务数据。其他角色保留已有授权视图。

| 管理员工作台 | 使用方法 |
| --- | --- |
| 工单分布 | 默认近一个月。可切换近一年、半年、一个季度、一个月、15 天、7 天。按上海自然日统计期间创建的全部可见工单当前状态。待受理和待安排归为待处理，检测至待验收归入处理中，结算中和待完结确认归入待完结，已完结单独统计。点扇区或图例筛选下方项目，再点一次恢复。 |
| 待办事项 | 汇总当前未完结工单的主待办、未出发上门行程、异议及余项。按时间优先，可分页并点开工单。业务文字和人员姓名保留原文。 |
| 项目列表 | 每单一行，按受理、报价、执行、交付、结算、完结显示当前所在阶段。点编号看详情，点「未设置」或现有计划日期调整，清空日期后须提交。上海日历明日到期和今日到期显示橙色，过期显示红色，完结后不再告警。期限和待办分开记录。 |
| JobsIM | 点业务概况右侧状态定位到本页实时监控。服务端需先完成[只读配置](../../../服务端代码/README.md#jobsim-monitor)。无监控数据时显示具体原因，工单照常办理。 |

原有 6 项指标、分页工单、完整详情、43 种授权动作表单、PNG 手写、8MB 内文件选择、收退款资料、库存借还、采购收货、公司设置、账号启停、审计及授权导出仍可使用。外观可切换白天、黑夜与跟随系统。

语言选择位于页头或登录区，完整支持简中、繁中、藏文、英文、日文、法文、西文、德文、俄文和韩文。`localization.js` 是 `共享组件/Resources/web-l10n.js` 的受控副本，读取共享语言包，翻译动态界面和表单提示，不修改业务原文、字段标识、控件值或请求；中文与藏文均有本地字体回退。

`assets/RepairLogo.png` 复用仓库既有 Logo，随管理端目录打包，以相对路径加载。字体与语言包走受控 `/admin-font/` 路由。

默认同源 API，2500ms 可配置超时覆盖连接与响应正文。测试／线上地址分别保存；跨源服务需其明确配置 CORS，当前Go演示不开放跨源。仅内存保存token。服务恢复后刷新重新采用服务端资料。离线是独立合成副本，支持主链与部分台账；复杂动作提示联网，不会自动上传演示改动。

### 2.1、<span id="support-logs">内部日志平台</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

在线内部管理员点击「内部日志平台 → 客服账号与授权」，选择新建或已有的独立客服账号。新密码至少 12 字符。给每个视图设置一个以小写英文字母起始、至多 32 位的小写字母、数字、下划线或短横线标识，填写显示名称并勾选所需服务。相同标识须采用相同名称和服务。修改已有授权时留空密码可保留原密码，移除所有视图并保存可撤销整个账号的查询权限。保存后须重新登录。

客服从 `/admin/` 登录后直接进入[日志查询](./support-logs.mjs)。点场景即查，或输入排查码、诊断码、状态码、服务名称后回车。更多筛选支持服务、级别、状态码、客户端与版本，管理员还能按用户 ID、登录名或姓名查询。在页面内切换十种语言时，保留当前视图、时间范围、条件和结果。离线副本不提供入口。

默认近 15 分钟，可选 5／15／30 分钟、1／6／24 小时、今天或自定义。显示 12 段分布、已识别用户数、5xx、服务排行、故障汇总和上一时段数量。点击汇总、状态码或诊断码可重新筛选。分页沿用首屏时间窗。点「清空」在当前视图恢复近 15 分钟。收藏和历史各限 8 条，仅保留在本页内存。自动刷新默认关闭，快捷时段可选 30／60 秒，编辑条件、翻页、打开处置、离开页面时停止。切后台清结果，恢复时重新验权。

展开单条可复制排查码和建议回复。客服可查看诊断单、告警和近 5 分钟的 5xx 计数，管理员可按用户查看相邻异常、新建或解决诊断单、配置阈值、确认告警。点「AI 辅助分析」只允许本机模型，未配置或失败时用规则建议。

[服务端契约](../../../服务端代码/README.md#support-logs) · [实机浏览器脚本](../../../../.测试/前端/后台管理端/Web/日志平台回归.mjs) · [运行前提](../../../../.测试/测试与分级验收/测试与分级验收.md#support-logs)

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">三、验证与源码 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```sh
node --test .测试/前端/后台管理端/Web/单元/*.test.mjs
```

以上测试命令从仓库根运行。`core.mjs` 负责会话、身份、请求键与演示状态；`app.mjs` 负责原生 DOM 与表单；`styles.css` 负责响应式主题。实际浏览器、HTTP、目标环境与执行状态见 [测试与验收](../../../../.测试/测试与分级验收/测试与分级验收.md)。API 超时按 [MDN AbortController](https://developer.mozilla.org/en-US/docs/Web/API/AbortController) 处理，模态使用 [HTML dialog](https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Elements/dialog)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
