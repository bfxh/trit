/-
trit-formal / WSPCanonicalWritebackPath.lean

`WSPCanonicalWriteback` 已证明“给定索引路径，存在规则表把 `normalizeNet` 写成
路径终点”。本文件把 zipper 的状态路径提升成索引路径，从而把这条写回接到真实
搜索选中的状态：

- `ixStep`：给 `layerZipperStep` 的每个分支补上候选编号；
- `ixPathsFrom`：携带索引表、键表与叶子状态的状态路径；
- `ixPathsFrom_project`：去掉索引后恰好是 `statePathsFrom layerZipperStep`；
- `mem_ixPaths_state`：索引路径的叶子状态就是 `replay` 的结果；
- `ixPaths_valid`：索引路径的每一步都在当前层候选数内；
- `exists_ix_of_mem_statePaths`：任意 zipper 状态路径都能提升成索引路径；
- `selected_writeback`：first-min 选中的 zipper 状态存在一条 `GaugeRule`，
  作用在 `normalizeNet L` 上得到选中网；
- `selected_writeback_rules_safe`：同一条规则表整体 `Safe`，且执行后整网
  前向输出逐位不变；
- `selected_writeback_rule_safe`：同一规则表折成 Rust `compose_rules` 同形的
  左嵌套 `Seq`，单条规则也 `Safe` 且前向不变。

边界：本文件把“选中状态 → 规则表 → 前向不变”接上；`WSPCanonicalEntry` 再把
`Canonicalization` 返回记录（`net` / `rule` / 七个计数）与 `pre` 前缀规则接线到
选中状态，具体小网的 `rule` / 最终网对拍仍由 `WSPCanonicalTraceData` 覆盖。
`selected_writeback*` 的 `normalizeNet` 端到端结论带 `Classical.choice`；
`run_safe` / `run_forward_eq` 不带。
-/

import TritFormal.WSPCanonicalWriteback
import TritFormal.WSPCanonicalBestSearch
import Init.RCases
import Init.NotationExtra
import TritFormal.WSPNetLayers

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace Writeback

open TritFormal.WSP
open TritFormal.WSP.CanonicalKey
open TritFormal.WSP.GaugeDsl
open TritFormal.WSP.GaugeCandidate
open TritFormal.WSP.GaugePrefilter
open TritFormal.WSP.GaugeRuleNet
open TritFormal.WSP.GaugeRuleSafe
open TritFormal.WSP.GaugeSearch.StateSearch
open TritFormal.WSP.GaugeSearch.StatePath
open TritFormal.WSP.GaugeSearch.NormalizeSearch
open TritFormal.WSP.GaugeSearch.NetZipper
open TritFormal.WSP.GaugeSearch.BestSearch

/-- 给 `layerZipperStep` 的每个分支补上候选编号。 -/
def ixStep (s : ZState) : List (Nat × List Int × ZState) :=
  match s with
  | (pre, l :: L1 :: post) =>
      (List.range (candidateCount l)).map (fun i =>
        (i, fullLayerKey (candidateLayer l i), step (pre, l :: L1 :: post) i))
  | _ => []

/-- 去掉索引后，`ixStep` 就是 `layerZipperStep`。 -/
theorem ixStep_project (s : ZState) :
    (ixStep s).map (fun t => (t.2.1, t.2.2)) = layerZipperStep s := by
  cases s with
  | mk pre L =>
      cases L with
      | nil => rfl
      | cons l rest =>
          cases rest with
          | nil => rfl
          | cons L1 post =>
              simp [ixStep, layerZipperStep, step]

/-- `ixStep` 分支的第三项就是 `step` 的结果。 -/
theorem ixStep_branch_snd (s : ZState) {c : Nat × List Int × ZState}
    (hc : c ∈ ixStep s) : c.2.2 = step s c.1 := by
  cases s with
  | mk pre L =>
      cases L with
      | nil => simp [ixStep] at hc
      | cons l rest =>
          cases rest with
          | nil => simp [ixStep] at hc
          | cons L1 post =>
              simp only [ixStep, List.mem_map, List.mem_range] at hc
              obtain ⟨i, _hi, rfl⟩ := hc
              rfl

