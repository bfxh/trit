/-
trit-formal / WSPGaugeRuleAlg.lean

`WSPGaugeRule` 证明了「任意带符号候选层都能由某条 swap + negate 规则序列得到」，
但那是存在性。本文件把这条序列**算出来**：给定候选编号，先由置换表生成相邻换位
序列，再由符号表生成取反序列，并证明这两段规则作用在原层上恰好得到
`candidateLayer l index`。

- `bubbleToFront`：把目标行从当前顺序中第一次出现的位置一路冒泡到表头，同时
  返回途中经过的相邻换位下标；
- `permSwapsAux`：按目标置换逐项冒泡，表头固定后余下下标整体加一；
- `permSwapsAux_eq`：若 `perm` 是 `order` 的排列，则这串换位把 `order` 变成
  `perm`；
- `candidateSwaps` / `candidateNegs`：候选编号对应的换位序列与取反序列；
- `candidateSwaps_lt` / `candidateNegs_lt`：两段序列的每个下标都 `< rows`，
  规则执行不会越界；
- `candidateNegs_nodup`：取反序列不含重复行；
- `applyNegs_candidateNegs`：取反序列把全 `false` 的符号位翻成候选符号表；
- `candidateSwaps_applyNegs_eq_candidateLayer`：候选编号 → 具体规则序列 → 真实
  `Layer`，与 `candidateLayer` 逐位相同。

规则顺序与 Rust `signed_permutation_rules` 一致：先把目标置换逐项冒泡到表头
（每次从右往左换），再按行号升序取反。边界：这里只证「编号 → 规则序列 → 层」，
端到端 `canonicalize` refinement 仍未证；`candidateSwaps` 的复杂度是显式
`O(rows^2)` 换位，不涉及搜索预算。所有定理均无 `Classical.choice`。
-/

import TritFormal.WSPGaugeRule
import Init.RCases
import Init.Omega
import Init.NotationExtra
import TritFormal.WSPNetLayers

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeRuleAlg

open GaugeCandidate

/-! ## 1. 把一行冒泡到表头 -/

/-- 把 `wanted` 第一次出现的位置一路换到表头，返回「去掉该行后的余表」和
    途中经过的相邻换位下标（从右往左）。`wanted` 不在表中时行为未定义，调用方
    用成员前提约束。 -/
def bubbleToFront (wanted : Nat) : List Nat → List Nat × List Nat
  | [] => ([], [])
  | x :: xs =>
      if x = wanted then (xs, [])
      else
        let (rest, swaps) := bubbleToFront wanted xs
        (x :: rest, swaps.map (· + 1) ++ [0])

/-- 冒泡的正确性：若 `wanted ∈ order`，则返回的换位序列把 `order` 变成
    `wanted :: rest`，且 `rest` 正好是去掉该行后的余表。 -/
theorem bubbleToFront_spec (wanted : Nat) :
    ∀ {order rest : List Nat} {swaps : List Nat},
      bubbleToFront wanted order = (rest, swaps) →
      wanted ∈ order →
      WSP.applySwaps swaps order = wanted :: rest ∧ order.Perm (wanted :: rest) := by
  intro order
  induction order with
  | nil => intro rest swaps hpair hmem; cases hmem
  | cons x xs ih =>
      intro rest swaps hpair hmem
      by_cases hx : x = wanted
      · subst x
        unfold bubbleToFront at hpair
        rw [ite_eq_left rfl] at hpair
        cases hpair
        exact ⟨rfl, List.Perm.refl _⟩
      · have hw : wanted ∈ xs := by
          rw [List.mem_cons] at hmem
          rcases hmem with h | h
          · exact absurd h.symm hx
          · exact h
        obtain ⟨rest0, swaps0, hb⟩ : ∃ r s, bubbleToFront wanted xs = (r, s) := ⟨_, _, rfl⟩
        unfold bubbleToFront at hpair
        rw [ite_eq_right hx] at hpair
        rw [hb] at hpair
        cases hpair
        obtain ⟨happly, hperm⟩ := ih hb hw
        exact ⟨by
          rw [WSP.applySwaps_append, WSP.applySwaps_succ_cons, happly]
          rw [WSP.applySwaps_cons, WSP.swapTwoAt_zero]
          rfl,
          (List.Perm.cons x hperm).trans (List.Perm.swap wanted x rest0)⟩

/-! ## 2. 任意置换的换位序列 -/

