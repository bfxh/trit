### Changed（模块预算债务拆分：成本搜索续篇与 compile 子层续篇）

- `lean/TritFormal/WSPCanonicalCostSearch.lean` 1587 → 757 行：成功侧预算精确性、
  剩余预算守恒与预算单调性拆到 `WSPCanonicalCostSearchExact.lean`（447 行），
  预算充分性、上界与双向契约拆到 `WSPCanonicalCostSearchBounds.lean`（453 行）。
  原文件保留两列表搜索定义、计数擦除与基础统计精确性；三模块分别保留
  `eraseResult_searchBestCostCounts` / `fold_addStatsCounts_inv` /
  `searchBestCost_some_stats`、`searchBestCost_mono` /
  `searchBestCost_zero_nodes_ne_some` / `searchBestBoundedCost_some_stats`、
  `searchBestCost_some_of_within` / `searchBestBoundedCost_none_iff_not_within` /
  `searchBestBoundedCost_some_iff_within` 三件套锚点。续篇中把依赖内部匹配器
  展开的 `simpa` 改为先 `simp` 消去分支再用 `exact`，避免跨模块展开差异。
- `lean/TritFormal/WSPLogicCompileAny.lean` 1635 → 713 行：OR 层与接受行证明
  拆到 `WSPLogicCompileAnyOr.lean`（466 行），输出层与整网语义证明拆到
  `WSPLogicCompileAnyOut.lean`（499 行）。原文件保留子层/层表、层形状、列表
  工具、初始化层与 AND 层；三模块分别补 `compileAnd_act` /
  `stateBits_two_zero_ne_one` / `compileAnd_state_sum`、`compileOr_act` /
  `compileOrW_unknown_off` / `mem_acceptingOf_iff`、`compile_forward_eq` /
  `compileOutW_unknown_off` / `compile_run_eq` 三件套锚点。
- 受影响的 `WSPCanonicalCostBoundedStats*` / `WSPCanonicalCostZipper` /
  `WSPLogicCompileExtract` / `WSPLogicAnchors` / `CompileDump` /
  `TritFormal.lean` 导入改指各自的末级续篇模块（续篇直接 import 前序模块）。
- module budget 超限债务 7 → 5；`lake build TritFormal`（630 jobs）通过。
