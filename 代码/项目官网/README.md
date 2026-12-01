# 啄木鸟维修平台 · 项目官网

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#%E5%89%8D%E8%A8%80)
- [一、部署](#jobs-toc-heading-2)

</details>
<!-- jobs-toc:end -->

## 🔥 <span id="前言">前言</span>

官网说明物业设备维修流程，并链接到同一部署的维修工作台和管理后台。页面使用原生 HTML 和 CSS，兼容手机与桌面浏览器。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、部署 <a href="#前言">🔼</a> <a href="#🔚">🔽</a></span><!-- jobs-toc:heading-end -->

通过[平台部署入口](../../部署/README.md#deployment-shortcuts)启动 Go 服务。服务启动时读取官网的 HTML、CSS 和配图，并在同源的 `/website/` 发布。本地测试通过本轮 HTTPS 地址访问，正式部署使用配置好的 HTTPS 代理域名。每次重新部署会加载本次源码。官网未用到业务数据或第三方脚本，管理后台继续由原服务鉴权。[浏览器证书信任](../../部署/README.md#local-debug-tls)

官网配图为本项目生成的维修现场示意照片，存于 `technician.jpg`，页面无需下载外链图片。

<a id="🔚" href="#前言">返回前言</a>