/-- 按索引表重放状态。 -/
def replay : List Nat → ZState → ZState
  | [], s => s
  | i :: is, s => replay is (step s i)

/-- `run` 的最终状态就是 `replay`。 -/
theorem run_snd (ixs : List Nat) (s : ZState) :
    (run ixs s).2 = replay ixs s := by
  induction ixs generalizing s with
  | nil => rfl
  | cons i is ih =>
      simp only [run, replay]
      exact ih (step s i)

/-- 携带索引、键与叶子状态的状态路径。 -/
def ixPathsFrom (step : ZState → List (Nat × List Int × ZState))
    (finish : ZState → List Int) :
    Nat → ZState → List (List Nat × List (List Int) × ZState)
  | 0, s => [([], [finish s], s)]
  | n + 1, s =>
      (step s).flatMap (fun c =>
        (ixPathsFrom step finish n c.2.2).map
          (fun q => (c.1 :: q.1, c.2.1 :: q.2.1, q.2.2)))

/-- 去掉索引后是普通状态路径。 -/
theorem ixPathsFrom_project :
    ∀ (n : Nat) (s : ZState),
      (ixPathsFrom ixStep layerZipperFinish n s).map (fun q => (q.2.1, q.2.2)) =
        statePathsFrom layerZipperStep layerZipperFinish n s := by
  intro n
  induction n with
  | zero => intro s; rfl
  | succ n ih =>
      intro s
      simp only [ixPathsFrom, statePathsFrom, List.map_flatMap, List.map_map]
      rw [← ixStep_project s]
      rw [List.flatMap_map]
      apply StatePath.flatMap_congr
      intro c _hc
      rw [← ih c.2.2]
      simp only [List.map_map]
      rfl

