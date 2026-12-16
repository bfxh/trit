### Changed（trit-count：residue 的临时数组改成跨节点复用）

`residue` 每节点要十几块短命缓冲（CSR 出现表、计数器、trail、map、keep …），旧写法每次 `vec!` 一遍，
分配计入 `allocs/节点` 41.3（40 对）。这刀把它们挂到 `Counter` 上（`dpll/scratch.rs`）：

- `Scratch` 只增不减地保留容量，每次按需 `resize` 覆盖写；`occurrence` 的前缀和就地算，
  省掉旧版 `prefix_offsets` 的两次 `to_vec` 与 `pos_at` / `neg_at` 的额外克隆。
- 传播与残基构造拆成 `dpll/propagate.rs`（97 行）/ `dpll/residue.rs`（163 → 98 行）两段，
  各自守住模块预算；传播仍是一趟计数器扫描，结果逐位不变。

读数（匹配族交错 5 轮，`examples/matching_alloc_probe.rs` 与 `matching_family` 同一份例子）：
`allocs/节点` **41.3 → 20.2**（40 对），`µs/节点` **18.2 → 17.0（1.07×）**，8 对 6.6 → 5.5（1.20×），
八档中七档下降 5%～17%。节点 / 分支 / 组件 / 缓存命中四个计数逐位不变（40 对 1163 / 237 / 344 / 570-807），
`cnf_fuzz` 的 432 条穷举对拍不变。

试过并否掉：把残基排序挪到换号之前（比较器要现查 `assign` / `map`，实测 25.7~27.2 µs/节点，更慢）；
删掉残基排序（顺序是缓存键的一部分，节点数从 1163 变 1169，不可省）。
