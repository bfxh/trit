# 高危门政策：并发 / 内存（比 rustc 更狠，但按设计分级）

> 门禁脚本：`scripts/hazard_gate.py`（CI 每次提交跑 `--self-test` + `--strict`）。
> 本文是那份脚本的**设计依据**：为什么这些规则存在、为什么放行清单里的东西
> 可以通过、为什么清单外一律红。

## 原则：危险能力按「是否提高上限且有防护」分三档

rustc 给的是内存安全的地板；clippy 给风格与常见错误。在这之上，本仓还有一些
**有意为之**的高危原语——它们不是疏忽，是能力上限的来源。所以政策不是
「越狠越好」，而是三档：

| 档 | 判定 | 例子 |
|---|---|---|
| **放行** | 提高能力上限 + 有成文防护 + 已登记设计理由 | `trit-ops` 的裸指针 SIMD GEMV（15.8× f32）、`Ptr<T>` 的 `unsafe impl Send/Sync` |
| **有条件** | 可用，但必须带成文不变量（`# Safety` / SAFETY 注释）（门禁：`scripts/hazard_gate.py`） | `from_raw_parts`、`target_feature`、`Ordering::Relaxed` |
| **禁止** | 不带来上限收益的高危（门禁：`scripts/hazard_gate.py`） | `static mut`、`transmute` |

判断一个高危用法落在哪一档，看三个问题：
1. **拿掉它能实现同样的能力吗？** 能（只是图方便）→ 禁止档。（门禁：`scripts/hazard_gate.py`）
2. **它的危险面有写下来的不变量吗？** 没有 → 有条件档变红，先写文档。
3. **它让某条关键路径快了多少？** 显著（如 15.8×）→ 走放行档，登记进 ALLOW 表。

## 现行规则（九条）

| 规则 | 面 | 档 | 匹配 |
|---|---|---|---|
| `static-mut` | 内存 | 禁止 | `static mut`（产品代码零放行）（门禁：`scripts/hazard_gate.py`） |
| `transmute` | 内存 | 禁止 | `mem::transmute`（类型双关走双导轨/查表）（门禁：`scripts/hazard_gate.py`） |
| `raw-memory-api` | 内存 | 有条件 | `from_raw_parts(_mut)` / `set_len` / `assume_init` / `mem::forget` / `Box::from_raw` |
| `unsafe-send-sync` | 并发 | 有条件 | `unsafe impl Send/Sync`（rustc 只要求 unsafe，本门还要求成文不变量） |
| `target-feature` | 并发 | 有条件 | `#[target_feature]`（无探测的机器上是非法指令） |
| `relaxed-ordering` | 并发 | 有条件 | `Ordering::Relaxed`（只许计数器/配置读取，不许用于同步）（门禁：`scripts/hazard_gate.py`） |
| `lock-unwrap` | 并发 | 有条件 | `.lock()/.read()/.write().unwrap()`（中毒不是值坏了；要么走带恢复的 helper，要么登记为什么必须 fail-fast）（门禁：`scripts/hazard_gate.py`） |
| `lock-poison-expect` | 并发 | 有条件 | `.lock()/.read()/.write().expect(..)`（同上，且 `.expect` 把 panic 升级成后续每次调用都红：只有毒化不跨调用的局部锁才配 fail-fast） |
| `thread-spawn-panic` | 并发 | 有条件 | `std::thread::spawn(..)` / `thread::spawn(..)`（起不来是 panic 不是 Err：常驻服务里会连 accept 循环一起掀掉，还常留下没人归还的名额；一律 `Builder::spawn` + 把 Err 交给调用方，只有「失败即整次操作失败、没有降级形态」的一次性工作线程才登记 fail-hard）（门禁：`scripts/hazard_gate.py`） |

## 放行清单（现状与理由）

