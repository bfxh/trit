# tryte whole-table vs split-table staged comparison

## Conclusion

This experiment cannot prove "L1 miss is the main bottleneck of whole-table performance", nor "split tables squeezed into L1 will be faster".
Splitting significantly saves table building, but lookup is slower; whole-table full GEMV is faster at large row counts, while at small row counts and 8 threads splitting gains by reducing fixed overhead.
Retract the earlier strong conclusions "205 L1 misses per row", "L2 traffic dominates", "thereby overturning other versions' SCORECARD".
No L1D hardware counters obtained; locality control cannot be converted into miss counts or wait-cycle fraction.

## Version, data and method

- Measurement date: 2026-12-17 (local); start UTC time `2026-12-16T17:35:42Z`.
- CPU: Intel Core Ultra 7 270K Plus, 24 logical cores, AVX2; no P/E core pinning this time.
- Code under test trit commit: `5d5ac01bf88ae45a95989512f22dd5080a1826bb`.
- rustc: 1.100.1, `x86_64-pc-windows-gnu`, release opt-level=3, thin LTO.
- Raw per-round data: 38 independent process experiments, 3724 staged timings, 190 correctness records (5 per process). Per-round CSV not in repo per public-tree privacy gate (new `.csv` turns red), 34-config summary in appendix at end, recomputable via `bench_tryte`.
- Environment: `wpr -pmcsources` lists only generic sources Timer / TotalCycles / CacheMisses / LLC etc., did not expose a clear L1D miss source.

Measurements originally ran in a separate Rust package. This repo's `bench_tryte` keeps the same fixture, seven measurement paths, timing intervals and bidirectional order, adds strict CLI argument checks and unit tests, does not change operators or thread pool.
Each table's median is the average of the two middle numbers of 14 rounds (28 rounds after merging repeated config); this repo entry's median output uses the same caliber.

### Measurement boundaries

1. Whole-table `build_tables` and split-table `build_tables_split` timed directly, returned slices kept written via `black_box`; includes allocation, building, freeing, does not use the "full minus lookup" difference method.
2. Lookup reuses prebuilt tables; full GEMV explicitly calls `gemv` / `gemv_split_map`, does not use row-count auto kernel selection.
3. Also measures split-table `%9` / `/9` lookup, distinguishing the gain of mapped indexing.
4. Each thread count, shape and weight mode is a separate process, because the global thread pool is initialized by `OnceLock`.
5. Seven paths each run 14 rounds, first seven forward, last seven reverse rotation, evenly covering positions; each timing batch pre-warmed once.
6. Each batch calibrates iteration count toward 20 ms, actual median 20.00 ms, range 1.84–75.75 ms; 223/3724 batches shorter than 5 ms, mostly table building, cannot treat small ratio changes as precise causal quantities.
7. Before each correctness call output filled with NaN, five output paths compared with scalar reference; max absolute error `4.005e-5`, split-table map/division results bit-identical.

## 8192×1024 staged results

Random ternary weights, unit µs/call, each stage independently measured 14-round median, using the last process re-measurement.

| Threads | Stage | Whole table | Split-table map | Split/whole |
|---:|---|---:|---:|---:|
| 1 | Build table | 9.64 | 1.66 | 0.17 |
| 1 | Prebuilt-table lookup | 479.94 | 1077.43 | 2.25 |
| 1 | Full GEMV | 491.66 | 1079.58 | 2.20 |
| 8 | Build table | 26.31 | 4.91 | 0.19 |
| 8 | Prebuilt-table lookup | 69.96 | 163.58 | 2.34 |
| 8 | Full GEMV | 95.48 | 162.00 | 1.70 |

First scan's 1-thread lookup 529.71/1231.75 µs, full 540.59/1235.44 µs; 8-thread lookup 79.20/163.06 µs, full 108.47/173.52 µs.
Two experiments 28 rounds per thread count: split table build wins 28/28, whole-table lookup wins 28/28, whole-table full GEMV wins 28/28.
Staged cache and allocation states differ, medians summing need not equal full GEMV median.

Last re-measurement split-table division lookup 1248.84 µs (1 thread)/186.72 µs (8 threads); division/map time ratio 1.14–1.16.
Map still clearly slower than whole table, cannot attribute split gap only to division.

## Locality control

Keeping same activations, size, encoding and lookup loop, repeat first row's random weights to all rows, reducing table access diversity.
These kernels have no zero-value skip logic; repeated input may still affect other data-dependent microarchitectural behavior, not a single-variable PMU experiment.

| cols=1024 | Allocation B | Distinct 64B table lines touched by random input | Distinct 64B table lines touched by repeated input |
|---|---:|---:|---:|
| Whole table | 199260 | 198656 B | 13056 B |
| Split table | 29520 | 29504 B | 22272 B |

These are distinct table address lines covered by the whole input, **not miss counts**, excluding matrix, output, mapping table and per-core resident state.
Full GEMV with repeated input still builds full tables, so locality evaluated with prebuilt-table lookup.

