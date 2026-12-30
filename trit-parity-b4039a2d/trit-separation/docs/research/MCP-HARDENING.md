# MCP 硬化：验证、错误面、引用、指标与并发

日期：2026-12-09
范围：`crates/trit-wspace` 的 `mcp` / `mcp_tools` / `eval` / `cli`。

## 为什么改

旧工具面能用，但把成本转嫁给了调用方：

- 每次调用重贴整段 WSP1，服务端每次重新 parse；模型为同一工件反复付 token。
- `wsp_verify` 为了 exact / loss / accuracy / mismatches / classification 各跑一遍前向，
  同一个 oracle 上 5–6 次全量推理。
- 参数 schema 只出现在 `tools/list`，运行时**不校验**；模型传错字段名会落到模糊错误。
- 失败是一整段中文；模型只能猜是缺参数、形状不匹配还是引用过期。
- 写工具没有统一的“改完是否成立”结果；有的分支自己算一个 `verify`，字段还不一致。
- 没有延迟、错误率、输出体积指标；stdio 一次只处理一条请求。

这版把“验证”拆成可组合的层级，并把面向模型/智能体的协议面补齐；速度是附带结果，
不是唯一目标。

## 验证体系（六层）

### 1. 输入契约

`tools/list` 的 `inputSchema` 在运行时执行一个 JSON Schema 子集：
`type` / `required` / `properties` / `additionalProperties` / `items` / `enum` /
`minimum` / `maximum` / `exclusiveMaximum` / `minLength` / `maxLength` /
`minItems` / `maxItems` / `uniqueItems`。

额外做跨字段检查：

- `artifact` 与 `path` 互斥；
- `oracle` 与 `oracle_ref` 互斥（两者都给直接拒绝，不玩“ref 优先”的隐式约定）；
- `artifact` 不能是空字符串；
- 所有 schema 都是 `additionalProperties: false`，未知字段直接报
  `invalid_arguments`，`details.violations` 给 `path / expected / got / message`（最多 8 条）。

这是**子集**，不是完整 JSON Schema：未覆盖 `oneOf` / `pattern` / 嵌套组合。够覆盖本仓
22 个工具，新增工具时应同步 `validate.rs` 支持的集合。

### 2. 状态门

写工具接受 `expect_state`（16 位 state）。补丁前先比对工件 state；不一致直接拒绝，
错误码 `state_mismatch`，提示重新 `wsp_read`。这防的是“模型拿旧工件继续打补丁”的脏写。

`expect_state` 是可选参数；不传就没有这层保护。`verify=strict` 不会自动补它——状态门
需要调用方显式承诺旧 state。

### 3. 结构验证（所有写操作常开）

`mcp::verify::mutation` 对每个写工具做：

- 产出文本能重新 `from_wsp`（WSP1 自洽）；
- arch 与补丁前一致（不允许工具偷偷改形状）；
- 非回滚分支 state 必须变化（避免“什么都没发生”被当成成功）；
- `rolled_back=true` 时产出的 state 必须与补丁前一致（回滚是逐位还原）；
- 只读工具走 `read_integrity`：WSP1 往返 + state 一致。

结构验证失败是 `verification_failed`，不是普通参数错误；它意味着工具实现或输入工件有问题。

### 4. 行为验证（有 oracle 才做）

`eval::evaluate(net, oracle)` **一次** `outputs_of` 派生：

- `outputs`、`mismatches`、`loss`、`accuracy`；
- 行为签名（逐样本输出哈希，用于跨调用比较）；
- 混淆矩阵 / 分类读数。

`verification` 块固定包含：

```json
{
  "level": "structural|behavioral",
  "ok": true,
  "checks": [{"name": "oracle_valid", "ok": true, "detail": "..."}],
  "oracle": {...},
  "metrics": {"loss": 0, "exact": true, "accuracy": 1.0},
  "warnings": []
}
```

`ok` **不是“拿到了读数”**，而是“验证通过”，只有同时满足以下条件才为 `true`：

- `oracle_valid`：没有矛盾标注；
- `sample_sufficient`：穷举域，或至少 8 个样本；
- `behavior_exact`：`loss = 0`（不是“准确率很高”）；
- `holdout_gap`：有留出集时 gap ≤ 0.05。

