### Changed（模块预算债务拆分：化简语义层与规则安全组合层）

- `lean/TritFormal/SimplifyRefines.lean` 1107 → 375 行：结构重写模型
  （`rewrite` / `simplifyWith`）、代数小引理、吸收候选引理与各重写规则的语义保持拆到
  `lean/TritFormal/SimplifyRefinesSemantics.lean`（769 行）；原文件保留整棵递归重写
  `evalExpr_rewrite`、`exprSize` 不增证明与最终 refinement 结论。新模块补
  `semantics_bochvar_no_absorption` 反例锚点；两个未使用的代数辅助引理改为
  `private` 以满足新模块职责面上限。
- `lean/TritFormal/WSPGaugeRuleSafe.lean` 1116 → 762 行：结构规则表保持
  `StackShaped`、逐层归一化组合与递归规则表安全证明拆到
  `lean/TritFormal/WSPGaugeRuleSafeNormalize.lean`（387 行）；原文件保留基础
  `Shape` / `Safe` / 候选规则序列与三件套锚点。新模块补独立三件套锚点；
  `WSPGaugeRowSort.lean` 的导入改指组合层模块。
- `lean/TritFormal.lean` 显式导入两个新模块，并压缩模块文档空行保持 765 行。
- `scripts/lean_proof_triple.py` 生成规格反向变异临时模块时，递归内联间接 import
  规格的本地依赖（如 `SimplifyRefinesSemantics`），避免拆分后控制组重复声明规格定义。
- module budget 超限债务 13 → 11；`lake build TritFormal`（614 jobs）、
  `lean_proof_triple.py`、`module_budget.py`、`god_object_surface_nonrust.py`
  均通过。
