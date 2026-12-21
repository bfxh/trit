/-
trit-formal / WSPGaugeRowTable.lean

Rust `choices_at_min_layer_key` 并不枚举全部候选的首行键求 `best_row`，而是用
`rows × 2` 的行/符号表压缩：每一行取正、反两种带符号行键，表上最小值即
`best_row`。`WSPGaugeFilterScan.firstRowAllowed` 目前按 `candidateCount` 个候选
首行键枚举；本文件证明两种最小值相同，并把 allowed 表换成行表版本：

- `rowKey` / `rowKeys`：单行带符号键与 `rows × 2` 行键表；
- `rowIndex`：让候选首行恰好是给定行/符号的显式编号
  `r * (rows-1)! * 2^rows + mask`；`permAt_mul_fact_head` 证明它的置换首项是 `r`；
- `exists_candidate_rowKey`：每个行键都出现在候选首行键表里；
- `firstRowKey_mem_rowKeys`：每个候选首行键都出现在行键表里；
- `firstRowMinKey_eq_rowMinKey`：两张表的最小值相同；
- `rowAllowed` / `rowAllowed_iff_firstRowMin`：用行表最小值定义的 allowed 表
  与 `FirstRowMin` 等价；
- `rowKeys_getElem?`：行键表在 `r * 2 + sign` 位置恰好是 `rowKey l r s`；
- `rowAllowedTable` / `rowAllowedTable_getElem?` / `rowAllowed_eq_table_lookup`：
  `rowAllowed l i` 等于 Rust `allowed[perm[0] * 2 + usize::from(signs[0])]`
  的查表结果，逐分支对拍首行预筛。

边界：`rowKeys` 仍是 Lean 的 `List`，没有建模 Rust 的只读切片/迭代器代价；
`layerKey` 仍不含 `scale` 的 f32 位模式、`bias_f32`、`resid`。
主定理均为 `[propext, Quot.sound]`，无 `Classical.choice`。
-/

import TritFormal.WSPGaugeFilterScan
import Init.RCases
import Init.Omega
import Init.NotationExtra
import TritFormal.WSPNetLayers

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeRowTable

open CanonicalKey
open GaugeCandidate
open GaugeChoice
open GaugeScanFilter
open GaugeIndex
open GaugePrefilter
open GaugeScan

theorem permAt_mul_fact_head {n r : Nat} (hn : 0 < n) (hr : r < n) :
    (permAt n (r * fact (n - 1))).getD 0 0 = r := by
  cases n with
  | zero => omega
  | succ m =>
      unfold permAt
      rw [List.range_succ_eq_map]
      have hb : 0 < fact m := fact_pos m
      have hdiv : r * fact m / fact m = r := by
        rw [Nat.mul_comm r (fact m), Nat.mul_div_right r hb]
      rw [unrank_cons (x := 0) (xs := List.map Nat.succ (List.range m))]
      · simp only [Nat.add_sub_cancel, List.length_map, List.length_range,
          List.getD_cons_zero]
        have hopt : (0 :: List.map Nat.succ (List.range m))[r * fact m / fact m]? = some r := by
          rw [hdiv]
          cases r with
          | zero => simp
          | succ k =>
              have hk : k < m := by omega
              simp [hk]
        exact (List.getElem?_eq_some_iff.mp hopt).2
      · simp only [Nat.add_sub_cancel, List.length_map, List.length_range,
          List.length_cons]
        rw [hdiv]
        simpa using hr

def rowKey (l : Layer) (r : Nat) (s : Bool) : List Int :=
  (signedRow (rowAt l.w r) s).map Trit.toInt

def rowKeys (l : Layer) : List (List Int) :=
  (List.range l.rows).flatMap (fun r => [rowKey l r false, rowKey l r true])

theorem mem_rowKeys {l : Layer} {k : List Int} :
    k ∈ rowKeys l ↔ ∃ r, r < l.rows ∧ (k = rowKey l r false ∨ k = rowKey l r true) := by
  unfold rowKeys
  rw [List.mem_flatMap]
  constructor
  · rintro ⟨r, hr, hk⟩
    rw [List.mem_range] at hr
    rw [List.mem_cons, List.mem_singleton] at hk
    exact ⟨r, hr, hk⟩
  · rintro ⟨r, hr, hk⟩
    exact ⟨r, List.mem_range.mpr hr, by simp [hk]⟩

