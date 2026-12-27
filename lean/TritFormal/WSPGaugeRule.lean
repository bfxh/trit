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
  只在该行置符号位的候选层；
- `negateRowAt_signedLayer`：单行取反作用在任意候选层上，等于翻转该行符号位；
- `applyNegs_eq_signedLayer`：任意一串 `negate-row` 作用在候选层上，仍是候选层，
  最终符号位由折叠翻转给出；
- `applySwaps_applyNegs_eq_signedLayer_false`：先做相邻换位、再做任意取反序列，
  结果就是置换由换位序列给出、符号位由取反折叠给出的候选层；
- `exists_applyNegs_eq_signedLayer`：任意符号位 `signs` 都能由一串 `negate-row`
  从全 `false` 的候选层得到；
- `exists_applySwaps_applyNegs_eq_signedLayer`：任意置换 `p` 和任意符号位 `signs`
  都能由「相邻换位序列 + 取反序列」得到对应的 `signedLayer`。

边界：这是规则序列的**存在性**，不直接给出 Rust 候选表按编号取序列的算法；端到端
`canonicalize` refinement 仍未证。整条规则序列的可复算对拍仍在 Rust 侧
`adjacent_swap_rules_realize_signed_permutation`。本文件的定理不依赖
`Classical.choice`。
-/

import TritFormal.WSPGaugeCandidate
import Init.RCases
import Init.Omega
import Init.NotationExtra
import TritFormal.WSPNetLayers
import TritFormal.WSPGaugeRowNet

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

/-- 依次按 `idxs` 做整行取反。 -/
def applyNegs (idxs : List Nat) (l : Layer) : Layer :=
  idxs.foldl (fun acc i => acc.negateRowAt i) l

@[simp] theorem applyNegs_nil (l : Layer) : l.applyNegs [] = l := rfl

theorem applyNegs_cons (i : Nat) (is : List Nat) (l : Layer) :
    l.applyNegs (i :: is) = (l.negateRowAt i).applyNegs is := rfl

/-- 依次按 `idxs` 做整列相邻换位。这是 `swap-adjacent-row` 对下一层诱导出的
    列动作。 -/
def applyColSwaps (idxs : List Nat) (l : Layer) : Layer :=
  idxs.foldl (fun acc i => acc.swapColsAtAdj i) l

@[simp] theorem applyColSwaps_nil (l : Layer) : l.applyColSwaps [] = l := rfl

theorem applyColSwaps_cons (i : Nat) (is : List Nat) (l : Layer) :
    l.applyColSwaps (i :: is) = (l.swapColsAtAdj i).applyColSwaps is := rfl

/-- 依次按 `idxs` 做整列取反。这是 `negate-row` 对下一层诱导出的列动作。 -/
def applyColNegs (idxs : List Nat) (l : Layer) : Layer :=
  idxs.foldl (fun acc i => acc.negateColAt i) l

@[simp] theorem applyColNegs_nil (l : Layer) : l.applyColNegs [] = l := rfl

theorem applyColNegs_cons (i : Nat) (is : List Nat) (l : Layer) :
    l.applyColNegs (i :: is) = (l.negateColAt i).applyColNegs is := rfl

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

/-- 按符号位取反一行后，再整行取反，等于翻转符号位。 -/
theorem signedRow_neg (row : List Trit) (b : Bool) :
    (signedRow row b).map Trit.neg = signedRow row (!b) := by
  cases b <;> simp [signedRow, List.map_map, Function.comp_def, Trit.neg_neg]

/-- 按符号位取反一个偏置后，再取反，等于翻转符号位。 -/
theorem signedBias_neg (x : Trit) (b : Bool) :
    (signedBias x b).neg = signedBias x (!b) := by
  cases b <;> simp [signedBias, Trit.neg_neg]

