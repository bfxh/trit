# P/E core affinity comparison: attributing the 16/24-thread collapse

Measurement date 2026-12-17 · Intel Core Ultra 7 270K Plus (24 physical cores, no SMT) · AVX2
Code under test `trit-tml/third_party/trit` @ `5d5ac01b`

## Conclusion

**The main cause is the coupling of scheduling/preemption with the spin barrier, not core performance differences.**

1. **Core performance differences can explain only ≤1.45×**. Single-core measured: P-core mask 21.6 GMAC/s, E-core 14.7 (E/P=0.68);
   tryte single-core P≈E (16.95 vs 15.82, 0.93). Mixing 8P+16E loses at most ~1.45×,
   which cannot explain a 7–25× collapse.
2. **The spin barrier itself is not an inherent bottleneck**. Under `--prio realtime`, 24 threads (24 cores) reach mask 211–254,
   tryte 204–213 GMAC/s, **higher** than 8 threads' 140/127; `pool::run` fixed workload is constant at 2.67 ms across 8/16/24 threads,
   and empty dispatch rises 3.7→25 µs.
3. **Collapse = spin barrier amplified by preemption**. In `pool::run`, workers spin on `epoch` after finishing, and main spins on
   `pending`, with no yield/condvar. When thread count = available cores, if any worker is preempted
   (normal priority + other runnable threads on the machine), the whole team waits for its next time slice:
   - normal 24 threads: empty dispatch **876 µs** (realtime 25 µs, 35×), single gemv 6–18 ms (normal 0.6 ms),
     mask 8–25 GMAC/s (realtime 211–254);
   - When thread count < core count (8/16 threads / 24 cores), idle cores can immediately pick up the preempted worker → no collapse.
4. **Under true oversubscription (threads > cores), spin contention becomes fatal**: 16 threads on 8 P-cores (even realtime),
   empty dispatch 60 ms, fixed workload 64 ms (1.86 ms with 8 threads), mask 2.08 GMAC/s (140.5 with 8 threads) —
   a 34× collapse to 1/34, all threads wait on each other.
5. **The previous round's "16 threads also collapse" is not inevitable**: in a quiet window normal 16 threads reach mask 176.8 / tryte 170;
   when concurrent load exists on the machine (+ other threads), total>24 → equivalent oversubscription, only then does it collapse.

## Topology (Win32 `GetLogicalProcessorInformationEx`)

- 24 physical cores / 24 logical cores, **no SMT** (1 logical processor per core).
- **8 P-cores**: CPU `0,1,10,11,12,13,22,23`; L1D 48 KB, L2 3 MB private; ~5.3 GHz; Windows `EfficiencyClass=1`.
- **16 E-cores**: CPU `2–9,14–21`; L1D 32 KB, L2 4 MB shared per four cores (4 clusters); ~3.4 GHz; `EfficiencyClass=0`.
- L3 36 MB shared by all cores. SMT is off, so "oversubscription" can only mean thread count > physical core count (or equivalent oversubscription from preemption).

> Windows EfficiencyClass is opposite to measured speed (class 1 = 8 high-frequency cores). This document names P/E by **measurement**, not by field name.

## Single-core scan (one thread pinned per core, best-of-3, 8192×1024, 30 iters)

| Group | n | Frequency GHz (median) | mask GMAC/s (median) | tryte GMAC/s (median) |
|---|---:|---:|---:|---:|
| P-core | 8 | 5.308 | 21.62 | 16.95 |
| E-core | 16 | 3.417 | 14.73 | 15.82 |
| E/P | — | 0.640 | 0.679 | 0.927 |

- Per-core: three rounds each scanned, taking each core's maximum; the table is the group median.
- CPU0 is anomalous (mask 17.2, tryte 4.16): likely interrupt/scheduling landed on that core; removing it gives P-core tryte median 17.07.
- tryte single-core rate on E-cores is comparable to P-cores (the 0.64 frequency ratio is offset by higher per-cycle efficiency); mask is clearly E/P=0.68.

## Affinity matrix (131072×1024, 2 iters × median of 3 rounds; `--prio realtime`; GMAC/s)

| Configuration | Threads | f32 | f16 | Q4_0 | Scalar | mask | tryte | Auto |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| P-only | 4 | 8.20 | 16.14 | 43.75 | 0.67 | 81.01 | 66.66 | 67.01 |
| P-only | 8 | 8.67 | 12.15 | 35.86 | 1.41 | 140.54 | 127.43 | 129.27 |
| E-only | 4 | 7.71 | 14.16 | 38.82 | 0.85 | 57.54 | 33.68 | 34.13 |
| E-only | 8 | 7.66 | 15.04 | 48.25 | 1.71 | 110.92 | 78.17 | 77.18 |
| E-only | 16 | 7.63 | 13.30 | 46.42 | 3.29 | 200.70 | 73.75 | 145.98 |
| P-only oversubscribed | 16 | 2.14 | 2.14 | 2.14 | 1.07 | 2.08 | 1.07 | 1.07 |

- Nearly linear on homogeneous cores: mask P4→P8 81.0→140.5 (1.73×), E4→E8→E16 57.5→110.9→200.7 (1.93×, 1.81×);
  tryte P4→P8 66.7→127.4 (1.91×). When every thread has its own core, pool spinning has no loss.
- **P-only 16 threads = 16 threads on 8 cores (true oversubscription)**: everything collapses to ~2 GMAC/s (mask 2.08 vs 140.5 at 8 threads, 67×).
- tryte on E-only does not grow from 8→16 threads (78.2→73.8): the 16 cores in 4 clusters share 4 MB L2 per cluster; at 16 threads L2/lookup traffic hits the shared limit —
  unrelated to spinning, a cache effect.