theorem firstRowKey_mem_rowKeys {l : Layer} {i : Nat}
    (hrows : 0 < l.rows) (hi : i < candidateCount l) :
    firstRowKey l i ∈ rowKeys l := by
  have hperm_lt : (candidatePerm l.rows i).getD 0 0 < l.rows :=
    candidatePerm_lt (by simpa [candidateCount] using hi) hrows
  rw [mem_rowKeys]
  refine ⟨(candidatePerm l.rows i).getD 0 0, hperm_lt, ?_⟩
  cases hsign : (candidateSigns l.rows i).getD 0 false
  · left
    rw [List.getD_eq_getElem?_getD] at hsign
    simp [firstRowKey, rowKey, candidateFirstRow, hsign]
  · right
    rw [List.getD_eq_getElem?_getD] at hsign
    simp [firstRowKey, rowKey, candidateFirstRow, hsign]

/-- 行表前缀版本：只用前 `n` 行的 `2n` 个带符号行键。 -/
def rowKeysUpTo (l : Layer) (n : Nat) : List (List Int) :=
  (List.range n).flatMap (fun r => [rowKey l r false, rowKey l r true])

theorem rowKeys_eq_rowKeysUpTo (l : Layer) : rowKeys l = rowKeysUpTo l l.rows := rfl

theorem rowKeysUpTo_succ (l : Layer) (n : Nat) :
    rowKeysUpTo l (n + 1) =
      rowKeysUpTo l n ++ [rowKey l n false, rowKey l n true] := by
  unfold rowKeysUpTo
  rw [List.range_succ, List.flatMap_append]
  simp

theorem sum_map_const (n c : Nat) :
    (List.map (fun _ => c) (List.range n)).sum = c * n := by
  induction n with
  | zero => simp
  | succ n ih =>
      rw [List.range_succ, List.map_append]
      simp [ih, Nat.mul_succ]

theorem length_rowKeysUpTo (l : Layer) (n : Nat) :
    (rowKeysUpTo l n).length = 2 * n := by
  unfold rowKeysUpTo
  rw [List.length_flatMap]
  simp [sum_map_const]

/-- Rust 行表下标：`row * 2 + usize::from(sign)`。 -/
def rowTableIndex (s : Bool) : Nat := if s then 1 else 0

theorem rowKeysUpTo_getElem? (l : Layer) {r n : Nat} (hr : r < n) (s : Bool) :
    (rowKeysUpTo l n)[r * 2 + rowTableIndex s]? = some (rowKey l r s) := by
  induction n with
  | zero => omega
  | succ n ih =>
      rw [rowKeysUpTo_succ]
      by_cases hrn : r < n
      · have hidx : r * 2 + rowTableIndex s < (rowKeysUpTo l n).length := by
          rw [length_rowKeysUpTo]
          cases s <;> simp [rowTableIndex] <;> omega
        rw [List.getElem?_append_left hidx]
        exact ih hrn
      · have hre : r = n := by omega
        subst r
        rw [List.getElem?_append_right (by
          rw [length_rowKeysUpTo]
          omega)]
        have hsub : n * 2 + rowTableIndex s - (rowKeysUpTo l n).length = rowTableIndex s := by
          rw [length_rowKeysUpTo]
          omega
        rw [hsub]
        cases s <;> simp [rowTableIndex]

/-- **行表按下标取值**：第 `r` 行、符号 `s` 的行键恰在 `r * 2 + sign` 位置，
    与 Rust `row_keys[perm[0] * 2 + usize::from(signs[0])]` 的数组下标一致。 -/
theorem rowKeys_getElem? (l : Layer) {r : Nat} (hr : r < l.rows) (s : Bool) :
    (rowKeys l)[r * 2 + rowTableIndex s]? = some (rowKey l r s) := by
  rw [rowKeys_eq_rowKeysUpTo]
  exact rowKeysUpTo_getElem? l hr s

