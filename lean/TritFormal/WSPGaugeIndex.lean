import Init.Data.List.Nat.Range
import TritFormal.WSPGaugePerm
import Init.RCases
import Init.Omega
import Init.NotationExtra

/-!
# 候选编号 ↔ 置换：factoradic 反排名的模型

Rust `signed_permutation_at` 用 `index / 2^n` 当置换编号、`index % 2^n` 当掩码，
置换本身由 `permutation_at` 做 factoradic 反排名：第 `i` 位取 `rank / (n-1-i)!`
号剩余元素，余数进入下一位。本文件把这条编号路径建模成 `unrank`，并证明：

- `unrank_perm`：界内编号返回的确实是一个行置换（`List.Perm`）；
- `unrank_inj`：`rank < n!` 时反排名是单射——不同编号不会撞到同一个置换；
- `unrank_lex_strict` / `permAt_lex_strict`：编号越大，置换在字典序中越靠后；
- `permAt_surjective` / `permAt_enumerates_lex`：`0 .. n!-1` 的编号覆盖全部
  `range n` 的排列，且顺序就是字典序——第 `r` 个恰好是字典序第 `r` 个；
- `allMasks_eq_map_maskBits`：数值掩码 `0 .. 2^n-1` 的位模式按“低位在表头”
  枚举，与 `WSPGaugePerm.allMasks` 的递归顺序逐位相同；
- `maskBits_inj` / `maskBits_surjective`：界内掩码与长度 `n` 的布尔表一一对应；
- `permAt_mem_signedOrbit`：返回的置换与掩码落在 `signedOrbit` 里；
- `signedCandidate` / `signedCandidate_bijective`：Rust 的
  `signed_permutation_at(index)` 把高位当置换编号、低位当掩码，`0 .. n!·2^n-1`
  与 `signedOrbit (range n)` 一一对应。

配合 `WSPGaugePerm.signedOrbit_exact` 的 `n! · 2^n` 计数，这就把“编号 → 候选”
完整接回了候选表模型。

公理面：`permAt_surjective` 的计数反证、以及依赖它的
`signedCandidate_surjective` / `signedCandidate_bijective` 带 `Classical.choice`；
`permAt`、`maskBits`、`signedCandidate` 的可执行路径只有 `[propext, Quot.sound]`。
choice 只用于“存在某个编号”的覆盖证明，不进入反排名计算。
-/

namespace TritFormal
namespace WSP
namespace GaugeIndex

/-- 从表中删掉第 `q` 个元素（越界时原样返回）。 -/
def removeAt : List Nat → Nat → List Nat
  | [], _ => []
  | _ :: xs, 0 => xs
  | x :: xs, q + 1 => x :: removeAt xs q

theorem removeAt_length_le (l : List Nat) (q : Nat) : (removeAt l q).length ≤ l.length := by
  induction l generalizing q with
  | nil => simp [removeAt]
  | cons x xs ih =>
      cases q with
      | zero => simp [removeAt]
      | succ q =>
          have := ih q
          simp only [removeAt, List.length_cons]
          omega

theorem removeAt_length_of_lt {l : List Nat} {q : Nat} (h : q < l.length) :
    (removeAt l q).length = l.length - 1 := by
  induction l generalizing q with
  | nil => simp at h
  | cons x xs ih =>
      cases q with
      | zero => simp [removeAt]
      | succ q =>
          simp only [removeAt, List.length_cons]
          have hq : q < xs.length := by simpa using h
          rw [ih hq]
          omega

theorem removeAt_mem {l : List Nat} {q : Nat} {x : Nat} (h : x ∈ removeAt l q) : x ∈ l := by
  induction l generalizing q with
  | nil => simp [removeAt] at h
  | cons y ys ih =>
      cases q with
      | zero =>
          simp only [removeAt, List.mem_cons] at h ⊢
          exact Or.inr h
      | succ q =>
          simp only [removeAt, List.mem_cons] at h ⊢
          rcases h with h | h
          · exact Or.inl h
          · exact Or.inr (ih h)

theorem removeAt_nodup {l : List Nat} (hl : l.Nodup) (q : Nat) : (removeAt l q).Nodup := by
  induction l generalizing q with
  | nil => simp [removeAt]
  | cons x xs ih =>
      rw [List.nodup_cons] at hl
      cases q with
      | zero => simpa [removeAt] using hl.2
      | succ q =>
          simp only [removeAt]
          rw [List.nodup_cons]
          refine ⟨?_, ih hl.2 q⟩
          intro hmem
          exact hl.1 (removeAt_mem hmem)

