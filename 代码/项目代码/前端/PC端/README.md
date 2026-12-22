# <span id="前言">PC 端</span>

![项目图标](../../../../icon.png)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、各端入口与实现](#%E5%90%84%E7%AB%AF%E5%85%A5%E5%8F%A3%E4%B8%8E%E5%AE%9E%E7%8E%B0)

</details>
<!-- jobs-toc:end -->

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：12（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

PC 端包含三个独立入口，共用现有 `/api/v38` 业务服务：

## 一、<span id="各端入口与实现">各端入口与实现</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

| 入口 | 技术与用途 |
| --- | --- |
| [Web 工作台](./Web/README.md) | 标准网页，覆盖桌面浏览器与手机竖屏 |
| [MacOS 原生桌面](./MacOS/README.md) | SwiftUI 原生窗口、表单、签名与系统文件选择 |
| [WindowsOS 原生桌面](./WindowsOS/README.md) | C#／WPF 原生窗口、表单、签名与系统文件选择 |

原生桌面直接访问 API，不内嵌网页。源码、构建入口、产物及目标系统实测分别核验，见[资产盘点](../../../../.项目相关报告/README.md)。

<a id="🔚" href="#前言">返回前言</a>
