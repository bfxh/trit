/-
trit-formal / WSPCanonicalEntry.lean

`canonicalize_impl` / `search` 的返回值状态机接线：Rust 在 `search` 结束后取
`best.expect`，把选中状态、累计规则表、候选总数与七个搜索计数装进
`Canonicalization`。

本文件把这条入口/出口接上已有的 zipper 与写回模型：

- `CanonicalRecord`：与 Rust `Canonicalization` 同字段的 Lean 记录；
- `prePath L`：`normalize_rules` 为空时 `[]`，否则 `[foldSeqRules ...]`，
  对应 Rust `path = if matches!(&pre, GaugeRule::Nop) { Vec::new() } else { vec![pre] }`；
- `canonicalRules L ixs`：`prePath` 拼上 `run ixs (start L)` 的候选规则表，
  对应 Rust 在叶子处 `path.clone()` 上的累计规则；
- `canonicalRecord L st ixs`：按 Rust 字段顺序装配 `net` / `rule` / `candidates`
  与 `expanded` / `visited` / `pruned` / `deduped` / `bounded` / `filtered` /
  `scanned`；
- `canonicalRecord_rule_apply_eq_net`：选中记录里 `rule.apply` 原网等于记录里的
  `net`（`rule` 含 `pre` 前缀，作用在原始 `⟨L⟩` 上）；
- `canonicalRecord_selected_wiring`：把预算层下界计数搜索的成功 best 落到
  first-min 状态 q，取到提升后的索引路径 `qx`，并给出该记录的字段接线与规则
  执行结论。

边界：这是返回值接线与规则语义，不声称搜索树本身逐语句 refinement；`SetScale`
的 f32 位模式与 `bias_f32` / `resid` 读数仍不在本模型内。
-/

-- @proof-triple positive: canonicalRecord_rule_apply_eq_net
-- @proof-triple negative: canonicalRecord_none_net_ne_cons
-- @proof-triple hardened: canonicalRecord_selected_wiring


import TritFormal.WSPCanonicalComposeRules
import TritFormal.WSPCanonicalCostZipper
import TritFormal.WSPCanonicalWritebackPath
import Init.RCases
import Init.NotationExtra
import TritFormal.WSPNetLayers

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace Entry

open TritFormal.WSP
open TritFormal.WSP.GaugeDsl
open TritFormal.WSP.GaugeRuleSafe
open TritFormal.WSP.GaugePrefilter
open TritFormal.WSP.GaugeSearch.StateSearch
open TritFormal.WSP.GaugeSearch.StatePath
open TritFormal.WSP.GaugeSearch.PrunedSearch
open TritFormal.WSP.GaugeSearch.NetZipper
open TritFormal.WSP.GaugeSearch.Writeback
open TritFormal.WSP.GaugeSearch.CostZipper
open TritFormal.WSP.GaugeSearch.CostBoundedStats
open TritFormal.WSP.GaugeSearch.NormalizeSearch
open TritFormal.WSP.GaugeSearch.ComposeRules

/-- Rust `Canonicalization` 的 Lean 同字段记录。 -/
structure CanonicalRecord where
  net : Net
  rule : GaugeRule
  candidates : Nat
  expanded : Nat
  visited : Nat
  pruned : Nat
  deduped : Nat
  bounded : Nat
  filtered : Nat
  scanned : Nat

/-- 候选总数：隐藏层逐层 `signed_permutation_count(rows)` 的乘积。Rust 在
`canonicalize_impl` 里对 `max_layer_candidates` 的溢出检查由调用方保证，
这里只保留总数公式。 -/
def candidateTotal (base : List Layer) : Nat :=
  (base.dropLast.map candidateCount).foldl (fun acc n => acc * n) 1

/-- `normalize_rules` 折出的前缀规则表：空表对应 Rust `GaugeRule::Nop`。 -/
def prePath (L : List Layer) : List GaugeRule :=
  let rs := normalizeRulesStateful [] L
  if rs = [] then [] else [foldSeqRules rs]

