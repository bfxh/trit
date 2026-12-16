### Added（Lean IR：常量折叠保语义）

`IrSemantics.lean` 证的是「编译不改语义」，编译的仍是原树。这一件先折常量再编译：
`IrFold.fold alg` 自底向上把「孩子全为常量」的节点折成常量，`and` / `or` / `xor` / `implies` /
`equiv` 按传入代数取真值表（k3、l3、b3 不同表，不能共用一套），然后证：

- `evalExpr_fold`：`evalExpr alg assign (fold alg e) = evalExpr alg assign e`；
- `compile_fold_correct`：折叠后再编译，根节点的值仍等于原表达式。

`enc` 与 `code` 互逆（`enc_code`），把三值真值落回 `const` 的 `0/1/2` 编码；`foldNot` / `foldBin`
各自保语义（`evalExpr_foldNot` / `evalExpr_foldBin`），主定理对 `e` 归纳。折叠只做「孩子全为
常量」的节点，不重排、不化简代数律——那属于 CSE 与规范化，不在这一件里。

反证：把 `bin` 的两个孩子交换（`foldBin op (fold b) (fold a)`）⇒ 两条 helper 引理全过，
主定理 `bin` 分支证不出（`lake env lean` 报 unsolved goals）——折叠的朝向不是随便写的。

`lake build` 152 job 全绿；`lean_axioms` 80 文件、sorry/admit 0、axiom 0；`lean_scope --verify`
29 条 pattern 与 6 条未证明面全命中；`prove_align.py` 40 份逐字一致。
