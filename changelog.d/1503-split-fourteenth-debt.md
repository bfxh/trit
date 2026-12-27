### Changed（模块预算债务拆分：层下界统计与 gauge 定义）

- `lean/TritFormal/WSPCanonicalCostBoundedStats.lean` 931 → 461 行：无预算两列表
  层下界统计折叠（`searchBestLayerKept` / `searchBestStatsCountsLayer` 及其
  一致性、`bounded ≤ pruned` 证明）拆到
  `lean/TritFormal/WSPCanonicalCostBoundedStatsLayer.lean`（517 行），原文件保留
  逐节点预算 DFS；新模块补独立三件套锚点，原文件三件套改指向留在本文件的定理。
- `lean/TritFormal/WSPPlanGauge.lean` 1038 → 674 行：有符号置换、层/网络结构、
  对齐搜寻与 `constraintsOK` 等定义拆到
  `lean/TritFormal/WSPPlanGaugeDefs.lean`（401 行），原文件保留行匹配/对齐
  可靠性证明；新模块补 `validB` 反例锚点，原文件 hardened 锚点改指
  `alignGauge_sound`。
- `lean/TritFormal.lean` 显式导入两个新模块，并压缩模块文档空行保持 765 行。
- module budget 超限债务 17 → 15；`lake build TritFormal.WSPCanonicalCostBoundedStats`、
  `lake build TritFormal.WSPPlanGauge`、`lean_proof_triple.py` 与
  `god_object_surface_nonrust.py` 均通过。
