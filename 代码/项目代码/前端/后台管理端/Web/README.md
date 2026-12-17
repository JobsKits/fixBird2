# <span id="前言">Web 管理工作台</span>

![Platform Web](https://img.shields.io/badge/platform-Web-2563eb)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [一、启动](#jobs-toc-heading-1)
- [二、能力](#jobs-toc-heading-2)
- [三、验证与源码](#jobs-toc-heading-3)

</details>
<!-- jobs-toc:end -->

使用浏览器原生 [**JavaScript、HTML、CSS**](https://developer.mozilla.org/en-US/docs/Web) 实现，直接读取 [共享界面规范](../共享契约/admin-ui.json)。

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">一、启动 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

运行 [MacOS 部署入口](../../../../../部署/MacOS/部署/【MacOS】启动维修工作台.command/【MacOS】启动维修工作台.command)，选择“本地部署 → 仅本机／模拟器”。网页直接由后端提供。配置浏览器信任公开 CA，打开终端显示的管理端 HTTPS 地址，默认是 `https://127.0.0.1:8098/admin/`。[本地调试证书](../../../../../部署/README.md#local-debug-tls) · [演示账号与使用步骤](../../../README.md#usage-guide)

独立离线预览在项目根执行：

```sh
node './代码/项目代码/前端/PC端/Web/离线预览.mjs'
```

然后访问 http://127.0.0.1:8099/admin/。不能直接双击 HTML，因为共享规范通过 HTTP 读取。

后台进入登录表单后须由操作者提交。MacOS 部署机的本地桌面菜单打开回环 HTTPS 管理端，且健康接口确认是同源合成演示时，可为当次表单预填演示账号和密码。页面消费本次打开的标记后从地址栏清除。直接访问、同网、Tunnel、正式部署及离线预览使用普通登录表单。停用账号和拒绝登录仍由对应服务状态处理。[MacOS 部署菜单](../../../../../部署/MacOS/README.md#runtime-result)

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">二、能力 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

概览6指标、搜索／分页工单、完整详情、43种授权动作表单、PNG手写、8MB内文件选择、收退款资料记录、库存借还、采购收货、公司设置、账号启停、审计与身份关联导出。桌面224px侧栏，窄屏顶部横向导航；白天／黑夜／跟随系统可切换。指标聚合呈现、待办采用连续清单，主动作与辅助操作分级。

语言选择位于页头或登录区，完整支持简中、繁中、藏文、英文、日文、法文、西文、德文、俄文和韩文。`localization.js` 是 `共享组件/Resources/web-l10n.js` 的受控副本，读取共享语言包，翻译动态界面和表单提示，不修改业务原文、字段标识、控件值或请求；中文与藏文均有本地字体回退。

`assets/RepairLogo.png` 复用仓库既有 Logo，随管理端目录打包，以相对路径加载。字体与语言包走受控 `/admin-font/` 路由。

默认同源 API，2500ms 可配置超时覆盖连接与响应正文。测试／线上地址分别保存；跨源服务需其明确配置 CORS，当前Go演示不开放跨源。仅内存保存token。服务恢复后刷新重新采用服务端资料。离线是独立合成副本，支持主链与部分台账；复杂动作提示联网，不会自动上传演示改动。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">三、验证与源码 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```sh
node --test 测试/前端/后台管理端/Web/单元/*.test.mjs
```

以上测试命令从仓库根运行。`core.mjs` 负责会话、身份、请求键与演示状态；`app.mjs` 负责原生 DOM 与表单；`styles.css` 负责响应式主题。实际浏览器、HTTP、目标环境与执行状态见 [测试与验收](../../../../../测试/测试与分级验收/测试与分级验收.md)。API 超时按 [MDN AbortController](https://developer.mozilla.org/en-US/docs/Web/API/AbortController) 处理，模态使用 [HTML dialog](https://developer.mozilla.org/en-US/docs/Web/HTML/Reference/Elements/dialog)。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