/-- 候选首行键就是 `perm[0]` 行、`signs[0]` 符号的行键。 -/
theorem firstRowKey_eq_rowKey (l : Layer) (i : Nat) :
    firstRowKey l i =
      rowKey l ((candidatePerm l.rows i).getD 0 0)
        ((candidateSigns l.rows i).getD 0 false) := by
  simp [firstRowKey, rowKey, candidateFirstRow]

def rowMask (s : Bool) : Nat := if s then 1 else 0

def rowIndex (n r : Nat) (s : Bool) : Nat :=
  r * fact (n - 1) * 2 ^ n + rowMask s

theorem rowMask_lt {n : Nat} (hn : 0 < n) (s : Bool) : rowMask s < 2 ^ n := by
  cases s
  · simp [rowMask]
    exact Nat.two_pow_pos n
  · simp [rowMask]
    exact Nat.ne_of_gt hn

theorem rowIndex_div {n r : Nat} {s : Bool} (hm : rowMask s < 2 ^ n) :
    rowIndex n r s / 2 ^ n = r * fact (n - 1) := by
  unfold rowIndex
  rw [Nat.mul_comm (r * fact (n - 1)) (2 ^ n)]
  rw [Nat.mul_add_div (Nat.two_pow_pos n) (r * fact (n - 1)) (rowMask s)]
  rw [Nat.div_eq_of_lt hm, Nat.add_zero]

theorem rowIndex_mod {n r : Nat} {s : Bool} (hm : rowMask s < 2 ^ n) :
    rowIndex n r s % 2 ^ n = rowMask s := by
  unfold rowIndex
  rw [Nat.mul_comm (r * fact (n - 1)) (2 ^ n)]
  rw [Nat.mul_add_mod (2 ^ n) (r * fact (n - 1)) (rowMask s)]
  rw [Nat.mod_eq_of_lt hm]

theorem rowIndex_lt {n r : Nat} {s : Bool} (hn : 0 < n) (hr : r < n)
    (hm : rowMask s < 2 ^ n) :
    rowIndex n r s < fact n * 2 ^ n := by
  unfold rowIndex
  have hrank : r * fact (n - 1) < fact n := by
    cases n with
    | zero => omega
    | succ m =>
        have hfm : 0 < fact m := fact_pos m
        have h := Nat.mul_lt_mul_of_pos_right hr hfm
        simpa [fact_succ] using h
  have hstep : r * fact (n - 1) * 2 ^ n + rowMask s <
      (r * fact (n - 1) + 1) * 2 ^ n := by
    rw [Nat.succ_mul]
    exact Nat.add_lt_add_left hm _
  have hle : (r * fact (n - 1) + 1) * 2 ^ n ≤ fact n * 2 ^ n :=
    Nat.mul_le_mul_right _ (Nat.succ_le_of_lt hrank)
  exact Nat.lt_of_lt_of_le hstep hle

theorem candidatePerm_rowIndex {n r : Nat} {s : Bool} (hn : 0 < n) (hr : r < n) :
    (candidatePerm n (rowIndex n r s)).getD 0 0 = r := by
  unfold candidatePerm signedCandidate
  rw [rowIndex_div (rowMask_lt hn s)]
  exact permAt_mul_fact_head hn hr

theorem candidateSigns_rowIndex {n r : Nat} {s : Bool} (hn : 0 < n) :
    (candidateSigns n (rowIndex n r s)).getD 0 false = s := by
  unfold candidateSigns signedCandidate
  rw [rowIndex_mod (rowMask_lt hn s)]
  cases n with
  | zero => omega
  | succ m =>
      rw [maskBits, List.range_succ_eq_map]
      cases s
      · rw [rowMask]
        rfl
      · rw [rowMask]
        rfl

theorem rowIndex_lt_candidateCount {l : Layer} {r : Nat} {s : Bool}
    (hrows : 0 < l.rows) (hr : r < l.rows) :
    rowIndex l.rows r s < candidateCount l := by
  rw [candidateCount]
  exact rowIndex_lt hrows hr (rowMask_lt hrows s)

