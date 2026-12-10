/-
trit-formal / WSPGaugeRule.lean

`WSPGaugeCandidate` 把候选编号落成真实 `Layer` 变换；`WSPGaugeDsl` 把结构规则
落成 `Net → Net`。本文件接中间一段：**候选层恰好由 `swap-adjacent-row` 与
`negate-row` 两类结构规则生成**。

精确地说，`Layer.applySwaps idxs` 按 `idxs` 依次做 `Layer.swapRowsAtAdj`，本文件
证明：

- `Layer.applySwaps_w` / `_b` / `_s`：三张行表分别等于 `WSP.applySwaps` 作用在
  原行表上；
- `applySwaps_eq_signedLayer_false`：若 `l.w` / `l.b` / `l.s` 长度都等于
  `l.rows`，则 `l.applySwaps idxs` 就是候选层
  `signedLayer l (applySwaps idxs (range rows)) (fun _ => false)`；
- `exists_applySwaps_eq_signedLayer_false`：任意 `List.Perm p (range rows)` 都能
  找到一组相邻换位，把原层变成 `p` 对应的无符号候选层；
- `negateRowAt_eq_signedLayer_single`：单行取反 `l.negateRowAt i` 就是恒等置换、
  只在该行置符号位的候选层。

边界：多行取反的序列合成尚未形式化；整条 `swap-adjacent-row` + `negate-row`
规则序列的可复算对拍仍在 Rust 侧
`adjacent_swap_rules_realize_signed_permutation`。本文件的定理不依赖
`Classical.choice`。
-/

import TritFormal.WSPGaugeCandidate

set_option autoImplicit false

namespace TritFormal
namespace WSP

namespace Layer

/-- 依次按 `idxs` 做整行相邻换位。 -/
def applySwaps (idxs : List Nat) (l : Layer) : Layer :=
  idxs.foldl (fun acc i => acc.swapRowsAtAdj i) l

@[simp] theorem applySwaps_nil (l : Layer) : l.applySwaps [] = l := rfl

theorem applySwaps_cons (i : Nat) (is : List Nat) (l : Layer) :
    l.applySwaps (i :: is) = (l.swapRowsAtAdj i).applySwaps is := rfl

@[simp] theorem applySwaps_w (idxs : List Nat) (l : Layer) :
    (l.applySwaps idxs).w = WSP.applySwaps idxs l.w := by
  induction idxs generalizing l with
  | nil => rfl
  | cons i is ih =>
      rw [applySwaps_cons, ih, WSP.applySwaps_cons]
      simp [Layer.swapRowsAtAdj]

@[simp] theorem applySwaps_b (idxs : List Nat) (l : Layer) :
    (l.applySwaps idxs).b = WSP.applySwaps idxs l.b := by
  induction idxs generalizing l with
  | nil => rfl
  | cons i is ih =>
      rw [applySwaps_cons, ih, WSP.applySwaps_cons]
      simp [Layer.swapRowsAtAdj]

@[simp] theorem applySwaps_s (idxs : List Nat) (l : Layer) :
    (l.applySwaps idxs).s = WSP.applySwaps idxs l.s := by
  induction idxs generalizing l with
  | nil => rfl
  | cons i is ih =>
      rw [applySwaps_cons, ih, WSP.applySwaps_cons]
      simp [Layer.swapRowsAtAdj]

@[simp] theorem applySwaps_rows (idxs : List Nat) (l : Layer) :
    (l.applySwaps idxs).rows = l.rows := by
  induction idxs generalizing l with
  | nil => rfl
  | cons i is ih => rw [applySwaps_cons, ih]; simp [Layer.swapRowsAtAdj]

@[simp] theorem applySwaps_cols (idxs : List Nat) (l : Layer) :
    (l.applySwaps idxs).cols = l.cols := by
  induction idxs generalizing l with
  | nil => rfl
  | cons i is ih => rw [applySwaps_cons, ih]; simp [Layer.swapRowsAtAdj]

end Layer

namespace GaugeRuleBridge

open GaugeCandidate
open CanonicalKey

variable {α β : Type}

theorem applySwaps_length (idxs : List Nat) (xs : List α) :
    (WSP.applySwaps idxs xs).length = xs.length := by
  induction idxs generalizing xs with
  | nil => rfl
  | cons i is ih =>
      rw [WSP.applySwaps_cons, ih, CanonicalKey.swapTwoAt_length]

theorem applySwaps_map (idxs : List Nat) (f : α → β) (xs : List α) :
    WSP.applySwaps idxs (xs.map f) = (WSP.applySwaps idxs xs).map f := by
  induction idxs generalizing xs with
  | nil => rfl
  | cons i is ih =>
      rw [WSP.applySwaps_cons, WSP.applySwaps_cons, ← swapTwoAt_map f i xs, ih]

theorem map_range_getD_w (w : List (List Trit)) :
    (List.range w.length).map (fun i => w.getD i ([] : List Trit)) = w := by
  apply List.ext_getElem
  · simp
  · intro i hi1 hi2
    rw [List.getElem_map, List.getElem_range, List.getD_eq_getElem?_getD,
      List.getElem?_eq_getElem hi2]
    rfl

