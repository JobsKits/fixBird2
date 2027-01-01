# `JobsGetWindow`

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

> 当前总行数：66（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

<!-- component-guide -->
<span id="component-guide"></span>**场景窗口定位**　[组件官网](https://jobskits.github.io/JobsSwiftBaseConfigDemo/JobsByPods/JobsGetWindow/) · [本地官网](./.官网/index.html) · [AI 维护规约](./AGENTS.md)

按当前场景定位窗口、顶部页面与安全区。

**适用环境**　`JobsGetWindow 0.1.14` · `iOS 12.0 及以上 · Swift 5.0`　[JobsGetWindow.podspec](./JobsGetWindow.podspec)

最低系统按组件清单列出。宿主还需满足所选子模块及传递依赖的要求。

**清单依赖**　清单未列出额外的包依赖。

**接入示例**　在宿主 Podfile 的目标内声明本地路径，补齐本地依赖后运行 pod install，打开生成的工作空间。

```ruby
pod 'JobsGetWindow', :path => 'JobsByPods/JobsGetWindow@Pods'
```

**调用示例**　优先从业务视图的 windowScene 获取 keyWindowCompat。场景尚未连接时延后展示，避免拿到另一窗口的方向或边距。

```swift
import UIKit
import JobsGetWindow

if #available(iOS 13.0, *),
   let window = view.window?.windowScene?.keyWindowCompat {
    print(window.safeAreaInsets)
}
```

**架构图**　[**Mermaid**](https://mermaid.js.org)

```mermaid
flowchart TD
  H["iOS 宿主"] --> P["JobsGetWindow"]
  P --> A["windowScene"]
  A --> B["keyWindowCompat"]
```

**关键流程图**

```mermaid
flowchart LR
  A["业务视图"] --> B["windowScene"] --> C["keyWindowCompat"] --> D["所在场景的主窗口"]
```

**数据库与版本**　此接入流程不要求独立的业务数据库。业务数据的持久化和迁移策略由宿主决定。

**工程评分 · 接入就绪度 95/100**　清单、入口、接入与说明共 70 分。可复核检查占 5 分，自动化通过率占 15 分，全过且无跳过再得 5 分，应用联验占 5 分。网页模拟不计分。 [验证记录](./.官网/验证记录.json)

| 维度 | 得分 / 满分 | 证据与扣分原因 |
| --- | ---: | --- |
| 发布信息 | 20 / 20 | JobsGetWindow.podspec 标明版本和适用环境。 |
| 入口与授权 | 15 / 15 | JobsGetWindow.podspec 可查。LICENSE 可查。 |
| 宿主接入 | 20 / 20 | JobsByPods/JobsGetWindow@Pods 已出现在宿主依赖清单。 |
| 使用说明 | 15 / 15 | 提供安装、调用、边界说明和两张可编辑图。 |
| 自动化验证 | 25 / 25 | 2026-12-26 · Apple Swift 6.4.4 · Swift 5 语言模式。语法解析 通过 3 份源码，失败 0，跳过 0。独立核验「场景窗口定位」本地源码。 2026-12-26 · Xcode 27.3 · iPhone 17 模拟器 · iOS 27.3 · Debug arm64。消费方独立 XCTest 通过 2 项，失败 0，跳过 0。从导航栈定位最上层控制器，切换标签后返回当前选中控制器。 |
| 应用联验 | 0 / 5 |  **待验证宿主流程「keyWindowCompat → 所在场景的主窗口」。** |
<!-- /component-guide -->

# <span id="前言">JobsGetWindow</span>

> 中文架构入口：[架构脉络与关键设计](#jobs-architecture)。

- `UIWindowScene.keyWindowCompat` 统一处理 iOS 15+ `keyWindow` 与旧系统 `windows` 回退。
- `legacyKeyWindowPreiOS13()` 仅作为已退役的 Jobs 兼容入口保留，其 deprecated message 指向 Jobs 替代 API；底层系统版本差异由实现内部处理。

<a id="jobs-architecture"></a>

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、架构脉络与关键设计 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

本节用于用中文快速理解组件，并为按框架重建提供入口；关注职责、运行关系和关键边界，不要求逐行复刻。

### <span id="jobs-toc-heading-3" data-jobs-toc="v2">1.1、设计目的与职责划分 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

封装多场景下的窗口选择与可见控制器查找。全局便利函数委托 UIApplication 和 UIWindowScene 扩展，在不同窗口和容器控制器之间寻找适合业务操作的入口。

### <span id="jobs-toc-heading-4" data-jobs-toc="v2">1.2、运行脉络 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

指定场景或使用默认选择 → 筛选并排序窗口 → 遍历展示和容器关系 → 返回可选窗口或控制器

### <span id="jobs-toc-heading-5" data-jobs-toc="v2">1.3、关键设计与边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 多窗口环境不能永久缓存第一次获取的 keyWindow；需要确定场景时优先使用显式 scene 入口。
- 前台状态、窗口层级、主屏偏好与可见性共同影响选择，不能简化成 connectedScenes 的第一个元素。
- 可见控制器查找涉及导航、标签、分栏、分页与 presented 关系，并有忽略提示框的选项。
- 获取结果可能为空，调用方应保留降级路径，不能强制解包假定应用始终存在活动窗口。

### <span id="jobs-toc-heading-6" data-jobs-toc="v2">1.4、阅读与重建顺序 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

先看 Inlines 中的公开入口，再看 UIApplication 的默认选择和 UIWindowScene 的局部查找。

源码定位（路径以本 README 所在目录为基准；只带走 README 时，可把文件名作为职责定位线索）：

- [Inlines.swift](<./Inlines.swift>)
- [UIApplication.swift](<./UIApplication.swift>)
- [UIWindowScene.swift](<./UIWindowScene.swift>)

依赖与编译入口：[JobsGetWindow.podspec](<./JobsGetWindow.podspec>)。源码范围、资源及可选 subspec 以这里的声明为准；辅助脚本动态补充的依赖不在上述摘录中展开。

## <span id="jobs-toc-heading-7" data-jobs-toc="v2">二、运行合同与边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

所有 UI 查询在主线程调用。多 Scene 页面优先使用显式 `in: scene` 或 `from: controller`；全局入口只能按当前可观察的窗口状态择优，无法判断业务的唯一正确窗口。没有窗口时返回 nil。空导航、标签、分栏和分页容器返回容器自身，查找会终止；已展示控制器优先，`ignoreAlert` 可以跳过提示框。

本 Pod 只链接 UIKit，不依赖第三方或其它自建 Pod，是 `UIApplication.jobsKeyWindow`、`jobsTopMostVC`、安全区和刘海查询的唯一声明与实现归属。只需要窗口查询时可直接 `import JobsGetWindow`；[JobsSwiftDSL](<../JobsSwiftDSL@Pods/README.md>) 直接依赖并再导出本模块，重新编译的旧源码仍可仅通过 `import JobsSwiftDSL` 使用这些查询。备用 AppIcon 的查询与切换 DSL 继续由 SwiftDSL 承接。

从旧 SwiftDSL 复制实现迁移到本模块时，公开查询名称和参数保持一致，但符号所属模块变化不属于预编译 ABI 兼容承诺。应重新解析依赖，并重编使用这些查询的 App、库和测试；不能只替换某个 Pod 二进制。

全局 `jobsGetMainWindow`、`jobsGetMainWindowBefore13`、`jobsGetMainWindowAfter13` 同样只在本模块定义，[JobsSwiftBaseTools](<../JobsSwiftBaseTools@Pods/README.md>) 直接依赖并再导出，避免同时导入产生歧义。通用入口用系统 availability 选择版本路径，当前版本窗口为空时再延迟求值旧入口；旧 `After13` 仍采用前台活动 Scene 的 key/首个窗口，需确定多窗口业务归属时使用显式 scene 查询。

`UIWindowScene.keyWindowCompat` 和已弃用的 `legacyKeyWindowPreiOS13` 也由本模块唯一承接，[JobsByUIKit](<../JobsByUIKit@Pods/README.md>) 通过直接依赖和再导出保持源码入口。使用这些符号的预编译客户端同样需要重编。


## <span id="jobs-toc-heading-8" data-jobs-toc="v2">三、生产交付与全量门禁 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

生产源码排除 Tests / Test、Demo / Example、build / DerivedData、测试入口及临时文件；回归脚本位于宿主 `.github/tests/JobsPodsUpgrade`，不被 Pod 生产 target 编入。

本次没有为未使用所需理由 API 的模块机械添加空隐私清单；业务用途变化后再按实际调用核对。

从宿主根目录执行当前 Pod 单元验证：

```shell
ruby .github/tests/JobsPodsUpgrade/validate_builds.rb --pods JobsGetWindow --skip-host
```

全量命令为 `ruby .github/tests/JobsPodsUpgrade/validate_builds.rb`：逐个自建 Pod 编译成功后才构建宿主 workspace。当前集成验证使用最低部署目标 iOS 15.6 / arm64 Simulator / Swift 5 语言模式；独立 Pod 更低部署目标、动态集成和真机行为需相应消费配置验证。编译日志、JSON 结果及行为回归边界见宿主根目录《JobsByPods升级与编译验收报告.md》，不能用 Parse 或 fixture 的成功替代真实模块 / App 编译。

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
