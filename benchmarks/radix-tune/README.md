# radix-tune

当前机器缓存层级上的两个进制参数扫参，外加分布形状与稀疏/压缩 trie 对照：

- `sort`：u32 LSD 基数排序（均匀随机），每趟取 `1..=16` bit，对照
  `slice::sort_unstable()`；
- `trie`：32 位键的固定扇出 trie，每层 `k=1..=8` bit（分支因子 `2..=256`），
  读可达节点数、节点池字节、建树耗时与 50% 命中探针查询耗时；
- `dist`：倾斜/重复/有序分布上的排序扫参（`uniform` / `few16` / `hot80` /
  `sorted` / `reverse` / `equal`），尺寸 16K–64M；
- `sparse`：同一组键同轮对照 dense k=4、dense k=8、ART（Node4/Node16 路径压缩）
  与 Patricia（crit-bit 路径压缩）的节点数、每键字节、建树与查询耗时；
- `all`：依次跑 `sort` / `trie` / `dist` / `sparse`。

独立小包（`[workspace]`，不并入主 workspace、不进主 CI），只依赖 `trit-bench`。
完整读数、口径与边界见 `docs/research/RADIX-TUNING.md`。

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

口径：每格取多轮中位数（轮数随 N 递减）；排序计时只含直方图、前缀和、重排，输入复制
在计时外；分布输入的生成/预排序也在计时外。trie 建树计时含节点池分配/清零与插入，
查询计时为 N 个命中键 + N 个非键探针；稀疏对照的 `bytes`/`nodes` 按节点池实际使用
长度计（不含 `Vec` 预留容量与分配器头），ART 包含提升后遗留的旧 Node4 槽。