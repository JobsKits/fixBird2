# <span id="前言">`JobsSwiftDebugTools`</span>

![Language Swift](https://img.shields.io/badge/language-Swift-0f766e) ![Type Debug Tools](https://img.shields.io/badge/type-Debug%20Tools-475569)

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、介绍](#jobs-toc-heading-2)
- [二、使用方式](#jobs-toc-heading-3)
- [三、架构脉络与关键设计](#jobs-toc-heading-4)
  - [3.1、设计目的与职责划分](#jobs-toc-heading-5)
  - [3.2、运行脉络](#jobs-toc-heading-6)
  - [3.3、关键设计与边界](#jobs-toc-heading-7)
  - [3.4、阅读与重建顺序](#jobs-toc-heading-8)
- [四、稳定性与编译验收](#jobs-toc-heading-9)
- [五、生产交付与全量门禁](#jobs-toc-heading-10)

</details>
<!-- jobs-toc:end -->

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 前言</span><!-- jobs-toc:heading-end -->

> 当前总行数：47（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、介绍 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

> 中文架构入口：[架构脉络与关键设计](#jobs-architecture)。

* 用**Toast**的方式来<font color=red>检验目标 **`UIViewController`** 是否释放</font>

* 利用协议挂载，没有入侵性

* 文案有默认值，亦可以在当前**`UIViewController`**中自定义文案

* 不占用当前的 `deinit{/// TODO}`方法

* 只在**Debug**环境下生效，能在**Release**环境下打包

* `VCDebugDeallocDebug.showsDeinitTips` 持久化控制销毁 Toast 是否显示，默认开启；关闭后仍保留控制器销毁与日志清理流程

* 第三方引用

  ```ruby
  s.source_files = '**/*.{swift,h,m,mm}'
  s.dependency 'JobsSwiftBaseDefines'
  s.dependency 'JobsByUIKit'
  s.dependency 'JobsToast'
  ```

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、使用方式 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

* 引入框架 **`JobsSwiftDebugTools`**

  ```swift
  #if DEBUG
  import JobsSwiftDebugTools
  #endif
  ```

* App入口处进行调用 **➤**  **`AppDelegate.swift`**

  ```swift
  #if DEBUG
  VCDebugDeallocDebug.install()
  #endif
  ```

* 在应用设置页或调试面板中切换销毁提示

  ```swift
  VCDebugDeallocDebug.showsDeinitTips.toggle()
  ```

<a id="jobs-architecture"></a>

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、架构脉络与关键设计 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

本节用于用中文快速理解组件，并为按框架重建提供入口；关注职责、运行关系和关键边界，不要求逐行复刻。

### <span id="jobs-toc-heading-5" data-jobs-toc="v2">3.1、设计目的与职责划分 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

通过控制器生命周期 Hook 绑定关联观察对象，在观察对象销毁时输出控制器销毁信息，并提供日志与可配置 Toast 提示。安装入口与显示开关分离。

### <span id="jobs-toc-heading-6" data-jobs-toc="v2">3.2、运行脉络 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

应用早期安装 Hook → 控制器加载时绑定观察对象 → 控制器释放 → 观察对象 deinit 记录并按开关提示

### <span id="jobs-toc-heading-7" data-jobs-toc="v2">3.3、关键设计与边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 当前观察方式交换 viewDidLoad 并关联监听器，不是直接替换控制器 dealloc。
- 安装应只执行一次；关闭销毁 Toast 不等于停止观察和日志清理流程。
- 提示开关持久化，默认保持原有开启行为，调试面板应调用公开入口调整。
- 有销毁提示可辅助确认释放，但没有提示不能单凭现象就判定内存泄漏，还需核对安装与开关。

### <span id="jobs-toc-heading-8" data-jobs-toc="v2">3.4、阅读与重建顺序 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

先读 VCDebugDeallocDebug.install 与显示开关，再看关联观察对象、一次性交换及自动加载入口。

源码定位（路径以本 README 所在目录为基准；只带走 README 时，可把文件名作为职责定位线索）：

- [UIViewController+DebugDeallocSwizzle.swift](<./UIViewController+DebugDeallocSwizzle.swift>)
- [JobsDebugDeinitAutoLoad.m](<./JobsDebugDeinitAutoLoad.m>)
- [JobsDebugLog.swift](<./JobsDebugLog.swift>)

依赖与编译入口：[JobsSwiftDebugTools.podspec](<./JobsSwiftDebugTools.podspec>)。其中显式依赖声明包括 `JobsSwiftBaseDefines`、`JobsByUIKit`、`JobsToast`。源码范围、资源及可选 subspec 以这里的声明为准；辅助脚本动态补充的依赖不在上述摘录中展开。


## <span id="jobs-toc-heading-9" data-jobs-toc="v2">四、稳定性与编译验收 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

DEBUG 安装入口将运行时交换安排到主线程，并使用一次性静态初始化。控制器销毁通知异步回到主线程显示 Toast，不在析构线程操作 UI；关联监听器只保存文案，不强持有控制器。Release 继续保留 DEBUG 守卫。持久开关的 UserDefaults 原因清单通过 `JobsSwiftDebugToolsPrivacy.bundle` 交付。

从宿主工程根目录执行单模块编译：

```shell
ruby .github/tests/JobsPodsUpgrade/validate_builds.rb --pods JobsSwiftDebugTools --skip-host
```

完整入口按 Pod → 宿主顺序构建，日志和 DerivedData 位于临时目录，不能把 Parse 成功视为模块编译成功。最低系统与集成形式以 Podspec / 消费工程为准；当前宿主按 iOS 15.6 构建。


## <span id="jobs-toc-heading-10" data-jobs-toc="v2">五、生产交付与全量门禁 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

生产源码排除 Tests / Test、Demo / Example、build / DerivedData、测试入口及临时文件；回归脚本位于宿主 `.github/tests/JobsPodsUpgrade`，不被 Pod 生产 target 编入。

隐私清单通过独立资源 bundle 交付。当前所需理由 API：`UserDefaults`（CA92.1）。理由对应本库实际用途；宿主仍需核对业务数据收集、App Group / 用户授权文件等实际使用场景，资源声明与最终 App 内 bundle 都应验收。

从宿主根目录执行当前 Pod 单元验证：

```shell
ruby .github/tests/JobsPodsUpgrade/validate_builds.rb --pods JobsSwiftDebugTools --skip-host
```

全量命令为 `ruby .github/tests/JobsPodsUpgrade/validate_builds.rb`：逐个自建 Pod 编译成功后才构建宿主 workspace。当前集成验证使用最低部署目标 iOS 15.6 / arm64 Simulator / Swift 5 语言模式；独立 Pod 更低部署目标、动态集成和真机行为需相应消费配置验证。编译日志、JSON 结果及行为回归边界见宿主根目录《JobsByPods升级与编译验收报告.md》，不能用 Parse 或 fixture 的成功替代真实模块 / App 编译。

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
