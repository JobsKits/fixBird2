# `JobsImageTools`

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、架构脉络与关键设计](#jobs-toc-heading-2)
  - [1.1、设计目的与职责划分](#jobs-toc-heading-3)
  - [1.2、运行脉络](#jobs-toc-heading-4)
  - [1.3、关键设计与边界](#jobs-toc-heading-5)
  - [1.4、阅读与重建顺序](#jobs-toc-heading-6)
- [二、运行合同与边界](#jobs-toc-heading-7)
- [三、生产交付与全量门禁](#jobs-toc-heading-8)

</details>
<!-- jobs-toc:end -->

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：63（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

<!-- component-guide -->
<span id="component-guide"></span>**图片加载与缓存**　[组件官网](https://jobskits.github.io/JobsSwiftBaseConfigDemo/JobsByPods/JobsImageTools/) · [本地官网](./.官网/index.html) · [AI 维护规约](./AGENTS.md)

从资源目录或远程地址加载图片，按缓存命中情况刷新列表缩略图。

**适用环境**　`JobsImageTools 0.1.14` · `iOS 12.0 及以上 · Swift 5.0`　[JobsImageTools.podspec](./JobsImageTools.podspec)

最低系统按组件清单列出。宿主还需满足所选子模块及传递依赖的要求。

**清单依赖**　[Kingfisher](https://github.com/onevcat/Kingfisher)、[SDWebImage](https://github.com/SDWebImage/SDWebImage)、[JobsSwiftBlock](../JobsSwiftBlock@Pods/.官网/index.html)、[JobsSwiftBaseDefines](../JobsSwiftBaseDefines@Pods/.官网/index.html)、[JobsSwiftDSL](../JobsSwiftDSL@Pods/.官网/index.html)。

**接入示例**　在宿主 Podfile 的目标内声明本地路径，补齐本地依赖后运行 pod install，打开生成的工作空间。

```ruby
pod 'JobsImageTools', :path => 'JobsByPods/JobsImageTools@Pods'
```

**调用示例**　imageURL 为有效的图片 URL。在可复用单元格中保留请求令牌，复用前调用 token.cancel()，回填前核对当前 URL。

```swift
import JobsImageTools

let token = JobsImageLoader.shared.load(.remote(imageURL)) { result in
    if case let .success(value) = result {
        print(value.image.size)
    }
}
```

**架构图**　[**Mermaid**](https://mermaid.js.org)

```mermaid
flowchart TD
  H["iOS 宿主"] --> P["JobsImageTools"]
  P --> A["JobsImageLoader"]
  A --> B["查询缓存并加载图片"]
  P -.-> D["Kingfisher · SDWebImage 等"]
```

**关键流程图**

```mermaid
flowchart LR
  A["图片 URL"] --> B["JobsImageLoader"] --> C["查询缓存并加载图片"] --> D["完成回调返回结果"]
```

**数据库与版本**　网络图片按选用的 SDWebImage 或 Kingfisher 配置使用内存和磁盘缓存，清理接口作用于对应图片库，不独立建业务库。

**工程评分 · 接入就绪度 95/100**　清单、入口、接入与说明共 70 分。可复核检查占 5 分，自动化通过率占 15 分，全过且无跳过再得 5 分，应用联验占 5 分。网页模拟不计分。 [验证记录](./.官网/验证记录.json)

| 维度 | 得分 / 满分 | 证据与扣分原因 |
| --- | ---: | --- |
| 发布信息 | 20 / 20 | JobsImageTools.podspec 标明版本和适用环境。 |
| 入口与授权 | 15 / 15 | JobsImageTools.podspec 可查。LICENSE 可查。 |
| 宿主接入 | 20 / 20 | JobsByPods/JobsImageTools@Pods 已出现在宿主依赖清单。 |
| 使用说明 | 15 / 15 | 提供安装、调用、边界说明和两张可编辑图。 |
| 自动化验证 | 25 / 25 | 2026-12-26 · Apple Swift 6.4.4 · Swift 5 语言模式。语法解析 通过 3 份源码，失败 0，跳过 0。独立核验「图片加载与缓存」本地源码。 2026-12-26 · Xcode 27.3 · iPhone 17 模拟器 · iOS 27.3 · Debug arm64。消费方独立 XCTest 通过 2 项，失败 0，跳过 0。空白图片来源会被拒绝，网址和本地资源名可正确区分，重复取消仅触发一次回调。 |
| 应用联验 | 0 / 5 |  **待验证宿主流程「查询缓存并加载图片 → 完成回调返回结果」。** |
<!-- /component-guide -->

# <span id="前言">`JobsImageTools`</span>

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、架构脉络与关键设计](#jobs-toc-heading-2)
  - [1.1、设计目的与职责划分](#jobs-toc-heading-3)
  - [1.2、运行脉络](#jobs-toc-heading-4)
  - [1.3、关键设计与边界](#jobs-toc-heading-5)
  - [1.4、阅读与重建顺序](#jobs-toc-heading-6)
- [二、运行合同与边界](#jobs-toc-heading-7)
- [三、生产交付与全量门禁](#jobs-toc-heading-8)

</details>
<!-- jobs-toc:end -->

> 中文架构入口：[架构脉络与关键设计](#jobs-architecture)。

<a id="jobs-architecture"></a>

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、架构脉络与关键设计 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

本节用于用中文快速理解组件，并为按框架重建提供入口；关注职责、运行关系和关键边界，不要求逐行复刻。

### <span id="jobs-toc-heading-3" data-jobs-toc="v2">1.1、设计目的与职责划分 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

分开处理简单图片加载、Kingfisher/SDWebImage 缓存清理，以及对现有 UIKit 视图树的图片刷新。核心不是重新实现图片框架，而是记录与协调实际加载来源。

### <span id="jobs-toc-heading-4" data-jobs-toc="v2">1.2、运行脉络 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

记录控件图片来源及加载器 → 发起图片加载 → 按需清理缓存 → 遍历已记录来源的控件重新请求

### <span id="jobs-toc-heading-5" data-jobs-toc="v2">1.3、关键设计与边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 同时存在两种图片框架时，应按每个控件记录的 jobs_imageLoaderKind 选择刷新方式，不能通过编译分支只处理其中一种。
- 强制重新下载依赖控件记录的远程地址，无法从任意 UIImage 反推出原始 URL。
- 缓存删除与屏幕上已显示图片更新是两件事；UIImageView、按钮前景图和背景图需要分别处理。
- UI 树遍历与控件更新遵循主线程要求，下载与磁盘缓存的完成时机应通过回调衔接。

### <span id="jobs-toc-heading-6" data-jobs-toc="v2">1.4、阅读与重建顺序 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

先看 JobsSimpleImageLoader，再看 JobsImageCacheCleaner，最后读 ByUIKit 中如何找控件和恢复加载。

源码定位（路径以本 README 所在目录为基准；只带走 README 时，可把文件名作为职责定位线索）：

- [JobsImageCacheCleaner.swift](<./JobsImageCacheCleaner.swift>)
- [JobsSimpleImageLoader.swift](<./JobsSimpleImageLoader.swift>)
- [JobsImageCacheCleanerByUIKit.swift](<./JobsImageCacheCleanerByUIKit.swift>)

依赖与编译入口：[JobsImageTools.podspec](<./JobsImageTools.podspec>)。其中显式依赖声明包括 `Kingfisher`、`SDWebImage`、`JobsSwiftBlock`、`JobsSwiftBaseDefines`、`JobsSwiftDSL`。源码范围、资源及可选 subspec 以这里的声明为准；辅助脚本动态补充的依赖不在上述摘录中展开。

## <span id="jobs-toc-heading-7" data-jobs-toc="v2">二、运行合同与边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

加载令牌 `cancel()` 可重复调用；取消会以 `.cancelled` 结束尚未交付的结果。缓存命中、网络完成和取消竞争时只交付一次，交付在主线程。URLSession 回退请求默认 15 秒，只接受 HTTP 2xx 和不超过 32 MiB 的下载数据；使用 ImageIO 缩略图，最长边不超过 4096 像素，单图解码预算 64 MiB。第三方加载器继续使用各自缓存和处理器。

回退内存缓存按 URL、目标尺寸和 scale 区分，成本按解码字节计算；URLSession 回退的 `cachedImage(for:)` 只查询默认规格，不能把小缩略图当作原规格返回。尺寸和 scale 必须有限且大于零，非法输入使用默认规格。`jobs_remoteURL` / `jobs_bgURL` 每次赋值会记录新的绑定代次，强制重载手动完成回填须同时匹配 URL 和代次，复用同 URL 也不会接受旧回调。自定义加载器需在每次重新绑定控件时更新这两个 URL 入口。


## <span id="jobs-toc-heading-8" data-jobs-toc="v2">三、生产交付与全量门禁 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

生产源码排除 Tests / Test、Demo / Example、build / DerivedData、测试入口及临时文件；回归脚本位于宿主 `.github/tests/JobsPodsUpgrade`，不被 Pod 生产 target 编入。

本次没有为未使用所需理由 API 的模块机械添加空隐私清单；业务用途变化后再按实际调用核对。

从宿主根目录执行当前 Pod 单元验证：

```shell
ruby .github/tests/JobsPodsUpgrade/validate_builds.rb --pods JobsImageTools --skip-host
```

全量命令为 `ruby .github/tests/JobsPodsUpgrade/validate_builds.rb`：逐个自建 Pod 编译成功后才构建宿主 workspace。当前集成验证使用最低部署目标 iOS 15.6 / arm64 Simulator / Swift 5 语言模式；独立 Pod 更低部署目标、动态集成和真机行为需相应消费配置验证。编译日志、JSON 结果及行为回归边界见宿主根目录《JobsByPods升级与编译验收报告.md》，不能用 Parse 或 fixture 的成功替代真实模块 / App 编译。

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