theorem map_range_getD_b (b : List Trit) :
    (List.range b.length).map (fun i => b.getD i .Unknown) = b := by
  apply List.ext_getElem
  · simp
  · intro i hi1 hi2
    rw [List.getElem_map, List.getElem_range, List.getD_eq_getElem?_getD,
      List.getElem?_eq_getElem hi2]
    rfl

theorem map_range_getD_s (s : List Rat) :
    (List.range s.length).map (fun i => s.getD i 1) = s := by
  apply List.ext_getElem
  · simp
  · intro i hi1 hi2
    rw [List.getElem_map, List.getElem_range, List.getD_eq_getElem?_getD,
      List.getElem?_eq_getElem hi2]
    rfl

theorem applySwaps_eq_map_getD_w (idxs : List Nat) (w : List (List Trit)) :
    WSP.applySwaps idxs w =
      (WSP.applySwaps idxs (List.range w.length)).map (fun i => w.getD i []) := by
  conv =>
    lhs
    rw [← map_range_getD_w w]
  rw [applySwaps_map]

theorem applySwaps_eq_map_getD_b (idxs : List Nat) (b : List Trit) :
    WSP.applySwaps idxs b =
      (WSP.applySwaps idxs (List.range b.length)).map (fun i => b.getD i .Unknown) := by
  conv =>
    lhs
    rw [← map_range_getD_b b]
  rw [applySwaps_map]

theorem applySwaps_eq_map_getD_s (idxs : List Nat) (s : List Rat) :
    WSP.applySwaps idxs s =
      (WSP.applySwaps idxs (List.range s.length)).map (fun i => s.getD i 1) := by
  conv =>
    lhs
    rw [← map_range_getD_s s]
  rw [applySwaps_map]

/-- 把 `p.map f` 写成 `finRange` 上的逐下标形式。 -/
theorem map_eq_map_finRange_getD {α : Type} (p : List Nat) (f : Nat → α) :
    p.map f = (List.finRange p.length).map (fun r => f (p.getD r.val 0)) := by
  apply List.ext_getElem
  · simp
  · intro i hi1 hi2
    rw [List.getElem_map, List.getElem_map, List.getElem_finRange]
    rw [getD_eq_getElem (by simpa using hi2)]
    simp

/-- 长度版：`n` 由 `p.length` 给出，避免在目标里重写 `p` 自身。 -/
theorem map_eq_map_finRange_getD_of_length {α : Type} (p : List Nat) (f : Nat → α)
    {n : Nat} (h : p.length = n) :
    p.map f = (List.finRange n).map (fun r => f (p.getD r.val 0)) := by
  subst n
  exact map_eq_map_finRange_getD p f

