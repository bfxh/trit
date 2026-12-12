### Added（Lean IR：编译保语义的第一条定理）

`trit ir` 的节点表此前只有「对拍」：`IrCert.lean` 从证书文本独立重算、与 Rust 检查器逐字比，
证明的是两套实现算得一样，不证明「树形表达式编译成节点表时语义没变」。

`lean/TritFormal/IrSemantics.lean` 补上后者：

- `Expr`（`const` / `var` / `not` / `bin`）与 `evalExpr`，叶子走 `enc` / `IrCert.nth?`，算子走
  `IrCert.evalOp`，不引入第二套语义；
- `compileFrom base` 从「已有 `base` 个节点」处编译，返回追加表与**绝对**根下标；
  `not` 的根是 `base + na.length`，`bin` 的右子树从 `base + na.length` 起编译、根是
  `base + na.length + nb.length`，因此不需要任何相对下标偏移；
- `compileFrom_correct`：对任意代数、任意赋值、任意已有前缀 `done`，
  `(run alg assign (compileFrom done.length e).1 done).getD (compileFrom done.length e).2`
  恒等于 `evalExpr alg assign e`；`compile_correct` 是 `done = []` 的特例。

结构引理：`run_length`、`run_append`、`getD_append_singleton`、`getD_append_of_lt`、
`nth?_getD_eq`（桥 `IrCert.nth?` 与 `List.getD`）、`getD_run_mono`（右子树求值后前缀内下标
仍读前缀）、`compileFrom_bounds`（根下标落在自己表内）。

反证：把 `bin` 的根下标从 `base + na.length + nb.length` 改成 `ra`，文件仍能通过语法检查，
但 `compileFrom_correct` 在 `nth?` 主元处证不出（`lake env lean` 报 rewrite 失败）——定理不是空壳。

`lake build` 150 个 job 全绿；`lean_axioms` 79 文件、sorry/admit 0、axiom 0；`lean_scope --verify`
29 条 pattern 与 6 条未证明面全命中。

