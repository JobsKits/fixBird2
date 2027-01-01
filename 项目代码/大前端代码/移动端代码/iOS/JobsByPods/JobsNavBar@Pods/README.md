# `JobsNavBar`

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [Jobs DSL 调用约定](#jobs-toc-heading-2)
- [一、架构脉络与关键设计](#jobs-toc-heading-3)
  - [1.1、设计目的与职责划分](#jobs-toc-heading-4)
  - [1.2、运行脉络](#jobs-toc-heading-5)
  - [1.3、关键设计与边界](#jobs-toc-heading-6)
  - [1.4、阅读与重建顺序](#jobs-toc-heading-7)
- [二、运行合同与边界](#jobs-toc-heading-8)
- [三、生产交付与全量门禁](#jobs-toc-heading-9)

</details>
<!-- jobs-toc:end -->

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：60（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

<!-- component-guide -->
<span id="component-guide"></span>**自定义导航栏**　[组件官网](https://jobskits.github.io/JobsSwiftBaseConfigDemo/JobsByPods/JobsNavBar/) · [本地官网](./.官网/index.html) · [AI 维护规约](./AGENTS.md)

在页面内布置带加载状态的自定义导航栏。

**适用环境**　`JobsNavBar 0.1.14` · `iOS 12.0 及以上 · Swift 5.0`　[JobsNavBar.podspec](./JobsNavBar.podspec)

最低系统按组件清单列出。宿主还需满足所选子模块及传递依赖的要求。

**清单依赖**　[SnapKit](https://github.com/SnapKit/SnapKit)、[JobsSwiftBlock](../JobsSwiftBlock@Pods/.官网/index.html)、[JobsSwiftBaseDefines](../JobsSwiftBaseDefines@Pods/.官网/index.html)、[SwiftMessages](https://github.com/SwiftKickMobile/SwiftMessages)、[JobsSwiftDSL](../JobsSwiftDSL@Pods/.官网/index.html)。

**接入示例**　在宿主 Podfile 的目标内声明本地路径，补齐本地依赖后运行 pod install，打开生成的工作空间。

```ruby
pod 'JobsNavBar', :path => 'JobsByPods/JobsNavBar@Pods'
```

**调用示例**　将 JobsNavBar 放入安全区布局，先用 showLoadingTitle 设置初始标题，数据就绪后调用 jobsNavBarRefresh。页面跳转仍由导航控制器负责。

```swift
import JobsNavBar

let bar = JobsNavBar()
bar.showLoadingTitle("正在读取订单…")
```

**架构图**　[**Mermaid**](https://mermaid.js.org)

```mermaid
flowchart TD
  H["iOS 宿主"] --> P["JobsNavBar"]
  P --> A["JobsNavBar"]
  A --> B["展示加载标题"]
  P -.-> D["SnapKit · JobsSwiftBlock 等"]
```

**关键流程图**

```mermaid
flowchart LR
  A["页面加载"] --> B["JobsNavBar"] --> C["展示加载标题"] --> D["刷新导航内容"]
```

**数据库与版本**　此接入流程不要求独立的业务数据库。业务数据的持久化和迁移策略由宿主决定。

**工程评分 · 接入就绪度 95/100**　清单、入口、接入与说明共 70 分。可复核检查占 5 分，自动化通过率占 15 分，全过且无跳过再得 5 分，应用联验占 5 分。网页模拟不计分。 [验证记录](./.官网/验证记录.json)

| 维度 | 得分 / 满分 | 证据与扣分原因 |
| --- | ---: | --- |
| 发布信息 | 20 / 20 | JobsNavBar.podspec 标明版本和适用环境。 |
| 入口与授权 | 15 / 15 | JobsNavBar.podspec 可查。LICENSE 可查。 |
| 宿主接入 | 20 / 20 | JobsByPods/JobsNavBar@Pods 已出现在宿主依赖清单。 |
| 使用说明 | 15 / 15 | 提供安装、调用、边界说明和两张可编辑图。 |
| 自动化验证 | 25 / 25 | 2026-12-26 · Apple Swift 6.4.4 · Swift 5 语言模式。语法解析 通过 4 份源码，失败 0，跳过 0。独立核验「自定义导航栏」本地源码。 2026-12-26 · Xcode 27.3 · iPhone 17 模拟器 · iOS 27.3 · Debug arm64。消费方独立 XCTest 通过 2 项，失败 0，跳过 0。导航栏底线样式在初始化时生效，未挂载网页或导航控制器时也能更新加载标题。 |
| 应用联验 | 0 / 5 |  **待验证宿主流程「展示加载标题 → 刷新导航内容」。** |
<!-- /component-guide -->

# <span id="前言">JobsNavBar</span>

> 中文架构入口：[架构脉络与关键设计](#jobs-architecture)。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">Jobs DSL 调用约定 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

Pod 内 Jobs 自维护代码统一采用“一镜到底”：同一配置语义的主对象只作为链起点出现一次；子对象通过宿主级 `byXxx` 或配置闭包继续收口。缺少链式入口时，先在低层补齐返回 `Self` 的 DSL，再改调用端。

<a id="jobs-architecture"></a>

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">一、架构脉络与关键设计 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

本节用于用中文快速理解组件，并为按框架重建提供入口；关注职责、运行关系和关键边界，不要求逐行复刻。

### <span id="jobs-toc-heading-4" data-jobs-toc="v2">1.1、设计目的与职责划分 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

提供独立的自定义导航栏视图，以样式与布局组织左右区域、标题及加载提示，并保留与网页标题等外部状态联动的入口。它是页面内的导航 UI，不单独拥有应用导航栈。

### <span id="jobs-toc-heading-5" data-jobs-toc="v2">1.2、运行脉络 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

配置样式和按钮 → 安装导航栏约束 → 绑定标题或加载状态 → 用户操作交给宿主处理

### <span id="jobs-toc-heading-6" data-jobs-toc="v2">1.3、关键设计与边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 标题定位需要考虑左右容器的实际宽度，不能只用整屏居中造成文字与按钮重叠。
- 布局约束的首次安装和配置变化后的更新应分开，避免每次刷新都叠加约束。
- 网页标题提供者、加载兜底文案和返回行为属于独立配置点，不能假设任意返回按钮都等于直接 pop。
- 安全区与导航栏内容高度应在宿主布局中保持一致，避免重复补顶部间距。

### <span id="jobs-toc-heading-7" data-jobs-toc="v2">1.4、阅读与重建顺序 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

先读 JobsNavBar 的样式和公开配置，再看布局、标题刷新与按钮动作。

源码定位（路径以本 README 所在目录为基准；只带走 README 时，可把文件名作为职责定位线索）：

- [JobsNavBar.swift](<./JobsNavBar.swift>)
- [JobsNavBarByUIKit.swift](<./JobsNavBarByUIKit.swift>)
- [JobsNavBarDef.swift](<./JobsNavBarDef.swift>)
- [JobsNavBarTools.swift](<./JobsNavBarTools.swift>)

依赖与编译入口：[JobsNavBar.podspec](<./JobsNavBar.podspec>)。其中显式依赖声明包括 `SnapKit`、`JobsSwiftBlock`、`JobsSwiftBaseDefines`、`SwiftMessages`、`JobsSwiftDSL`。源码范围、资源及可选 subspec 以这里的声明为准；辅助脚本动态补充的依赖不在上述摘录中展开。

## <span id="jobs-toc-heading-8" data-jobs-toc="v2">二、运行合同与边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

导航栏配置、标题刷新与布局在主线程；旋转、分屏和长标题时同时验证左右按钮及标题不重叠。使用系统导航栏、GK 导航栏或 Jobs 导航栏的页面由宿主选择配置策略，标题刷新回调不要强持有网页/控制器。页面退出后的返回按钮动作仍需服从真实导航栈。


## <span id="jobs-toc-heading-9" data-jobs-toc="v2">三、生产交付与全量门禁 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

生产源码排除 Tests / Test、Demo / Example、build / DerivedData、测试入口及临时文件；回归脚本位于宿主 `.github/tests/JobsPodsUpgrade`，不被 Pod 生产 target 编入。

本次没有为未使用所需理由 API 的模块机械添加空隐私清单；业务用途变化后再按实际调用核对。

从宿主根目录执行当前 Pod 单元验证：

```shell
ruby .github/tests/JobsPodsUpgrade/validate_builds.rb --pods JobsNavBar --skip-host
```

全量命令为 `ruby .github/tests/JobsPodsUpgrade/validate_builds.rb`：逐个自建 Pod 编译成功后才构建宿主 workspace。当前集成验证使用最低部署目标 iOS 15.6 / arm64 Simulator / Swift 5 语言模式；独立 Pod 更低部署目标、动态集成和真机行为需相应消费配置验证。编译日志、JSON 结果及行为回归边界见宿主根目录《JobsByPods升级与编译验收报告.md》，不能用 Parse 或 fixture 的成功替代真实模块 / App 编译。

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
