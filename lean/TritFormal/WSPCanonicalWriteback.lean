/-
trit-formal / WSPCanonicalWriteback.lean

`WSPCanonicalNetZipper` 的叶子状态 `(pre, cur)` 已经给出选中的整张网
`pre ++ cur`，但还没有把它写回成一条可执行的 `GaugeRule` 列表。本文件给
zipper 的每个候选编号补上显式索引路径：

- `step` / `ruleAt`：一步只做两件事——把 `candidateRules` 追加进规则表，
  把 `candidateLayer` 追加进 `pre`、`candidateNextLayer` 改写下一层；
- `run`：按索引表执行，返回累计规则表与最终状态；
- `PathValid`：索引在当前层候选数内，递归到下一步；
- `run_spec`：若起点层表等于 `applyRules rules base`，则执行后累计规则
  作用在 `base` 上恰好得到叶子状态 `pre ++ cur`；
- `writeback_layers` / `writeback_net`：从 `normalizeNet` 的层表出发，
  任一条合法索引路径都存在一条规则表，把原网写成路径终点的整网。

边界：本文件只做“索引路径 → 规则表 → 最终层表”的写回，不证明最终网
就是 first-min 选中的网；把 zipper 状态路径提升成索引路径、以及规则表
整体 `Safe` / 前向不变，见后续增量。所有定理无 `Classical.choice`。
-/

import TritFormal.WSPCanonicalNetZipper
import TritFormal.WSPCanonicalNormalizeSearch
import TritFormal.WSPGaugeRuleSafe
import TritFormal.WSPGaugeRowSort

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
open TritFormal.WSP.GaugeSearch.NormalizeSearch
open TritFormal.WSP.GaugeSearch.NetZipper

/-- zipper 状态：已落定的前缀层与尚未处理的当前层栈。 -/
abbrev ZState := List Layer × List Layer

/-- 走候选编号 `i`：当前层换成 `candidateLayer`，下一层换成
`candidateNextLayer`，当前层从 `cur` 中丢掉。 -/
def step (s : ZState) (i : Nat) : ZState :=
  match s with
  | (pre, l :: L1 :: post) =>
      (pre ++ [candidateLayer l i], candidateNextLayer L1 l i :: post)
  | _ => s

/-- 走候选编号 `i` 时追加的规则表。 -/
def ruleAt (s : ZState) (i : Nat) : List GaugeRule :=
  match s with
  | (pre, l :: _ :: _) => candidateRules pre.length l.rows i
  | _ => []

/-- 按索引表执行，返回累计规则表与最终状态。 -/
def run : List Nat → ZState → List GaugeRule × ZState
  | [], s => ([], s)
  | i :: is, s =>
      let s' := step s i
      let rest := run is s'
      (ruleAt s i ++ rest.1, rest.2)

/-- 索引路径合法：每一步的编号都在当前层候选数内。 -/
def PathValid : List Nat → ZState → Prop
  | [], _ => True
  | i :: is, s =>
      match s with
      | (_, l :: _ :: _) => i < candidateCount l ∧ PathValid is (step s i)
      | _ => False

/-- 从 `normalizeNet` 出发的初始 zipper 状态。 -/
def start (L : List Layer) : ZState := ([], (normalizeNet L).layers)

