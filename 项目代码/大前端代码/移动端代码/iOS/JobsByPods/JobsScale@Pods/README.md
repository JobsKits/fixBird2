# `JobsScale`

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

> 当前总行数：71（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

<!-- component-guide -->
<span id="component-guide"></span>**设计稿尺寸换算**　[组件官网](https://jobskits.github.io/JobsSwiftBaseConfigDemo/JobsByPods/JobsScale/) · [本地官网](./.官网/index.html) · [AI 维护规约](./AGENTS.md)

根据设计稿和当前窗口宽高计算适合页面的尺寸与字号。

**适用环境**　`JobsScale 0.1.14` · `iOS 12.0 及以上 · Swift 5.0`　[JobsScale.podspec](./JobsScale.podspec)

最低系统按组件清单列出。宿主还需满足所选子模块及传递依赖的要求。

**清单依赖**　[JobsGetWindow](../JobsGetWindow@Pods/.官网/index.html)。

**接入示例**　在宿主 Podfile 的目标内声明本地路径，补齐本地依赖后运行 pod install，打开生成的工作空间。

```ruby
pod 'JobsScale', :path => 'JobsByPods/JobsScale@Pods'
```

**调用示例**　启动时配置设计稿尺寸，待视图加入窗口后使用该 UIWindow 计算缩放比例。旋转或分屏变化时重新计算布局。

```swift
import UIKit
import JobsScale

JobsScale.setup(designWidth: 375,
                designHeight: 812)
if let window = view.window {
    let margin = 16 * JobsScale.widthScale(in: window)
    print(margin)
}
```

**架构图**　[**Mermaid**](https://mermaid.js.org)

```mermaid
flowchart TD
  H["iOS 宿主"] --> P["JobsScale"]
  P --> A["JobsScale.setup"]
  A --> B["按窗口计算宽度比例"]
  P -.-> D["JobsGetWindow"]
```

**关键流程图**

```mermaid
flowchart LR
  A["设计稿宽高"] --> B["JobsScale.setup"] --> C["按窗口计算宽度比例"] --> D["换算页面边距"]
```

**数据库与版本**　此接入流程不要求独立的业务数据库。业务数据的持久化和迁移策略由宿主决定。

**工程评分 · 接入就绪度 95/100**　清单、入口、接入与说明共 70 分。可复核检查占 5 分，自动化通过率占 15 分，全过且无跳过再得 5 分，应用联验占 5 分。网页模拟不计分。 [验证记录](./.官网/验证记录.json)

| 维度 | 得分 / 满分 | 证据与扣分原因 |
| --- | ---: | --- |
| 发布信息 | 20 / 20 | JobsScale.podspec 标明版本和适用环境。 |
| 入口与授权 | 15 / 15 | JobsScale.podspec 可查。LICENSE 可查。 |
| 宿主接入 | 20 / 20 | JobsByPods/JobsScale@Pods 已出现在宿主依赖清单。 |
| 使用说明 | 15 / 15 | 提供安装、调用、边界说明和两张可编辑图。 |
| 自动化验证 | 25 / 25 | 2026-12-26 · Apple Swift 6.4.4 · Swift 5 语言模式。语法解析 通过 1 份源码，失败 0，跳过 0。独立核验「设计稿尺寸换算」本地源码。 2026-12-26 · Xcode 27.3 · iPhone 17 模拟器 · iOS 27.3 · Debug arm64。消费方独立 XCTest 通过 2 项，失败 0，跳过 0。按当前屏幕尺寸单独验证横纵比例，连续字号缩放在指定上下界内生效。 |
| 应用联验 | 0 / 5 |  **待验证宿主流程「按窗口计算宽度比例 → 换算页面边距」。** |
<!-- /component-guide -->

# <span id="前言">📏比例尺</span>

> 中文架构入口：[架构脉络与关键设计](#jobs-architecture)。

* **JobsScale**主要是协调**iPhone**的不同设备屏幕和设计稿之间的比例转换问题

  * 对于UI宽高各一个比例尺（参考[**Flutter**](https://flutter.dev/)中关于屏幕的适配方案）

    ```swift
    3.w // 宽
    3.h // 高
    ```

  * 对于字体单独的一个比例尺

  * App启动时需要配置当前UI锚定的设计稿尺寸

    ```swift
    // MARK: - 比例尺
    JobsScale.setup(designWidth: 375, designHeight: 812)
    ```

  * 兼容**iPad**

<a id="jobs-architecture"></a>

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、架构脉络与关键设计 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

本节用于用中文快速理解组件，并为按框架重建提供入口；关注职责、运行关系和关键边界，不要求逐行复刻。

### <span id="jobs-toc-heading-3" data-jobs-toc="v2">1.1、设计目的与职责划分 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

将设计稿尺寸到当前显示尺寸的转换集中管理，宽高布局与字体缩放分别计算。字体支持连续比例或按屏幕宽度分档，窗口尺寸由 JobsGetWindow 辅助获取。

### <span id="jobs-toc-heading-4" data-jobs-toc="v2">1.2、运行脉络 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

启动时设置设计稿尺寸 → 获取当前显示尺寸 → 计算宽高比例与字体比例 → 供布局和字体入口使用

### <span id="jobs-toc-heading-5" data-jobs-toc="v2">1.3、关键设计与边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 字体只看宽度，避免横屏或 iPad 上随高度比例异常变化；布局宽高不能混为一个比例。
- Safe Area 是布局约束，默认不作为全局比例尺；兼容开关取不到可靠窗口时会回退。
- 比例缩放不等于自动布局，宿主仍需处理安全区、旋转、分屏及内容固有尺寸。
- 启动配置必须先于业务使用，不能让不同页面各自偷偷修改全局设计稿基准。

### <span id="jobs-toc-heading-6" data-jobs-toc="v2">1.4、阅读与重建顺序 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

先读 setup 与设计稿基准，再看 screenSize、UI 比例和字体分档策略，最后看便利数值入口。

源码定位（路径以本 README 所在目录为基准；只带走 README 时，可把文件名作为职责定位线索）：

- [JobsScale.swift](<./JobsScale.swift>)

依赖与编译入口：[JobsScale.podspec](<./JobsScale.podspec>)。其中显式依赖声明包括 `JobsGetWindow`。源码范围、资源及可选 subspec 以这里的声明为准；辅助脚本动态补充的依赖不在上述摘录中展开。

## <span id="jobs-toc-heading-7" data-jobs-toc="v2">二、运行合同与边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

setup 接受有限正设计稿宽高；非法宽高回退到 375×812。字体最小/最大比例为有限正值并排序；断点过滤非法项后按宽度排序，超过最后断点继续使用其比例。空或全部非法的断点表保留现有配置。

全局比例适用于单一设计稿上下文，初始化和读取在主线程。多窗口/分屏页面使用 `screenSize(in:)`、`widthScale(in:)`、`heightScale(in:)` 传实际 UIWindow，避免不同页面修改全局基准。比例尺不代替 Auto Layout 和 Dynamic Type；需要额外动态字体支持时由宿主按内容尺寸类别调整。


## <span id="jobs-toc-heading-8" data-jobs-toc="v2">三、生产交付与全量门禁 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

生产源码排除 Tests / Test、Demo / Example、build / DerivedData、测试入口及临时文件；回归脚本位于宿主 `.github/tests/JobsPodsUpgrade`，不被 Pod 生产 target 编入。

本次没有为未使用所需理由 API 的模块机械添加空隐私清单；业务用途变化后再按实际调用核对。

从宿主根目录执行当前 Pod 单元验证：

```shell
ruby .github/tests/JobsPodsUpgrade/validate_builds.rb --pods JobsScale --skip-host
```

全量命令为 `ruby .github/tests/JobsPodsUpgrade/validate_builds.rb`：逐个自建 Pod 编译成功后才构建宿主 workspace。当前集成验证使用最低部署目标 iOS 15.6 / arm64 Simulator / Swift 5 语言模式；独立 Pod 更低部署目标、动态集成和真机行为需相应消费配置验证。编译日志、JSON 结果及行为回归边界见宿主根目录《JobsByPods升级与编译验收报告.md》，不能用 Parse 或 fixture 的成功替代真实模块 / App 编译。

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
