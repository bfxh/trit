### Formal（Lean 锚点：UNSAT 证书检查器语义）

- 新增 `lean/TritFormal/DratCert.lean`（零 Mathlib，`TritFormal.lean` 引入）：
  建模 `trit-sat` 的 `cert.rs` 检查规则——`Lit` / `Clause` / `Cnf` 完整赋值语义、
  部分赋值下的 `Propagates` 单位传播、`RupRefutes`（重言式或 `¬C` 种子传播到冲突）、
  `Cnf.RatOk`（非空子句主元消解子句全满足 RUP）、按 `same_clause` 顺序无关比较的
  `removeClause` 与逐条镜像 `verify_drat` 接受分支的 `CheckOK`（含初始/末尾根层冲突、
  空子句提前接受、重言式、RUP/RAT 添加与删除）。
- 主定理：`rupRefutes_sound`（RUP ⇒ `Cnf.Entails`）、`sat_cons_of_rat`（RAT 保
  可满足性）、`checkOK_sound`（检查器接受 ⇒ 活跃 CNF 不可满足）；
  `proofTriple_DratCert_negative` 证 `∃ p, ¬ Cnf.RatOk [[p]] [p.neg]`。
- Rust 锚点：`crates/trit-sat/tests/lean_unsat_anchor.rs` 对拍 `verify_drat` 的
  RUP/RAT/删除/重言式统计、根层冲突与初始空子句（含带后续步骤的初始提前接受）、
  可满足 CNF 拒绝空子句、顺序无关删除的活跃子句数、RAT 负例与篡改 CNF 拒绝。
- 证明域登记：`.github/lean-scope.txt` 纳入 `crates/trit-sat/src/cert.rs` 与
  `crates/trit-ir/src/oracle.rs`；`.github/lean-pending.txt` 移出
  `crates/trit-ir/src/oracle.rs`、登记 `trit-sat` 入库入口未建模的
  `encoder.rs` / `symbolic.rs`；`.github/lean-crates.txt` 将 `trit-sat` 标为 `proven`。
- `lean/README.md` §6.30 记录定理、锚点与边界：模型层，不建模 DRAT 文本解析、
  CNF 初始化归一化（重复文字去重与初始重言式丢弃）、`i32` / 变量越界检查、预算、
  哈希出现表与队列优化 `rup_conflict`，不声称 Rust 代码级 refinement。
