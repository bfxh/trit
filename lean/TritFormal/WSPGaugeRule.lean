/-
trit-formal / WSPGaugeRule.lean

`WSPGaugeCandidate` 把候选编号落成真实 `Layer` 变换；`WSPGaugeDsl` 把结构规则
落成 `Net → Net`。本文件接中间一段：**不取反的候选层，恰好是若干次
`swap-adjacent-row` 的作用结果**。

精确地说，`Layer.applySwaps idxs` 按 `idxs` 依次做 `Layer.swapRowsAtAdj`，本文件
证明：

- `Layer.applySwaps_w` / `_b` / `_s`：三张行表分别等于 `WSP.applySwaps` 作用在
  原行表上；
- `applySwaps_eq_signedLayer_false`：若 `l.w` / `l.b` / `l.s` 长度都等于
  `l.rows`，则 `l.applySwaps idxs` 就是候选层
  `signedLayer l (applySwaps idxs (range rows)) (fun _ => false)`；
- `exists_applySwaps_eq_signedLayer_false`：任意 `List.Perm p (range rows)` 都能
  找到一组相邻换位，把原层变成 `p` 对应的无符号候选层。

边界：这里只覆盖置换这一半，`negate-row` 的符号位尚未接到 `signedLayer`；整条
`swap-adjacent-row` + `negate-row` 规则序列的可复算对拍仍在 Rust 侧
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

end GaugeRuleBridge
end WSP
end TritFormal
