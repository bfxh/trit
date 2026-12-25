# radix-tune

当前机器缓存层级上的两个进制参数扫参：

- `sort`：u32 LSD 基数排序，每趟取 `1..=16` bit，对照 `slice::sort_unstable()`；
- `trie`：32 位键的固定扇出 trie，每层 `k=1..=8` bit（分支因子 `2..=256`），
  读可达节点数、节点池字节、建树耗时与 50% 命中探针查询耗时。

独立小包（`[workspace]`，不并入主 workspace、不进主 CI），只依赖 `trit-bench`。
完整读数、口径与边界见 `docs/research/RADIX-TUNING.md`。

```bash
cargo test --release --manifest-path benchmarks/radix-tune/Cargo.toml
taskset -c 0 cargo run --release --manifest-path benchmarks/radix-tune/Cargo.toml -- sort
taskset -c 0 cargo run --release --manifest-path benchmarks/radix-tune/Cargo.toml -- trie
# 单点复测（可选第二个参数）：
taskset -c 0 cargo run --release --manifest-path benchmarks/radix-tune/Cargo.toml -- sort 16777216
taskset -c 0 cargo run --release --manifest-path benchmarks/radix-tune/Cargo.toml -- trie 16384
```

口径：每格取多轮中位数（轮数随 N 递减）；排序计时只含直方图、前缀和、重排，输入复制在
计时外；trie 建树计时含节点池分配/清零与插入，查询计时为 N 个命中键 + N 个非键探针。
