# ⏰ `JobsSwiftTimer`

![Jobs出品，必属精品](https://picsum.photos/1500/400)

<!-- jobs-toc:start -->
<!-- jobs-toc:source {"v":2,"token":"[toc]"} -->
<details>
<summary>📚 目录（点击展开 / 收起）</summary>

- [🔥 前言](#jobs-toc-heading-1)
- [一、定位](#jobs-toc-heading-2)
- [二、基础用法](#jobs-toc-heading-3)
- [三、一次性任务](#jobs-toc-heading-4)
- [四、生命周期保证](#jobs-toc-heading-5)
- [五、前后台策略](#jobs-toc-heading-6)
- [六、验证](#jobs-toc-heading-7)
- [七、系统计时机制对比与选型](#jobs-toc-heading-8)
  - [7.1、先统一概念](#jobs-toc-heading-9)
  - [7.2、四种内核怎么选](#jobs-toc-heading-10)
  - [7.3、经常被误当成 Timer 的 API](#jobs-toc-heading-11)
  - [7.4、场景决策顺序](#jobs-toc-heading-12)
  - [7.5、正确性底线](#jobs-toc-heading-13)
- [八、架构脉络与关键设计](#jobs-toc-heading-14)
  - [8.1、设计目的与职责划分](#jobs-toc-heading-15)
  - [8.2、运行脉络](#jobs-toc-heading-16)
  - [8.3、关键设计与边界](#jobs-toc-heading-17)
  - [8.4、阅读与重建顺序](#jobs-toc-heading-18)
- [九、使用合同与边界](#jobs-toc-heading-19)
- [十、生产交付与全量门禁](#jobs-toc-heading-20)

</details>
<!-- jobs-toc:end -->

> 中文架构入口：[架构脉络与关键设计](#jobs-architecture)。

---

## <span id="jobs-toc-heading-1" data-jobs-toc="v2">🔥 <font id=前言>前言</font></span><!-- jobs-toc:heading-end -->

> 当前总行数：172（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

<!-- component-guide -->
<span id="component-guide"></span>**多内核计时器**　[组件官网](https://jobskits.github.io/JobsSwiftBaseConfigDemo/JobsByPods/JobsSwiftTimer/) · [本地官网](./.官网/index.html) · [AI 维护规约](./AGENTS.md)

用相同生命周期管理四种计时内核。

**适用环境**　`JobsSwiftTimer 0.1.0` · `iOS 12.0 及以上 · Swift 5.0`　[JobsSwiftTimer.podspec](./JobsSwiftTimer.podspec)

最低系统按组件清单列出。宿主还需满足所选子模块及传递依赖的要求。

**清单依赖**　清单未列出额外的包依赖。

**接入示例**　在宿主 Podfile 的目标内声明本地路径，补齐本地依赖后运行 pod install，打开生成的工作空间。

```ruby
pod 'JobsSwiftTimer', :path => 'JobsByPods/JobsSwiftTimer@Pods'
```

**调用示例**　在主线程创建并持有 Foundation 计时器。页面离开时调用 timer.stop()，回调中避免强持有页面。

```swift
import JobsSwiftTimer

let config = JobsSwiftTimerConfig(interval: 1,
                                  repeats: true,
                                  tolerance: 0.1)
let timer = JobsTimer(kind: .foundation,
                      config: config) {
    print("刷新时间")
}
timer.start()
```

**架构图**　[**Mermaid**](https://mermaid.js.org)

```mermaid
flowchart TD
  H["iOS 宿主"] --> P["JobsSwiftTimer"]
  P --> A["JobsTimer"]
  A --> B["启动 Foundation 计时器"]
```

**关键流程图**

```mermaid
flowchart LR
  A["时间间隔与容差"] --> B["JobsTimer"] --> C["启动 Foundation 计时器"] --> D["定期触发回调"]
```

**数据库与版本**　此接入流程不要求独立的业务数据库。业务数据的持久化和迁移策略由宿主决定。

**工程评分 · 接入就绪度 95/100**　清单、入口、接入与说明共 70 分。可复核检查占 5 分，自动化通过率占 15 分，全过且无跳过再得 5 分，应用联验占 5 分。网页模拟不计分。 [验证记录](./.官网/验证记录.json)

| 维度 | 得分 / 满分 | 证据与扣分原因 |
| --- | ---: | --- |
| 发布信息 | 20 / 20 | JobsSwiftTimer.podspec 标明版本和适用环境。 |
| 入口与授权 | 15 / 15 | JobsSwiftTimer.podspec 可查。LICENSE 可查。 |
| 宿主接入 | 20 / 20 | JobsByPods/JobsSwiftTimer@Pods 已出现在宿主依赖清单。 |
| 使用说明 | 15 / 15 | 提供安装、调用、边界说明和两张可编辑图。 |
| 自动化验证 | 25 / 25 | 2026-12-26 · Apple Swift 6.4.4 · Swift 5 语言模式。语法解析 通过 5 份源码，失败 0，跳过 0。独立核验「多内核计时器」本地源码。 2026-12-26 · Xcode 27.3 · iPhone 17 模拟器 · iOS 27.3 · Debug arm64。消费方独立 XCTest 通过 3 项，失败 0，跳过 0。无效或过大的计时参数会被修正，未启动计时器时也可读取一致的倒计时初始状态。 |
| 应用联验 | 0 / 5 |  **待验证宿主流程「启动 Foundation 计时器 → 定期触发回调」。** |
<!-- /component-guide -->

> `JobsSwiftTimer` 统一四种定时器内核，并负责线程亲和、回调防穿透和应用活跃态治理。

## <span id="jobs-toc-heading-2" data-jobs-toc="v2">一、定位 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

`JobsSwiftTimer` 用 `JobsSwiftTimerProtocol` 统一四种定时器内核，并把回调队列、前后台策略与生命周期语义收口到 `JobsTimer`。

| 内核 | `JobsTimerKind` | 线程要求 | 典型场景 |
| ---- | ---- | ---- | ---- |
| GCD | `.gcd` | 生命周期可在任意线程调用 | 后台轮询、非 UI 调度 |
| Foundation | `.foundation` | 创建及生命周期操作必须在主线程 | 常规 UI 定时 |
| DisplayLink | `.displayLink` | 创建及生命周期操作必须在主线程 | 与屏幕刷新同步的视觉更新 |
| CFRunLoopTimer | `.runLoop` | 创建及生命周期操作必须在主线程 | 明确依赖 RunLoop 的场景 |

非 GCD 内核当前只支持 `RunLoop.main`；`runLoopMode` 推荐使用 `.common`。

## <span id="jobs-toc-heading-3" data-jobs-toc="v2">二、基础用法 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```swift
import JobsSwiftTimer

private var timer: JobsTimer?

func startTimer() {
    let config = JobsSwiftTimerConfig(
        interval: 1,
        repeats: true,
        tolerance: 0.1,
        queue: .main,
        runLoop: .main,
        runLoopMode: .common,
        pauseInBackground: true,
        autoManageAppState: true
    )

    timer?.stop()
    timer = JobsTimer(kind: .foundation, config: config) {
        // 更新 UI
    }
    timer?.start()
}
```

`JobsSwiftTimerConfig` 会把非有限的 `interval` 回退到 `1` 秒，把有效间隔限制为至少 `0.000001` 秒；非有限的 `tolerance` 回退到 `0`，有效值限制在 `0...interval`。

## <span id="jobs-toc-heading-4" data-jobs-toc="v2">三、一次性任务 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```swift
let config = JobsSwiftTimerConfig(
    interval: 0.5,
    repeats: false,
    queue: .main
)

let timer = JobsTimer(kind: .gcd, config: config) {
    print("tick")
}.onFinish {
    print("finish")
}.start()
```

一次性任务先进入终态并销毁底层引擎，再在同一回调队列中依次执行 `tick`、`finish`，避免重复触发和完成顺序漂移。

`fireOnce()` 不要求先 `start()`：它停止当前内核，并在 `config.queue` 提交一次当前 `tick`，随后执行可选 `finish`。两个回调使用同一份终态快照，已提交的投递不会因 Manager 先移除注册或外部释放 timer 而丢失；再次 `fireOnce()` 或 `stop()` 不重复投递这份快照。周期 tick 的旧 generation 仍会失效；已经开始的业务回调不能被撤回。非 GCD 内核从后台调用时，会先将生命周期操作提交主线程。

## <span id="jobs-toc-heading-5" data-jobs-toc="v2">四、生命周期保证 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- `start`、`pause`、`resume`、`fireOnce`、`stop` 由生命周期锁串行化。
- `JobsSwiftTimerProtocol.requiresMainThreadLifecycle` 公开生命周期执行上下文；自定义实现默认按主线程路由，Manager 不再依赖具体类型强转。
- 每次状态切换都会刷新 generation token；已排队的旧 tick 在执行前会再次校验，`pause` / `stop` 后不会穿透。
- GCD 内核恢复时会同步重绑 event handler，避免继续携带暂停前的 token。
- Foundation `Timer` 使用弱捕获闭包，`CADisplayLink` 使用弱代理，不会通过回调链反向强持有 `JobsTimer`。
- `CFRunLoopTimer` 使用弱捕获的 block API，不保存未托管裸指针。
- `CADisplayLink` 会按 `config.interval` 节流，不再把每一帧都当成一次业务 tick。
- `deinit` 会撤销底层引擎；非 GCD 引擎在主线程完成失效处理。

## <span id="jobs-toc-heading-6" data-jobs-toc="v2">五、前后台策略 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```swift
let config = JobsSwiftTimerConfig(
    interval: 2,
    repeats: true,
    queue: .global(qos: .utility),
    pauseInBackground: true,
    autoManageAppState: true
)
```

`pauseInBackground = true` 且 `autoManageAppState = true` 时，应用进入 `.inactive` 或 `.background` 都会自动暂停；只有收到重新活跃通知时，才恢复由应用状态自动暂停的 timer。手动 `pause` 会清除自动恢复资格，因此控制中心、系统弹窗等 inactive→active 路径不会遗留暂停状态，也不会误恢复手动暂停项。

多定时器、页面复用和 identifier 去重场景统一使用 [JobsSwiftTimerMgr](../JobsSwiftTimerMgr@Pods/README.md)。

## <span id="jobs-toc-heading-7" data-jobs-toc="v2">六、验证 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

```shell
xcrun swiftc -frontend -parse JobsSwiftTimer.swift JobsSwiftTimerConfig.swift JobsSwiftTimerDefs.swift JobsSwiftTimerProtocol.swift
```

```shell
xcodebuild -workspace JobsSwiftBaseConfigDemo.xcworkspace -scheme JobsSwiftTimer -configuration Debug -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

应用测试 target 还覆盖自动暂停恢复、手动暂停保护以及 Manager 替换句柄隔离。

## <span id="jobs-toc-heading-8" data-jobs-toc="v2">七、系统计时机制对比与选型 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

### <span id="jobs-toc-heading-9" data-jobs-toc="v2">7.1、先统一概念 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

日常所说的“iOS 系统 Timer”并不是都属于 UIKit：

- `Timer` 位于 [**Foundation**](https://developer.apple.com/documentation/foundation/timer)，Objective-C 名称是 `NSTimer`。
- `DispatchSourceTimer` 位于 [**Dispatch**](https://developer.apple.com/documentation/dispatch/dispatchsourcetimer)。
- `CADisplayLink` 位于 [**QuartzCore**](https://developer.apple.com/documentation/quartzcore/cadisplaylink)。
- `CFRunLoopTimer` 位于 [**Core Foundation**](https://developer.apple.com/documentation/corefoundation/cfrunlooptimer)，并与 `Timer/NSTimer` toll-free bridged。

它们不是同一种计时器的重复写法，而是四种不同的调度模型。它们都不是硬实时机制，也都不会赋予 App 后台保活能力。

### <span id="jobs-toc-heading-10" data-jobs-toc="v2">7.2、四种内核怎么选 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| 系统机制 | 调度模型 | 优势 | 代价与风险 | 推荐场景 | `JobsTimerKind` |
| ---- | ---- | ---- | ---- | ---- | ---- |
| `Timer/NSTimer` | 依赖指定线程的 RunLoop 与 Mode | API 简单；适合 UI 低频刷新；支持 `tolerance` 节能 | RunLoop 忙或 Mode 不匹配会延后；不是实时计时器；需处理失效与引用关系 | 轮播、验证码、普通 UI 倒计时 | `.foundation` |
| `DispatchSourceTimer` | 在指定 GCD Queue 上投递事件，不依赖 RunLoop | 可选择串行/并发队列；适合非 UI 调度；`leeway` 可平衡功耗 | suspend/resume/cancel 状态必须配平；仍受 QoS、系统负载和队列阻塞影响 | 心跳、轮询、缓存清理、工作队列节拍 | `.gcd` |
| `CADisplayLink` | 跟随显示刷新周期回调 | 与屏幕刷新协调；提供 `timestamp` / `targetTimestamp`；适配高刷屏 | 实际帧率会受硬件、低电量、温控和主线程负载影响；不适合业务倒计时 | 逐帧动画、进度绘制、视觉插值 | `.displayLink` |
| `CFRunLoopTimer` | Core Foundation 级 RunLoop Timer | 可显式控制 RunLoop、Mode、下一次触发时间与上下文 | C API 更冗长；所有权与线程亲和更容易出错；仍受 RunLoop 延迟 | 基础设施、需要精细 RunLoop 集成或 C/CF 互操作 | `.runLoop` |

### <span id="jobs-toc-heading-11" data-jobs-toc="v2">7.3、经常被误当成 Timer 的 API <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

| API | 适合 | 不适合 |
| ---- | ---- | ---- |
| `DispatchQueue.asyncAfter` | 一次性延迟执行 | 重复、暂停、恢复、统一生命周期管理 |
| `Task.sleep` / `Clock.sleep` | Swift 并发流程中的一次性、可取消等待；等待时不阻塞线程 | 页面多 Timer 注册表、OC 调用、天然重复调度 |
| `BGTaskScheduler` | 由系统择机执行后台刷新或维护任务 | 秒级准点触发、常驻后台 Timer |

如果需求只是“稍后执行一次”，优先使用一次性延时 API；不要为了一个延时动作创建重复 Timer。反过来，需要 pause/resume、重复 tick、前后台策略或统一清理时，延时 API 也不能替代 `JobsSwiftTimer`。

### <span id="jobs-toc-heading-12" data-jobs-toc="v2">7.4、场景决策顺序 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

1. 回调是否必须跟屏幕刷新同步？是，选 `.displayLink`。
2. 是否必须脱离 RunLoop，或需要在工作队列执行？是，选 `.gcd`。
3. 是否只是主线程上的低频 UI 刷新？是，选 `.foundation`，并使用 `.common` Mode。
4. 是否需要直接控制 RunLoop Timer 的底层行为或进行 Core Foundation 互操作？是，选 `.runLoop`。
5. 是否只有一次延迟等待？使用 `Task.sleep` 或 `DispatchQueue.asyncAfter`，不创建重复 Timer。
6. 是否要求 App 被系统挂起后仍按秒运行？四种 Timer 都不满足，应改用合适的后台任务、定位、音频、网络传输等系统机制，并接受系统调度边界。

### <span id="jobs-toc-heading-13" data-jobs-toc="v2">7.5、正确性底线 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- “更准”不等于硬实时：GCD Timer 只是避免了 RunLoop Mode 影响，仍可能因队列阻塞、QoS、系统负载和 `leeway` 延后。
- 倒计时以绝对 `endAt` 为时间真值，每次 tick 都重新计算剩余时间；不要把 tick 次数当时间。
- 动画以 `timestamp` / `targetTimestamp` 或单调时钟计算进度；不要假设 DisplayLink 每帧必到。
- 可接受少量延迟的重复任务应设置合理 `tolerance` / `leeway`，减少无意义唤醒。
- 单个局部 Timer 使用 `JobsTimer`；需要 identifier 去重、列表复用、Scope、前后台策略或批量治理时使用 `JobsSwiftTimerMgr`。

<a id="jobs-architecture"></a>

## <span id="jobs-toc-heading-14" data-jobs-toc="v2">八、架构脉络与关键设计 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

本节用于用中文快速理解组件，并为按框架重建提供入口；关注职责、运行关系和关键边界，不要求逐行复刻。

### <span id="jobs-toc-heading-15" data-jobs-toc="v2">8.1、设计目的与职责划分 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

用同一协议和配置包裹 GCD、Foundation、RunLoop、DisplayLink 四种计时内核。JobsTimer 管理状态、回调和生命周期，倒计时便利层在其上组合时间计算。

### <span id="jobs-toc-heading-16" data-jobs-toc="v2">8.2、运行脉络 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

配置内核与队列 → 启动 → 接收并按策略派发 tick → 暂停或恢复 → 停止并使旧回调失效

下图用于说明主要关系；异常、退出与线程边界结合下一节阅读。

```mermaid
stateDiagram-v2
    [*] --> 待启动
    待启动 --> 运行: start
    运行 --> 暂停: pause
    暂停 --> 运行: resume
    运行 --> 已停止: stop
    暂停 --> 已停止: stop
    已停止 --> [*]
    note right of 已停止
        旧代回调失效
        底层资源清理
    end note
```

### <span id="jobs-toc-heading-17" data-jobs-toc="v2">8.3、关键设计与边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 非 GCD 内核要求主线程及主 RunLoop，GCD 的队列行为不能直接套到其余内核。
- generation token 防止停止后的残留事件穿透，GCD suspend/resume/cancel 必须保持配平。
- 回调积压策略影响同一时刻是否允许多个回调、是否仅保留最新 tick，不能默认每次触发都无限排队。
- 手动暂停与应用状态自动暂停分开，回到前台只能恢复由应用状态暂停的计时器。
- 倒计时应以绝对结束时间重算，动画以时间戳算进度；tick 次数与硬实时保证都不能作为时间真值。

### <span id="jobs-toc-heading-18" data-jobs-toc="v2">8.4、阅读与重建顺序 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

先读 Protocol、Config、Defs，再看 JobsTimer 的状态和线程约束，最后核对各内核清理及 Countdown。

源码定位（路径以本 README 所在目录为基准；只带走 README 时，可把文件名作为职责定位线索）：

- [JobsSwiftTimer.swift](<./JobsSwiftTimer.swift>)
- [JobsSwiftTimerConfig.swift](<./JobsSwiftTimerConfig.swift>)
- [JobsSwiftTimerDefs.swift](<./JobsSwiftTimerDefs.swift>)
- [JobsSwiftTimerProtocol.swift](<./JobsSwiftTimerProtocol.swift>)
- [JobsSwiftTimerCountdown.swift](<./JobsSwiftTimerCountdown.swift>)

依赖与编译入口：[JobsSwiftTimer.podspec](<./JobsSwiftTimer.podspec>)。源码范围、资源及可选 subspec 以这里的声明为准；辅助脚本动态补充的依赖不在上述摘录中展开。

## <span id="jobs-toc-heading-19" data-jobs-toc="v2">九、使用合同与边界 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

- 构造时和 `JobsTimer` 消费配置时都校验时间参数。`interval` 限制在 `0.000001...1_000_000_000` 秒，非有限值回退到 1 秒；`tolerance` 限制在 `0...interval`，非有限值归零。
- 配置仍可按原来的可变结构体方式创建和修改，引擎保存的是规范化快照。
- 四种生产内核的回调防穿透、主线程亲和和前后台治理继续由统一门面管理；Task/Worker 的 macOS fixture 回归不等于四内核真机验收。


## <span id="jobs-toc-heading-20" data-jobs-toc="v2">十、生产交付与全量门禁 <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a></span><!-- jobs-toc:heading-end -->

生产源码排除 Tests / Test、Demo / Example、build / DerivedData、测试入口及临时文件；回归脚本位于宿主 `.github/tests/JobsPodsUpgrade`，不被 Pod 生产 target 编入。

隐私清单通过独立资源 bundle 交付。当前所需理由 API：`SystemBootTime`（35F9.1）。理由对应本库实际用途；宿主仍需核对业务数据收集、App Group / 用户授权文件等实际使用场景，资源声明与最终 App 内 bundle 都应验收。

从宿主根目录执行当前 Pod 单元验证：

```shell
ruby .github/tests/JobsPodsUpgrade/validate_builds.rb --pods JobsSwiftTimer --skip-host
```

全量命令为 `ruby .github/tests/JobsPodsUpgrade/validate_builds.rb`：逐个自建 Pod 编译成功后才构建宿主 workspace。当前集成验证使用最低部署目标 iOS 15.6 / arm64 Simulator / Swift 5 语言模式；独立 Pod 更低部署目标、动态集成和真机行为需相应消费配置验证。编译日志、JSON 结果及行为回归边界见宿主根目录《JobsByPods升级与编译验收报告.md》，不能用 Parse 或 fixture 的成功替代真实模块 / App 编译。

**终端配色保护：** 独立运行时，在支持完整保存与恢复配色的交互终端中临时使用黑底白字及统一强调色；正常结束、失败或可捕获中断后恢复进入前的配色，不修改终端全局偏好或 Shell 启动配置。不支持完整保护、无交互终端、`NO_COLOR`、既有纯文本模式和 Sourcetree 场景不切换配色，并沿用纯文本输出约定。强制终止（如 `kill -9`）无法由脚本自身保证恢复，请使用运行时显示的独立恢复入口。

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