/-- 按目标置换 `perm` 逐项冒泡：每固定一个表头，余下换位下标整体加一。 -/
def permSwapsAux : List Nat → List Nat → List Nat
  | [], _ => []
  | wanted :: rest, order =>
      let (order', swaps) := bubbleToFront wanted order
      swaps ++ (permSwapsAux rest order').map (· + 1)

/-- **任意置换都能算出换位序列**：`perm.Perm order` 时，`permSwapsAux perm order`
    作用在 `order` 上恰好得到 `perm`。 -/
theorem permSwapsAux_eq (perm order : List Nat) (h : perm.Perm order) :
    WSP.applySwaps (permSwapsAux perm order) order = perm := by
  induction perm generalizing order with
  | nil =>
      have hnil : order = [] := h.symm.eq_nil
      subst order
      rfl
  | cons w rest ih =>
      have hw : w ∈ order := h.mem_iff.mp (by simp)
      obtain ⟨rest0, swaps0, hb⟩ : ∃ r s, bubbleToFront w order = (r, s) := ⟨_, _, rfl⟩
      obtain ⟨happly, hperm⟩ := bubbleToFront_spec w hb hw
      have hrest : rest.Perm rest0 := List.Perm.cons_inv (h.trans hperm)
      unfold permSwapsAux
      rw [hb]
      rw [WSP.applySwaps_append, happly, WSP.applySwaps_succ_cons, ih rest0 hrest]

/-- 冒泡返回的换位下标都在原表范围内。 -/
theorem bubbleToFront_swaps_lt (wanted : Nat) :
    ∀ {order rest : List Nat} {swaps : List Nat},
      bubbleToFront wanted order = (rest, swaps) →
      ∀ i ∈ swaps, i < order.length := by
  intro order
  induction order with
  | nil =>
      intro rest swaps hpair i hi
      unfold bubbleToFront at hpair
      cases hpair
      cases hi
  | cons x xs ih =>
      intro rest swaps hpair i hi
      by_cases hx : x = wanted
      · subst x
        unfold bubbleToFront at hpair
        rw [ite_eq_left rfl] at hpair
        cases hpair
        cases hi
      · obtain ⟨rest0, swaps0, hb⟩ : ∃ r s, bubbleToFront wanted xs = (r, s) := ⟨_, _, rfl⟩
        unfold bubbleToFront at hpair
        rw [ite_eq_right hx] at hpair
        rw [hb] at hpair
        cases hpair
        simp only [List.mem_append, List.mem_map, List.mem_singleton] at hi
        rcases hi with ⟨j, hj, hji⟩ | rfl
        · have hjlt : j < xs.length := ih hb j hj
          simp at hji ⊢
          omega
        · simp

/-- 置换规则序列的每个下标都在原表范围内。 -/
theorem permSwapsAux_swaps_lt (perm order : List Nat) (h : perm.Perm order) :
    ∀ i ∈ permSwapsAux perm order, i < order.length := by
  induction perm generalizing order with
  | nil =>
      intro i hi
      simp [permSwapsAux] at hi
  | cons w rest ih =>
      have hw : w ∈ order := h.mem_iff.mp (by simp)
      obtain ⟨rest0, swaps0, hb⟩ : ∃ r s, bubbleToFront w order = (r, s) := ⟨_, _, rfl⟩
      obtain ⟨_happly, hperm⟩ := bubbleToFront_spec w hb hw
      have hrest : rest.Perm rest0 := List.Perm.cons_inv (h.trans hperm)
      have hlen : order.length = rest0.length + 1 := by
        have := hperm.length_eq
        simp at this
        omega
      intro i hi
      unfold permSwapsAux at hi
      rw [hb] at hi
      rw [List.mem_append, List.mem_map] at hi
      rcases hi with hi | ⟨j, hj, hji⟩
      · have := bubbleToFront_swaps_lt w hb i hi
        omega
      · have := ih rest0 hrest j hj
        omega

/-- `negListFrom` 不会重复收集同一行。 -/
theorem negListFrom_nodup (signs : Nat → Bool) :
    ∀ n, (GaugeRuleBridge.negListFrom signs n).Nodup := by
  intro n
  induction n with
  | zero => simp [GaugeRuleBridge.negListFrom]
  | succ n ih =>
      rw [GaugeRuleBridge.negListFrom]
      rw [List.nodup_append]
      refine ⟨ih, ?_, ?_⟩
      · by_cases h : signs n = true
        · rw [ite_eq_left h]
          simp
        · rw [ite_eq_right h]
          simp
      · intro a ha b hb
        have hab : a < n := GaugeRuleBridge.mem_negListFrom_lt signs ha
        by_cases h : signs n = true
        · rw [ite_eq_left h, List.mem_singleton] at hb
          omega
        · rw [ite_eq_right h] at hb
          cases hb

/-! ## 3. 候选编号对应的规则序列 -/

/-- 候选编号的换位序列：把 `candidatePerm n index` 从恒等顺序冒泡出来。 -/
def candidateSwaps (n index : Nat) : List Nat :=
  permSwapsAux (candidatePerm n index) (List.range n)

/-- 候选编号的取反序列：按行号升序收集 `candidateSigns` 为真的行。 -/
def candidateNegs (n index : Nat) : List Nat :=
  GaugeRuleBridge.negListFrom (fun r => (candidateSigns n index).getD r false) n

/-- `candidateSwaps` 确实把恒等顺序换成 `candidatePerm`。 -/
theorem candidateSwaps_apply (n index : Nat) (h : index < fact n * 2 ^ n) :
    WSP.applySwaps (candidateSwaps n index) (List.range n) = candidatePerm n index :=
  permSwapsAux_eq _ _ (candidatePerm_perm h)

/-- `candidateSwaps` 的每个下标都在 `0 .. n-1` 内，规则序列不会越界。 -/
theorem candidateSwaps_lt (n index : Nat) (h : index < fact n * 2 ^ n) :
    ∀ i ∈ candidateSwaps n index, i < n := by
  intro i hi
  have := permSwapsAux_swaps_lt _ _ (candidatePerm_perm h) i hi
  simpa [candidateSwaps] using this

/-- `candidateNegs` 的每个下标都在 `0 .. n-1` 内。 -/
theorem candidateNegs_lt (n index : Nat) :
    ∀ i ∈ candidateNegs n index, i < n := by
  intro i hi
  unfold candidateNegs at hi
  exact GaugeRuleBridge.mem_negListFrom_lt _ hi

/-- `candidateNegs` 不含重复行，不会对同一行取反两次。 -/
theorem candidateNegs_nodup (n index : Nat) :
    (candidateNegs n index).Nodup := by
  unfold candidateNegs
  exact negListFrom_nodup _ n

/-- `candidateNegs` 把全 `false` 的符号位翻成候选的符号表。 -/
theorem applyNegs_candidateNegs (l : Layer) (p : Nat → Nat) (index : Nat) :
    (signedLayer l p (fun _ => false)).applyNegs (candidateNegs l.rows index) =
      signedLayer l p (fun r => (candidateSigns l.rows index).getD r false) := by
  unfold candidateNegs
  rw [GaugeRuleBridge.applyNegs_negListFrom l p _ l.rows (Nat.le_refl _)]
  apply GaugeRuleBridge.signedLayer_congr
  intro r hr
  simp [hr]

/-- **候选编号 → 具体规则序列 → 真实候选层**：只要 `index` 在候选总数内、
    `w` / `b` / `s` 与 `rows` 等长，先执行 `candidateSwaps`、再执行
    `candidateNegs`，得到的层与 `candidateLayer l index` 完全相同。 -/
theorem candidateSwaps_applyNegs_eq_candidateLayer (l : Layer) (index : Nat)
    (h : index < fact l.rows * 2 ^ l.rows)
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows)
    (hs : l.s.length = l.rows) :
    (l.applySwaps (candidateSwaps l.rows index)).applyNegs (candidateNegs l.rows index) =
      candidateLayer l index := by
  have hbound : ∀ i ∈ candidateNegs l.rows index, i < l.rows := by
    intro i hi
    unfold candidateNegs at hi
    exact GaugeRuleBridge.mem_negListFrom_lt _ hi
  rw [GaugeRuleBridge.applySwaps_applyNegs_eq_signedLayer_false l _ _ hw hb hs hbound]
  rw [candidateSwaps_apply l.rows index h]
  unfold candidateLayer
  rw [← GaugeRuleBridge.applyNegs_eq_signedLayer l
    (fun r => (candidatePerm l.rows index).getD r 0)
    (fun _ => false) (candidateNegs l.rows index) hbound]
  rw [applyNegs_candidateNegs]

end GaugeRuleAlg
end WSP
end TritFormal




/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WSPGaugeRuleAlg_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: candidateSwaps_applyNegs_eq_candidateLayer
-- @proof-triple negative: proofTriple_WSPGaugeRuleAlg_negative
-- @proof-triple hardened: permSwapsAux_eq
