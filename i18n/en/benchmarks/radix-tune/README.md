# radix-tune

Two radix parameters swept over the current machine's cache hierarchy, plus distribution-shape and sparse/compressed trie comparisons:

- `sort`: u32 LSD radix sort (uniform random), taking `1..=16` bits per pass, compared with
  `slice::sort_unstable()`;
- `trie`: fixed-fanout trie over 32-bit keys, `k=1..=8` bits per level (branching factor `2..=256`),
  measuring reachable node count, node-pool bytes, build time, and 50%-hit probe query time;
- `dist`: sort sweep over skewed/duplicate/ordered distributions (`uniform` / `few16` / `hot80` /
  `sorted` / `reverse` / `equal`), sizes 16K–64M;
- `sparse`: the same key set compared in one run across dense k=4, dense k=8, ART (Node4/Node16 path compression),
  and Patricia (crit-bit path compression): node count, bytes per key, build and query time;
- `all`: run `sort` / `trie` / `dist` / `sparse` in sequence.

Standalone small package (`[workspace]`, not merged into the main workspace, not in main CI), depends only on `trit-bench`.
Full readings, methodology, and limits are in `docs/research/RADIX-TUNING.md`.

```bash
cargo test --release --manifest-path benchmarks/radix-tune/Cargo.toml
taskset -c 0 cargo run --release --manifest-path benchmarks/radix-tune/Cargo.toml -- sort
taskset -c 0 cargo run --release --manifest-path benchmarks/radix-tune/Cargo.toml -- trie
taskset -c 0 cargo run --release --manifest-path benchmarks/radix-tune/Cargo.toml -- dist
taskset -c 0 cargo run --release --manifest-path benchmarks/radix-tune/Cargo.toml -- sparse
# 单点复测（可选参数：N 与分布名）：
taskset -c 0 cargo run --release --manifest-path benchmarks/radix-tune/Cargo.toml -- sort 16777216
taskset -c 0 cargo run --release --manifest-path benchmarks/radix-tune/Cargo.toml -- trie 16384
taskset -c 0 cargo run --release --manifest-path benchmarks/radix-tune/Cargo.toml -- dist 16384 hot80
taskset -c 0 cargo run --release --manifest-path benchmarks/radix-tune/Cargo.toml -- sparse 1048576
```

Methodology: each cell takes the median over multiple rounds (round count decreases with N); sort timing includes only histogram, prefix sum, and permutation, with input copying
outside the timer; generating/presorting distribution inputs is also outside the timer. Trie build timing includes node-pool allocation/zeroing and insertion,
query timing is N hit keys + N non-key probes; sparse comparison `bytes`/`nodes` count actual used node-pool
length (excluding `Vec` reserved capacity and allocator headers), and ART includes old Node4 slots left over after promotion.