/-- 索引路径的叶子状态就是 `replay` 的结果。 -/
theorem mem_ixPaths_state :
    ∀ {n : Nat} {s : ZState} {q : List Nat × List (List Int) × ZState},
      q ∈ ixPathsFrom ixStep layerZipperFinish n s → q.2.2 = replay q.1 s := by
  intro n
  induction n with
  | zero =>
      intro s q hq
      simp only [ixPathsFrom, List.mem_singleton] at hq
      subst q
      rfl
  | succ n ih =>
      intro s q hq
      simp only [ixPathsFrom, List.mem_flatMap, List.mem_map] at hq
      obtain ⟨c, hc, q', hq', rfl⟩ := hq
      simp only [replay]
      rw [ih hq', ixStep_branch_snd s hc]

/-- 一个 `ixStep` 分支的编号在当前层候选数内。 -/
theorem ixStep_valid (s : ZState) {t : Nat × List Int × ZState}
    (ht : t ∈ ixStep s) : PathValid [t.1] s := by
  cases s with
  | mk pre L =>
      cases L with
      | nil => simp [ixStep] at ht
      | cons l rest =>
          cases rest with
          | nil => simp [ixStep] at ht
          | cons L1 post =>
              simp only [ixStep, List.mem_map, List.mem_range] at ht
              obtain ⟨i, hi, rfl⟩ := ht
              simp [PathValid, hi]

/-- 索引路径每一步都合法。 -/
theorem ixPaths_valid :
    ∀ {n : Nat} {s : ZState} {q : List Nat × List (List Int) × ZState},
      q ∈ ixPathsFrom ixStep layerZipperFinish n s → PathValid q.1 s := by
  intro n
  induction n with
  | zero =>
      intro s q hq
      simp only [ixPathsFrom, List.mem_singleton] at hq
      subst q
      trivial
  | succ n ih =>
      intro s q hq
      rcases s with ⟨pre, cur⟩
      cases cur with
      | nil => simp [ixPathsFrom, ixStep] at hq
      | cons l rest =>
          cases rest with
          | nil => simp [ixPathsFrom, ixStep] at hq
          | cons L1 post =>
              simp only [ixPathsFrom, List.mem_flatMap, List.mem_map] at hq
              obtain ⟨t, ht, q', hq', rfl⟩ := hq
              have htvalid := ixStep_valid (pre, l :: L1 :: post) ht
              have hqvalid := ih hq'
              rw [ixStep_branch_snd (pre, l :: L1 :: post) ht] at hqvalid
              simp only [PathValid] at htvalid ⊢
              exact ⟨htvalid.1, hqvalid⟩

/-- 任意 zipper 状态路径都能提升成携带索引的路径。 -/
theorem exists_ix_of_mem_statePaths :
    ∀ {n : Nat} {s : ZState} {q : List (List Int) × ZState},
      q ∈ statePathsFrom layerZipperStep layerZipperFinish n s →
        ∃ qx : List Nat × List (List Int) × ZState,
          qx ∈ ixPathsFrom ixStep layerZipperFinish n s ∧
            qx.2.1 = q.1 ∧ qx.2.2 = q.2 := by
  intro n
  induction n with
  | zero =>
      intro s q hq
      simp only [statePathsFrom, List.mem_singleton] at hq
      subst q
      exact ⟨([], [layerZipperFinish s], s), by simp [ixPathsFrom], rfl, rfl⟩
  | succ n ih =>
      intro s q hq
      simp only [statePathsFrom, List.mem_flatMap, List.mem_map] at hq
      obtain ⟨c, hc, q', hq', rfl⟩ := hq
      have hc' : c ∈ (ixStep s).map (fun t => (t.2.1, t.2.2)) := by
        simpa [ixStep_project] using hc
      simp only [List.mem_map] at hc'
      obtain ⟨t, ht, rfl⟩ := hc'
      obtain ⟨qx', hqx', hk, hs⟩ := ih hq'
      refine ⟨(t.1 :: qx'.1, t.2.1 :: qx'.2.1, qx'.2.2), ?_, ?_, ?_⟩
      · simp only [ixPathsFrom, List.mem_flatMap, List.mem_map]
        exact ⟨t, ht, qx', hqx', rfl⟩
      · simp [hk]
      · exact hs

/-- **first-min 选中的 zipper 状态可写回成 `GaugeRule`**：存在一条规则，作用在
`normalizeNet L` 上得到选中状态 `pre ++ cur`。 -/
theorem selected_writeback (L : List Layer) (hL : 1 ≤ L.length) (hstack : StackShaped L) :
    ∃ q : List (List Int) × ZState,
      chooseFirstMinState? (stateLayerPathsFrom layerZipperStep layerZipperFinish
        ((normalizeNet L).layers.length - 1) (start L)) = some q ∧
      ∃ rule : GaugeRule,
        rule.apply (normalizeNet L) = ⟨q.2.1 ++ q.2.2⟩ := by
  obtain ⟨q, hsel, _hsearch⟩ := searchBest_normalizeNet_state_eq_selected L hL hstack
  have hqmem : q ∈ stateLayerPathsFrom layerZipperStep layerZipperFinish
      ((normalizeNet L).layers.length - 1) (start L) := by
    simpa [start] using chooseFirstMinState?_mem hsel
  have hqfull : q ∈ statePathsFrom layerZipperStep layerZipperFinish
      ((normalizeNet L).layers.length - 1) (start L) :=
    mem_statePaths_of_mem_stateLayerPaths hqmem
  obtain ⟨qx, hqx, _hk, hs⟩ := exists_ix_of_mem_statePaths hqfull
  have hvalid : PathValid qx.1 (start L) := ixPaths_valid hqx
  obtain ⟨rule, hrule⟩ := writeback_net L hstack qx.1 hvalid
  have hstate : (run qx.1 (start L)).2 = q.2 := by
    rw [run_snd, ← mem_ixPaths_state hqx]
    exact hs
  refine ⟨q, hsel, rule, ?_⟩
  simpa [hstate] using hrule

/-- **选中状态的规则表写回**：返回完整的 `GaugeRule` 列表，而不是折成单条规则。 -/
theorem selected_writeback_rules (L : List Layer) (hL : 1 ≤ L.length)
    (hstack : StackShaped L) :
    ∃ q : List (List Int) × ZState,
      chooseFirstMinState? (stateLayerPathsFrom layerZipperStep layerZipperFinish
        ((normalizeNet L).layers.length - 1) (start L)) = some q ∧
      ∃ rules : List GaugeRule,
        applyRules rules (normalizeNet L) = ⟨q.2.1 ++ q.2.2⟩ := by
  obtain ⟨q, hsel, _hsearch⟩ := searchBest_normalizeNet_state_eq_selected L hL hstack
  have hqmem : q ∈ stateLayerPathsFrom layerZipperStep layerZipperFinish
      ((normalizeNet L).layers.length - 1) (start L) := by
    simpa [start] using chooseFirstMinState?_mem hsel
  have hqfull : q ∈ statePathsFrom layerZipperStep layerZipperFinish
      ((normalizeNet L).layers.length - 1) (start L) :=
    mem_statePaths_of_mem_stateLayerPaths hqmem
  obtain ⟨qx, hqx, _hk, hs⟩ := exists_ix_of_mem_statePaths hqfull
  have hvalid : PathValid qx.1 (start L) := ixPaths_valid hqx
  obtain ⟨rules, hrule⟩ := writeback_layers L hstack qx.1 hvalid
  have hstate : (run qx.1 (start L)).2 = q.2 := by
    rw [run_snd, ← mem_ixPaths_state hqx]
    exact hs
  refine ⟨q, hsel, rules, ?_⟩
  have hnet : applyRules rules (normalizeNet L) =
      ⟨(run qx.1 (start L)).2.1 ++ (run qx.1 (start L)).2.2⟩ := by
    exact congrArg (fun ls => (⟨ls⟩ : Net)) hrule
  simpa [hstate] using hnet

/-- **选中状态的规则表既安全又保持前向**：first-min 选中的状态存在完整
`GaugeRule` 列表，作用在 `normalizeNet L` 上得到选中网，且整条规则表在起点
层栈上逐条 `Safe`、执行后整网前向输出逐位不变。 -/
theorem selected_writeback_rules_safe (L : List Layer) (hL : 1 ≤ L.length)
    (hstack : StackShaped L) (x : List Trit) :
    ∃ q : List (List Int) × ZState,
      chooseFirstMinState? (stateLayerPathsFrom layerZipperStep layerZipperFinish
        ((normalizeNet L).layers.length - 1) (start L)) = some q ∧
      ∃ rules : List GaugeRule,
        applyRules rules (normalizeNet L) = ⟨q.2.1 ++ q.2.2⟩ ∧
        RulesSafeL rules ((start L).1 ++ (start L).2) x ∧
        (applyRules rules (normalizeNet L)).forward x =
          (normalizeNet L).forward x := by
  obtain ⟨q, hsel, _hsearch⟩ := searchBest_normalizeNet_state_eq_selected L hL hstack
  have hqmem : q ∈ stateLayerPathsFrom layerZipperStep layerZipperFinish
      ((normalizeNet L).layers.length - 1) (start L) := by
    simpa [start] using chooseFirstMinState?_mem hsel
  have hqfull : q ∈ statePathsFrom layerZipperStep layerZipperFinish
      ((normalizeNet L).layers.length - 1) (start L) :=
    mem_statePaths_of_mem_stateLayerPaths hqmem
  obtain ⟨qx, hqx, _hk, hs⟩ := exists_ix_of_mem_statePaths hqfull
  have hvalid : PathValid qx.1 (start L) := ixPaths_valid hqx
  have hstartStack : StackShaped ((start L).1 ++ (start L).2) := by
    simpa [start] using normalizeNet_layers_stackShaped L hstack
  have hstartShaped : StateShaped ((start L).1 ++ (start L).2) :=
    stackShaped_stateShaped _ hstartStack
  have hstate : (run qx.1 (start L)).2 = q.2 := by
    rw [run_snd, ← mem_ixPaths_state hqx]
    exact hs
  have hrule : (applyRules (run qx.1 (start L)).1 (normalizeNet L)).layers =
      (run qx.1 (start L)).2.1 ++ (run qx.1 (start L)).2.2 := by
    simpa [start] using run_spec (normalizeNet L) qx.1 (start L) []
      hvalid hstartShaped rfl
  have hnet : applyRules (run qx.1 (start L)).1 (normalizeNet L) =
      ⟨q.2.1 ++ q.2.2⟩ := by
    have hnet' : applyRules (run qx.1 (start L)).1 (normalizeNet L) =
        ⟨(run qx.1 (start L)).2.1 ++ (run qx.1 (start L)).2.2⟩ :=
      congrArg (fun ls => (⟨ls⟩ : Net)) hrule
    simpa [hstate] using hnet'
  have hsafe : RulesSafeL (run qx.1 (start L)).1
      ((start L).1 ++ (start L).2) x :=
    run_safe qx.1 (start L) x hvalid hstartStack
  have hfwd : (applyRules (run qx.1 (start L)).1 (normalizeNet L)).forward x =
      (normalizeNet L).forward x := by
    simpa [start] using run_forward_eq qx.1 (start L) x hvalid hstartStack
  exact ⟨q, hsel, (run qx.1 (start L)).1, hnet, hsafe, hfwd⟩

/-- **选中状态的单条规则既安全又保持前向**：把完整规则表折成 Rust
`compose_rules` 同形的左嵌套 `Seq`，得到一条 `GaugeRule`，同时给出写回等式、
`Safe` 与前向逐位不变。 -/
theorem selected_writeback_rule_safe (L : List Layer) (hL : 1 ≤ L.length)
    (hstack : StackShaped L) (x : List Trit) :
    ∃ q : List (List Int) × ZState,
      chooseFirstMinState? (stateLayerPathsFrom layerZipperStep layerZipperFinish
        ((normalizeNet L).layers.length - 1) (start L)) = some q ∧
      ∃ rule : GaugeRule,
        rule.apply (normalizeNet L) = ⟨q.2.1 ++ q.2.2⟩ ∧
        rule.Safe (normalizeNet L) x ∧
        (rule.apply (normalizeNet L)).forward x =
          (normalizeNet L).forward x := by
  obtain ⟨q, hsel, rules, hnet, hsafe, hfwd⟩ :=
    selected_writeback_rules_safe L hL hstack x
  refine ⟨q, hsel, foldSeqRules rules, ?_, ?_, ?_⟩
  · rw [foldSeqRules_apply]; exact hnet
  · exact rulesSafeL_foldSeqRules_safe rules ((start L).1 ++ (start L).2) x hsafe
  · rw [foldSeqRules_apply]; exact hfwd

/-- 选中的整张网层表就是 `q.2.1 ++ q.2.2`。 -/
theorem selected_writeback_layers (L : List Layer) (hL : 1 ≤ L.length)
    (hstack : StackShaped L) :
    ∃ q : List (List Int) × ZState,
      chooseFirstMinState? (stateLayerPathsFrom layerZipperStep layerZipperFinish
        ((normalizeNet L).layers.length - 1) (start L)) = some q ∧
      ∃ rule : GaugeRule,
        (rule.apply (normalizeNet L)).layers = q.2.1 ++ q.2.2 := by
  obtain ⟨q, hsel, rule, hrule⟩ := selected_writeback L hL hstack
  exact ⟨q, hsel, rule, by rw [hrule]⟩

end Writeback
end GaugeSearch
end WSP
end TritFormal

-- @proof-triple positive: ixStep_valid
-- @proof-triple negative: selected_writeback_rules_safe
-- @proof-triple hardened: ixPaths_valid