/-- `canonicalize_impl` 叶子处的累计规则表：规范化前缀 + 索引路径规则。 -/
def canonicalRules (L : List Layer) (ixs : List Nat) : List GaugeRule :=
  prePath L ++ (run ixs (start L)).1

/-- 按 Rust `Canonicalization` 字段顺序装配记录。`net` 取 `best` 的最终
`(pre ++ cur)`；`none` 分支只保留一个占位层表（Rust 侧由 `best.expect` 排除）。 -/
def canonicalRecord (L : List Layer) (st : SearchStats ZState) (ixs : List Nat) :
    CanonicalRecord :=
  let net := match st.best with
    | some p => (⟨p.2.1 ++ p.2.2⟩ : Net)
    | none => (⟨[]⟩ : Net)
  { net := net
    rule := composeRules (canonicalRules L ixs)
    candidates := candidateTotal (normalizeNet L).layers
    expanded := st.nodes
    visited := st.leaves
    pruned := st.pruned
    deduped := st.deduped
    bounded := st.bounded
    filtered := st.filtered
    scanned := st.scanned }

/-- `prePath` 作用在原网上的层表就是 `normalizeNet` 的层表。 -/
theorem applyRules_prePath_layers (L : List Layer) :
    (applyRules (prePath L) (⟨L⟩ : Net)).layers = (normalizeNet L).layers := by
  unfold prePath normalizeNet
  cases h : normalizeRulesStateful [] L with
  | nil =>
      simp [applyRules, foldSeqRules, GaugeRule.apply]
  | cons r rs =>
      simp [applyRules, foldSeqRules_apply]

/-- 同一条结论的 `Net` 相等版本。 -/
theorem applyRules_prePath_eq_normalizeNet (L : List Layer) :
    applyRules (prePath L) (⟨L⟩ : Net) = normalizeNet L := by
  have h := applyRules_prePath_layers L
  exact congrArg (fun ls => (⟨ls⟩ : Net)) h

theorem canonicalRecord_none_net_ne_cons
    (L : List Layer) (st : SearchStats ZState) (ixs : List Nat)
    (h : st.best = none) {l : Layer} {rest : List Layer} :
    (canonicalRecord L st ixs).net.layers ≠ l :: rest := by
  simp [canonicalRecord, h]

