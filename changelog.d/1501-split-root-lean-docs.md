### Changed（根模块 Lean 文档拆分）

- `lean/TritFormal.lean` 919 → 765 行：把 151 行核心模块清单（原「模块图」代码块）
  移到 `lean/MODULES.md`（158 行），根模块保留一行指向该文档；
  显式 `import` 列表与模块文档其余内容不变。
- module budget 债务在本分支再减 1（与第十二批合并后 18 → 17）。
- `lake build TritFormal`、`module_budget.py`、`god_object_surface_nonrust.py`、
  `lean_proof_triple.py` 与 `docs_hygiene.py` 均通过。
