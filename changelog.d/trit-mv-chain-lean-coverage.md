### Added（trit-mv：有限 Łukasiewicz 链的 t-norm 与伴随律首次有 Lean 覆盖）

`trit-mv` 此前在 `.github/lean-crates.txt` 里标的是 `none`——**完全没有 Lean 覆盖**。
它是仓里少数「纯整数精确、无浮点、无副作用」的数学模块，很适合形式化。这一轮补上
最核心的那几条。

Lean 侧新增 `lean/TritFormal/Spec/MvChainSpec.lean`（规格层）与
`lean/TritFormal/MvChainRefines.lean`（证明层）：

- `luk_le` / `luk_gt`：Łukasiewicz t-norm 的两支（`x+y ≤ n` 取 0，`n < x+y` 取
  `x+y-n`）——把「取模类」收成两条引理，主定理就只剩 `rw` + `omega`
  （`Nat` 减法的截断语义不直接喂给 `omega`）；
- `lukasiewicz_assoc` / `minimum_assoc`：**t-norm 在有限链上结合**（`minimum_assoc`
  对任意 `x y z` 成立；`lukasiewicz_assoc` 需要 `x ≤ n` 与 `z ≤ n`；Rust 侧原有
  测试只穷举到 `n ≤ 6`）；
- `minimum_adjunction` / `lukasiewicz_adjunction`：**伴随律**
  `t(x,y) ≤ z ⟺ y ≤ R(x,z)`——MV 蕴含的定义性性质，也是 `residuum` 存在的
  唯一理由；
- `lukasiewicz_dual`：**对偶律** `t_conorm(x,y) = n - t(n-x, n-y)`，正是 Rust
  `Chain::t_conorm` 声称的性质；
- `drastic_le` / `drastic_mid` / `drastic_low`：**Drastic 的三分支**（`y = n` 取 `x`；
  否则 `x = n` 取 `y`；否则取 0）；
- `drastic_no_residuum`：**Drastic 没有 residuum**（不是左连续；零公理，`rfl`），
  对应 Rust 的 `MvError::NoResiduum`；
- `residuum_le` / `residuum_nonneg`：residuum 的取值落在链内且非负；
- `lukasiewicz_le` / `_nonneg` / `_top` / `_comm`：取值在链内、非负、单位元是链顶、
  交换律。

链内边界（Rust 的 `Chain::check`）：Lean 侧的定理带「输入在链内」的前提
（`x ≤ n` 等），对应 Rust 侧链外输入被 `Err` 拒绝。

Rust 锚点：`crates/trit-mv/tests/mv_chain_anchor.rs` 8 条——结合律、伴随律、对偶律
在 `n ≤ 20` 上的读数、Drastic 无 residuum、residuum 在链内、链外输入被拒。

`.github/lean-scope.txt` 纳入 `crates/trit-mv/src/lib.rs` 与新测试；
`.github/lean-crates.txt` 里 `trit-mv` 从 `none` 改为 `proven`。

**边界**：Drastic 与 NilpotentMinimum 的**结合律**尚未证——两者数学上都成立（Rust 侧
实测 n ≤ 12 零违例），但 Drastic 的分支要按「内层 tnorm 的三种取值」重组，三条分支
引理已就位、结合律的分支组织留给后续切片；`MAX_LEVELS` 上限、
`weak_and` / `weak_or` 与三值 Kleene 语义的一致性（`tests/kleene_parity.rs` 对拍）
也不在本模块范围内。

门禁：`lake build` 756 jobs；`lean_axioms.py` 388 文件 / 0 sorry / 0 axiom /
native_decide 22/22；`module_budget.py` debt=0；`god_object_surface` 7 passed；
`lean_scope.py --verify` 141/141 + 12 条未证明面；`cargo test --workspace` 全绿。
