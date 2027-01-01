# <span id="前言">啄木鸟维修平台 · 官网测试</span>

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、准备与运行](#run)
- [二、验收范围](#coverage)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：12（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## 一、<span id="run">准备与运行</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

使用 [**Node.js**](https://nodejs.org/) 和本机 [**Chrome**](https://www.google.com/chrome/)，在项目根目录运行。首次使用或锁文件变更时安装[官网依赖](../../../.官网/package.json)。

```sh
npm --prefix .官网 ci
npm --prefix .官网 run build
node --test .测试/前端/项目官网/*.test.mjs
```

## 二、<span id="coverage">验收范围</span> <a href="#前言">🔼</a> <a href="#🔚">🔽</a>

- [数据库测试](./databases.test.mjs)核对官网的数据库与版本入口、客户端本地存储、服务启动要求和依赖版本。
- [楼宇交互测试](./scene.test.mjs)离线打开[首页](../../../.官网/index.html)，核对桌面及手机视口下的拖动、键盘复位、三个设备热点及关闭、离线业务入口、窄屏菜单、架构图和六套系统的部署图。在 320 至 1440 像素宽度逐项检查顶栏与正文的标题、顺序及点击落点，并验证部署流程页可返回「项目内部架构」。测试会模拟 WebGL 上下文丢失与恢复，并检查无 WebGL 时配图可见、交互控件隐藏。
- 可用 `SAVE_SCREENSHOTS=1 node --test .测试/前端/项目官网/scene.test.mjs` 更新[桌面](../../../.项目相关报告/测试/前端/项目官网/桌面.png)与[手机](../../../.项目相关报告/测试/前端/项目官网/手机.png)截图。脚本使用浏览器视口和触控模拟，实机体验、正式部署及工单办理另行验收。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