/-- 把第 `q` 个元素挪到表头，仍是原表的一个排列。 -/
theorem perm_cons_removeAt {l : List Nat} {q : Nat} (h : q < l.length) :
    (l[q] :: removeAt l q).Perm l := by
  induction l generalizing q with
  | nil => simp at h
  | cons x xs ih =>
      cases q with
      | zero =>
          simp only [removeAt]
          rfl
      | succ q =>
          have hq : q < xs.length := by simpa using h
          simp only [removeAt, List.getElem_cons_succ]
          exact List.Perm.trans (List.Perm.swap x xs[q] (removeAt xs q))
            (List.Perm.cons x (ih hq))

theorem fact_pos (n : Nat) : 0 < fact n := by
  induction n with
  | zero => simp [fact]
  | succ n ih =>
      rw [fact_succ]
      exact Nat.mul_pos (by omega) ih

/-- factoradic 反排名：按剩余列表现取第 `rank` 个置换。 -/
def unrank (l : List Nat) (r : Nat) : List Nat :=
  if h : l.length = 0 then []
  else
    let b := fact (l.length - 1)
    let q := r / b
    if hq : q < l.length then
      l[q] :: unrank (removeAt l q) (r % b)
    else []
termination_by l.length
decreasing_by
  rw [removeAt_length_of_lt hq]
  omega

