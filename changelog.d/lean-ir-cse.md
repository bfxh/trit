### Added（Lean IR：CSE 保语义，M3.6 第三刀）

`compile` 后序展开，相同子树重复发射。`lean/TritFormal/IrCse.lean` 做 CSE：`go` 带一张
「表达式 → 根下标」的线性记忆表，命中就复用已发射节点，未命中才追加并登记。节点表仍是
`List Node`，下标引用本来就能表达共享，证书格式不动。

- `Sound` 不变量：每个登记项的下标落在表内，且 `run` 读出的值等于 `evalExpr`；
- `memo_go`：编完的表达式一定登记在结果状态的记忆表里；
- `memo_subset_go`：`go` 只追加节点、记忆表只增不减；
- `go_correct`：对表达式归纳，命中走不变量，未命中走 `sound_add`；`bin` 分支用
  `getD_run_mono` 把左子树的值带进右子树编译后的表，再拼父节点；
- `compileCse_correct`：从空表起步，根节点值等于 `evalExpr`；
- `compileCse_fold_correct`：先常量折叠再 CSE，仍与原表达式同值。

反证：把 `bin` 的记忆键写成 `bin op b a`（孩子写反）⇒ `memo_go` 的 `bin` 分支证不出；
语义上 `implies T F` 与 `implies F T` 会被并成同一个下标——记忆键不是随便写的。

`lake build` 154 job 全绿；`lean_axioms` 81 文件、sorry/admit 0、axiom 0；`lean_scope --verify`
29 条 pattern 与 6 条未证明面全命中；`prove_align.py` 40 份逐字一致。