/-- 一步之后整张网的层栈仍逐层形状合法。 -/
theorem stateShaped_step (pre post : List Layer) (l L1 : Layer) (i : Nat)
    (hi : i < candidateCount l)
    (h : StateShaped (pre ++ l :: L1 :: post)) :
    StateShaped
      ((step (pre, l :: L1 :: post) i).1 ++ (step (pre, l :: L1 :: post) i).2) := by
  intro x hx
  have hx' : x ∈ (pre ++ [candidateLayer l i]) ++
      (candidateNextLayer L1 l i :: post) := by
    simpa [step] using hx
  rw [List.mem_append] at hx'
  rcases hx' with hx' | hx'
  · rw [List.mem_append] at hx'
    rcases hx' with hx' | hx'
    · exact h x (by simp [hx'])
    · rw [List.mem_singleton] at hx'
      subst x
      exact candidateLayer_shaped hi (h l (by simp))
  · rw [List.mem_cons] at hx'
    rcases hx' with rfl | hx'
    · exact candidateNextLayer_shaped (l := l) (L1 := L1) (i := i) (h L1 (by simp))
    · exact h x (by simp [hx'])

/-- **写回不变量**：若当前层表是 `applyRules rules base`，则执行索引表后，
累计规则表作用在 `base` 上恰好得到 `pre ++ cur`。 -/
theorem run_spec (base : Net) (ixs : List Nat) (s : ZState) (rules : List GaugeRule)
    (hvalid : PathValid ixs s)
    (hshape : StateShaped (s.1 ++ s.2))
    (hlayers : (applyRules rules base).layers = s.1 ++ s.2) :
    (applyRules (rules ++ (run ixs s).1) base).layers =
      (run ixs s).2.1 ++ (run ixs s).2.2 := by
  induction ixs generalizing s rules with
  | nil => simpa [run] using hlayers
  | cons i is ih =>
      rcases s with ⟨pre, cur⟩
      cases cur with
      | nil => simp [PathValid] at hvalid
      | cons l rest =>
          cases rest with
          | nil => simp [PathValid] at hvalid
          | cons L1 post =>
              simp only [PathValid, step, ruleAt, run] at hvalid ⊢
              rcases hvalid with ⟨hi, hvalid'⟩
              have hlayerShape : LayerShaped l := hshape l (by simp)
              obtain ⟨hw, hb, _hrow, hs⟩ := hlayerShape
              have hstepLayers :
                  (applyRules (rules ++ candidateRules pre.length l.rows i) base).layers =
                    pre ++ candidateLayer l i :: candidateNextLayer L1 l i :: post := by
                rw [applyRules_append]
                exact candidateRules_apply_next (applyRules rules base) pre post l L1 i hi hw hb hs
                  (by simpa using hlayers)
              have hshape' : StateShaped
                  ((step (pre, l :: L1 :: post) i).1 ++
                    (step (pre, l :: L1 :: post) i).2) :=
                stateShaped_step pre post l L1 i hi (by simpa using hshape)
              have hstepLayers' :
                  (applyRules (rules ++ candidateRules pre.length l.rows i) base).layers =
                    (step (pre, l :: L1 :: post) i).1 ++
                      (step (pre, l :: L1 :: post) i).2 := by
                simpa [step, List.append_assoc] using hstepLayers
              have hrec := ih (s := step (pre, l :: L1 :: post) i)
                (rules := rules ++ candidateRules pre.length l.rows i)
                hvalid' hshape' hstepLayers'
              simpa [run, ruleAt, step, List.append_assoc] using hrec

/-- 从 `normalizeNet` 的层表出发，任一合法索引路径都存在规则表，把原网
写成路径终点的层表。 -/
theorem writeback_layers (L : List Layer) (hstack : StackShaped L) (ixs : List Nat)
    (hvalid : PathValid ixs (start L)) :
    ∃ rules : List GaugeRule,
      (applyRules rules (normalizeNet L)).layers =
        (run ixs (start L)).2.1 ++ (run ixs (start L)).2.2 := by
  refine ⟨(run ixs (start L)).1, ?_⟩
  have hshape : StateShaped ((start L).1 ++ (start L).2) := by
    simpa [start] using
      stackShaped_stateShaped (normalizeNet L).layers
        (normalizeNet_layers_stackShaped L hstack)
  simpa [start] using run_spec (normalizeNet L) ixs (start L) []
    hvalid hshape rfl

/-- 同一条规则表折成单条 `GaugeRule` 后，作用在 `normalizeNet L` 上得到
路径终点的整张网。 -/
theorem writeback_net (L : List Layer) (hstack : StackShaped L) (ixs : List Nat)
    (hvalid : PathValid ixs (start L)) :
    ∃ rule : GaugeRule,
      rule.apply (normalizeNet L) =
        ⟨(run ixs (start L)).2.1 ++ (run ixs (start L)).2.2⟩ := by
  obtain ⟨rules, h⟩ := writeback_layers L hstack ixs hvalid
  refine ⟨foldSeqRules rules, ?_⟩
  rw [foldSeqRules_apply]
  have h' : (⟨(applyRules rules (normalizeNet L)).layers⟩ : Net) =
      ⟨(run ixs (start L)).2.1 ++ (run ixs (start L)).2.2⟩ :=
    congrArg (fun ls => (⟨ls⟩ : Net)) h
  change (⟨(applyRules rules (normalizeNet L)).layers⟩ : Net) =
    ⟨(run ixs (start L)).2.1 ++ (run ixs (start L)).2.2⟩
  exact h'

end Writeback
end GaugeSearch
end WSP
end TritFormal
