/-
trit-formal / WSPGaugeChoice.lean

`gauge::canonicalize` 在每层做两件事：`min_layer_key` 枚举全部候选求层键下界，
`choices_at_min_layer_key` 再收集达到该下界的候选编号。`WSPGaugePrefilter` 已证
“首行预筛通过 ∧ 整键最小 ⟺ 整键最小”的谓词语义；本文件把**计算出来的最小值**和
**收集结果**接到同一套候选编号上：

- `KeyLt_iff_lt`：自定义字典序 `KeyLt` 与 Lean `List Int` 自带字典序 `<` 一致；
- `keyLtBool` / `keyLtBool_eq_true_iff`：用 `decide` 给出可执行比较，且与
  `KeyLt` 等价——不经过带 `Classical.choice` 的 `List.min?` 引理；
- `keyMin?` / `candidateMinKey`：choice-free 的列表最小键计算，对应 Rust
  `min_layer_key` 返回的层键；
- `keyMin?_mem` / `keyMin?_isLowerBound` / `candidateMinKey_isLayerLowerBound`：
  算出的最小值确实属于候选键表，且是 `IsLayerLowerBound`；
- `candidateMinKey_prunes`：把 `WSPCanonicalKey.layer_lower_bound_excludes_full_key`
  实例化到真实候选键表——`min_layer_key` 的剪枝依据；
- `keptByMinKey`：按“层键等于算出的最小值”收集候选编号，对应
  `choices_at_min_layer_key` 的 `kept` 结果；
- `keptByMinKey_iff_fullKeyMin`：收集结果恰是 `FullKeyMin` 集合；
- `keptByMinKey_subset_firstRowMin`：这些候选全部通过首行预筛。

边界：`keptByMinKey` 建模的是 `choices_at_min_layer_key` 的**集合结果**，其
best/kept 左到右一遍扫描实现由 `WSPGaugeScan` 覆盖，首行预筛分支由
`WSPGaugeFilterScan` 接上；`layerKey` 仍不含 `scale` 的 f32 位模式、`bias_f32`、
`resid`；`search` 的具体状态转移与预算截断仍未建模。
-/

import Init.Data.List.Lex
import TritFormal.WSPGaugePrefilter
import Init.RCases
import Init.NotationExtra

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeChoice

open CanonicalKey
open GaugeCandidate
open GaugeIndex
open GaugePrefilter

/-! ## 1. `KeyLt` 与 `List Int` 的字典序 -/

/-- 自定义 `KeyLt` 与 `List Int` 自带的字典序 `<` 完全一致。 -/
theorem KeyLt_iff_lt : ∀ a b : List Int, KeyLt a b ↔ a < b
  | [], [] => by
      constructor
      · intro h
        cases h
      · intro h
        exact absurd h (List.not_lt_nil [])
  | [], b :: bs => by
      constructor
      · intro _
        exact List.nil_lt_cons b bs
      · intro _
        exact KeyLt.nil
  | a :: as, [] => by
      constructor
      · intro h
        cases h
      · intro h
        exact absurd h (List.not_lt_nil (a :: as))
  | a :: as, b :: bs => by
      rw [List.cons_lt_cons_iff]
      constructor
      · intro h
        cases h with
        | head hab => exact Or.inl hab
        | tail htail => exact Or.inr ⟨rfl, (KeyLt_iff_lt as bs).mp htail⟩
      · rintro (hlt | ⟨heq, hlt⟩)
        · exact KeyLt.head hlt
        · subst heq
          exact KeyLt.tail ((KeyLt_iff_lt as bs).mpr hlt)

/-! ## 2. 可执行的键比较与最小值 -/

/-- `KeyLt` 的可执行判定：直接用 `List Int` 自带的字典序 `decide`，
    避免把 `min?` 的 `Classical.choice` 引理带进主定理。 -/
def keyLtBool (a b : List Int) : Bool := decide (a < b)

