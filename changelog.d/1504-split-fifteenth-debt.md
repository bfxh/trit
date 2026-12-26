### Changed（模块预算债务拆分：TritMod3 基础层与燃料搜索基础层）

- `lean/TritFormal/TritMod3.lean` 1070 → 660 行：布尔向量、逐位子集、
  `card`/`cnt`/`cnt2` 计数、双轨 `mod 3` 线性式与单步递推 `W` 拆到
  `lean/TritFormal/TritMod3Core.lean`（443 行）；原文件保留 F₂ ANF 分离定理、
  `pvec` 周期与指数下界。新模块补 `subset_cons_true_false` 反例锚点并登记
  独立三件套。
- `lean/TritFormal/WSPCanonicalFuelSearch.lean` 1075 → 422 行：预算搜索
  `searchBestFuel` / `searchBestBounded`、`foldStats` 及统计精确性/预算单调性
  基础引理拆到 `lean/TritFormal/WSPCanonicalFuelSearchCore.lean`（696 行）；
  原文件保留预算足够 ⇔ 成功与剩余预算刻画，三件套改指向留在本文件的定理。
  新模块补 `searchBestBounded_zero_ne_some` 反例锚点。
- `lean/TritFormal.lean` 显式导入两个新模块，并压缩模块文档空行保持 765 行。
- module budget 超限债务 15 → 13；`lake build TritFormal`（610 jobs）、
  `lean_proof_triple.py`、`module_budget.py`、`god_object_surface_nonrust.py`
  均通过。
