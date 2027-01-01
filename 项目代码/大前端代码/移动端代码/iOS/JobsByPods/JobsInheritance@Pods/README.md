# `JobsInheritance`

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、控制器基类](#jobs-toc-heading-2)
- [明暗主题契约](#jobs-toc-heading-3)
- [Jobs DSL 调用约定](#jobs-toc-heading-4)
- [二、架构脉络与关键设计](#jobs-toc-heading-5)
  - [2.1、设计目的与职责划分](#jobs-toc-heading-6)
  - [2.2、运行脉络](#jobs-toc-heading-7)
  - [2.3、关键设计与边界](#jobs-toc-heading-8)
  - [2.4、阅读与重建顺序](#jobs-toc-heading-9)
- [三、运行合同与边界](#jobs-toc-heading-10)
- [四、生产交付与全量门禁](#jobs-toc-heading-11)

</details>
<!-- jobs-toc:end -->

> 中文架构入口：[架构脉络与关键设计](#jobs-architecture)。

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 <font id=前言>前言</font></span><!-- jobs-toc:heading-end -->

> 当前总行数：76（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

<!-- component-guide -->
<span id="component-guide"></span>**页面与控件基类**　[组件官网](https://jobskits.github.io/JobsSwiftBaseConfigDemo/JobsByPods/JobsInheritance/) · [本地官网](./.官网/index.html) · [AI 维护规约](./AGENTS.md)

让页面和控件继承统一的导航与生命周期约定。

**适用环境**　`JobsInheritance 0.0.1` · `iOS 12.0 及以上 · Swift 5.0`　[JobsInheritance.podspec](./JobsInheritance.podspec)

最低系统按组件清单列出。宿主还需满足所选子模块及传递依赖的要求。

**清单依赖**　[SnapKit](https://github.com/SnapKit/SnapKit)、[GKNavigationBarSwift](https://github.com/QuintGao/GKNavigationBarSwift)、[JobsToast](../JobsToast@Pods/.官网/index.html)、[JobsNavBar](../JobsNavBar@Pods/.官网/index.html)、[JobsByUIKit](../JobsByUIKit@Pods/.官网/index.html)、[JobsByWebKit](../JobsByWebKit@Pods/.官网/index.html)、[JobsSwiftBlock](../JobsSwiftBlock@Pods/.官网/index.html)、[JobsSwiftDebugTools](../JobsSwiftDebugTools@Pods/.官网/index.html)、[JobsSwiftFoundation](../JobsSwiftFoundation@Pods/.官网/index.html)、[JobsSwiftBaseDefines](../JobsSwiftBaseDefines@Pods/.官网/index.html)、[JobsSwiftStandardLibrary](../JobsSwiftStandardLibrary@Pods/.官网/index.html)、[JobsSwiftDSL](../JobsSwiftDSL@Pods/.官网/index.html)。

**接入示例**　在宿主 Podfile 的目标内声明本地路径，补齐本地依赖后运行 pod install，打开生成的工作空间。

```ruby
pod 'JobsInheritance', :path => 'JobsByPods/JobsInheritance@Pods'
```

**调用示例**　业务页面继承 BaseVC，调用父类生命周期方法，跳转时传入标题。需要特定导航样式时检查页面出现阶段的默认处理。

```swift
import UIKit
import JobsInheritance

final class DetailsViewController: BaseVC {
    override func viewDidLoad() {
        super.viewDidLoad()
        print("详情页已加载")
    }
}
```

**架构图**　[**Mermaid**](https://mermaid.js.org)

```mermaid
flowchart TD
  H["iOS 宿主"] --> P["JobsInheritance"]
  P --> A["BaseVC"]
  A --> B["执行父类生命周期"]
  P -.-> D["SnapKit · GKNavigationBarSwift 等"]
```

**关键流程图**

```mermaid
flowchart LR
  A["业务页面"] --> B["BaseVC"] --> C["执行父类生命周期"] --> D["应用公共导航设置"]
```

**数据库与版本**　网页数据与 Cookie 由 WebKit 的网站数据存储管理，网页下载可写入临时目录，不独立建业务库。

**工程评分 · 接入就绪度 95/100**　清单、入口、接入与说明共 70 分。可复核检查占 5 分，自动化通过率占 15 分，全过且无跳过再得 5 分，应用联验占 5 分。网页模拟不计分。 [验证记录](./.官网/验证记录.json)

| 维度 | 得分 / 满分 | 证据与扣分原因 |
| --- | ---: | --- |
| 发布信息 | 20 / 20 | JobsInheritance.podspec 标明版本和适用环境。 |
| 入口与授权 | 15 / 15 | JobsInheritance.podspec 可查。LICENSE 可查。 |
| 宿主接入 | 20 / 20 | JobsByPods/JobsInheritance@Pods 已出现在宿主依赖清单。 |
| 使用说明 | 15 / 15 | 提供安装、调用、边界说明和两张可编辑图。 |
| 自动化验证 | 25 / 25 | 2026-12-26 · Apple Swift 6.4.4 · Swift 5 语言模式。语法解析 通过 23 份源码，失败 0，跳过 0。独立核验「页面与控件基类」本地源码。 2026-12-26 · Xcode 27.3 · iPhone 17 模拟器 · iOS 27.3 · Debug arm64。消费方独立 XCTest 通过 2 项，失败 0，跳过 0。混合 JSON 中的布尔值、数字和空值保留各自类型，格式错误时解码会报错。 |
| 应用联验 | 0 / 5 |  **待验证宿主流程「执行父类生命周期 → 应用公共导航设置」。** |
<!-- /component-guide -->

> `JobsInheritance` 集中维护 Jobs [**Swift**](https://www.swift.org/) 工程的公共基类。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、控制器基类 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 业务控制器统一继承 `BaseVC`，避免直接继承 `UIViewController` 后重复配置公共行为。
- `BaseVC` 在 `viewWillAppear(_:)` 和 `viewDidAppear(_:)` 调用 `jobsEnsureNavigationDefaults()`，统一兜底 Jobs/GK 导航栏、Jobs 返回按钮和标题，但不覆盖页面在 `viewDidLoad` 中声明的背景色；标题优先沿用跳转入口传入值，根页面不处理，专门演示系统导航栏的 `JobsNavigationDemoVC` 保持原样。
- `BaseVC` 在 `viewDidAppear(_:)` 按导航栈深度恢复系统侧滑返回能力。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">明暗主题契约 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 页面、列表和弹框的普通承载面使用 `JobsCor.systemBackground` / `JobsCor.secondarySystemBackground`，正文、说明和占位文字使用 `JobsCor.label` / `JobsCor.secondaryLabel` / `JobsCor.placeholderText`，确保白天浅底深字、黑夜深底浅字。
- 品牌色、媒体画布、二维码、相机、视频、手写和马赛克内容保留业务色；颜色写入 `CGColor`、`CALayer` 或自绘上下文时，需要在主题 Trait 变化后重新解析和绘制。
- 验证时从 Demo 全局主题入口分别切换白天和黑夜，检查组件的背景、文字、禁用态、占位态与弹出层对比度。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">Jobs DSL 调用约定 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

Pod 内 Jobs 自维护代码统一采用“一镜到底”：同一配置语义的主对象只作为链起点出现一次；子对象通过宿主级 `byXxx` 或配置闭包继续收口。缺少链式入口时，先在低层补齐返回 `Self` 的 DSL，再改调用端。

<a id="jobs-architecture"></a>

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">二、架构脉络与关键设计 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

本节用于用中文快速理解组件，并为按框架重建提供入口；关注职责、运行关系和关键边界，不要求逐行复刻。

### <span id="jobs-toc-heading-6" data-jobs-toc="v2">2.1、设计目的与职责划分 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

以继承方式提供常用 UIKit 组件和页面基类，覆盖按钮式图片视图、带内边距标签、表格 Cell、输入框、基础控制器及网页容器。公共基类承接复用行为，具体子类仍由业务配置。

### <span id="jobs-toc-heading-7" data-jobs-toc="v2">2.2、运行脉络 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

选择适合的基类 → 配置子视图或页面能力 → 绑定事件与桥接 → 宿主管理展示及销毁

### <span id="jobs-toc-heading-8" data-jobs-toc="v2">2.3、关键设计与边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- JobsButton 实际继承 UIImageView，并非 UIButton；标题、副标题和前景图属于其自有子视图，不能直接套用 UIButton 的状态模型。
- 前景图片加载期间的 nil 与显式隐藏图片区域是不同语义，重建时不能无条件清空预留布局。
- 网页相关能力拆成配置、桥接、下载及导航栏宿主等文件，需要分别理解消息入口、网页导航和资源生命周期。
- 不要让所有业务页面都强制承担不使用的网页、播放器或表格功能；先重建实际需要的基类边界。

### <span id="jobs-toc-heading-9" data-jobs-toc="v2">2.4、阅读与重建顺序 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

先选具体基类阅读，再沿扩展文件看组合关系；网页部分从 BaseWebVC/BaseWebView 追到 Bridge、Download 和 NavBarHost。

源码定位（路径以本 README 所在目录为基准；只带走 README 时，可把文件名作为职责定位线索）：

- [UIWebView/BaseWebView/BaseWebView+Bridge.swift](<./UIWebView/BaseWebView/BaseWebView+Bridge.swift>)
- [UIWebView/BaseWebView/BaseWebView+MobileBridge.swift](<./UIWebView/BaseWebView/BaseWebView+MobileBridge.swift>)
- [UIWebView/BaseWebView/BaseWebView.swift](<./UIWebView/BaseWebView/BaseWebView.swift>)
- [UIViewController/BaseWebVC.swift](<./UIViewController/BaseWebVC.swift>)
- [UITableViewCell/BaseTableViewCellByDefault.swift](<./UITableViewCell/BaseTableViewCellByDefault.swift>)

依赖与编译入口：[JobsInheritance.podspec](<./JobsInheritance.podspec>)。其中显式依赖声明包括 `SnapKit`、`GKNavigationBarSwift`、`JobsToast`、`JobsNavBar`、`JobsByUIKit`、`JobsByWebKit`、`JobsSwiftBlock`、`JobsSwiftDebugTools`、`JobsSwiftFoundation`、`JobsSwiftBaseDefines`、`JobsSwiftStandardLibrary`、`JobsSwiftDSL`。源码范围、资源及可选 subspec 以这里的声明为准；辅助脚本动态补充的依赖不在上述摘录中展开。

## <span id="jobs-toc-heading-10" data-jobs-toc="v2">三、运行合同与边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

`byWebViewConfiguration`、`byPersistentStore`、`byEphemeralStore` 和 `byWebsiteDataStore` 必须在首次文档加载前调用；此时重建内部 WKWebView，配置会作用于实际实例。加载后再次配置会保留实例并设置 `lastConfigurationError`、调用 `onConfigurationError`。宿主不要长期缓存配置前的 `webView` 引用。`isInspectableEnabled` 运行时修改会同步到内部网页实例。

`evalAsyncRaw` 允许 JavaScript `undefined` / `null` 返回 nil；回调、任务取消、超时采用一次性终态。timeout 必须为有限正数且不超过 86400 秒，否则立即抛错。取消不会撤销已经执行的 JavaScript 副作用。

远程桥接默认不开放：用 `byBridgeAllowedOrigins(["https://example.com"])` 声明受信任的协议、主机和端口。消息仅接受主 frame；`allowsLocalFileBridge` 默认 true，仅用于实际 file 文档。导航 host 白名单先于重写和强制重载检查。原生完成回调会切回主线程并拒绝旧页面代次，普通 bridge handler 默认 15 秒超时（`bridgeReplyTimeout`）；多次回调只回复一次。mobile token provider 应由宿主提供可终止的异步实现；token 和 callback 名均通过 JSON 转义后写入 JavaScript。


## <span id="jobs-toc-heading-11" data-jobs-toc="v2">四、生产交付与全量门禁 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

生产源码排除 Tests / Test、Demo / Example、build / DerivedData、测试入口及临时文件；回归脚本位于宿主 `.github/tests/JobsPodsUpgrade`，不被 Pod 生产 target 编入。

本次没有为未使用所需理由 API 的模块机械添加空隐私清单；业务用途变化后再按实际调用核对。

从宿主根目录执行当前 Pod 单元验证：

```shell
ruby .github/tests/JobsPodsUpgrade/validate_builds.rb --pods JobsInheritance --skip-host
```

全量命令为 `ruby .github/tests/JobsPodsUpgrade/validate_builds.rb`：逐个自建 Pod 编译成功后才构建宿主 workspace。当前集成验证使用最低部署目标 iOS 15.6 / arm64 Simulator / Swift 5 语言模式；独立 Pod 更低部署目标、动态集成和真机行为需相应消费配置验证。编译日志、JSON 结果及行为回归边界见宿主根目录《JobsByPods升级与编译验收报告.md》，不能用 Parse 或 fixture 的成功替代真实模块 / App 编译。

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
