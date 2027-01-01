## 🔥 前言

> 当前总行数：67（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

<!-- component-guide -->
<span id="component-guide"></span>**小数精度与类型转换**　[组件官网](https://jobskits.github.io/JobsSwiftBaseConfigDemo/JobsByPods/JobsSwiftFoundation/) · [本地官网](./.官网/index.html) · [AI 维护规约](./AGENTS.md)

补齐 Foundation 中常用的精度和类型转换操作。

**适用环境**　`JobsSwiftFoundation 0.1.1` · `iOS 12.0 及以上 · Swift 5.0`　[JobsSwiftFoundation.podspec](./JobsSwiftFoundation.podspec)

最低系统按组件清单列出。宿主还需满足所选子模块及传递依赖的要求。

**清单依赖**　[JobsByUIKit](../JobsByUIKit@Pods/.官网/index.html)、[JobsSwiftDSL](../JobsSwiftDSL@Pods/.官网/index.html)。

**接入示例**　在宿主 Podfile 的目标内声明本地路径，补齐本地依赖后运行 pod install，打开生成的工作空间。

```ruby
pod 'JobsSwiftFoundation', :path => 'JobsByPods/JobsSwiftFoundation@Pods'
```

**调用示例**　示例使用银行家舍入，保留两位小数。计算与展示应按业务约定统一舍入时点和规则。

```swift
import Foundation
import JobsSwiftFoundation

func amountForDisplay(_ amount: Decimal) -> Decimal {
    return amount.rounded(scale: 2,
                          mode: .bankers)
}
```

**架构图**　[**Mermaid**](https://mermaid.js.org)

```mermaid
flowchart TD
  H["iOS 宿主"] --> P["JobsSwiftFoundation"]
  P --> A["rounded"]
  A --> B["按精度与规则舍入"]
  P -.-> D["JobsByUIKit · JobsSwiftDSL"]
```

**关键流程图**

```mermaid
flowchart LR
  A["Decimal 金额"] --> B["rounded"] --> C["按精度与规则舍入"] --> D["返回新值"]
```

**数据库与版本**　提供 UserDefaults 的按键读写与清理操作，保存范围由调用方指定的偏好域和键决定，不独立建业务库。

**工程评分 · 接入就绪度 95/100**　清单、入口、接入与说明共 70 分。可复核检查占 5 分，自动化通过率占 15 分，全过且无跳过再得 5 分，应用联验占 5 分。网页模拟不计分。 [验证记录](./.官网/验证记录.json)

| 维度 | 得分 / 满分 | 证据与扣分原因 |
| --- | ---: | --- |
| 发布信息 | 20 / 20 | JobsSwiftFoundation.podspec 标明版本和适用环境。 |
| 入口与授权 | 15 / 15 | JobsSwiftFoundation.podspec 可查。LICENSE 可查。 |
| 宿主接入 | 20 / 20 | JobsByPods/JobsSwiftFoundation@Pods 已出现在宿主依赖清单。 |
| 使用说明 | 15 / 15 | 提供安装、调用、边界说明和两张可编辑图。 |
| 自动化验证 | 25 / 25 | 2026-12-26 · Apple Swift 6.4.4 · Swift 5 语言模式。语法解析 通过 6 份源码，失败 0，跳过 0。独立核验「小数精度与类型转换」本地源码。 2026-12-26 · Xcode 27.3 · iPhone 17 模拟器 · iOS 27.3 · Debug arm64。消费方独立 XCTest 通过 2 项，失败 0，跳过 0。小数舍入能区分四舍五入与银行家舍入，正负数均按指定方向趋近或远离零。 |
| 应用联验 | 0 / 5 |  **待验证宿主流程「按精度与规则舍入 → 返回新值」。** |
<!-- /component-guide -->

> 中文架构入口：[架构脉络与关键设计](#jobs-architecture)。

![Jobs出品，必属精品](https://picsum.photos/1500/400)


## <span id="前言">DSL 迁移说明 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span>

- 本 Pod 原有的链式 DSL / 点语法封装已经抽离到 `JobsSwiftDSL`。
- 继续使用 `byXxx(...)`、`dsl(_:)` 这类语法时，请在调用文件显式 `import JobsSwiftDSL`。
- 本 Pod 保留薄桥接文件和 `JobsSwiftDSL` 依赖，用于兼容旧代码的过渡期。

<a id="jobs-architecture"></a>

## 一、架构脉络与关键设计 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

本节用于用中文快速理解组件，并为按框架重建提供入口；关注职责、运行关系和关键边界，不要求逐行复刻。

### 1.1、设计目的与职责划分 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

保留 Foundation 相关的数据转换、数值舍入、富文本测量和 UserDefaults 便利能力，原有纯链式配置迁入 JobsSwiftDSL，通过桥接维持过渡关系。

### 1.2、运行脉络 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

输入基础值 → 按指定转换或存储规则处理 → 返回结果或读取默认值 → 上层解释业务含义

### 1.3、关键设计与边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- 这里仍有实际数据处理实现，不是只有桥接文件；但 byXxx DSL 应继续追到 JobsSwiftDSL。
- Decimal 舍入模式、精度与负数方向必须按实现核对，不能把显示格式化等同于业务计算精度。
- UserDefaults 的缺失值和存储的 false/0 需要按便利读取入口的默认策略解释。
- 富文本高度依赖指定宽度和字体兜底，不能脱离布局条件当作固定值。

### 1.4、阅读与重建顺序 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

先选 Decimal、UserDefaults 或 NSAttributedString 等目标文件，再看桥接说明与迁出后的 DSL 边界。

源码定位（路径以本 README 所在目录为基准；只带走 README 时，可把文件名作为职责定位线索）：

- [Decimal.swift](<./Decimal.swift>)
- [NSAttributedString.swift](<./NSAttributedString.swift>)
- [UserDefaults.swift](<./UserDefaults.swift>)
- [JobsSwiftFoundationDSLBridge.swift](<./JobsSwiftFoundationDSLBridge.swift>)
- [BinaryFloatingPoint.swift](<./BinaryFloatingPoint.swift>)

依赖与编译入口：[JobsSwiftFoundation.podspec](<./JobsSwiftFoundation.podspec>)。其中显式依赖声明包括 `JobsByUIKit`、`JobsSwiftDSL`。源码范围、资源及可选 subspec 以这里的声明为准；辅助脚本动态补充的依赖不在上述摘录中展开。

## 二、使用合同与边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- `UserDefaults.uint32(forKey:)` 只在整数能精确表示为 `UInt32` 时返回值；负值与超过 `UInt32.max` 的值返回 `nil`。
- 返回 `nil` 表示不存在、无法转换或越界，业务应显式选择默认值，不能把截断结果当作有效配置。
- Foundation 便利封装保留系统对象的执行与并发约束；可变容器和回调捕获状态仍由调用方管理。


## 三、生产交付与全量门禁 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

生产源码排除 Tests / Test、Demo / Example、build / DerivedData、测试入口及临时文件；回归脚本位于宿主 `.github/tests/JobsPodsUpgrade`，不被 Pod 生产 target 编入。

隐私清单通过独立资源 bundle 交付。当前所需理由 API：`UserDefaults`（CA92.1）。理由对应本库实际用途；宿主仍需核对业务数据收集、App Group / 用户授权文件等实际使用场景，资源声明与最终 App 内 bundle 都应验收。

从宿主根目录执行当前 Pod 单元验证：

```shell
ruby .github/tests/JobsPodsUpgrade/validate_builds.rb --pods JobsSwiftFoundation --skip-host
```

全量命令为 `ruby .github/tests/JobsPodsUpgrade/validate_builds.rb`：逐个自建 Pod 编译成功后才构建宿主 workspace。当前集成验证使用最低部署目标 iOS 15.6 / arm64 Simulator / Swift 5 语言模式；独立 Pod 更低部署目标、动态集成和真机行为需相应消费配置验证。编译日志、JSON 结果及行为回归边界见宿主根目录《JobsByPods升级与编译验收报告.md》，不能用 Parse 或 fixture 的成功替代真实模块 / App 编译。

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
