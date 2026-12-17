### MDD vs BDD 第二轮：完整函数口径、指数墙与 radix 扫参

`trit-bdd` 的 `Encoder` 加子树记忆化，并新增 `function_bdd_nodes` /
`function_bdd_nodes_from_table` / `boolean_bdd_nodes_from_table`，按完整三值函数
（True 半 + Unknown 半）计节点；`trit-mdd` 新增 `Mdd::from_truth_table` 与三个基准
（`fair` / `wall` / `radix`）。读数见 `docs/research/MDD-VS-BDD-ROUND2.md`：
完整函数口径下 MDD 节点少 3–4×；同函数的 3^n vs 4^n 指数墙量不到（负结果留档）；
radix-9 是节点数、字节、耗时三项都占优的默认档。
