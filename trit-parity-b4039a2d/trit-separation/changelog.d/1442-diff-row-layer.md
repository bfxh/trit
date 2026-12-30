### Added（`lean`：行级编辑的逐层幅度语义 `WSPDiffExactRowLayer`）

- 新模块 `lean/TritFormal/WSPDiffExactRowLayer.lean`：`layerOf` / `editOf` / `stepRL` / `runRL` 把 `swapRows` / `negateRow` 落到它们点名的那一层，别的层一位不动；层号越界时 `List.set` 原样返回，与 `runM` 一致。
- 投影定理 `runRL_getElem?`：第 `l` 层在多层行模型里的读数 = 筛出同层编辑后跑单层 `WSPDiffExactRow.runMag`；`runRL_getElem?_none` 说越界层不会被任何编辑创建。
- `runRL_nil_imp_mem_setBias`（某层原本非空、跑完为空 ⇒ 补丁里必有命名该层的 `setBias`）与 `runRL_ne_nil`（没有该层 `setBias` ⇒ 非空层跑完仍非空）对**任意** `EditL` 序列成立，`reconcile` 首档判定不再依赖 `Pointwise` 前提。
- 辅助：`getElem?_set_self_map`、`layerOf_of_stripEdit_some` / `editOf_of_stripEdit_some` / `stripEdit_eq_none_iff`，以及 `two_layers_row_demo`。

### Gates

- `lake build` 324 jobs；`scripts/lean_axioms.py` 168 文件、0 sorry / 0 axiom、`native_decide` 22/22；`scripts/lean_scope.py --verify` 29/29 + 7/7。