theorem unrank_cons {x : Nat} {xs : List Nat} {r : Nat}
    (hq : r / fact xs.length < (x :: xs).length) :
    unrank (x :: xs) r =
      (x :: xs)[r / fact xs.length] ::
        unrank (removeAt (x :: xs) (r / fact xs.length)) (r % fact xs.length) := by
  rw [unrank]
  simp only [List.length_cons, Nat.succ_sub_one]
  have hq' : r / fact xs.length < xs.length + 1 := by simpa using hq
  rw [dite_eq_right (by simp), dite_eq_left hq']

/-- `a < b * c ⇒ a / b < c`，choice-free 版本（core 的同名引理带 `Classical.choice`）。 -/
theorem div_lt_of_lt_mul {a b c : Nat} (h : a < b * c) : a / b < c := by
  rcases Nat.eq_zero_or_pos b with hb | hb
  · subst hb
    simp at h
  · refine Nat.lt_of_not_ge ?_
    intro hge
    have h1 : c * b ≤ (a / b) * b := Nat.mul_le_mul_right b hge
    have h2 : (a / b) * b ≤ a := Nat.div_mul_le_self a b
    have h3 : c * b ≤ a := Nat.le_trans h1 h2
    have h4 : a < c * b := by simpa [Nat.mul_comm] using h
    exact Nat.not_le_of_lt h4 h3

/-- 界内编号返回的确实是原表的一个排列。 -/
theorem unrank_perm_aux (n : Nat) :
    ∀ (l : List Nat), l.length = n → l.Nodup →
      ∀ r, r < fact n → (unrank l r).Perm l := by
  induction n with
  | zero =>
      intro l hlen _ r _
      have hnil : l = [] := List.length_eq_zero_iff.mp hlen
      subst hnil
      simp [unrank]
  | succ n ih =>
      intro l hlen hl r hr
      cases l with
      | nil => exact Nat.noConfusion hlen
      | cons x xs =>
          have hxs : xs.length = n := by simpa using hlen
          have hb : 0 < fact xs.length := fact_pos _

          have hr_n : r < (n + 1) * fact n := by
            rw [fact_succ] at hr
            exact hr
          have hr' : r < (xs.length + 1) * fact xs.length := by
            simpa [hxs] using hr_n
          have hq : r / fact xs.length < (x :: xs).length := by
            rw [List.length_cons]
            exact div_lt_of_lt_mul (by simpa [Nat.mul_comm] using hr')
          rw [unrank_cons hq]
          have hrest_len : (removeAt (x :: xs) (r / fact xs.length)).length = n := by
            rw [removeAt_length_of_lt hq, List.length_cons, hxs]
            omega
          have hrest_nodup : (removeAt (x :: xs) (r / fact xs.length)).Nodup :=
            removeAt_nodup hl _
          have hmod : r % fact xs.length < fact n := by
            simpa [hxs] using Nat.mod_lt r hb
          have hperm_rest : (unrank (removeAt (x :: xs) (r / fact xs.length))
              (r % fact xs.length)).Perm (removeAt (x :: xs) (r / fact xs.length)) :=
            ih _ hrest_len hrest_nodup _ hmod
          exact List.Perm.trans (List.Perm.cons _ hperm_rest) (perm_cons_removeAt hq)

/-- **反排名在界内是单射**：`rank < n!` 时不同编号不会得到同一个置换。 -/
theorem unrank_inj_aux (n : Nat) :
    ∀ (l : List Nat), l.length = n → l.Nodup →
      ∀ r₁ r₂, r₁ < fact n → r₂ < fact n → unrank l r₁ = unrank l r₂ → r₁ = r₂ := by
  induction n with
  | zero =>
      intro l hlen _ r₁ r₂ h1 h2 _
      have hnil : l = [] := List.length_eq_zero_iff.mp hlen
      subst hnil
      have h1' : r₁ = 0 := by simpa [fact] using h1
      have h2' : r₂ = 0 := by simpa [fact] using h2
      omega
  | succ n ih =>
      intro l hlen hl r₁ r₂ h1 h2 heq
      cases l with
      | nil => exact Nat.noConfusion hlen
      | cons x xs =>
          have hxs : xs.length = n := by simpa using hlen
          have hb : 0 < fact xs.length := fact_pos _

          have hr1_n : r₁ < (n + 1) * fact n := by
            rw [fact_succ] at h1
            exact h1
          have hr2_n : r₂ < (n + 1) * fact n := by
            rw [fact_succ] at h2
            exact h2
          have hr1' : r₁ < (xs.length + 1) * fact xs.length := by
            simpa [hxs] using hr1_n
          have hr2' : r₂ < (xs.length + 1) * fact xs.length := by
            simpa [hxs] using hr2_n
          have hq_of (r : Nat) (hr : r < (xs.length + 1) * fact xs.length) :
              r / fact xs.length < (x :: xs).length := by
            rw [List.length_cons]
            exact div_lt_of_lt_mul (by simpa [Nat.mul_comm] using hr)
          have hq1 := hq_of r₁ hr1'
          have hq2 := hq_of r₂ hr2'
          rw [unrank_cons hq1, unrank_cons hq2] at heq
          injection heq with hhead htail
          have hqeq : r₁ / fact xs.length = r₂ / fact xs.length :=
            (List.Nodup.getElem_inj hl).mp hhead
          rw [← hqeq] at htail
          have hrest_len : (removeAt (x :: xs) (r₁ / fact xs.length)).length = n := by
            rw [removeAt_length_of_lt hq1, List.length_cons, hxs]
            omega
          have hrest_nodup : (removeAt (x :: xs) (r₁ / fact xs.length)).Nodup :=
            removeAt_nodup hl _
          have hmod1 : r₁ % fact xs.length < fact n := by
            simpa [hxs] using Nat.mod_lt r₁ hb
          have hmod2 : r₂ % fact xs.length < fact n := by
            simpa [hxs] using Nat.mod_lt r₂ hb
          have hs : r₁ % fact xs.length = r₂ % fact xs.length :=
            ih _ hrest_len hrest_nodup _ _ hmod1 hmod2 htail
          have hd1 := Nat.div_add_mod r₁ (fact xs.length)
          have hd2 := Nat.div_add_mod r₂ (fact xs.length)
          rw [hqeq, hs] at hd1
          omega

/-- 界内编号返回的确实是原表的一个排列。 -/
theorem unrank_perm {l : List Nat} {r : Nat} (hl : l.Nodup) (hr : r < fact l.length) :
    (unrank l r).Perm l :=
  unrank_perm_aux l.length l rfl hl r hr

/-- 界内编号的反排名是单射。 -/
theorem unrank_inj {l : List Nat} {r₁ r₂ : Nat} (hl : l.Nodup)
    (h1 : r₁ < fact l.length) (h2 : r₂ < fact l.length)
    (heq : unrank l r₁ = unrank l r₂) : r₁ = r₂ :=
  unrank_inj_aux l.length l rfl hl r₁ r₂ h1 h2 heq

/-- 编号 0 返回原表本身（枚举的首项）。 -/
theorem unrank_zero (l : List Nat) : unrank l 0 = l := by
  induction l with
  | nil => simp [unrank]
  | cons x xs ih =>
      have hq : 0 / fact xs.length < (x :: xs).length := by
        simp [List.length_cons]
      rw [unrank_cons hq]
      simp [removeAt, ih]

/-- 删元素保严格递增（`Pairwise (· < ·)`）。 -/
theorem removeAt_pairwise_lt {l : List Nat} (hs : l.Pairwise (· < ·)) (q : Nat) :
    (removeAt l q).Pairwise (· < ·) := by
  induction l generalizing q with
  | nil => simp [removeAt]
  | cons x xs ih =>
      cases q with
      | zero => simpa [removeAt] using hs.tail
      | succ q =>
          rw [removeAt]
          refine List.Pairwise.cons ?_ (ih hs.tail q)
          intro a ha
          exact (List.pairwise_cons.mp hs).1 a (removeAt_mem ha)

/-- 首元素相等时，把严格的字典序抬到 `a :: ·` 上（两侧首元素相同）。 -/
theorem lex_cons_of_eq {a b : Nat} (hab : a = b) {l₁ l₂ : List Nat}
    (h : List.Lex (· < ·) l₁ l₂) : List.Lex (· < ·) (a :: l₁) (b :: l₂) := by
  subst hab
  exact List.Lex.cons h

/-- **反排名保字典序**：严格有序表上，编号越大，置换在字典序中越靠后。 -/
theorem unrank_lex_strict_aux (n : Nat) :
    ∀ (l : List Nat), l.length = n → l.Pairwise (· < ·) →
      ∀ {r r' : Nat}, r < r' → r' < fact n →
        List.Lex (· < ·) (unrank l r) (unrank l r') := by
  induction n with
  | zero =>
      intro l _ _ r r' _ hr'
      have hr1 : r' < 1 := by simpa [fact] using hr'
      exact False.elim (by omega)
  | succ n ih =>
      intro l hlen hs r r' hr hr'
      cases l with
      | nil => exact Nat.noConfusion hlen
      | cons x xs =>
          have hxs : xs.length = n := by simpa using hlen
          have hb : 0 < fact xs.length := fact_pos _
          have hr'_n : r' < (n + 1) * fact n := by
            rw [fact_succ] at hr'
            exact hr'
          have hr'_b : r' < (xs.length + 1) * fact xs.length := by
            simpa [hxs] using hr'_n
          have hr_b : r < (xs.length + 1) * fact xs.length := Nat.lt_trans hr hr'_b
          have hq : r / fact xs.length < (x :: xs).length := by
            rw [List.length_cons]
            exact div_lt_of_lt_mul (by simpa [Nat.mul_comm] using hr_b)
          have hq' : r' / fact xs.length < (x :: xs).length := by
            rw [List.length_cons]
            exact div_lt_of_lt_mul (by simpa [Nat.mul_comm] using hr'_b)
          rw [unrank_cons hq, unrank_cons hq']
          have hqle : r / fact xs.length ≤ r' / fact xs.length :=
            Nat.div_le_div_right (Nat.le_of_lt hr)
          rcases Nat.lt_or_eq_of_le hqle with hlt | heq
          · refine List.Lex.rel ?_
            exact (List.pairwise_iff_getElem.mp hs) _ _ hq hq' hlt
          · have hhead : (x :: xs)[r / fact xs.length] =
                (x :: xs)[r' / fact xs.length] := by
              have h1 := List.getElem?_eq_getElem hq
              have h2 := List.getElem?_eq_getElem hq'
              have hqeq : (x :: xs)[r / fact xs.length]? =
                  (x :: xs)[r' / fact xs.length]? := by
                rw [heq]
              have : some ((x :: xs)[r / fact xs.length]) =
                  some ((x :: xs)[r' / fact xs.length]) := by
                rw [← h1, ← h2]
                exact hqeq
              exact Option.some.inj this
            have hrest_eq : removeAt (x :: xs) (r / fact xs.length) =
                removeAt (x :: xs) (r' / fact xs.length) :=
              congrArg (fun k => removeAt (x :: xs) k) heq
            have hmod_lt : r % fact xs.length < r' % fact xs.length := by
              have hd1 := Nat.div_add_mod r (fact xs.length)
              have hd2 := Nat.div_add_mod r' (fact xs.length)
              rw [← heq] at hd2
              have hb1 := Nat.mod_lt r hb
              have hb2 := Nat.mod_lt r' hb
              omega
            have hrest_len : (removeAt (x :: xs) (r / fact xs.length)).length = n := by
              rw [removeAt_length_of_lt hq, List.length_cons, hxs]
              omega
            have hrest_pairwise : (removeAt (x :: xs) (r / fact xs.length)).Pairwise (· < ·) :=
              removeAt_pairwise_lt hs _
            have hmod_bound : r' % fact xs.length < fact n := by
              simpa [hxs] using Nat.mod_lt r' hb
            rw [← hrest_eq]
            exact lex_cons_of_eq hhead
              (ih (removeAt (x :: xs) (r / fact xs.length)) hrest_len hrest_pairwise
                hmod_lt hmod_bound)

theorem unrank_lex_strict {l : List Nat} (hs : l.Pairwise (· < ·)) {r r' : Nat}
    (hr : r < r') (hr' : r' < fact l.length) :
    List.Lex (· < ·) (unrank l r) (unrank l r') :=
  unrank_lex_strict_aux l.length l rfl hs hr hr'

/-- `List.range n` 无重复，choice-free 版本（core 的 `List.nodup_range` 带 `Classical.choice`）。 -/
theorem range_nodup : ∀ n : Nat, (List.range n).Nodup
  | 0 => by rw [List.range_zero]; exact List.nodup_nil
  | n + 1 => by
      rw [List.range_succ, List.nodup_append]
      refine ⟨range_nodup n, ?_, ?_⟩
      · exact List.nodup_cons.mpr ⟨by simp, List.nodup_nil⟩
      · intro a ha b hb
        simp only [List.mem_singleton] at hb
        subst hb
        have := List.mem_range.mp ha
        omega

/-- `List.range n` 严格递增（choice-free）。 -/
theorem range_pairwise_lt (n : Nat) : (List.range n).Pairwise (· < ·) := by
  rw [List.pairwise_iff_getElem]
  intro i j hi hj hij
  rw [List.getElem_range hi, List.getElem_range hj]
  exact hij

/-- Rust `permutation_at` 的模型：`range n` 上按 factoradic 反排名取置换。 -/
def permAt (n rank : Nat) : List Nat :=
  unrank (List.range n) rank

theorem permAt_perm {n rank : Nat} (hr : rank < fact n) : (permAt n rank).Perm (List.range n) :=
  unrank_perm_aux n (List.range n) (List.length_range (n := n)) (range_nodup n) rank hr

theorem permAt_inj {n : Nat} {r₁ r₂ : Nat} (h1 : r₁ < fact n) (h2 : r₂ < fact n)
    (heq : permAt n r₁ = permAt n r₂) : r₁ = r₂ :=
  unrank_inj_aux n (List.range n) (List.length_range (n := n)) (range_nodup n)
    r₁ r₂ h1 h2 heq

theorem permAt_zero (n : Nat) : permAt n 0 = List.range n :=
  unrank_zero _

/-- **编号顺序保字典序**：`permAt n` 随编号严格递增。 -/
theorem permAt_lex_strict {n r r' : Nat} (hr : r < r') (hr' : r' < fact n) :
    List.Lex (· < ·) (permAt n r) (permAt n r') :=
  unrank_lex_strict_aux n (List.range n) (List.length_range (n := n))
    (range_pairwise_lt n) hr (by simpa using hr')

/-- 编号像无重复：`permAt n` 在 `0 .. n!-1` 上单射。 -/
theorem permAt_image_nodup (n : Nat) :
    ((List.range (fact n)).map (permAt n)).Nodup := by
  unfold List.Nodup
  rw [List.pairwise_map]
  rw [List.pairwise_iff_getElem]
  intro i j hi hj hij
  have hi' : i < fact n := by simpa using hi
  have hj' : j < fact n := by simpa using hj
  intro heq
  have heq' : permAt n i = permAt n j := by simpa using heq
  have : i = j := permAt_inj hi' hj' heq'
  omega

/-- 编号像落在 `permsOf (range n)` 里。 -/
theorem permAt_image_subset_permsOf (n : Nat) :
    ((List.range (fact n)).map (permAt n)) ⊆ permsOf (List.range n) := by
  intro q hq
  rw [List.mem_map] at hq
  rcases hq with ⟨r, hr, rfl⟩
  exact mem_permsOf.mpr (permAt_perm (List.mem_range.mp hr))

/-- `permsOf (range n)` 的每个元素都在编号像里。

证明用计数：若某个排列 `p` 缺失，编号像就落在 `permsOf` 删掉 `p` 的子表里；
像与 `permsOf` 都无重复、长度都是 `n!`，删一个元素后长度只剩 `n!-1`，
和子表长度不等式矛盾。

这条计数引理走 core 的 `List.erase` 长度定理，公理面带 `Classical.choice`；
它只用于“存在某个编号”的证明，`unrank` / `permAt` 的可执行路径仍是 choice-free。 -/
theorem permAt_mem_image_of_mem_permsOf {n : Nat} {p : List Nat}
    (hp : p ∈ permsOf (List.range n)) :
    p ∈ ((List.range (fact n)).map (permAt n)) := by
  by_cases hmem : p ∈ ((List.range (fact n)).map (permAt n))
  · exact hmem
  exfalso
  have hnot := hmem
  have hsubset : ((List.range (fact n)).map (permAt n)) ⊆
      (permsOf (List.range n)).erase p := by
    intro q hq
    have hqperm : q ∈ permsOf (List.range n) := permAt_image_subset_permsOf n hq
    have hne : q ≠ p := by
      intro heq
      exact hnot (heq ▸ hq)
    exact (List.mem_erase_of_ne hne).mpr hqperm
  have hle := List.Nodup.length_le_of_subset (permAt_image_nodup n) hsubset
  have himg_len : ((List.range (fact n)).map (permAt n)).length = fact n := by simp
  have herase_len : ((permsOf (List.range n)).erase p).length =
      (permsOf (List.range n)).length - 1 := List.length_erase_of_mem hp
  have hperms_len : (permsOf (List.range n)).length = fact n := by
    rw [permsOf_len, List.length_range]
  rw [himg_len, herase_len, hperms_len] at hle
  have hpos := fact_pos n
  omega

/-- 编号 `0 .. n!-1` 覆盖 `range n` 的全部排列。 -/
theorem permAt_surjective {n : Nat} {p : List Nat} (hp : p.Perm (List.range n)) :
    ∃ r, r < fact n ∧ permAt n r = p := by
  have hmem : p ∈ ((List.range (fact n)).map (permAt n)) :=
    permAt_mem_image_of_mem_permsOf (mem_permsOf.mpr hp)
  rw [List.mem_map] at hmem
  rcases hmem with ⟨r, hr, hpr⟩
  exact ⟨r, List.mem_range.mp hr, hpr⟩

/-- **精确的字典序枚举**：`0 .. n!-1` 的编号既覆盖全部排列，又严格按字典序
递增。因此 `permAt n r` 就是全部排列按字典序排好后的第 `r` 个（0 起）。 -/
theorem permAt_enumerates_lex (n : Nat) :
    (∀ p : List Nat, p.Perm (List.range n) → ∃ r, r < fact n ∧ permAt n r = p) ∧
    (∀ r r', r < r' → r' < fact n →
      List.Lex (· < ·) (permAt n r) (permAt n r')) :=
  ⟨fun _ hp => permAt_surjective hp, fun _ _ hr hr' => permAt_lex_strict hr hr'⟩

/-- 长度 `n` 的符号模式，第 `i` 位取 `mask` 的第 `i` 个二进制位。 -/
def maskBits (n mask : Nat) : List Bool :=
  (List.range n).map (fun i => (mask / 2 ^ i) % 2 == 1)

theorem maskBits_length (n mask : Nat) : (maskBits n mask).length = n := by
  simp [maskBits]

/-- 第 `i` 位就是 Rust 的 `mask >> i & 1`（写成除 2 的幂）。 -/
theorem maskBits_getElem? {n mask i : Nat} (h : i < n) :
    (maskBits n mask)[i]? = some ((mask / 2 ^ i) % 2 == 1) := by
  simp [maskBits, h]

/-- `maskBits` 的头分解：最低位在表头，高位是 `mask / 2` 的位。 -/
theorem maskBits_succ (n mask : Nat) :
    maskBits (n + 1) mask = ((mask % 2 == 1) :: maskBits n (mask / 2)) := by
  rw [maskBits, List.range_succ_eq_map]
  simp only [List.map_cons, List.map_map]
  congr 1
  · simp
  · apply List.map_congr_left
    intro i _
    simp only [Function.comp_apply]
    rw [Nat.pow_succ, Nat.div_div_eq_div_mul, Nat.mul_comm]

/-- `(range n).flatMap (fun q => [2q, 2q+1]) = range (2n)`。 -/
theorem range_two_mul_flatMap (n : Nat) :
    (List.range n).flatMap (fun q => [2 * q, 2 * q + 1]) = List.range (2 * n) := by
  induction n with
  | zero => simp
  | succ n ih =>
      rw [List.range_succ, List.flatMap_append, ih]
      rw [show 2 * (n + 1) = 2 * n + 2 by omega]
      rw [List.range_succ, List.range_succ]
      simp

/-- **掩码编号就是 `allMasks` 的枚举顺序**：第 `mask` 个符号模式恰好是
`maskBits n mask`，低位在表头。`allMasks` 的 cons 构造与此逐位对齐。 -/
theorem allMasks_eq_map_maskBits (n : Nat) :
    allMasks n = (List.range (2 ^ n)).map (maskBits n) := by
  induction n with
  | zero => simp [allMasks, maskBits]
  | succ n ih =>
      rw [allMasks, ih, List.flatMap_map]
      rw [Nat.pow_succ']
      rw [← range_two_mul_flatMap (2 ^ n)]
      rw [List.map_flatMap]
      simp only [List.map_cons, List.map_nil]
      have hfun : (fun q => [maskBits (n + 1) (2 * q),
          maskBits (n + 1) (2 * q + 1)]) =
          (fun q => [false :: maskBits n q, true :: maskBits n q]) := by
        funext q
        rw [show maskBits (n + 1) (2 * q) = false :: maskBits n q by
          rw [maskBits_succ]
          have hmod : (2 * q) % 2 = 0 := Nat.mul_mod_right 2 q
          have hdiv : (2 * q) / 2 = q := Nat.mul_div_right q (by omega)
          rw [hmod, hdiv]
          rfl]
        rw [show maskBits (n + 1) (2 * q + 1) = true :: maskBits n q by
          rw [maskBits_succ]
          have hmod : (2 * q + 1) % 2 = 1 := by
            rw [Nat.mul_add_mod, Nat.mod_eq_of_lt (by omega)]
          have hdiv : (2 * q + 1) / 2 = q := by
            rw [Nat.mul_add_div (by omega), Nat.div_eq_of_lt (by omega), Nat.add_zero]
          rw [hmod, hdiv]
          rfl]
      rw [hfun]

/-- 界内掩码的位模式在 `allMasks n` 里。 -/
theorem maskBits_mem_allMasks {n m : Nat} (hm : m < 2 ^ n) :
    maskBits n m ∈ allMasks n := by
  rw [allMasks_eq_map_maskBits]
  exact List.mem_map.mpr ⟨m, List.mem_range.mpr hm, rfl⟩

/-- 长度 `n` 的任意布尔表都来自唯一一个界内掩码。 -/
theorem maskBits_surjective {n : Nat} {s : List Bool} (hs : s.length = n) :
    ∃ m, m < 2 ^ n ∧ maskBits n m = s := by
  have hmem : s ∈ ((List.range (2 ^ n)).map (maskBits n)) := by
    rw [← allMasks_eq_map_maskBits]
    exact mem_allMasks.mpr hs
  rw [List.mem_map] at hmem
  rcases hmem with ⟨m, hm, hms⟩
  exact ⟨m, List.mem_range.mp hm, hms⟩

/-- 掩码像无重复。 -/
theorem maskBits_image_nodup (n : Nat) :
    ((List.range (2 ^ n)).map (maskBits n)).Nodup := by
  rw [← allMasks_eq_map_maskBits]
  exact allMasks_nodup n

/-- 界内掩码由位模式唯一决定。 -/
theorem maskBits_inj {n m₁ m₂ : Nat} (h₁ : m₁ < 2 ^ n) (h₂ : m₂ < 2 ^ n)
    (heq : maskBits n m₁ = maskBits n m₂) : m₁ = m₂ := by
  have hnodup := maskBits_image_nodup n
  have hlen₁ : m₁ < ((List.range (2 ^ n)).map (maskBits n)).length := by simpa using h₁
  have hlen₂ : m₂ < ((List.range (2 ^ n)).map (maskBits n)).length := by simpa using h₂
  have hget : ((List.range (2 ^ n)).map (maskBits n))[m₁] =
      ((List.range (2 ^ n)).map (maskBits n))[m₂] := by
    simpa [List.getElem_map, List.getElem_range, h₁, h₂] using heq
  exact (List.Nodup.getElem_inj hnodup (hi := hlen₁) (hj := hlen₂)).mp hget

/-- Rust `signed_permutation_at` 的返回值落在 `signedOrbit` 里。 -/
theorem permAt_mem_signedOrbit {n rank mask : Nat} (hr : rank < fact n)
    (_hm : mask < 2 ^ n) :
    (permAt n rank, maskBits n mask) ∈ signedOrbit (List.range n) := by
  apply mem_signedOrbit.mpr
  constructor
  · exact permAt_perm hr
  · rw [maskBits_length]
    exact (List.length_range (n := n)).symm

/-- Rust `signed_permutation_at(index)` 的模型：高位 `index / 2^n` 是置换编号，
低位 `index % 2^n` 是掩码。 -/
def signedCandidate (n index : Nat) : List Nat × List Bool :=
  (permAt n (index / 2 ^ n), maskBits n (index % 2 ^ n))

/-- 界内 `index` 的候选落在 `signedOrbit` 里。 -/
theorem signedCandidate_mem_signedOrbit {n index : Nat}
    (h : index < fact n * 2 ^ n) :
    signedCandidate n index ∈ signedOrbit (List.range n) := by
  unfold signedCandidate
  have hb : 0 < 2 ^ n := Nat.two_pow_pos n
  have hr : index / 2 ^ n < fact n := by
    exact div_lt_of_lt_mul (by simpa [Nat.mul_comm] using h)
  have hm : index % 2 ^ n < 2 ^ n := Nat.mod_lt _ hb
  exact permAt_mem_signedOrbit hr hm

/-- 界内 `index` 由候选唯一决定：置换编号和掩码两段都单射。 -/
theorem signedCandidate_inj {n i j : Nat} (hi : i < fact n * 2 ^ n)
    (hj : j < fact n * 2 ^ n)
    (heq : signedCandidate n i = signedCandidate n j) : i = j := by
  unfold signedCandidate at heq
  have hpair := Prod.mk.inj heq
  rcases hpair with ⟨hperm, hmask⟩
  have hb : 0 < 2 ^ n := Nat.two_pow_pos n
  have hri : i / 2 ^ n < fact n :=
    div_lt_of_lt_mul (by simpa [Nat.mul_comm] using hi)
  have hrj : j / 2 ^ n < fact n :=
    div_lt_of_lt_mul (by simpa [Nat.mul_comm] using hj)
  have hmi : i % 2 ^ n < 2 ^ n := Nat.mod_lt _ hb
  have hmj : j % 2 ^ n < 2 ^ n := Nat.mod_lt _ hb
  have hrank : i / 2 ^ n = j / 2 ^ n := permAt_inj hri hrj hperm
  have hmask' : i % 2 ^ n = j % 2 ^ n := maskBits_inj hmi hmj hmask
  calc
    i = 2 ^ n * (i / 2 ^ n) + i % 2 ^ n := (Nat.div_add_mod i (2 ^ n)).symm
    _ = 2 ^ n * (j / 2 ^ n) + j % 2 ^ n := by rw [hrank, hmask']
    _ = j := Nat.div_add_mod j (2 ^ n)

/-- 每个 `signedOrbit` 元素都等于某个界内 `index` 的候选。 -/
theorem signedCandidate_surjective {n : Nat} {x : List Nat × List Bool}
    (hx : x ∈ signedOrbit (List.range n)) :
    ∃ index, index < fact n * 2 ^ n ∧ signedCandidate n index = x := by
  rcases x with ⟨p, s⟩
  have hsnd := signedOrbit_sound hx
  rcases hsnd with ⟨hp, hslen⟩
  rcases permAt_surjective hp with ⟨r, hr, hpr⟩
  have hslen' : s.length = n := by simpa using hslen
  rcases maskBits_surjective hslen' with ⟨m, hm, hms⟩
  let index := r * 2 ^ n + m
  refine ⟨index, ?_, ?_⟩
  · dsimp [index]
    have hlt : r * 2 ^ n + m < r * 2 ^ n + 2 ^ n := Nat.add_lt_add_left hm _
    have hle : r * 2 ^ n + 2 ^ n ≤ fact n * 2 ^ n := by
      have hs : r + 1 ≤ fact n := Nat.succ_le_of_lt hr
      have := Nat.mul_le_mul_right (2 ^ n) hs
      simpa [Nat.add_mul] using this
    exact Nat.lt_of_lt_of_le hlt hle
  · dsimp [signedCandidate, index]
    have hdiv : (r * 2 ^ n + m) / 2 ^ n = r := by
      rw [Nat.mul_comm r (2 ^ n), Nat.mul_add_div (Nat.two_pow_pos n),
        Nat.div_eq_of_lt hm, Nat.add_zero]
    have hmod : (r * 2 ^ n + m) % 2 ^ n = m := by
      rw [Nat.mul_comm r (2 ^ n), Nat.mul_add_mod, Nat.mod_eq_of_lt hm]
    rw [hdiv, hmod, hpr, hms]

/-- **精确的符号候选编号**：`0 .. n!·2^n-1` 与 `signedOrbit (range n)` 一一对应，
`index` 的高位就是置换编号、低位就是掩码。 -/
theorem signedCandidate_bijective (n : Nat) :
    (∀ index, index < fact n * 2 ^ n →
      signedCandidate n index ∈ signedOrbit (List.range n)) ∧
    (∀ i j, i < fact n * 2 ^ n → j < fact n * 2 ^ n →
      signedCandidate n i = signedCandidate n j → i = j) ∧
    (∀ x, x ∈ signedOrbit (List.range n) →
      ∃ index, index < fact n * 2 ^ n ∧ signedCandidate n index = x) :=
  ⟨fun _ h => signedCandidate_mem_signedOrbit h,
    fun _ _ hi hj heq => signedCandidate_inj hi hj heq,
    fun _ hx => signedCandidate_surjective hx⟩

end GaugeIndex
end WSP
end TritFormal

-- @proof-triple positive: lex_cons_of_eq
-- @proof-triple negative: signedCandidate_surjective
-- @proof-triple hardened: maskBits_mem_allMasks
