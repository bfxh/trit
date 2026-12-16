### Refactor（分片算术收进 `pool/shard.rs`：不变量可断言、`usize::MAX` 不溢出）

- `par_rows_mut` 的 `chunk / start / end` 三行搬到 `pool/shard.rs::of(len, n, k)`，返回 `Range<usize>`；调用点从「先算三个数再 `for start..end`」变成 `for r in shard::of(len, n, k)`，`rows.rs` 反而少了两行。
- 乘法与加法改成饱和：`len = usize::MAX`、`n = 2` 时 `start + chunk` 正好是 `2^64`，原来在 debug 下 panic、release 下回绕成空段（最后一个线程分不到活）。
- 新增 `pool/shard_tests.rs` 两条用例：`len ∈ 0..=300 × n ∈ 1..=16` 全矩阵验证「段间首尾相接、并集正好 `0..len`」；另一条把 `usize::MAX` 的 `2^64` 边界钉死。
- 变异登记 +1（末尾不饱和），并把「分片用整除」那条的锚点跟着搬到 `shard.rs`。
- 新条目的过滤器是 lib 用例，声明 `target: lib` 只编库目标。