| Experiment order | 1-thread whole-table random/repeated µs | Ratio | 8-thread whole-table random/repeated µs | Ratio |
|---|---|---|---:|---|---:|
| Random first then repeated | 529.71/515.25 | 1.03 | 79.20/70.56 | 1.12 |
| Repeated first then random | 479.94/430.38 | 1.12 | 69.96/67.84 | 1.03 |

When working set shrinks significantly, whole-table lookup speeds up only ~3%–12%; magnitude differs across the two orders, includes scheduling/frequency fluctuation, cannot be taken as L1 miss time fraction.
Split-table change within a few percentage points, did not overtake whole table due to small working set.

## Table size scan

Fixed rows=8192, random input, 1 thread; unit ns/group/row, avoiding total-time growth from column count itself.

| cols | Whole table B | Split table B | Whole-table lookup | Split-map lookup |
|---:|---:|---:|---:|---:|
| 128 | 25272 | 3744 | 0.1477 | 0.3914 |
| 240 | 46656 | 6912 | 0.1846 | 0.4905 |
| 256 | 50544 | 7488 | 0.1874 | 0.5006 |
| 512 | 100116 | 14832 | 0.2392 | 0.6165 |
| 1536 | 299376 | 44352 | 0.3500 | 0.7835 |

cols=240→256 around the 48 KiB allocation threshold has no obvious jump, whole table is also faster when tables are small.
Not core-pinned and matrix traffic not isolated, P/E core L1 capacities also differ, cannot rule out L1 miss from this curve.

## Row count scan

cols=1024, random input, 8 threads, full GEMV unit µs.

| rows | Whole table | Split-table map | Split/whole |
|---:|---:|---:|---:|
| 192 | 27.43 | 12.34 | 0.45 |
| 576 | 30.40 | 18.20 | 0.60 |
| 1024 | 35.29 | 29.11 | 0.83 |
| 2048 | 43.39 | 48.29 | 1.11 |
| 8192, last re-measurement | 95.48 | 162.00 | 1.70 |
| 131072 | 1149.19 | 2411.61 | 2.10 |

Split's small-row gain comes from saving table build, lookup itself still slower; local crossover between 1024–2048 rows, direction consistent with existing 2048-row threshold, not a cross-machine unified threshold.
Single-thread whole-table full GEMV faster in all rows≥192 scans this time, smaller rows not systematically scanned.

## L1 hypothesis and limitations

Split table changes each group from one load/accumulate to two, plus mapping handling, measurements fit the explanation "extra loop cost offsets cache gain" better; without PMU cannot further diagnose instruction or dependency-chain bottleneck.
`wpr -pmcsources` did not expose a clear L1D miss source, no system-level recording, profiler or driver installed this time, nor generic CacheMisses treated as L1D.
To directly confirm L1 miss fraction and wait cycles, need a tool that can read this CPU's L1D PMU events and sample pinned separately on P/E cores.

Encoded size also cannot be confused with total memory traffic: tryte packs by whole row, cols=1024 is `205/1024 = 0.200195 B/权重`, not 0.203 B; this value excludes activations, table building or lookup traffic.
This time only compares existing implementations, does not modify operators, thread pool or auto kernel-selection threshold, nor can it overturn SCORECARD results produced by another commit.

## Appendix: 34-config summary (µs/call, median)

`建表整/拆` is whole-table and split-table map table build; `查表拆(映射)` uses 243→36 mapping, `查表拆(除法)` uses `%9`/`/9`.
`n` is sample count: repeated config (same row repeated) two experiments merged into 28, rest 14.