/-- `keyLtBool` 与 `KeyLt` 等价。 -/
theorem keyLtBool_eq_true_iff (a b : List Int) : keyLtBool a b = true ↔ KeyLt a b := by
  rw [keyLtBool, decide_eq_true_eq, KeyLt_iff_lt]

/-- 列表上的可执行最小值：空表 `none`，否则保留当前最小键。相等时保留后者，
    与 Rust `min_layer_key` 只关心键值一致。 -/
def keyMin? : List (List Int) → Option (List Int)
  | [] => none
  | k :: ks =>
      match keyMin? ks with
      | none => some k
      | some m => if keyLtBool k m then some k else some m

/-- `keyMin?` 为空当且仅当原表为空。 -/
theorem keyMin?_eq_none_iff : ∀ xs : List (List Int), keyMin? xs = none ↔ xs = []
  | [] => by simp [keyMin?]
  | k :: ks => by
      cases hmin : keyMin? ks with
      | none => simp [keyMin?, hmin]
      | some m =>
          by_cases hlt : keyLtBool k m = true <;> simp [keyMin?, hmin, hlt]

/-- `keyMin?` 返回的键属于原表。 -/
theorem keyMin?_mem : ∀ {xs : List (List Int)} {m : List Int},
    keyMin? xs = some m → m ∈ xs
  | [], _, h => by simp [keyMin?] at h
  | k :: ks, m, h => by
      cases hmin : keyMin? ks with
      | none =>
          simp [keyMin?, hmin] at h
          subst m
          exact List.mem_cons_self
      | some m0 =>
          by_cases hlt : keyLtBool k m0 = true
          · simp [keyMin?, hmin, hlt] at h
            subst m
            exact List.mem_cons_self
          · simp [keyMin?, hmin, hlt] at h
            subst m
            exact List.mem_cons_of_mem k (keyMin?_mem hmin)

/-- `keyMin?` 返回的键是原表的下界。 -/
theorem keyMin?_isLowerBound : ∀ {xs : List (List Int)} {m : List Int},
    keyMin? xs = some m → ∀ k ∈ xs, ¬ KeyLt k m
  | [], _, h => by simp [keyMin?] at h
  | k0 :: ks, m, h => by
      cases hmin : keyMin? ks with
      | none =>
          simp [keyMin?, hmin] at h
          subst m
          intro x hx hlt
          rcases List.mem_cons.mp hx with rfl | hx'
          · exact KeyLt.asymm hlt hlt
          · have hks : ks = [] := (keyMin?_eq_none_iff ks).mp hmin
            subst ks
            simp at hx'
      | some m0 =>
          have ih := keyMin?_isLowerBound hmin
          by_cases hlt : keyLtBool k0 m0 = true
          · have hm : k0 = m := by simpa [keyMin?, hmin, hlt] using h
            rw [← hm]
            intro x hx hxlt
            rcases List.mem_cons.mp hx with rfl | hx'
            · exact KeyLt.asymm hxlt hxlt
            · exact ih x hx' (KeyLt.trans hxlt ((keyLtBool_eq_true_iff k0 m0).mp hlt))
          · have hm : m0 = m := by simpa [keyMin?, hmin, hlt] using h
            rw [← hm]
            intro x hx hxlt
            rcases List.mem_cons.mp hx with rfl | hx'
            · exact hlt ((keyLtBool_eq_true_iff _ m0).mpr hxlt)
            · exact ih x hx' hxlt

/-- 非空表上 `keyMin?` 一定返回某个键。 -/
theorem keyMin?_some_of_ne_nil : ∀ {xs : List (List Int)}, xs ≠ [] →
    ∃ m, keyMin? xs = some m
  | [], h => absurd rfl h
  | k :: ks, _ => by
      cases hmin : keyMin? ks with
      | none => exact ⟨k, by simp [keyMin?, hmin]⟩
      | some m0 =>
          by_cases hlt : keyLtBool k m0 = true
          · exact ⟨k, by simp [keyMin?, hmin, hlt]⟩
          · exact ⟨m0, by simp [keyMin?, hmin, hlt]⟩

