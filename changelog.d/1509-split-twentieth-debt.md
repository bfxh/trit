### Changed（模块预算债务拆分：状态搜索拆成六段）

- `lean/TritFormal/WSPCanonicalStateSearch.lean` 3387 → 409 行：保留通用路径枚举、
  `minBranches`、存活路径、全局最小与过滤搜索最小键，并补三件套锚点
  `live_paths` / `minBranches_empty_ne_singleton` /
  `keyMin?_layerPaths_eq_keyMin?_paths`。
- 新增 `WSPCanonicalStateSearchDedup.lean`（777 行）：兄弟去重、单节点与整树扫描
  计数守恒、成本树预算契约、去重最小键保持；三件套为
  `walk_keyCostTree_contract` / `walk_none_iff` /
  `keyMin?_dedupPaths_eq_layerPaths`。
- 新增 `WSPCanonicalStateSearchScale.lean`（787 行）：真实层分支、层 scale 统一、
  逐行改 1、`scaleRulesUpTo`、结构规则保前缀统一与 `Net.forward_unitScale`；三件套为
  `applyRules_uniform` / `setOnes_zero_ne_nil` / `prefixUniform_swapAdjacentAt`。
- 新增 `WSPCanonicalStateSearchLayers.lean`（459 行）：骨架+尾块分支、层维度与
  骨架/尾块一致性、真实层分支键表；三件套为 `layerBranches_keys` /
  `layerFinish_nil_ne_singleton` / `layerFullPaths_tail_eq_of_dims_uniform`。
- 新增 `WSPCanonicalStateSearchShaped.lean`（632 行）：`LayerShaped` / `StateShaped`、
  层操作与规则保形状、真实层栈存活与全局最小实例；三件套为
  `candidateLayer_shaped` / `emptyLayer_not_shaped` / `live_layerBranches`。
- 新增 `WSPCanonicalStateSearchRules.lean`（465 行）：归一层规则表、行键全序与
  相邻排序判定、`negateRows` 与结构规则表；三件套为
  `normalizeRuleListRows_stateUniform` / `empty_structuralRuleTable_not_mem` /
  `rowKeyLeBool_eq_true_iff`。
- 原导入 `WSPCanonicalStateSearch` 的 Lean 模块改指末级续篇
  `WSPCanonicalStateSearchRules`，续篇按顺序 import 前一段。
- module budget 超限债务 5 → 4；`lake build TritFormal`（640 jobs）通过。
