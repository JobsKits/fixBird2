# `JobsSwiftBlock`

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、创建与依赖边界](#jobs-toc-heading-2)
- [二、编译兼容与回归](#jobs-toc-heading-3)
- [三、架构脉络与关键设计](#jobs-toc-heading-4)
  - [3.1、设计目的与职责划分](#jobs-toc-heading-5)
  - [3.2、运行脉络](#jobs-toc-heading-6)
  - [3.3、关键设计与边界](#jobs-toc-heading-7)
  - [3.4、阅读与重建顺序](#jobs-toc-heading-8)
- [四、使用合同与边界](#jobs-toc-heading-9)
- [五、生产交付与全量门禁](#jobs-toc-heading-10)

</details>
<!-- jobs-toc:end -->

> 中文架构入口：[架构脉络与关键设计](#jobs-architecture)。

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 <font id=前言>前言</font></span><!-- jobs-toc:heading-end -->

> 当前总行数：79（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

<!-- component-guide -->
<span id="component-guide"></span>**类型化闭包与对象工厂**　[组件官网](https://jobskits.github.io/JobsSwiftBaseConfigDemo/JobsByPods/JobsSwiftBlock/) · [本地官网](./.官网/index.html) · [AI 维护规约](./AGENTS.md)

共享强类型回调与保留原类型的对象工厂。

**适用环境**　`JobsSwiftBlock 0.1.0` · `iOS 12.0 及以上 · Swift 5.0`　[JobsSwiftBlock.podspec](./JobsSwiftBlock.podspec)

最低系统按组件清单列出。宿主还需满足所选子模块及传递依赖的要求。

**清单依赖**　[SnapKit](https://github.com/SnapKit/SnapKit)、[Kingfisher](https://github.com/onevcat/Kingfisher)、[Moya](https://github.com/Moya/Moya)。

**接入示例**　在宿主 Podfile 的目标内声明本地路径，补齐本地依赖后运行 pod install，打开生成的工作空间。

```ruby
pod 'JobsSwiftBlock', :path => 'JobsByPods/JobsSwiftBlock@Pods'
```

**调用示例**　回调注册与调用须使用相同的名称和参数类型。捕获页面对象时注意引用周期。

```swift
import Foundation
import JobsSwiftBlock

let action: jobsByVoidBlock = {
    print("已完成")
}
let owner = NSObject.jobsMake { object in
    object.jobsBy("finished", action)
}
owner.jobsCall("finished")
```

**架构图**　[**Mermaid**](https://mermaid.js.org)

```mermaid
flowchart TD
  H["iOS 宿主"] --> P["JobsSwiftBlock"]
  P --> A["NSObject.jobsMake"]
  A --> B["注册 jobsBy 回调"]
  P -.-> D["SnapKit · Kingfisher 等"]
```

**关键流程图**

```mermaid
flowchart LR
  A["具名闭包"] --> B["NSObject.jobsMake"] --> C["注册 jobsBy 回调"] --> D["按名称 jobsCall"]
```

**数据库与版本**　此接入流程不要求独立的业务数据库。业务数据的持久化和迁移策略由宿主决定。

**工程评分 · 接入就绪度 95/100**　清单、入口、接入与说明共 70 分。可复核检查占 5 分，自动化通过率占 15 分，全过且无跳过再得 5 分，应用联验占 5 分。网页模拟不计分。 [验证记录](./.官网/验证记录.json)

| 维度 | 得分 / 满分 | 证据与扣分原因 |
| --- | ---: | --- |
| 发布信息 | 20 / 20 | JobsSwiftBlock.podspec 标明版本和适用环境。 |
| 入口与授权 | 15 / 15 | JobsSwiftBlock.podspec 可查。LICENSE 可查。 |
| 宿主接入 | 20 / 20 | JobsByPods/JobsSwiftBlock@Pods 已出现在宿主依赖清单。 |
| 使用说明 | 15 / 15 | 提供安装、调用、边界说明和两张可编辑图。 |
| 自动化验证 | 25 / 25 | 2026-12-26 · Apple Swift 6.4.4 · Swift 5 语言模式。语法解析 通过 5 份源码，失败 0，跳过 0。独立核验「类型化闭包与对象工厂」本地源码。 2026-12-26 · Xcode 27.3 · iPhone 17 模拟器 · iOS 27.3 · Debug arm64。消费方独立 XCTest 通过 2 项，失败 0，跳过 0。带类型的回调可替换和移除，释放旧闭包捕获的对象时仍可再次访问回调存储。 |
| 应用联验 | 0 / 5 |  **待验证宿主流程「注册 jobsBy 回调 → 按名称 jobsCall」。** |
<!-- /component-guide -->

`JobsSwiftBlock` 集中提供 [**Swift**](https://www.swift.org/) Block / closure 类型别名，并承接不能放在高层 UI Pod 的最低层创建 closure。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、创建与依赖边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- `NSObject.jobsMake(_:)` 统一无参系统对象创建，原生 `init()` 只存在于该入口内部。
- `NSObject` 统一遵循 `JobsNSObjectMaking`，工厂在 `Self: NSObject` 的协议扩展中实现；配置参数和返回值都保留调用类型，调用方无需额外遵循协议或改变现有写法。
- `JSONDecoder.make(_:)` / `JSONEncoder.make(_:)` 为不继承 `NSObject` 的 Foundation 类提供同语义入口。
- `JobsSwiftDSL` 通过桥接文件公开转出本 Pod；底层 Pod 可以直接依赖 `JobsSwiftBlock`，避免为了创建对象反向依赖 `JobsByUIKit`。

创建完成后的属性、无参实例方法和单参实例方法不由本 Pod 承担，统一进入真实类型的 `JobsSwiftDSL.byXxx(...)`。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、编译兼容与回归 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 工厂使用协议泛型 `Self`，避免类扩展动态 `Self` 在协议调用方的 IR 生成路径。Xcode 26.3 / Swift 6.2.4 曾在 `JobsCallbackable.jobs_callbackStore` 调用工厂时于 `getDynamicSelfMetadata()` 崩溃；不能仅用语法解析通过判断该问题已修复。
- [**GitHub Actions**](https://docs.github.com/en/actions) 工作流 `../../.github/workflows/build_simulator_app.yml` 在安装依赖之前执行 `../../.github/tests/JobsSwiftBlockRegression.swift`，验证跨模块调用、具体子类、动态元类型、配置闭包只执行一次，以及回调注册、替换、移除、返回值和实例隔离。
- 同一检查使用当前 [**Xcode**](https://developer.apple.com/xcode) 为 `arm64`、`x86_64` 模拟器生成实际回调源码的 IR；完整 App 构建仍保持 `ONLY_ACTIVE_ARCH=NO`，不通过排除架构或忽略编译失败放行。
- 完整构建失败时上传 `Simulator-Build-Diagnostics-运行ID-尝试次数`，包含 `simulator-build.log` 和 `SimulatorBuild.xcresult`。日志经过 `tee` 保存，但 `pipefail` 保留真实构建失败状态。

<a id="jobs-architecture"></a>

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、架构脉络与关键设计 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

本节用于用中文快速理解组件，并为按框架重建提供入口；关注职责、运行关系和关键边界，不要求逐行复刻。

### <span id="jobs-toc-heading-5" data-jobs-toc="v2">3.1、设计目的与职责划分 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

提供统一闭包类型、对象回调登记和轻量创建配置入口。JobsCallbackable 以稳定键保存闭包，调用方法按参数与返回类型取出执行；JSON 编解码器和 NSObject 的创建入口复用同一配置思想。

### <span id="jobs-toc-heading-6" data-jobs-toc="v2">3.2、运行脉络 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

选择闭包类型与键 → 在对象上注册 → 事件发生时按键和签名调用 → 替换或清除绑定

### <span id="jobs-toc-heading-7" data-jobs-toc="v2">3.3、关键设计与边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 回调容器以 String 到 Any 保存，注册和读取的签名必须对应；键正确但类型不一致仍无法正确调用。
- 以 #function 推导键时有规范化规则，重建不能让注册端和调用端采用不同字符串。
- 闭包可能捕获所属对象，宿主应明确弱引用与清理边界，避免对象和回调互相持有。
- 基础闭包、第三方专用闭包和对象工厂是三类入口，不能把第三方类型依赖隐去后承诺完全独立。

### <span id="jobs-toc-heading-8" data-jobs-toc="v2">3.4、阅读与重建顺序 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

先读 BaseBlock 与 Callbackable，再看键规范化和调用重载，最后看 ThirdPodsBlock 及 Make 扩展。

源码定位（路径以本 README 所在目录为基准；只带走 README 时，可把文件名作为职责定位线索）：

- [JSONCoder+Make.swift](<./JSONCoder+Make.swift>)
- [JobsCallbackable.swift](<./JobsCallbackable.swift>)
- [JobsSwift3rdPodsBlock.swift](<./JobsSwift3rdPodsBlock.swift>)
- [JobsSwiftBaseBlock.swift](<./JobsSwiftBaseBlock.swift>)
- [NSObject+Make.swift](<./NSObject+Make.swift>)

依赖与编译入口：[JobsSwiftBlock.podspec](<./JobsSwiftBlock.podspec>)。其中显式依赖声明包括 `SnapKit`、`YTKNetwork`、`Kingfisher`、`Moya`。源码范围、资源及可选 subspec 以这里的声明为准；辅助脚本动态补充的依赖不在上述摘录中展开。

## <span id="jobs-toc-heading-9" data-jobs-toc="v2">四、使用合同与边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- `JobsCallbackable` 为每个对象创建独立加锁回调存储，关联存储创建和按 key 读写可并发进行。
- 业务回调从存储取出后在锁外调用；替换或清除旧回调的捕获对象也在锁外释放，支持回调与析构重入。清除只能阻止后续读取，已经取出的回调可能继续执行。
- 存储安全不代表闭包内部捕获状态自动并发安全；注册方负责对象隔离与页面释放，避免闭包强捕获宿主形成环。系统类工厂继续保持已有元类型创建语义。


## <span id="jobs-toc-heading-10" data-jobs-toc="v2">五、生产交付与全量门禁 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

生产源码排除 Tests / Test、Demo / Example、build / DerivedData、测试入口及临时文件；回归脚本位于宿主 `.github/tests/JobsPodsUpgrade`，不被 Pod 生产 target 编入。

本次没有为未使用所需理由 API 的模块机械添加空隐私清单；业务用途变化后再按实际调用核对。

从宿主根目录执行当前 Pod 单元验证：

```shell
ruby .github/tests/JobsPodsUpgrade/validate_builds.rb --pods JobsSwiftBlock --skip-host
```

全量命令为 `ruby .github/tests/JobsPodsUpgrade/validate_builds.rb`：逐个自建 Pod 编译成功后才构建宿主 workspace。当前集成验证使用最低部署目标 iOS 15.6 / arm64 Simulator / Swift 5 语言模式；独立 Pod 更低部署目标、动态集成和真机行为需相应消费配置验证。编译日志、JSON 结果及行为回归边界见宿主根目录《JobsByPods升级与编译验收报告.md》，不能用 Parse 或 fixture 的成功替代真实模块 / App 编译。

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
