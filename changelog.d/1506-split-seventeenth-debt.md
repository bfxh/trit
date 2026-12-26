### Changed（模块预算债务拆分：zipper 键序续篇与行序规范化续篇）

- `lean/TritFormal/WSPCanonicalNetZipper.lean` 1137 → 751 行：过滤/全候选 zipper
  first-min 状态一致、维数与均匀 scale 下的键序退化、以及选中网骨架键接到过滤
  最小键的证明拆到 `lean/TritFormal/WSPCanonicalNetZipperKeys.lean`（429 行）。
  原文件保留 zipper 状态模型、路径键定理、活跃性与不变量，并补新的三件套锚点；
  新模块补 `zipper_keys_nil_ne_singleton` 反例锚点。
- `lean/TritFormal/WSPGaugeRowSort.lean` 1146 → 613 行：从 `normalizeLayer_target_sorted`
  起的逐层规范化目标、`normalizeLayers*` / `normalizeRules*` / `normalizeNet`
  构造与规则安全证明拆到 `lean/TritFormal/WSPGaugeRowSortNormalize.lean`（564 行）。
  原文件保留行键排序、排序唯一性与三件套锚点；新模块补
  `normalizeLayers_nil_ne_cons` 反例锚点。
- `lean/TritFormal.lean` 与 `WSPCanonicalNormalizeSearch` / `WSPCanonicalWriteback` /
  `WSPGaugeBubble` 的导入改指新续篇模块（续篇模块直接 import 原基础模块）。
- module budget 超限债务 11 → 9；`lake build TritFormal`（618 jobs）通过。
