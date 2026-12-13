# MCP 性能读数：单次评估、引用复用、stdio 并发

日期：2026-12-09
机器：Intel Core Ultra 7 270K Plus（24 逻辑核），Windows，Rust 1.100.1，`--release`。
复现：`cargo run -p trit-wspace --release --example mcp_bench`。

基准夹具刻意小：`[2, 32, 1]` 网络，WSP1 541 B，512 样本 oracle（JSON 4.6 KB）。
绝对值随机器变化，**比值**才是要守住的结论。

## 1. 一次评估替代 5–6 次前向

旧 `wsp_verify` 为 exact / loss / accuracy / mismatches / classification 各跑一遍
`outputs_of`。基准模拟 6 次全量前向，与新 `eval::evaluate` 的单次前向对比（30 轮，
含 3 轮预热）：

| 路径 | mean | p50 | p95 |
|---|---:|---:|---:|
| 旧：6 次 `outputs_of` | 0.298 ms | 0.297 ms | 0.312 ms |
| 新：1 次 `evaluate` | 0.056 ms | 0.053 ms | 0.071 ms |

**5.33×**。两次独立 release 运行给出 5.33× / 5.67×，差异来自机器负载；保守记 **5.3×**。
这是纯前向 + 派生的比值；端到端还受 JSON 序列化、oracle 解析影响，见下一节。

## 2. `artifact_ref` + `oracle_ref`

同一 `wsp_verify` 调用，30 轮：

| 入参 | mean | p50 | p95 | 输出 token 侧 |
|---|---:|---:|---:|---|
| 内联 WSP1 + 内联 oracle | 0.274 ms | 0.263 ms | 0.328 ms | 每轮重发 541 B + 4.6 KB |
| `artifact_ref` + `oracle_ref` | 0.107 ms | 0.103 ms | 0.130 ms | 每轮 22 + 22 字符 |

**2.55×** 延迟（连续三次运行 2.46× / 2.69× / 2.55×，保守记 **2.4×**），token 侧
从约 5.2 KB 降到 44 字符。缓存命中读数：`w` 67 hits / 1 miss，`o` 66 hits / 1 miss
（含基准准备调用）。

这组读数包含 schema 缓存：`tools()` 用 `OnceLock` 只构建一次，`tools/call` 走
`tool_schema(name)` 只克隆命中的那一个 schema，不再为每次调用重建 22 份 schema；
`tools/list` 的 usage 统计复用预序列化的 `tools_json()`。同一夹具下，schema 缓存前
`wsp_verify` 引用路径约 0.29 ms，缓存后约 0.10 ms——这部分是**所有工具调用**共享的
收益，不只属于 `wsp_verify`。

负结果：这个夹具的工件只有 541 B，parse 本来不是大瓶颈；如果工件只有几十字节，
1.6× 不会成立，收益主要落在 token。不要把这个比值当成所有调用的上限；两次运行的
离散度也说明单次读数不能当 SLA。

## 3. stdio 并发

256 条 `tools/list`，每条响应约 26 KB（22 个工具的完整 schema），总输出 6.7 MB。
`serve_concurrent` 的 worker 数：

| workers | 总耗时 | 吞吐 | 相对 1 worker |
|---:|---:|---:|---:|
| 1 | 65.9 ms | 3,883 req/s | 1.00× |
| 2 | 34.5 ms | 7,422 req/s | 1.91× |
| 4 | 21.4 ms | 11,985 req/s | 3.09× |
| 8 | 15.1 ms | 16,927 req/s | 4.36× |

schema 缓存前的 1 worker 只有 3,209 req/s（每次请求都重建 22 份 schema），缓存后 1 worker
到 3,883–4,817 req/s，所以“8 worker 相对 1 worker”的倍数从 5.1–5.3× 降到 3.1–4.4×；
**绝对吞吐**仍在 16,000–18,000 req/s 量级。多工队列现在是有界 `sync_channel`（容量
`workers * 2`），读快于 worker 时会反压读线程；这是用少量吞吐换内存上限。
8 worker 仍未饱和（24 逻辑核），但没有继续测 16/32；缓存与指标是共享锁，真实工具调用
（尤其是写操作）不会像 `tools/list` 这样纯读，扩展性会更早到顶。

`tools/list` 的 26 KB/条是 schema 体积，不是典型调用；这个基准压的是读行、JSON 解析、
序列化与写锁，不代表 `wsp_verify` 的并发曲线。

## 4. 写并发与大工件

同一台 Windows 机器，`cargo run -p trit-wspace --release --example mcp_bench_write`。

`wsp_patch` 写并发：64 条请求，小工件 `[2,32,1]`，每条 `set_trit` 一个坐标，
不开 oracle，响应关掉内联工件：

| workers | 总耗时 | 吞吐 |
|---:|---:|---:|
| 1 | 4.44 ms | 14,404 req/s |
| 2 | 2.90 ms | 22,074 req/s |
| 4 | 1.55 ms | 41,208 req/s |
| 8 | 1.33 ms | 47,983 req/s |

这是内存内补丁路径，不是落盘写；64 条样本也短，绝对值只用于比较 worker 数
和后续回归。

大工件：`[1, 2048, 2048]` 网络，WSP1 8,409,186 B（8.4 MB），`wsp_read`
只做解析与结构往返、关掉内联工件，13 次调用（3 次预热）：

| p50 | p95 | p50 吞吐 |
|---:|---:|---:|
| 285.5 ms | 288.5 ms | 29.5 MB/s |

大工件路径的瓶颈从 schema 校验转成 WSP1 parse 与 state 哈希；8.4 MB 单次
近 0.3 s，调用方应按 `artifact_ref` 复用，而不是每轮重贴整段文本。

RSS 用进程外每 50 ms 采样 `Get-Process WorkingSet64`：跑完整示例峰值 97.7 MB。
这是含 8.4 MB 工件与 4M 权重构造临时分配的进程峰值，不是稳态净内存；跨进程/
网络与落盘写仍未测。

## 5. 结论

- 验证的核心成本从“5–6 次前向”降到“1 次”，这是 5.3–5.7× 的来源；
- 引用复用对中等工件是 2.4–2.7× + 两个数量级的入参 token 削减；
- schema 缓存让每次 `tools/call` 少建 22 份 schema，`tools/list` 也省掉一次 26 KB 序列化；
- stdio worker 池在纯读负载上绝对到 16–18k req/s，相对加速 3.1–4.4×；写负载需要单独测；
- 这三项都不改变结果语义：引用未命中就重新 parse，验证块仍从同一份工件计算。

未测：跨进程/网络传输、落盘写。写并发、8.4 MB 大工件与进程峰值 RSS 已补在
本机 `mcp_bench_write`；这些读数仍不能外推到磁盘或远程传输。
