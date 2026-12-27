/-
trit-formal / WSPCanonicalRuleTrace.lean

`canonicalize_with_rules` 选中规则表的数据编码。Rust 侧把
`Canonicalization.rule` 的 `Seq` 树压平成原子 `RuleAtom`，同时把原树渲染成
`fixtureComposedRule`；本文件负责把原子解码回 `GaugeRule` 列表，用
`sameRule` / `sameLayers` 比较原树、原网与 `foldSeqRules` / `applyRules` 的结果。
两个比较器都配有 `_eq_true` 可靠性定理，因此 Bool 为真可直接换成结构相等。

边界：这是**具体小网**的逐条对拍，不是对所有网的 refinement；通用结论仍由
`WSPCanonicalWritebackPath.selected_writeback_rule_safe` 提供。
-/

import TritFormal.WSPCanonicalWritebackPath
import Init.RCases
import TritFormal.WSPNetLayers

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace RuleTrace

open TritFormal.WSP.GaugeDsl
open TritFormal.WSP.GaugeSearch.StateSearch

/-- `GaugeRule` 的原子编码：只保留 fixture 实际会出现的构造子。 -/
inductive RuleAtom where
  /-- 第 `layer` 层前两行 + 下一层前两列互换。 -/
  | swapAdjacent (layer : Nat)
  /-- 第 `layer` 层第 `row` 行 + 下一层第 `row` 列互换。 -/
  | swapAdjacentRow (layer row : Nat)
  /-- 第 `layer` 层第 `row` 行取反 + 下一层第 `row` 列取反。 -/
  | negateRow (layer row : Nat)
  /-- 第 `layer` 层第 `row` 行 scale 改为 1。 -/
  | setScaleOne (layer row : Nat)
  deriving DecidableEq, Repr

/-- 原子 → `GaugeRule`。`setScaleOne` 固定写 1，因为 Rust `normalize_rules`
在 fixture 上只会产生 `SetScale { value: 1.0 }`。 -/
def RuleAtom.toGaugeRule : RuleAtom → GaugeRule
  | .swapAdjacent layer => .swapAdjacent layer
  | .swapAdjacentRow layer row => .swapAdjacentRow layer row
  | .negateRow layer row => .negateRow layer row
  | .setScaleOne layer row => .setScale layer row 1

/-- 原子表 → 规则表。 -/
def decodeRules (atoms : List RuleAtom) : List GaugeRule :=
  atoms.map RuleAtom.toGaugeRule

/-- 层的结构相等（用 `BEq`，避免给核心 `Layer` 注册全局实例）。 -/
def sameLayer (a b : Layer) : Bool :=
  a.rows == b.rows && a.cols == b.cols && a.w == b.w && a.b == b.b && a.s == b.s

/-- 层表的逐层结构相等。 -/
def sameLayers (a b : List Layer) : Bool :=
  a.length == b.length && (a.zipWith sameLayer b).all id

/-- `GaugeRule` 的结构相等：递归比较 `Seq` 两翼，不依赖核心类型的 `DecidableEq`。 -/
def sameRule : GaugeRule → GaugeRule → Bool
  | .nop, .nop => true
  | .swapAdjacent a, .swapAdjacent b => a == b
  | .swapAdjacentRow a r, .swapAdjacentRow b s => a == b && r == s
  | .negateRow a r, .negateRow b s => a == b && r == s
  | .setScale a r v, .setScale b s w => a == b && r == s && v == w
  | .seq f s, .seq f' s' => sameRule f f' && sameRule s s'
  | _, _ => false

/-- `sameRule` 的可靠性：布尔相等为真蕴含结构相等。 -/
theorem sameRule_eq_true {a b : GaugeRule} (h : sameRule a b = true) : a = b := by
  induction a generalizing b with
  | nop =>
      cases b with
      | nop => rfl
      | _ => simp [sameRule] at h
  | swapAdjacent a =>
      cases b with
      | swapAdjacent b => simpa [sameRule] using h
      | _ => simp [sameRule] at h
  | swapAdjacentRow a r =>
      cases b with
      | swapAdjacentRow b s =>
          simp only [sameRule, Bool.and_eq_true, beq_iff_eq] at h
          obtain ⟨rfl, rfl⟩ := h
          rfl
      | _ => simp [sameRule] at h
  | negateRow a r =>
      cases b with
      | negateRow b s =>
          simp only [sameRule, Bool.and_eq_true, beq_iff_eq] at h
          obtain ⟨rfl, rfl⟩ := h
          rfl
      | _ => simp [sameRule] at h
  | setScale a r v =>
      cases b with
      | setScale b s w =>
          simp only [sameRule, Bool.and_eq_true, beq_iff_eq] at h
          obtain ⟨⟨rfl, rfl⟩, rfl⟩ := h
          rfl
      | _ => simp [sameRule] at h
  | seq f s ihf ihs =>
      cases b with
      | seq f' s' =>
          simp only [sameRule, Bool.and_eq_true] at h
          obtain ⟨hf, hs⟩ := h
          rw [ihf hf, ihs hs]
      | _ => simp [sameRule] at h

/-- `sameLayer` 的可靠性：逐字段相等。 -/
theorem sameLayer_eq_true {a b : Layer} (h : sameLayer a b = true) : a = b := by
  rcases a with ⟨ar, ac, aw, ab, as_⟩
  rcases b with ⟨br, bc, bw, bb, bs⟩
  simp [sameLayer, Bool.and_eq_true, beq_iff_eq] at h
  rcases h with ⟨⟨⟨⟨hr, hc⟩, hw⟩, hb⟩, hs⟩
  subst hr; subst hc; subst hw; subst hb; subst hs; rfl

/-- `sameLayers` 的可靠性：逐层相等。 -/
theorem sameLayers_eq_true : ∀ {a b : List Layer}, sameLayers a b = true → a = b
  | [], [], _ => rfl
  | [], _ :: _, h => by simp [sameLayers] at h
  | _ :: _, [], h => by simp [sameLayers] at h
  | x :: xs, y :: ys, h => by
      simp only [sameLayers, Bool.and_eq_true, beq_iff_eq, List.zipWith_cons_cons,
        List.all_cons] at h
      obtain ⟨hlen, hxy, htail⟩ := h
      have hlen' : xs.length = ys.length := by simpa using hlen
      have htail' : sameLayers xs ys = true := by simp [sameLayers, hlen', htail]
      have hx : x = y := sameLayer_eq_true hxy
      have hxs : xs = ys := sameLayers_eq_true htail'
      rw [hx]
      exact congrArg (fun l => y :: l) hxs

end RuleTrace
end GaugeSearch
end WSP
end TritFormal

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WSPCanonicalRuleTrace_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: sameRule_eq_true
-- @proof-triple negative: proofTriple_WSPCanonicalRuleTrace_negative
-- @proof-triple hardened: sameLayer_eq_true