这条规则直接由合同测试 `verification_refuses_to_call_mismatch_ok` 钉住：XOR 网络配
AND oracle 时 `exact=false`、`verification.ok=false`，不会出现“验证块存在但行为是错的”。
`wsp_repair` 的 `found=false` 同样是 `ok=false`；没找到补丁不等于修复已确认。
`wsp_rebase` 的 `rejected=true` 表示冲突整体放弃、target 未变，`ok=true` 但明确带
`rejected=true`，不要把它读成“重放成功”。

`verify` 策略：

- `auto`（默认）：有 oracle 就行为验证，没有就只结构；
- `structural`：强制只结构，明确告诉调用方“没做行为验证”；
- `behavioral`：必须给 oracle，否则 `missing_oracle`；返回报告，不把 `ok=false` 变成硬错误；
- `strict`：必须给 oracle；自动补 `require_after=true`；`verification.ok=false` 直接返回
  `verification_failed`，`details` 带完整 `checks`，不静默成功。

`auto` 的默认不是“强验证”，而是“不假装强验证”：没有 oracle 时 `level=structural`，
`warnings` 明确写“未做行为验证”。智能体要闭环，必须显式给 oracle 或用 `strict`。

### 5. oracle 自审

`eval::audit` 在行为验证之上检查 oracle 本身：

- 重复输入、同输入矛盾标注；
- 域识别：`boolean` / `ternary` / `explicit`，域大小、覆盖率、是否穷举；
- 类别分布、多数类基线、95% Wilson 区间；
- 固定 25% 留出集（`index % 4 == 3`）与 train/holdout gap；
- `verdict`：`invalid` / `complete` / `exhaustive-fail` / `sampled-pass` /
  `sampled-fail` / `weak`。

它不是“证明正确”，只是把“这个 oracle 够不够格下结论”摊开。几个明确边界：

- oracle > 200k 样本时跳过逐输入去重，标 `deduplicated=false`；
- 留出集是**确定性下标**，不是随机划分；小样本上 gap 可能过于乐观或悲观；
- `sampled-pass` 只对采样域成立，不能外推整个输入空间。

### 6. 引用与来源

`artifact_ref` / `oracle_ref` 是进程内 LRU 引用（默认 32 条 / 64 MiB；
`TRIT_MCP_CACHE=0` 关闭，字节上限用 `TRIT_MCP_CACHE_BYTES`）：

- `w:` + 16 位 FNV + 4 位长度；`o:` 同构，类型前缀防跨类型碰撞；
- 文本逐字节比对，指纹碰撞退化为 miss，不会返回错工件；
- 字节上限优先淘汰旧条目；单条文本超过 `TRIT_MCP_CACHE_BYTES` 时仍保留这一条，
  保证刚返回的引用可用，此时 `bytes` 会短暂超过上限；
- 引用失效 → `unknown_ref`，提示改传文本；
- 缓存不改变无状态语义：拿同样的文本重算，结果一致。

引用省的是 token 与 parse，不是正确性；服务重启后旧引用全部失效。

## 面向模型 / 智能体的协议面

### initialize

`initialize` 返回 `instructions`（中文操作指南）：先读后改、复用 `artifact_ref` /
`oracle_ref`、`expect_state`、验证层级、token 预算、错误码分支。模型只需在会话开始
读一次，不必每轮重复系统提示。

协议版本接受 `2024-11-05` 与 `2025-06-18`；请求未覆盖的版本时回默认版本，不报错。

### tools/list

每个工具都有：

- `title`：短人类可读名；
- `annotations`：`readOnlyHint` / `destructiveHint=false` / `idempotentHint` /
  `openWorldHint=false`；
- `inputSchema.additionalProperties=false`；
- 数值上下限、`enum`（如 `depth: [1,2,3]`）。

写工具统一挂 `verify` / `expect_state` / `inline_artifact`；有 oracle 的工具统一挂
`oracle_ref`，并把 `oracle` 从 `required` 里拿掉——二选一由运行时判定。

### 错误面

错误线格式：

```json
{"error":{"code":"invalid_arguments","message":"...","hint":"...","retryable":true,
          "details":{"violations":[...]}}}
```

稳定错误码：`unknown_tool` / `missing_argument` / `missing_oracle` /
`invalid_arguments` / `out_of_range` / `shape_mismatch` / `too_large` /
`path_denied` / `unsupported` / `unknown_ref` / `state_mismatch` / `conflict` /
`verification_failed` / `tool_failed`。

`retryable` 表示“改参数后立刻重试是否有意义”，不是“服务端会自动重试”。

### 输出预算

