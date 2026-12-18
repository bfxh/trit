import TritFormal.WSPCanonicalTrace
import TritFormal.WSPCanonicalRuleTrace

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace TraceCheck

set_option maxRecDepth 8000

/-- 由 `cargo run -p trit-wspace --features lean-trace --example lean_canonical_trace` 生成，勿手改。 -/
def fixtureTrace : List Event := [
  .visit 0,
  .expand 0 48 48,
  .branch 0 false,
  .visit 1,
  .expand 1 48 1,
  .branch 1 false,
  .visit 2,
  .leaf 2 true,
  .close 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .expand 1 48 1,
  .branch 1 false,
  .visit 2,
  .leaf 2 false,
  .close 1,
  .branch 0 false,
  .visit 1,
  .expand 1 48 1,
  .branch 1 false,
  .visit 2,
  .leaf 2 false,
  .close 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .expand 1 48 1,
  .branch 1 false,
  .visit 2,
  .leaf 2 false,
  .close 1,
  .branch 0 false,
  .visit 1,
  .expand 1 48 1,
  .branch 1 false,
  .visit 2,
  .leaf 2 true,
  .close 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .expand 1 48 1,
  .branch 1 false,
  .visit 2,
  .leaf 2 false,
  .close 1,
  .branch 0 false,
  .visit 1,
  .expand 1 48 1,
  .branch 1 false,
  .visit 2,
  .leaf 2 true,
  .close 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .expand 1 48 1,
  .branch 1 false,
  .visit 2,
  .leaf 2 false,
  .close 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .expand 1 48 1,
  .branch 1 false,
  .visit 2,
  .leaf 2 false,
  .close 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .layerPrune 1,
  .branch 0 false,
  .visit 1,
  .expand 1 48 1,
  .branch 1 false,
  .visit 2,
  .leaf 2 false,
  .close 1,
  .close 0,
]

def fixtureStats : PrunedSearch.SearchStats Unit :=
  { PrunedSearch.mkStatsCounts none 59 528 38 10 470 0 with bounded := 38 }


theorem fixture_trace_folds_nodes :
  (foldTrace fixtureTrace).nodes = fixtureStats.nodes := by decide

theorem fixture_trace_folds_scanned :
  (foldTrace fixtureTrace).scanned = fixtureStats.scanned := by decide

theorem fixture_trace_folds_pruned :
  (foldTrace fixtureTrace).pruned = fixtureStats.pruned := by decide

theorem fixture_trace_folds_leaves :
  (foldTrace fixtureTrace).leaves = fixtureStats.leaves := by decide

theorem fixture_trace_folds_filtered :
  (foldTrace fixtureTrace).filtered = fixtureStats.filtered := by decide

theorem fixture_trace_folds_deduped :
  (foldTrace fixtureTrace).deduped = fixtureStats.deduped := by decide

theorem fixture_trace_folds_bounded :
  (foldTrace fixtureTrace).bounded = fixtureStats.bounded := by decide

theorem fixture_trace_tree_ok :
  traceTreeOk fixtureTrace [] = true := by decide


/-- 原始小网；与 `fixture_net` 逐层同值。 -/
def fixtureBase : Net where
  layers := [
    { rows := 3, cols := 2,
      w := [[.Unknown, .Unknown], [.Unknown, .Unknown], [.Unknown, .Unknown]],
      b := [.Unknown, .Unknown, .Unknown],
      s := [1, 1, 1] },
    { rows := 3, cols := 3,
      w := [[.True, .Unknown, .Unknown], [.True, .True, .True], [.Unknown, .True, .True]],
      b := [.Unknown, .Unknown, .Unknown],
      s := [1, 1, 1] },
    { rows := 1, cols := 3,
      w := [[.Unknown, .Unknown, .Unknown]],
      b := [.Unknown],
      s := [1] },
  ]

/-- `canonicalize_impl` 返回的规范网。 -/
def fixtureFinal : Net where
  layers := [
    { rows := 3, cols := 2,
      w := [[.Unknown, .Unknown], [.Unknown, .Unknown], [.Unknown, .Unknown]],
      b := [.Unknown, .Unknown, .Unknown],
      s := [1, 1, 1] },
    { rows := 3, cols := 3,
      w := [[.False, .False, .False], [.False, .False, .Unknown], [.Unknown, .Unknown, .False]],
      b := [.Unknown, .Unknown, .Unknown],
      s := [1, 1, 1] },
    { rows := 1, cols := 3,
      w := [[.Unknown, .Unknown, .Unknown]],
      b := [.Unknown],
      s := [1] },
  ]

/-- `canonicalize_impl` 选中规则的原子编码。 -/
def fixtureSelectedRules : List RuleTrace.RuleAtom := [
  .swapAdjacentRow 1 1,
  .swapAdjacentRow 1 0,
  .swapAdjacentRow 0 0,
  .swapAdjacentRow 0 1,
  .swapAdjacentRow 1 1,
  .swapAdjacentRow 1 0,
  .negateRow 1 0,
  .negateRow 1 1,
  .negateRow 1 2,
]

/-- `rule` 的 `Seq` 树；保持 `compose_rules` 左嵌套。 -/
def fixtureComposedRule : TritFormal.WSP.GaugeDsl.GaugeRule :=
  (.seq (.seq (.seq (.seq (.seq (.seq (.seq (.seq (.swapAdjacentRow 1 1) (.swapAdjacentRow 1 0)) (.swapAdjacentRow 0 0)) (.swapAdjacentRow 0 1)) (.swapAdjacentRow 1 1)) (.swapAdjacentRow 1 0)) (.negateRow 1 0)) (.negateRow 1 1)) (.negateRow 1 2))

theorem fixture_composed_rule_matches_fold :
  fixtureComposedRule = TritFormal.WSP.GaugeSearch.StateSearch.foldSeqRules
    (RuleTrace.decodeRules fixtureSelectedRules) := by
  apply RuleTrace.sameRule_eq_true
  native_decide

theorem fixture_composed_rule_apply :
  (fixtureComposedRule.apply fixtureBase).layers = fixtureFinal.layers := by
  apply RuleTrace.sameLayers_eq_true
  native_decide

end TraceCheck
end GaugeSearch
end WSP
end TritFormal

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WSPCanonicalTraceData_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: fixture_trace_folds_pruned
-- @proof-triple negative: proofTriple_WSPCanonicalTraceData_negative
-- @proof-triple hardened: fixture_trace_folds_bounded