theorem exists_candidate_rowKey {l : Layer} {r : Nat} {s : Bool}
    (hrows : 0 < l.rows) (hr : r < l.rows) :
    ∃ i, i < candidateCount l ∧ firstRowKey l i = rowKey l r s := by
  refine ⟨rowIndex l.rows r s, rowIndex_lt_candidateCount hrows hr, ?_⟩
  unfold firstRowKey rowKey candidateFirstRow
  rw [candidatePerm_rowIndex hrows hr, candidateSigns_rowIndex hrows]

/-- 行/符号表的最小值，对应 Rust `choices_at_min_layer_key` 的 `best_row`。 -/
def rowMinKey (l : Layer) : Option (List Int) :=
  keyMin? (rowKeys l)

theorem rowKeys_ne_nil (l : Layer) (hrows : 0 < l.rows) : rowKeys l ≠ [] := by
  obtain ⟨i, hi, _⟩ := exists_candidate_rowKey (l := l) (r := 0) (s := false) hrows hrows
  have hmem : firstRowKey l i ∈ rowKeys l := firstRowKey_mem_rowKeys hrows hi
  intro hnil
  rw [hnil] at hmem
  simp at hmem

theorem rowMinKey_exists (l : Layer) (hrows : 0 < l.rows) :
    ∃ m, rowMinKey l = some m := by
  exact keyMin?_some_of_ne_nil (rowKeys_ne_nil l hrows)

/-- 行键 `rowKey l r s` 一定出现在候选首行键表里。 -/
theorem rowKey_mem_firstRowKeys {l : Layer} {r : Nat} {s : Bool}
    (hrows : 0 < l.rows) (hr : r < l.rows) :
    rowKey l r s ∈ firstRowKeys l := by
  obtain ⟨i, hi, hfirst⟩ := exists_candidate_rowKey hrows hr (s := s)
  rw [firstRowKeys]
  exact List.mem_map.mpr ⟨i, List.mem_range.mpr hi, hfirst⟩

/-- **候选首行键表与行/符号表的最小值相同**：Rust 用 `rows × 2` 行键表压缩
    求 `best_row`，与枚举全部候选首行键求最小值等价。 -/