| rows | cols | thr | Weights | Build whole/split | Lookup whole | Lookup split(map) | Lookup split(division) | Full whole | Full split | n |
|---:|---:|---:|---|---:|---:|---:|---:|---:|---:|---:|
| 8192 | 128 | 1 | random | 1.039 / 0.537 | 31.45 | 83.37 | 143.4 | 32.72 | 84.21 | 14 |
| 8192 | 128 | 1 | repeated | 1.082 / 0.549 | 31.64 | 84.85 | 145.9 | 32.85 | 85.61 | 14 |
| 8192 | 240 | 1 | random | 1.850 / 0.936 | 72.60 | 192.9 | 286.6 | 74.10 | 193.8 | 14 |
| 8192 | 240 | 1 | repeated | 1.846 / 0.935 | 61.20 | 193.0 | 278.9 | 63.19 | 193.7 | 14 |
| 8192 | 256 | 1 | random | 2.005 / 1.010 | 79.84 | 213.2 | 302.9 | 81.83 | 214.2 | 14 |
| 8192 | 256 | 1 | repeated | 2.042 / 1.029 | 68.95 | 216.4 | 307.3 | 71.05 | 217.5 | 14 |
| 8192 | 512 | 1 | random | 8.314 / 1.941 | 201.8 | 520.2 | 642.4 | 215.3 | 521.1 | 14 |
| 8192 | 512 | 1 | repeated | 8.039 / 1.940 | 178.0 | 521.4 | 642.2 | 188.8 | 523.5 | 14 |
| 192 | 1024 | 1 | random | 8.360 / 1.724 | 11.12 | 25.02 | 28.90 | 19.29 | 27.38 | 14 |
| 576 | 1024 | 1 | random | 8.338 / 1.625 | 33.00 | 75.18 | 86.16 | 41.65 | 76.74 | 14 |
| 1024 | 1024 | 1 | random | 9.338 / 1.624 | 58.20 | 133.2 | 153.3 | 69.15 | 135.2 | 14 |
| 2048 | 1024 | 1 | random | 10.73 / 1.639 | 119.3 | 267.9 | 307.4 | 129.4 | 270.9 | 14 |
| 8192 | 1024 | 1 | random | 9.706 / 1.719 | 527.5 | 1184.7 | 1361.0 | 525.2 | 1168.9 | 28 |
| 8192 | 1024 | 1 | repeated | 10.64 / 2.676 | 456.0 | 1204.4 | 1366.5 | 474.3 | 1171.1 | 28 |
| 131072 | 1024 | 1 | random | 13.07 / 1.687 | 7913.0 | 17481.0 | 20068.0 | 7778.8 | 17438.2 | 14 |
| 8192 | 1536 | 1 | random | 17.66 / 5.797 | 883.2 | 1976.9 | 2184.5 | 910.5 | 1992.0 | 14 |
| 8192 | 1536 | 1 | repeated | 18.18 / 5.806 | 882.1 | 1987.2 | 2192.1 | 898.8 | 2002.6 | 14 |
| 8192 | 128 | 8 | random | 1.051 / 0.544 | 8.270 | 15.20 | 23.04 | 12.30 | 15.96 | 14 |
| 8192 | 128 | 8 | repeated | 1.036 / 0.534 | 7.824 | 14.79 | 22.78 | 10.21 | 15.50 | 14 |
| 8192 | 240 | 8 | random | 5.950 / 4.031 | 12.24 | 27.51 | 38.19 | 20.53 | 31.77 | 14 |
| 8192 | 240 | 8 | repeated | 5.979 / 4.069 | 10.87 | 27.62 | 38.71 | 17.03 | 32.75 | 14 |
| 8192 | 256 | 8 | random | 7.091 / 5.334 | 14.29 | 31.21 | 42.61 | 23.88 | 36.29 | 14 |
| 8192 | 256 | 8 | repeated | 7.506 / 5.474 | 12.77 | 30.98 | 42.60 | 20.48 | 37.14 | 14 |
| 8192 | 512 | 8 | random | 14.51 / 6.013 | 38.64 | 70.17 | 86.41 | 52.58 | 76.69 | 14 |
| 8192 | 512 | 8 | repeated | 12.95 / 5.925 | 26.66 | 70.46 | 86.58 | 39.79 | 76.67 | 14 |
| 192 | 1024 | 8 | random | 25.21 / 5.569 | 3.824 | 5.806 | 6.349 | 27.43 | 12.34 | 14 |
| 576 | 1024 | 8 | random | 24.30 / 5.479 | 7.041 | 12.72 | 14.77 | 30.40 | 18.20 | 14 |
| 1024 | 1024 | 8 | random | 26.38 / 5.844 | 11.17 | 22.11 | 25.69 | 35.29 | 29.11 | 14 |
| 2048 | 1024 | 8 | random | 22.97 / 5.053 | 19.38 | 42.70 | 49.12 | 43.39 | 48.29 | 14 |
| 8192 | 1024 | 8 | random | 24.46 / 5.541 | 74.11 | 163.3 | 190.6 | 99.36 | 171.4 | 28 |
| 8192 | 1024 | 8 | repeated | 26.44 / 5.794 | 69.87 | 164.6 | 187.1 | 92.45 | 170.2 | 28 |
| 131072 | 1024 | 8 | random | 28.73 / 5.828 | 1152.4 | 2425.7 | 2792.6 | 1149.2 | 2411.6 | 14 |
| 8192 | 1536 | 8 | random | 33.64 / 6.225 | 116.7 | 262.3 | 282.1 | 154.5 | 262.5 | 14 |
| 8192 | 1536 | 8 | repeated | 33.21 / 6.242 | 111.2 | 256.1 | 275.6 | 137.9 | 251.6 | 14 |

## Reproduce

```bash
cargo build --release -p trit-ops --features bench-tools --bin bench_tryte --config 'profile.release.lto="thin"'
./target/release/bench_tryte --rows 8192 --cols 1024 --threads 8 --rounds 14 --batch-ms 20 --weights random
./target/release/bench_tryte --rows 8192 --cols 1024 --threads 8 --rounds 14 --batch-ms 20 --weights repeated
cargo test -p trit-ops --features bench-tools --bin bench_tryte
```

Windows executables carry `.exe`; if an external target is set, use the binary Cargo output points to.
Scanned cols 128/240/256/512/1024/1536, rows 192/576/1024/2048/8192/131072, threads 1/8, each config run separately, do not run performance measurements concurrently.
Raw output contains `#` metadata and per-process CSV headers; parsing should read only timing rows starting with a digit, and preserve process boundaries pairing rounds.