/-- **最小值的唯一性**：若 `m` 属于原表，且表中没有键严格小于 `m`，
则 `keyMin?` 恰好返回 `m`。这把“成员 + 下界”的刻画接到可执行最小值。 -/
theorem keyMin?_eq_some_of_mem_isLowerBound {xs : List (List Int)} {m : List Int}
    (hm : m ∈ xs) (hlb : ∀ k ∈ xs, ¬ KeyLt k m) : keyMin? xs = some m := by
  have hne : xs ≠ [] := by
    rintro rfl
    simp at hm
  obtain ⟨m0, hmin0⟩ := keyMin?_some_of_ne_nil hne
  have hm0 : m0 ∈ xs := keyMin?_mem hmin0
  have hlb0 := keyMin?_isLowerBound hmin0
  rcases KeyLt.trichotomy_total m0 m with hlt | heq | hgt
  · exact absurd hlt (hlb m0 hm0)
  · rw [← heq]
    exact hmin0
  · exact absurd hgt (hlb0 m hm)

/-- **序等价下的最小值传递**：若两张键函数在同一个列表上逐对同序，
且 `a` 是 `f` 键表的最小元，则 `a` 也是 `g` 键表的最小元。
用于把完整路径键的最小性传到骨架键。 -/
theorem keyMin?_map_eq_of_orderIso {α : Type} (l : List α) (f g : α → List Int)
    (h : ∀ a ∈ l, ∀ b ∈ l, KeyLt (f a) (f b) ↔ KeyLt (g a) (g b))
    {a : α} (ha : a ∈ l) (hmin : keyMin? (l.map f) = some (f a)) :
    keyMin? (l.map g) = some (g a) := by
  apply keyMin?_eq_some_of_mem_isLowerBound
  · exact List.mem_map_of_mem ha
  · intro k hk hlt
    rcases List.mem_map.mp hk with ⟨b, hb, rfl⟩
    have hltf : KeyLt (f b) (f a) := (h b hb a ha).mpr hlt
    exact keyMin?_isLowerBound hmin (f b) (List.mem_map_of_mem hb) hltf

