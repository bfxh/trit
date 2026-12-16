### Changed（`trit-count`：组件的连通块与换号并进已有的两趟）

- `residue` 写残基那一趟顺手把「同一子句里的变量」并进并查集，返回值里带上 `parent`；`decompose` 不再为“谁跟谁连通”单走一遍全表，只按根分组。
- 组件变量集合与换号（`seen` / `map` 两个 `m + 1` 的 scratch 跨组件复用）并进 `renumber` 的一趟：不再每组件收集全部文字、排序、去重、再分配一个 `map`；编号仍按老号升序发，换号结果与旧写法逐位相同。
- `renumber` 末尾那次 `sort` 删掉：换号是有序嵌入，段间字典序原样保留（由 `renumber_preserves_the_table_invariants` 的不变量断言钉住）。
- 匹配族交错 5 轮：本轮 19.4 → 17.5 µs/节点（1.11×），累计（含 #1221）23.6 → 17.5（1.35×）；8 对 6.8 → 5.6，八档全部 −12%～−18%；节点 / 分支 / 组件 / 缓存四个计数逐位不变（40 对 1163 / 237 / 344 / 570-807）。
- 按模块台账拆成 `dpll/components.rs`（并查集 + `decompose` + `renumber`）、`dpll/occurrence.rs`（CSR 出现表）与 `dpll/heuristic.rs`（分支变量选择 + 缓存键），测试拆到 `dpll/tests/components.rs`；`dpll.rs` 从 570 行降到 198。4 条 dpll 变异锚点仍落在 `dpll/residue.rs`，不变。