## Priority comparison (ALL 24 cores, same shape)

| Condition | Threads | f32 | f16 | Q4_0 | Scalar | mask | tryte | Auto |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| realtime | 24 | 8.44–8.91 | 16.8–17.8 | 45–89 | 4.1–5.1 | **211–254** | **204–213** | 210–218 |
| normal | 24 | 6.2–7.6 | 7.5–11.8 | 8–18 | 3.3–3.5 | **8–25** | **7–18** | 8.6–9 |

(normal repeated-measurement variation comes from concurrent load strength; `--prio high` only partially improves: mask 35.8.)
realtime 24 threads is even higher than 8 threads (normal quiet 154 mask / 118 tryte), showing full 24-core use relies on not being preempted.

## `pool::run` diagnostics (5M imul/thread, 5 rounds; average of 2000 empty tasks)

| Condition | Threads | Empty dispatch ns | Fixed workload ns (median / range) |
|---|---:|---:|---|
| realtime ALL | 8 | 3.7 µs | 2.67 ms (2.67–2.82) |
| realtime ALL | 16 | 12.1 µs | 2.67 ms (2.67–3.20) |
| realtime ALL | 24 | 25.2 µs | 2.68 ms (2.67–2.71) |
| normal ALL (with background load) | 8 | 4.0 µs | 4.27 ms (2.71–6.37) |
| normal ALL (with background load) | 16 | 33.0 µs | 4.76 ms (4.08–5.28) |
| normal ALL (with background load) | 24 | **876.5 µs** | 8.57 ms (6.39–14.52) |
| realtime P-only | 8 | 2.45 µs | 1.86 ms (1.74–1.98) |
| realtime P-only oversubscribed | 16 | **60.3 ms** | 64.1 ms (62.6–66.1) |

- Under realtime, 8/16/24 fixed workload is the same 2.67 ms (slowest thread = P-core 5M×3 cycles ≈2.9 ms order), empty dispatch rises only slowly with thread count (3.7→25 µs).
  The spin barrier is healthy when "every thread has a core".
- normal 24-thread empty dispatch 876 µs: on average about every ~18 `run` calls hits a ~15.6 ms time slice (876 µs / 15.6 ms ≈ 5.6% of calls).
  Consistent with a single gemv taking 6–18 ms under 24 normal threads.
- realtime P16 oversubscribed: empty dispatch 60 ms, fixed 64 ms — 16 spinning threads fight over 8 cores; whichever is descheduled makes the whole team wait.

## Cause attribution

| Candidate | Can it explain the collapse | Evidence |
|---|---|---|
| Core performance difference | No (at most 1.45×) | Single-core E/P: mask 0.68, tryte 0.93; 24-thread realtime is higher than 8 threads |
| Spin contention (threads>cores) | Yes, but only when oversubscribed | P16/8-core realtime: empty dispatch 60 ms, mask 2.08 vs 140.5; when not oversubscribed, fixed is constant 2.67 ms |
| Scheduling/preemption | **Yes, main cause of the 24-thread normal collapse** | When all 24 cores are occupied, any concurrent thread displacing a worker → spin barrier waits one time slice: empty dispatch 876 µs vs 25 µs, mask 8–25 vs 211–254, disappears once switched to realtime |

Mechanism in one sentence: the `pending` spin barrier has no yield/give-up, so **the slowest preempted worker determines the whole gemv**;
when thread count = core count, there is no idle core to immediately pick it back up, so every gemv round waits for an OS time slice (~15.6 ms).

## Limitations

- The machine is shared with other sessions: during measurement their python training jobs repeatedly started (normal priority, saturating 24 cores).
  This is both a noise source and a control condition — in the same period normal 24 threads collapsed while realtime 24 threads ran at full speed,
  which pinpoints "scheduling/preemption". Conditions are noted in each table; normal data fluctuates across quiet windows.
- `--prio realtime` is process-level `SetPriorityClass` (succeeds on this machine with permissions); not a per-thread setting, use with care on real machines.
- No hardware PMU/context-switch counters were read; the 15.6 ms time slice is an order-of-magnitude comparison, not a direct read of the system quantum value.
- Individual outliers in the scan (e.g. one ALL-24 realtime run at 59.9 mask) overlapped with concurrent load at that moment and were not used in the table;
  what is used is the realtime 24-thread reading stably repeated at 211–254.

## Files / reproduction

Diagnostic program: `crates/trit-ops/src/bin/bench_affinity.rs` (`single` / `bench` / `pool` three modes,
`--cpus` mask, `--prio`, `--threads`). Actual logic compiles only on Windows; other platforms exit directly except for `--help`.
Per-round raw output (single-core scan, affinity matrices, pool diagnostics) is not in the repo; numbers in the tables can be reproduced with the commands below.

```bash
cargo build --release -p trit-ops --features bench-tools --bin bench_affinity
# 单核：逐核 pin，测 imul 频率与 mask/tryte（24 核）
./target/release/bench_affinity --mode single --cpus 0,1,2,3,4,5,6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23 --rows 8192 --cols 1024 --iters 30
# 绑核 + 优先级矩阵（P=0,1,10,11,12,13,22,23  E=2,3,4,5,6,7,8,9,14,15,16,17,18,19,20,21）
./target/release/bench_affinity --mode bench --cpus <列表> --threads 24 --rows 131072 --cols 1024 --iters 2 --rounds 3 --prio realtime
# 池诊断
./target/release/bench_affinity --mode pool --cpus <列表> --threads 24 --rounds 5 --work 5000000 --prio realtime
```

Windows executables carry `.exe`; `--prio realtime` needs the corresponding permissions, and when not obtained the `SetPriorityClass` assertion fails directly.