/-- **无符号候选层 = 相邻换位序列**：`idxs` 依次做整行换位后，得到的层恰好是
`p = applySwaps idxs (range rows)` 对应的候选层（符号全 `false`）。 -/
theorem applySwaps_eq_signedLayer_false (l : Layer) (idxs : List Nat)
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows) (hs : l.s.length = l.rows) :
    l.applySwaps idxs =
      signedLayer l
        (fun r => (WSP.applySwaps idxs (List.range l.rows)).getD r 0)
        (fun _ => false) := by
  have hlen : (WSP.applySwaps idxs (List.range l.rows)).length = l.rows := by
    rw [applySwaps_length, List.length_range]
  have hw' : WSP.applySwaps idxs l.w =
      (WSP.applySwaps idxs (List.range l.rows)).map (fun i => l.w.getD i []) := by
    rw [applySwaps_eq_map_getD_w, hw]
  have hb' : WSP.applySwaps idxs l.b =
      (WSP.applySwaps idxs (List.range l.rows)).map (fun i => l.b.getD i .Unknown) := by
    rw [applySwaps_eq_map_getD_b, hb]
  have hs' : WSP.applySwaps idxs l.s =
      (WSP.applySwaps idxs (List.range l.rows)).map (fun i => l.s.getD i 1) := by
    rw [applySwaps_eq_map_getD_s, hs]
  cases l with
  | mk rows cols w b s =>
    dsimp at hw hb hs hw' hb' hs' hlen ⊢
    rw [Layer.mk.injEq]
    refine ⟨?_, ?_, ?_, ?_, ?_⟩
    · rw [Layer.applySwaps_rows]
      simp [signedLayer]
    · rw [Layer.applySwaps_cols]
      simp [signedLayer]
    · rw [Layer.applySwaps_w, hw']
      simp only [signedLayer, signedRow, Bool.false_eq_true, ite_false, rowAt_eq_getD]
      exact map_eq_map_finRange_getD_of_length _ _ hlen
    · rw [Layer.applySwaps_b, hb']
      simp only [signedLayer, signedBias, Bool.false_eq_true, ite_false, biasAt_eq_getD]
      exact map_eq_map_finRange_getD_of_length _ _ hlen
    · rw [Layer.applySwaps_s, hs']
      simp only [signedLayer, scaleAt_eq_getD]
      exact map_eq_map_finRange_getD_of_length _ _ hlen

/-- 任意行置换都能由一组相邻换位把原层变成对应的无符号候选层。 -/
theorem exists_applySwaps_eq_signedLayer_false (l : Layer) (p : List Nat)
    (hp : List.Perm p (List.range l.rows))
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows) (hs : l.s.length = l.rows) :
    ∃ idxs : List Nat,
      l.applySwaps idxs = signedLayer l (fun r => p.getD r 0) (fun _ => false) := by
  obtain ⟨idxs, hidx⟩ := perm_reachable_by_adjacent_swaps hp.symm
  refine ⟨idxs, ?_⟩
  rw [applySwaps_eq_signedLayer_false l idxs hw hb hs]
  rw [← hidx]

/-! ### 单行取反 -/

/-- 不依赖 `Inhabited` 的 `getD` 取值。`Trit` 没有 `Inhabited` 实例，所以
`GaugeCandidate.getD_eq_getElem` 不能直接用于 `List Trit`。 -/
theorem getD_eq_getElem' {α : Type} (l : List α) (i : Nat) (d : α)
    (h : i < l.length) : l.getD i d = l[i] := by
  rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem h]
  rfl

/-- `Nat` 的自等 `BEq`，绕开 `LawfulBEq` 实例里带 `Classical.choice` 的
`Nat.instTransOrd`。 -/
theorem beq_self_nat (i : Nat) : (i == i) = true := by
  rw [show (i == i) = decide (i = i) from rfl]
  rw [decide_eq_true_eq]

/-- `Nat` 的不等 `BEq`，同样绕开 `LawfulBEq` 实例。 -/
theorem beq_eq_false_nat {i j : Nat} (h : ¬ j = i) : (j == i) = false := by
  rw [show (j == i) = decide (j = i) from rfl]
  rw [decide_eq_false_iff_not]
  exact h

/-- **单行取反 = 恒等置换 + 只在该行取反的候选层**。 -/
theorem negateRowAt_eq_signedLayer_single (l : Layer) (i : Nat)
    (hrows : i < l.rows) (hw : l.w.length = l.rows) (hb : l.b.length = l.rows)
    (hs : l.s.length = l.rows) :
    l.negateRowAt i =
      signedLayer l (fun r => r) (fun r => r == i) := by
  cases l with
  | mk rows cols w b s =>
    dsimp at hrows hw hb hs ⊢
    simp only [Layer.negateRowAt, signedLayer] at ⊢
    rw [Layer.mk.injEq]
    refine ⟨rfl, rfl, ?_, ?_, ?_⟩
    · apply List.ext_getElem
      · rw [List.length_set, List.length_map, List.length_finRange]
        exact hw
      · intro j hj1 hj2
        rw [List.length_map, List.length_finRange] at hj2
        have hjw : j < w.length := by simpa [List.length_set] using hj1
        rw [List.getElem_map, List.getElem_finRange]
        rw [List.getElem_set (l := w) (i := i) (a := (w.getD i []).map Trit.neg) (j := j) hj1]
        by_cases h : i = j
        · subst j
          rw [ite_eq_left rfl, signedRow, rowAt_eq_getD, Fin.val_cast, beq_self_nat i,
            ite_eq_left rfl]
        · have h' : ¬ j = i := fun hh => h hh.symm
          have hbeq : (j == i) = false := beq_eq_false_nat h'
          rw [ite_eq_right h, signedRow, rowAt_eq_getD, Fin.val_cast, hbeq,
            ite_eq_right Bool.false_ne_true,
            getD_eq_getElem' w j [] hjw]
    · apply List.ext_getElem
      · rw [List.length_set, List.length_map, List.length_finRange]
        exact hb
      · intro j hj1 hj2
        rw [List.length_map, List.length_finRange] at hj2
        have hjb : j < b.length := by simpa [List.length_set] using hj1
        rw [List.getElem_map, List.getElem_finRange]
        rw [List.getElem_set (l := b) (i := i) (a := (b.getD i .Unknown).neg) (j := j) hj1]
        by_cases h : i = j
        · subst j
          rw [ite_eq_left rfl, signedBias, Fin.val_cast, beq_self_nat i, ite_eq_left rfl,
            biasAt_eq_getD]
        · have h' : ¬ j = i := fun hh => h hh.symm
          have hbeq : (j == i) = false := beq_eq_false_nat h'
          rw [ite_eq_right h, signedBias, Fin.val_cast, Fin.val_mk, hbeq,
            ite_eq_right Bool.false_ne_true, biasAt_eq_getD,
            getD_eq_getElem' b j .Unknown hjb]
    · apply List.ext_getElem
      · rw [List.length_map, List.length_finRange]
        exact hs
      · intro j hj1 hj2
        rw [List.length_map, List.length_finRange] at hj2
        rw [List.getElem_map, List.getElem_finRange]
        rw [scaleAt_eq_getD, Fin.val_cast, getD_eq_getElem' s j 1 hj1]

end GaugeRuleBridge
end WSP
end TritFormal

