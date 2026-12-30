### Fixed（trit-mdd：混合基数打包的二值槽位保护；全局编号与域大小口径修正）

`Packing::to_index` / `Packing::from_index` 原先直接走 `trit_eval::assignment_index` /
`decode_assignment` 那套**纯三进制**编号，绕过了 `Level::encode` / `Level::decode` 的
二值保护：

- `assignment_count()` 无条件返回 `3^n`，但有二值槽位时真实域是 `2^b · 3^(n-b)`；
- `from_index()` 在二值位上解出 `Unknown`——那是该位**装不进去**的取值；
  `to_index()` 同样接受 `[Unknown, False]`，而 `encode` 自己会拒绝它。

最小反例（`names = ["a","b"]`、`binary = [true, false]`、`group = 1`）：
`assignment_count()` 给 `9`（真实 `6`）；`from_index(2)` 给 `[Unknown, False]`；
`to_index([Unknown, False])` 给 `Some(2)`。

这不是数值问题而是**证书健全性**问题：`crates/trit-mdd/src/lib.rs` 把
`assignment_count()` 直接写进 `TableCert.points`，二值打包下会虚高（`9` vs `6`），
于是「已检查 `points` 个点」的证书声称覆盖了域外赋值。

修复：全局编号改成**层 0 最低位的混合基数**，与 `Level::encode` / `Level::decode`
同一套编码（`Ternary::index`：`False = 0`、`Unknown = 1`、`True = 2`）；
`assignment_count` 改成各层基数连乘。全三值时这套编号与纯三进制**逐位相同**
（层基数都是 3），既有行为不变。

配套：`crates/trit-mdd/src/domain.rs` 拆成 `domain/mod.rs` + `domain/global.rs`
（`global.rs` 放全局编号三个函数；`mod.rs` 因此从 370 收到 350 行，过模块预算棘轮）。
`to_index` / `from_index` / `assignment_count` 全仓零调用者，改动面可控。

Lean 侧新增 `lean/TritFormal/Spec/TritMDDPackSpec.lean`（规格层）与
`lean/TritFormal/TritMDDPackRefines.lean`（证明层）：二值位装不进 `Unknown`
（`binary_digit_unknown` / `legal_of_digit` / `valueOf_binary_not_unknown`）、槽位编号
单射（`digit_injective` / `ternary_index_inj`）、**域大小是各槽位基数之积而非 `3^n`**
（`levelRadix_all_ternary` 给全三值时的 `3^n`，`levelRadix_binary_lt` 给含二值位时
严格小于 `3^(n+1)`）。

`.github/lean-scope.txt` 纳入 `crates/trit-mdd/src/domain/**` 与 `src/mdd.rs`；
`.github/lean-crates.txt` 里 `trit-mdd` 从 `none` 改为 `proven`；其余 12 个 trit-mdd
模块（`cert` / `expr` / `expr2` / `gf2` / `intexpr` / `modpoly` / `multipoly` /
`ratfunc` / `residue` / `table` / `term` / `witness`）登记进 `lean-pending.txt`——它们
尚无 Lean 模型，改动只跑向量对齐。

**边界**：`Ternary.index`（`Unknown = 1`）与 `trit_eval::assignment_index`
（`Unknown = 2`）是**两套编码**，`Packing` 内部一律用前者，不能与后者混用；
`Packing` 的层切分（`group`）与变量名查表未建模。

Rust 锚点：`crates/trit-mdd/tests/packing_domain.rs` 7 条——二值域大小是 `2^b·3^(n-b)`
而不是 `3^n`、`from_index` 在二值位永不给 `Unknown`、`to_index` 拒绝二值位上的
`Unknown`、往返成立、枚举恰好覆盖全部合法赋值且不重复、全三值时编号与逐位编码
一致、分组方式不改变合法域大小。

门禁：`lake build` 752 jobs；`lean_axioms.py` 386 文件 / 0 sorry / 0 axiom /
native_decide 22/22；`lean_engine_matrix.py --verify` 49 项 0 pending；
`module_budget.py` debt=0（4294 文件）；`lean_scope.py --verify` 139/139 + 12 条未证明面；
`cargo test --workspace` 全绿。
