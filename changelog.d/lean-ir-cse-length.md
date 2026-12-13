### Added（Lean IR：CSE 表不更长）

上一件证了 CSE 不改语义，但没说复用到底省不省节点。这一件把「省」量化：

- `IrSemantics.exprSize`：表达式树的节点数；
- `compileFrom_length` / `compile_length`：逐节点展开正好发射 `exprSize e` 个节点，与基址无关；
- `IrCse.go_length_le`：`go` 最多为每个树节点发射一个节点——命中记忆表不增长，未命中才 +1，
  `not` / `bin` 用子树的界相加；
- `compileCse_length_le`：`(compileCse e).1.length ≤ (compile e).1.length`。

反证：把 `addNode` 改成一次追加两个节点（多发射一个、语义不变）⇒ `addNode_root` 的
`getD_append_singleton` 立刻失配（`p ++ [x]` 的形态不存在），长度界也不再成立——
「一次未命中只发一个节点」不是可选项，是长度界的前提。

`lake build` 154 job 全绿；`lean_axioms` 81 文件、sorry/admit 0、axiom 0；`lean_scope --verify`
29 条 pattern 与 7 条未证明面全命中；`prove_align.py` 40 份逐字一致。