/-- `signedLayer` 的 `w` 表在第 `i` 行（`i < rows`）的 `getD` 展开。 -/
theorem signedLayer_w_getD (l : Layer) (p : Nat → Nat) (signs : Nat → Bool)
    (i : Nat) (hi : i < l.rows) :
    (List.map (fun r : Fin l.rows => signedRow (rowAt l.w (p r.val)) (signs r.val))
      (List.finRange l.rows)).getD i [] =
      signedRow (rowAt l.w (p i)) (signs i) := by
  rw [getD_eq_getElem' _ _ _ (by simp [hi])]
  rw [List.getElem_map, List.getElem_finRange]
  rw [Fin.val_cast, Fin.val_mk]

/-- `signedLayer` 的 `b` 表在第 `i` 行的 `getD` 展开。 -/
theorem signedLayer_b_getD (l : Layer) (p : Nat → Nat) (signs : Nat → Bool)
    (i : Nat) (hi : i < l.rows) :
    (List.map (fun r : Fin l.rows => signedBias (biasAt l.b (p r.val)) (signs r.val))
      (List.finRange l.rows)).getD i .Unknown =
      signedBias (biasAt l.b (p i)) (signs i) := by
  rw [getD_eq_getElem' _ _ _ (by simp [hi])]
  rw [List.getElem_map, List.getElem_finRange]
  rw [Fin.val_cast, Fin.val_mk]

/-- **单行取反作用在候选层上**：把第 `i` 行的符号位翻转。 -/
theorem negateRowAt_signedLayer (l : Layer) (p : Nat → Nat) (signs : Nat → Bool)
    (i : Nat) (hi : i < l.rows) :
    (signedLayer l p signs).negateRowAt i =
      signedLayer l p (fun r => if r = i then !signs r else signs r) := by
  cases l with
  | mk rows cols w b s =>
    dsimp at hi ⊢
    simp only [Layer.negateRowAt, signedLayer] at ⊢
    rw [Layer.mk.injEq]
    refine ⟨rfl, rfl, ?_, ?_, ?_⟩
    · apply List.ext_getElem
      · rw [List.length_set, List.length_map, List.length_finRange,
          List.length_map, List.length_finRange]
      · intro j hj1 hj2
        rw [List.length_map, List.length_finRange] at hj2
        rw [List.getElem_map, List.getElem_finRange]
        rw [List.getElem_set (l := List.map (fun r : Fin rows =>
          signedRow (rowAt w (p r.val)) (signs r.val)) (List.finRange rows))
          (i := i) (a := List.map Trit.neg ((List.map (fun r : Fin rows =>
            signedRow (rowAt w (p r.val)) (signs r.val)) (List.finRange rows)).getD i []))
          (j := j) hj1]
        by_cases h : i = j
        · subst j
          rw [ite_eq_left rfl]
          rw [signedLayer_w_getD (⟨rows, cols, w, b, s⟩ : Layer) p signs i hi]
          rw [signedRow_neg]
          rw [Fin.val_cast, Fin.val_mk, ite_eq_left rfl]
        · have h' : ¬ j = i := fun hh => h hh.symm
          rw [ite_eq_right h]
          rw [List.getElem_map, List.getElem_finRange, Fin.val_cast, Fin.val_mk,
            ite_eq_right h']
    · apply List.ext_getElem
      · rw [List.length_set, List.length_map, List.length_finRange,
          List.length_map, List.length_finRange]
      · intro j hj1 hj2
        rw [List.length_map, List.length_finRange] at hj2
        rw [List.getElem_map, List.getElem_finRange]
        rw [List.getElem_set (l := List.map (fun r : Fin rows =>
          signedBias (biasAt b (p r.val)) (signs r.val)) (List.finRange rows))
          (i := i) (a := ((List.map (fun r : Fin rows =>
            signedBias (biasAt b (p r.val)) (signs r.val)) (List.finRange rows)).getD i .Unknown).neg)
          (j := j) hj1]
        by_cases h : i = j
        · subst j
          rw [ite_eq_left rfl]
          rw [signedLayer_b_getD (⟨rows, cols, w, b, s⟩ : Layer) p signs i hi]
          rw [signedBias_neg]
          rw [Fin.val_cast, Fin.val_mk, ite_eq_left rfl]
        · have h' : ¬ j = i := fun hh => h hh.symm
          rw [ite_eq_right h]
          rw [List.getElem_map, List.getElem_finRange, Fin.val_cast, Fin.val_mk,
            ite_eq_right h']
    · apply List.ext_getElem
      · rfl
      · intro j hj1 hj2
        rfl

/-- 任意一串整行取反作用在候选层上，仍然是候选层；符号位由折叠翻转给出。 -/
theorem applyNegs_eq_signedLayer (l : Layer) (p : Nat → Nat) (signs : Nat → Bool)
    (idxs : List Nat) (hbound : ∀ i ∈ idxs, i < l.rows) :
    (signedLayer l p signs).applyNegs idxs =
      signedLayer l p
        (idxs.foldl (fun s i => fun r => if r = i then !s r else s r) signs) := by
  induction idxs generalizing signs with
  | nil => rfl
  | cons i is ih =>
      rw [Layer.applyNegs_cons, negateRowAt_signedLayer _ _ _ i (hbound i (by simp))]
      rw [ih (fun r => if r = i then !signs r else signs r)
        (fun j hj => hbound j (List.mem_cons_of_mem i hj))]
      rfl

/-- **换位序列 + 取反序列 = 带符号候选层**：先做 `swap-adjacent-row` 的整行
换位，再做任意一串 `negate-row`，结果仍是 `signedLayer`，置换由换位序列给出、
符号位由取反序列折叠给出。 -/
theorem applySwaps_applyNegs_eq_signedLayer_false (l : Layer) (sidxs nidxs : List Nat)
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows) (hs : l.s.length = l.rows)
    (hbound : ∀ i ∈ nidxs, i < l.rows) :
    (l.applySwaps sidxs).applyNegs nidxs =
      signedLayer l
        (fun r => (WSP.applySwaps sidxs (List.range l.rows)).getD r 0)
        (nidxs.foldl (fun s i => fun r => if r = i then !s r else s r)
          (fun _ => false)) := by
  rw [applySwaps_eq_signedLayer_false l sidxs hw hb hs]
  exact applyNegs_eq_signedLayer l _ (fun _ => false) nidxs hbound

/-- 候选层只依赖符号位在 `0..rows-1` 上的取值。 -/
theorem signedLayer_congr (l : Layer) (p : Nat → Nat) {s1 s2 : Nat → Bool}
    (h : ∀ r < l.rows, s1 r = s2 r) :
    signedLayer l p s1 = signedLayer l p s2 := by
  cases l with
  | mk rows cols w b s =>
    simp only [signedLayer]
    rw [Layer.mk.injEq]
    refine ⟨rfl, rfl, ?_, ?_, rfl⟩
    · apply List.map_congr_left
      intro r hr
      have hr' : r.val < rows := by simp
      rw [h r.val hr']
    · apply List.map_congr_left
      intro r hr
      have hr' : r.val < rows := by simp
      rw [h r.val hr']

/-- 取反序列可拼接。 -/
theorem applyNegs_append (xs ys : List Nat) (l : Layer) :
    l.applyNegs (xs ++ ys) = (l.applyNegs xs).applyNegs ys := by
  induction xs generalizing l with
  | nil => rfl
  | cons i is ih => simp [Layer.applyNegs_cons, ih]

/-- 按行号从小到大收集需要取反的行。 -/
def negListFrom (signs : Nat → Bool) : Nat → List Nat
  | 0 => []
  | n + 1 => negListFrom signs n ++ (if signs n then [n] else [])

theorem mem_negListFrom_lt (signs : Nat → Bool) :
    ∀ {n i : Nat}, i ∈ negListFrom signs n → i < n := by
  intro n
  induction n with
  | zero =>
      intro i hi
      simp [negListFrom] at hi
  | succ n ih =>
      intro i hi
      simp [negListFrom] at hi
      rcases hi with hi | hi
      · exact Nat.lt_succ_of_lt (ih hi)
      · by_cases h : signs n = true
        · simp [h] at hi
          subst i
          exact Nat.lt_succ_self n
        · simp [h] at hi

/-- 前 `n` 行的取反序列，把全 `false` 的符号位翻成 `signs` 在前 `n` 行的值。 -/
theorem applyNegs_negListFrom (l : Layer) (p : Nat → Nat) (signs : Nat → Bool) :
    ∀ n, n ≤ l.rows →
      (signedLayer l p (fun _ => false)).applyNegs (negListFrom signs n) =
        signedLayer l p (fun r => if r < n then signs r else false) := by
  intro n
  induction n with
  | zero =>
      intro _hn
      simp only [negListFrom, Layer.applyNegs_nil]
      apply signedLayer_congr
      intro r hr
      simp
  | succ n ih =>
      intro hn
      have hnlt : n < l.rows := Nat.lt_of_succ_le hn
      rw [negListFrom, applyNegs_append, ih (Nat.le_of_lt hnlt)]
      by_cases hsign : signs n = true
      · rw [ite_eq_left hsign]
        rw [Layer.applyNegs_cons, Layer.applyNegs_nil]
        rw [negateRowAt_signedLayer _ _ _ n hnlt]
        apply signedLayer_congr
        intro r hr
        by_cases hrn : r = n
        · subst r
          simp [hsign]
        · by_cases hlt : r < n
          · have hlt' : r < n + 1 := Nat.lt_succ_of_lt hlt
            simp [hrn, hlt, hlt']
          · have hge' : ¬ r < n + 1 := by omega
            simp [hrn, hlt, hge']
      · rw [ite_eq_right hsign]
        rw [Layer.applyNegs_nil]
        apply signedLayer_congr
        intro r hr
        by_cases hrn : r = n
        · subst r
          simp [hsign]
        · by_cases hlt : r < n
          · have hlt' : r < n + 1 := Nat.lt_succ_of_lt hlt
            simp [hrn, hlt, hlt']
          · have hge' : ¬ r < n + 1 := by omega
            simp [hrn, hlt, hge']

/-- 任意符号位都能由一串 `negate-row` 从全 `false` 的候选层得到。 -/
theorem exists_applyNegs_eq_signedLayer (l : Layer) (p : Nat → Nat) (signs : Nat → Bool) :
    ∃ nidxs : List Nat,
      (∀ i ∈ nidxs, i < l.rows) ∧
        (signedLayer l p (fun _ => false)).applyNegs nidxs = signedLayer l p signs := by
  refine ⟨negListFrom signs l.rows, ?_, ?_⟩
  · intro i hi
    exact Nat.lt_of_lt_of_le (mem_negListFrom_lt signs hi) (Nat.le_refl l.rows)
  · rw [applyNegs_negListFrom l p signs l.rows (Nat.le_refl _)]
    apply signedLayer_congr
    intro r hr
    simp [hr]

/-- **任意带符号候选层 = 相邻换位序列 + 取反序列**：给定置换 `p` 和任意符号位
`signs`，都存在一组 `swap-adjacent-row` 和一组 `negate-row`，把原层变成对应的
`signedLayer`。 -/
theorem exists_applySwaps_applyNegs_eq_signedLayer (l : Layer) (p : List Nat)
    (signs : Nat → Bool) (hp : List.Perm p (List.range l.rows))
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows) (hs : l.s.length = l.rows) :
    ∃ sidxs nidxs : List Nat,
      (l.applySwaps sidxs).applyNegs nidxs =
        signedLayer l (fun r => p.getD r 0) signs := by
  obtain ⟨sidxs, hsw⟩ := exists_applySwaps_eq_signedLayer_false l p hp hw hb hs
  obtain ⟨nidxs, _hbound, hneg⟩ :=
    exists_applyNegs_eq_signedLayer l (fun r => p.getD r 0) signs
  refine ⟨sidxs, nidxs, ?_⟩
  rw [hsw, hneg]

end GaugeRuleBridge
end WSP
end TritFormal




-- @proof-triple positive: map_eq_map_finRange_getD_of_length
-- @proof-triple negative: exists_applySwaps_eq_signedLayer_false
-- @proof-triple hardened: applySwaps_eq_map_getD_w