/-- **返回值规则接线**：若统计量里的 `best` 正好是索引路径 `ixs` 的终点，
则装配记录的 `rule` 执行在原网上恰好得到记录里的 `net`。 -/
theorem canonicalRecord_rule_apply_eq_net
    (L : List Layer) (hstack : StackShaped L) (ixs : List Nat)
    (hvalid : PathValid ixs (start L))
    {st : SearchStats ZState} {key : List Int}
    (hbest : st.best = some (key, (run ixs (start L)).2)) :
    (canonicalRecord L st ixs).rule.apply (⟨L⟩ : Net) =
      (canonicalRecord L st ixs).net := by
  have hshape : StateShaped ((start L).1 ++ (start L).2) := by
    simpa [start] using
      stackShaped_stateShaped (normalizeNet L).layers
        (normalizeNet_layers_stackShaped L hstack)
  have hrun := run_spec (normalizeNet L) ixs (start L) [] hvalid hshape rfl
  have hrun' : applyRules (run ixs (start L)).1 (normalizeNet L) =
      (⟨(run ixs (start L)).2.1 ++ (run ixs (start L)).2.2⟩ : Net) := by
    rw [List.nil_append] at hrun
    exact congrArg (fun ls => (⟨ls⟩ : Net)) hrun
  unfold canonicalRecord
  rw [hbest]
  simp only
  rw [composeRules_apply]
  unfold canonicalRules
  rw [applyRules_append, applyRules_prePath_eq_normalizeNet, hrun']

/-- **选中 best 的字段接线**：预算层下界计数搜索在 zipper 根上成功时，返回值状态
机落到 first-min 选中状态，并且候选总数、七个计数、最终 `net` 与 `rule.apply`
全部与 Rust `Canonicalization` 的字段对应。 -/
theorem canonicalRecord_selected_wiring
    (L : List Layer) (hL : 1 ≤ L.length) (hstack : StackShaped L)
    (nodes scans : Nat) {st : SearchStats ZState}
    (hcost : searchBestBoundedCostCountsLayer layerZipperStep
      (minBranches layerZipperStep) zipperKept layerZipperFinish nodes scans
      ((normalizeNet L).layers.length - 1) (start L) = some st) :
    ∃ q : List (List Int) × ZState, ∃ qx : List Nat × List (List Int) × ZState,
      chooseFirstMinState?
        (stateLayerPathsFrom layerZipperStep layerZipperFinish
          ((normalizeNet L).layers.length - 1) (start L)) = some q ∧
      qx ∈ ixPathsFrom ixStep layerZipperFinish
        ((normalizeNet L).layers.length - 1) (start L) ∧
      qx.2.2 = q.2 ∧
      st.best.map (fun p => p.2) = some q.2 ∧
      let out := canonicalRecord L st qx.1
      out.net = (⟨q.2.1 ++ q.2.2⟩ : Net) ∧
      out.rule.apply (⟨L⟩ : Net) = out.net ∧
      out.candidates = candidateTotal (normalizeNet L).layers ∧
      out.expanded = st.nodes ∧ out.visited = st.leaves ∧
      out.pruned = st.pruned ∧ out.deduped = st.deduped ∧
      out.bounded = st.bounded ∧ out.filtered = st.filtered ∧
      out.scanned = st.scanned := by
  have hcost' : searchBestBoundedCostCountsLayer layerZipperStep
      (minBranches layerZipperStep) zipperKept layerZipperFinish nodes scans
      ((normalizeNet L).layers.length - 1) ([], (normalizeNet L).layers) = some st := by
    simpa [start] using hcost
  obtain ⟨q, hsel, hbestMap⟩ :=
    searchBestBoundedCostCountsLayer_normalizeNet_some_state_eq_selected
      L hL hstack nodes scans hcost'
  have hqmem : q ∈ stateLayerPathsFrom layerZipperStep layerZipperFinish
      ((normalizeNet L).layers.length - 1) (start L) := by
    simpa [start] using chooseFirstMinState?_mem hsel
  have hqfull : q ∈ statePathsFrom layerZipperStep layerZipperFinish
      ((normalizeNet L).layers.length - 1) (start L) :=
    mem_statePaths_of_mem_stateLayerPaths hqmem
  obtain ⟨qx, hqx, _hk, hs⟩ := exists_ix_of_mem_statePaths hqfull
  have hvalid : PathValid qx.1 (start L) := ixPaths_valid hqx
  have hstate : (run qx.1 (start L)).2 = q.2 := by
    rw [run_snd, ← mem_ixPaths_state hqx]
    exact hs
  obtain ⟨key, hbest⟩ : ∃ key, st.best = some (key, q.2) := by
    cases hb : st.best with
    | none => simp [hb] at hbestMap
    | some p =>
        have hp : p.2 = q.2 := by simpa [hb] using hbestMap
        cases p with
        | mk k s =>
            simp only at hp
            exact ⟨k, by simp [hp]⟩
  refine ⟨q, qx, hsel, hqx, hs, hbestMap, ?_⟩
  have hbest' : st.best = some (key, (run qx.1 (start L)).2) := by
    rw [hstate]; exact hbest
  have hnet : (canonicalRecord L st qx.1).net =
      (⟨q.2.1 ++ q.2.2⟩ : Net) := by
    unfold canonicalRecord
    rw [hbest]
  refine ⟨hnet, ?_, rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl⟩
  exact canonicalRecord_rule_apply_eq_net L hstack qx.1 hvalid hbest'

end Entry
end GaugeSearch
end WSP
end TritFormal