theorem firstRowMinKey_eq_rowMinKey {l : Layer}
    (hrows : 0 < l.rows) (hw : l.w.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    firstRowMinKey l = rowMinKey l := by
  obtain ⟨m, hm⟩ := firstRowMinKey_exists l
  obtain ⟨r, hr⟩ := rowMinKey_exists l hrows
  have hm_mem : m ∈ firstRowKeys l := keyMin?_mem hm
  have hm_lb : IsLayerLowerBound (firstRowKeys l) m := keyMin?_isLowerBound hm
  have hr_mem : r ∈ rowKeys l := keyMin?_mem hr
  have hr_lb : IsLayerLowerBound (rowKeys l) r := keyMin?_isLowerBound hr
  have hm_row : m ∈ rowKeys l := by
    rcases List.mem_map.mp hm_mem with ⟨k, hk, hkey⟩
    rw [← hkey]
    exact firstRowKey_mem_rowKeys hrows (List.mem_range.mp hk)
  have hnot_m_r : ¬ KeyLt m r := hr_lb _ hm_row
  have hr_candidate : ∃ i, i < candidateCount l ∧ firstRowKey l i = r := by
    rw [mem_rowKeys] at hr_mem
    rcases hr_mem with ⟨k, hk, hkf | hkt⟩
    · obtain ⟨i, hi, hfirst⟩ := exists_candidate_rowKey hrows hk (s := false)
      exact ⟨i, hi, by rw [hkf, ← hfirst]⟩
    · obtain ⟨i, hi, hfirst⟩ := exists_candidate_rowKey hrows hk (s := true)
      exact ⟨i, hi, by rw [hkt, ← hfirst]⟩
  have hnot_r_m : ¬ KeyLt r m := by
    rcases hr_candidate with ⟨i, hi, hfirst⟩
    have h := hm_lb _ (List.mem_map.mpr ⟨i, List.mem_range.mpr hi, rfl⟩)
    simpa [hfirst] using h
  have hlen : m.length = r.length := by
    rcases List.mem_map.mp hm_mem with ⟨km, hkm, hmkey⟩
    rcases hr_candidate with ⟨kr, hkr, hrkey⟩
    rw [← hmkey, ← hrkey]
    rw [firstRowKey_length l km hrows (List.mem_range.mp hkm) hw hrow,
      firstRowKey_length l kr hrows hkr hw hrow]
  rcases KeyLt.trichotomy (b := r) (a := m) hlen with hlt | heq | hgt
  · exact absurd hlt hnot_m_r
  · rw [hm, hr, heq]
  · exact absurd hgt hnot_r_m
/-- 行表最小值版 allowed：对应 Rust `choices_at_min_layer_key` 的 `best_row` 预筛。 -/
def rowAllowed (l : Layer) (i : Nat) : Bool :=
  if i < candidateCount l then
    match rowMinKey l with
    | none => false
    | some m => decide (firstRowKey l i = m)
  else false

theorem rowAllowed_eq_firstRowAllowed {l : Layer} {i : Nat}
    (hrows : 0 < l.rows) (hw : l.w.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    rowAllowed l i = firstRowAllowed l i := by
  unfold rowAllowed firstRowAllowed
  rw [firstRowMinKey_eq_rowMinKey hrows hw hrow]
  rfl

theorem rowAllowed_iff_firstRowMin {l : Layer} {i : Nat}
    (hrows : 0 < l.rows) (hw : l.w.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    rowAllowed l i = true ↔ FirstRowMin l i := by
  rw [rowAllowed_eq_firstRowAllowed hrows hw hrow]
  exact firstRowAllowed_iff_firstRowMin hrows hw hrow

/-- 行表版 allowed 的单个表项：行 `r`、符号 `s` 的行键是否达到 `best_row`。 -/
def rowAllowedAt (l : Layer) (r : Nat) (s : Bool) : Bool :=
  match rowMinKey l with
  | none => false
  | some m => decide (rowKey l r s = m)

theorem rowAllowed_eq_rowAllowedAt (l : Layer) {i : Nat}
    (hi : i < candidateCount l) :
    rowAllowed l i = rowAllowedAt l ((candidatePerm l.rows i).getD 0 0)
      ((candidateSigns l.rows i).getD 0 false) := by
  unfold rowAllowed rowAllowedAt
  rw [ite_eq_left hi]
  rw [firstRowKey_eq_rowKey]

/-- Rust 的 `allowed` 表：`row_keys` 逐项与 `best_row` 比较。 -/
def rowAllowedTable (l : Layer) : List Bool :=
  match rowMinKey l with
  | none => []
  | some m => (rowKeys l).map (fun k => decide (k = m))

theorem rowAllowedTable_getElem? (l : Layer) {r : Nat} (hrows : 0 < l.rows)
    (hr : r < l.rows) (s : Bool) :
    (rowAllowedTable l)[r * 2 + rowTableIndex s]? = some (rowAllowedAt l r s) := by
  unfold rowAllowedTable rowAllowedAt
  cases h : rowMinKey l with
  | none =>
      obtain ⟨m, hm⟩ := rowMinKey_exists l hrows
      rw [h] at hm
      simp at hm
  | some m =>
      rw [List.getElem?_map, rowKeys_getElem? l hr s]
      rfl

/-- **首行预筛的逐分支对拍**：`rowAllowed l i` 等于 Rust
    `allowed[perm[0] * 2 + usize::from(signs[0])]` 的查表结果。 -/
theorem rowAllowed_eq_table_lookup (l : Layer) {i : Nat}
    (hrows : 0 < l.rows) (hi : i < candidateCount l) :
    rowAllowed l i =
      ((rowAllowedTable l)[
        (candidatePerm l.rows i).getD 0 0 * 2 +
          rowTableIndex ((candidateSigns l.rows i).getD 0 false)]?).getD false := by
  rw [rowAllowedTable_getElem? l hrows
    (candidatePerm_lt (by simpa [candidateCount] using hi) hrows)
    ((candidateSigns l.rows i).getD 0 false)]
  simp [rowAllowed_eq_rowAllowedAt l hi]

end GaugeRowTable
end WSP
end TritFormal

-- @proof-triple positive: rowAllowed_eq_table_lookup
-- @proof-triple negative: rowKeys_ne_nil
-- @proof-triple hardened: rowAllowed_iff_firstRowMin
