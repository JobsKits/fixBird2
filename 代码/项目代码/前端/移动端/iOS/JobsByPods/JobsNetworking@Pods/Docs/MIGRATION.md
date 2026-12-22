# JobsNetworking vNext compatibility notes

## 🔥 <span id="前言">前言</span>

> 当前总行数：9（有效行，不计空行、以 # 开头的行和代码围栏行，代码正文计入）

本页说明 JobsNetworking 接口迁移时需要调整的调用。

## 一、<span id="接口与调用方式">接口与调用方式</span> <a href="#前言" style="font-size:17px; color:green;"><b>🔼</b></a> <a href="#🔚" style="font-size:17px; color:green;"><b>🔽</b></a>

- `DefaultJobsAgent` is kept as a public typealias to `JobsDefaultAgent`.
- `APIResponse<T>` is restored for legacy business-envelope decoding.
- `AnySendable` remains available as a deprecated typealias to `JobsValue`.
- `JobsBatch.concurrent` and `JobsBatch.chain` remain available and forward to `JobsWorkflow`.
- `JobsNetworking/AF5` and `JobsNetworking/AF4` are preserved as compatibility subspecs so old Podfiles do not break.
- New projects should prefer `Core + AF5 + Async` (and `PromiseKit` only when truly needed).

<a id="🔚" href="#前言" style="font-size:17px; color:green; font-weight:bold;">我是有底线的➤点我回到首页</a>