/-- **等长键拼接同一尾不影响最小值**：`keyMin?` 与 `++ tail` 可交换。
这是 `fullLayerKey = layerKey ++ layerTail` 在均匀 scale 下把层内最小值
搬到完整层键的关键引理。 -/
theorem keyMin?_map_append_tail_of_length (xs : List (List Int)) (tail : List Int) (n : Nat)
    (hlen : ∀ a ∈ xs, a.length = n) :
    keyMin? (xs.map (fun a => a ++ tail)) = (keyMin? xs).map (fun m => m ++ tail) := by
  induction xs with
  | nil => rfl
  | cons a as ih =>
      have ha : a.length = n := hlen a (by simp)
      have has : ∀ b ∈ as, b.length = n := fun b hb => hlen b (by simp [hb])
      have hrec := ih has
      simp only [List.map_cons, keyMin?]
      rw [hrec]
      cases hmin : keyMin? as with
      | none => rfl
      | some m =>
          have hm : m ∈ as := keyMin?_mem hmin
          have hm_len : m.length = n := has m hm
          have hiff : KeyLt (a ++ tail) (m ++ tail) ↔ KeyLt a m :=
            (KeyLt.append_same_right (a := a) (b := m) (by rw [ha, hm_len]) tail).symm
          by_cases hlt : keyLtBool a m = true
          · have hlt' : keyLtBool (a ++ tail) (m ++ tail) = true :=
              (keyLtBool_eq_true_iff _ _).mpr
                (hiff.mpr ((keyLtBool_eq_true_iff _ _).mp hlt))
            simp [hlt, hlt']
          · have hlt' : keyLtBool (a ++ tail) (m ++ tail) = false := by
              cases h : keyLtBool (a ++ tail) (m ++ tail) with
              | false => rfl
              | true =>
                  exact absurd ((keyLtBool_eq_true_iff _ _).mpr
                    (hiff.mp ((keyLtBool_eq_true_iff _ _).mp h))) hlt
            simp [hlt, hlt']

/-- 候选层键表上的最小值，对应 Rust `min_layer_key` 的返回值。 -/
def candidateMinKey (l : Layer) : Option (List Int) :=
  keyMin? (candidateKeys l)

/-- 算出的最小值属于候选键表。 -/
theorem candidateMinKey_mem {l : Layer} {m : List Int}
    (h : candidateMinKey l = some m) : m ∈ candidateKeys l :=
  keyMin?_mem h

/-- **`min_layer_key` 是层内下界**：没有候选层键严格小于算出的最小值。 -/
theorem candidateMinKey_isLayerLowerBound {l : Layer} {m : List Int}
    (h : candidateMinKey l = some m) :
    IsLayerLowerBound (candidateKeys l) m :=
  keyMin?_isLowerBound h

/-- 候选键表非空时 `min_layer_key` 一定返回某个键。 -/
theorem candidateMinKey_exists (l : Layer) :
    ∃ m, candidateMinKey l = some m := by
  have hcount : 0 < candidateCount l := by
    unfold candidateCount
    exact Nat.mul_pos (fact_pos l.rows) (Nat.two_pow_pos l.rows)
  exact keyMin?_some_of_ne_nil (candidateKeys_ne_nil hcount)

/-- 计算出的最小值确实是一个候选键，并且是层内下界。 -/
theorem exists_candidateMinKey_lowerBound (l : Layer) :
    ∃ m, candidateMinKey l = some m ∧ IsLayerLowerBound (candidateKeys l) m := by
  obtain ⟨m, hm⟩ := candidateMinKey_exists l
  exact ⟨m, hm, candidateMinKey_isLayerLowerBound hm⟩

/-- **`min_layer_key` 剪枝**：若当前最优层键 `best` 严格小于算出的下界 `m`，
    则本层任何候选拼接任意后缀都不可能追上 `best`。 -/
theorem candidateMinKey_prunes {l : Layer} {m : List Int}
    (hm : candidateMinKey l = some m)
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols)
    {best pre bestSuffix candSuffix : List Int}
    (hbestlen : best.length = m.length)
    (hlt : KeyLt best m) :
    ∀ k ∈ candidateKeys l,
      KeyLt (pre ++ best ++ bestSuffix) (pre ++ k ++ candSuffix) := by
  have hm_len : m.length = (layerKey l).length :=
    candidateKeys_equal_length l hw hb hrow m (candidateMinKey_mem hm)
  intro k hk
  exact layer_lower_bound_excludes_full_key (S := candidateKeys l) (lb := m)
    (best := best) (pre := pre)
    (candidateMinKey_isLayerLowerBound hm) (by
      intro k hk
      rw [candidateKeys_equal_length l hw hb hrow k hk, ← hm_len]) hbestlen hlt
    k hk bestSuffix candSuffix

/-! ## 3. `choices_at_min_layer_key` 的 `kept` 结果 -/

/-- 按“层键等于算出的最小值”收集候选编号，保持编号升序。 -/
def keptByMinKey (l : Layer) (m : List Int) : List Nat :=
  (List.range (candidateCount l)).filter
    (fun i => decide (layerKey (candidateLayer l i) = m))

/-- `keptByMinKey` 的成员刻画。 -/
theorem mem_keptByMinKey {l : Layer} {m : List Int} {i : Nat} :
    i ∈ keptByMinKey l m ↔
      i < candidateCount l ∧ layerKey (candidateLayer l i) = m := by
  rw [keptByMinKey, List.mem_filter, List.mem_range]
  constructor
  · rintro ⟨hi, hdec⟩
    exact ⟨hi, of_decide_eq_true hdec⟩
  · rintro ⟨hi, heq⟩
    exact ⟨hi, decide_eq_true heq⟩

/-- `kept` 的编号保持严格升序，和 Rust 的 `Vec<usize>` 展开顺序一致。 -/
theorem keptByMinKey_pairwise_lt (l : Layer) (m : List Int) :
    List.Pairwise (fun a b => a < b) (keptByMinKey l m) := by
  unfold keptByMinKey
  exact List.Pairwise.filter _ List.pairwise_lt_range

/-- `kept` 是候选编号区间 `0..candidateCount l` 的子序列。 -/
theorem keptByMinKey_sublist_range (l : Layer) (m : List Int) :
    (keptByMinKey l m).Sublist (List.range (candidateCount l)) := by
  unfold keptByMinKey
  exact List.filter_sublist

/-- **`kept` 恰好是全键最小元集合**：按算出的最小值收集的候选编号，正是
    `FullKeyMin` 定义的那些编号。 -/
theorem keptByMinKey_iff_fullKeyMin {l : Layer} {m : List Int}
    (hm : candidateMinKey l = some m)
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    ∀ i, i ∈ keptByMinKey l m ↔ FullKeyMin l i := by
  intro i
  constructor
  · intro hi
    rcases mem_keptByMinKey.mp hi with ⟨hcount, hkey⟩
    refine ⟨hcount, ?_⟩
    intro j hj hlt
    have hmem : layerKey (candidateLayer l j) ∈ candidateKeys l :=
      List.mem_map.mpr ⟨j, List.mem_range.mpr hj, rfl⟩
    have hnot := candidateMinKey_isLayerLowerBound hm _ hmem
    rw [← hkey] at hnot
    exact hnot hlt
  · intro hfull
    rcases hfull with ⟨hcount, hmin⟩
    have hi_mem : layerKey (candidateLayer l i) ∈ candidateKeys l :=
      List.mem_map.mpr ⟨i, List.mem_range.mpr hcount, rfl⟩
    have hm_mem : m ∈ candidateKeys l := candidateMinKey_mem hm
    rcases List.mem_map.mp hm_mem with ⟨j, hj, hkeyj⟩
    have hnot_mi : ¬ KeyLt m (layerKey (candidateLayer l i)) := by
      rw [← hkeyj]
      exact hmin j (List.mem_range.mp hj)
    have hnot_im : ¬ KeyLt (layerKey (candidateLayer l i)) m :=
      candidateMinKey_isLayerLowerBound hm _ hi_mem
    have hlen : m.length = (layerKey (candidateLayer l i)).length := by
      rw [candidateKeys_equal_length l hw hb hrow m hm_mem,
        candidateKeys_equal_length l hw hb hrow _ hi_mem]
    rcases KeyLt.trichotomy (b := layerKey (candidateLayer l i)) (a := m) hlen with
      hlt | heq | hgt
    · exact absurd hlt hnot_mi
    · exact mem_keptByMinKey.mpr ⟨hcount, heq.symm⟩
    · exact absurd hgt hnot_im

/-- `kept` 里的候选全部通过首行预筛。 -/
theorem keptByMinKey_subset_firstRowMin {l : Layer} {m : List Int} {i : Nat}
    (hm : candidateMinKey l = some m)
    (hrows : 0 < l.rows)
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols)
    (hi : i ∈ keptByMinKey l m) : FirstRowMin l i := by
  have hfull : FullKeyMin l i :=
    (keptByMinKey_iff_fullKeyMin hm hw hb hrow i).mp hi
  exact fullKeyMin_implies_firstRowMin hrows hw hrow hfull

end GaugeChoice
end WSP
end TritFormal

-- @proof-triple positive: keyLtBool_eq_true_iff
-- @proof-triple negative: exists_candidateMinKey_lowerBound
-- @proof-triple hardened: KeyLt_iff_lt