| 文件 | 规则 | 理由（为什么这是「提高上限」） |
|---|---|---|
| `crates/trit-ops/src/gemv.rs` | raw-memory / target-feature | SIMD GEMV 内核，15.8× f32 流式吞吐的上限来源；长度不变量由 padded 布局保证，SAFETY 注释在每个 unsafe 块上方 |
| `crates/trit-ops/src/simd.rs` | raw-memory / target-feature | AVX 行点积内核；调用方 `is_x86_feature_detected` 运行时探测 |
| `crates/trit-ops/src/bench.rs` | raw-memory | 内核对照基准：必须复用与内核相同的内存布局，否则测的不是同一条路径（放行由 `scripts/hazard_gate.py` 的 ALLOW 表核） |
| `crates/trit-dot/src/lib.rs` | raw-memory / target-feature | POPCNT 位并行点积；调用方运行时探测 |
| `crates/trit-mmap/src/lib.rs` | raw-memory / unsafe-send-sync | 只读映射：`from_raw_parts` 的指针来自成功的 `mmap`/`CreateFileMappingW`、长度与映射一致、`Drop` 恰好释放一次；只读视图无内部可变性，多线程共享等价于共享 `&[u8]`。映射后文件被外部改写属未定义行为（crate 文档写死） |
| `crates/trit-simd/src/lib.rs` | target-feature | popcount / XOR-popcount 运行时派发：每个 `target_feature` 函数只在 `is_x86_feature_detected!`（aarch64 为必选 NEON）之后调用；AVX512 模块由 `build.rs` 按 rustc ≥1.89 才编译 |
| `crates/trit-ops/src/pool.rs` | unsafe-send-sync / relaxed-ordering | `Ptr<T>`：按行切分、无重叠写、join 屏障；Relaxed 用于线程数配置与完成计数（单变量、无同步依赖） |
| `crates/trit-build/src/parallel.rs` | lock-poison-expect | `scope` 内的调度锁：`shared` 是本次 run 的局部量，毒化随调用结束；worker panic 由 `thread::scope` 重抛，解毒不改变任何可观察结果 |
| `crates/trit-immune/src/scheduler.rs` | lock-poison-expect | 同上：`queue`/`handler` 都是 `run()` 的局部量，毒化不可能跨调用存活 |
| `crates/trit-count/examples/matching_alloc_probe.rs` | relaxed-ordering | 分配口径探针（example，不在产品路径）：三个 `AtomicU64` 只做 alloc/free 的次数与字节累加，读数只依赖 `fetch_add` 自身的原子性与 `main` 的单线程顺序，不用于任何跨线程同步或可见性屏障 |
| `crates/trit-data/src/rewrite/command_run.rs` | thread-spawn-panic | 重写命令的 stdin/stdout/stderr 线程：读不到输出整次重写就无从记账，调用方按失败整体退出，没有常驻服务可降级 |
| `crates/trit-orch/src/bin/cli_finish/measure/core.rs` | thread-spawn-panic | CLI 量测的 pipe 读线程：一次性作业，起不来就整次量测失败 |
| `crates/trit-parts/src/bin/parts_guard.rs` | thread-spawn-panic | 看门狗 tee 线程：日志 mtime 就是心跳源，起不来就没有可守护的对象，直接失败 |
| `crates/trit-procscan/src/collector.rs` | thread-spawn-panic | 子进程管道读线程：pipe 没人读会反压住子进程，宁可整次采集失败也不假装采到 |

**新增高危用法的流程**：先回答上面三个问题；确属放行档 → 在
`scripts/hazard_gate.py` 的 ALLOW 表登记（文件 + 设计理由），CI 才会绿；
属于有条件档 → 写好 SAFETY 注释即可；属于禁止档 → 没有后门。

## 边界（不猜）

- 本门是**源码级文本门**：先剥注释/字符串/char 字面量/原始字符串再匹配
  （文档示例与检测 needle 不会「复活」成匹配——trit-redteam 自审的教训）；
- 不是类型系统，不证明任何东西；它补充 rustc / clippy / `trit-unsafe`，
  不替代——rustc 管不了 SAFETY 文档缺失，本门管；
- `#[cfg(test)]` 之后与 `tests/` 目录属于演练区：高危形态在那里只计数不拦截，
  产品代码（`crates/*/src` 的非测试区）才是门。