`_meta.usage` 给 `bytes` 与 `tokens_est`（ASCII 4 字符 / token，非 ASCII 1 字符 / token）。
产出工具接受 `inline_artifact=false`；超过 `TRIT_MCP_MAX_INLINE_BYTES`（默认 256 KiB）
自动移除内联字段，保留 `artifact_ref`、`artifact_bytes`、`artifact_omitted=true` 和提示。

这是**粗估**，不是 tokenizer 精算；用途是比较两次调用谁更贵，不是计费。

### wsp_stats

返回：

- `server` / `protocol` / `protocol_versions` / `tools`；
- `metrics`：请求数、通知数、解析失败、当前/峰值并发、每工具 calls/errors/error_rate、
  p50/mean/max/p95、8 个延迟桶、输出 bytes/tokens；
- `cache` / `oracle_cache`：entries/capacity/bytes/byte_capacity/hits/misses/hit_rate；
- `config`：`max_inline_bytes` / `cache` / `verify`。

延迟桶边界：0.1 / 1 / 5 / 20 / 100 / 500 / 2000 / +inf ms；p50/p95 取桶上界，
用于发现量级退化，不用于 SLA 精确分位。亚毫秒调用会落到 0.1 ms 桶。

## 并发

`serve_concurrent(reader, writer, workers)`：

- 主线程读行 → 有界 channel → worker 池 `dispatch` → 写锁串行输出；
- 每个响应仍是完整一行 JSON-RPC；**响应可以乱序**，客户端必须按 `id` 配对；
- `workers < 2` 退化为顺序 `serve`；
- 单行上限 32 MiB：`fill_buf` 有界逐块收集，超限后继续消费到换行但不再保留字节，
  返回 JSON-RPC 错误而不是 OOM；多工队列是有界 `sync_channel`，worker 跟不上时反压读线程。

CLI：`trit-wspace mcp --concurrency N`，或 `TRIT_MCP_CONCURRENCY=N`。`--concurrency`
优先；worker 上限 64，避免误配开上千线程。

并发提升的是吞吐，不是单次延迟；`wsp_stats.metrics.p95_ms` 是单次调用延迟，
`max_in_flight` 才是并发峰值。写缓存/指标都带锁，缓存容量小时锁竞争会成为上限。

## 负结果与边界

- 引用复用对**小工件**收益有限：541 B 工件 + 4.6 KB oracle 的 `wsp_verify` 在 schema
  缓存后从 0.28 ms 降到 0.10 ms（2.4–2.7×）；schema 缓存前是 0.47→0.29 ms（1.6–1.9×）。
  工件只有几十字节时 parse 本来就不是瓶颈；省 token 仍然成立，但不要宣称“任何调用快
  一倍”。schema 缓存的收益属于所有工具调用，不要全记在引用头上。
- `tools/call` 的 schema 查找与 `tools/list` 序列化已走进程内 `OnceLock` 缓存：
  每个调用只克隆命中的那一份 schema，`tools/list` 的 usage 不再重复序列化 26 KB。
  这是纯 CPU/分配优化，不改变工具清单内容。
- `wsp_verify` 的单次前向改造是 5.3–5.7×（同一 512 样本 oracle，两次 release 运行），
  这是去掉重复前向的上限；真实端到端还受 JSON 序列化、oracle 解析影响。
- 并发基准的 `tools/list` 响应 26 KB/条，256 条输出 6.7 MB；它是传输/序列化压力，
  不代表真实工具调用的分布。
- oracle 审计不做全量语义证明；`sampled-pass` 不是“对所有输入正确”。
- 缓存是进程内、无持久化、无跨进程共享；多客户端各自一份。
- stdio 是本地信任边界：`--root` 限制文件读取，但没有认证/加密；不要暴露到不可信网络。
- 没有实现 MCP 的 `resources` / `prompts` / `sampling`，只做 tools。

## 验收

```bash
cargo test -p trit-wspace
cargo test -p trit-wspace --test mcp --test mcp_contract
cargo run -p trit-wspace --release --example mcp_bench
```

合同测试覆盖：schema 拒未知/互斥参数、`artifact_ref` 往返与缓存命中、`oracle_ref`
复用、`unknown_ref`、`expect_state` 拦截、strict 缺 oracle、结构/行为验证、
`inline_artifact=false` 省略、initialize 指南与 annotations、JSON-RPC parse error、
4 worker 并发 16 请求按 id 全回。
