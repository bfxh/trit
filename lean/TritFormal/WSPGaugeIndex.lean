import TritFormal.WSPGaugePerm

/-!
# 候选编号 ↔ 置换：factoradic 反排名的模型

Rust `signed_permutation_at` 用 `index / 2^n` 当置换编号、`index % 2^n` 当掩码，
置换本身由 `permutation_at` 做 factoradic 反排名：第 `i` 位取 `rank / (n-1-i)!`
号剩余元素，余数进入下一位。本文件把这条编号路径建模成 `unrank`，并证明：

- `unrank_perm`：界内编号返回的确实是一个行置换（`List.Perm`）；
- `unrank_inj`：`rank < n!` 时反排名是单射——不同编号不会撞到同一个置换；
- `permAt_mem_signedOrbit`：返回的置换与掩码落在 `signedOrbit` 里。

配合 `WSPGaugePerm.signedOrbit_exact` 的 `n! · 2^n` 计数，这就把“编号 → 候选”
接回了候选表模型。剩余边界：Rust 的编号顺序是字典序，本文件只证单射与成员，
不证“第 k 个恰好等于字典序第 k 个”。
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

/-- Rust `permutation_at` 的模型：`range n` 上按 factoradic 反排名取置换。 -/
def permAt (n rank : Nat) : List Nat :=
  unrank (List.range n) rank

theorem permAt_perm {n rank : Nat} (hr : rank < fact n) : (permAt n rank).Perm (List.range n) :=
  unrank_perm_aux n (List.range n) (List.length_range (n := n)) (range_nodup n) rank hr

theorem permAt_inj {n : Nat} {r₁ r₂ : Nat} (h1 : r₁ < fact n) (h2 : r₂ < fact n)
    (heq : permAt n r₁ = permAt n r₂) : r₁ = r₂ :=
  unrank_inj_aux n (List.range n) (List.length_range (n := n)) (range_nodup n)
    r₁ r₂ h1 h2 heq

/-- 长度 `n` 的符号模式，第 `i` 位取 `mask` 的第 `i` 个二进制位。 -/
def maskBits (n mask : Nat) : List Bool :=
  (List.range n).map (fun i => (mask / 2 ^ i) % 2 == 1)

theorem maskBits_length (n mask : Nat) : (maskBits n mask).length = n := by
  simp [maskBits]

/-- 第 `i` 位就是 Rust 的 `mask >> i & 1`（写成除 2 的幂）。 -/
theorem maskBits_getElem? {n mask i : Nat} (h : i < n) :
    (maskBits n mask)[i]? = some ((mask / 2 ^ i) % 2 == 1) := by
  simp [maskBits, h]

/-- Rust `signed_permutation_at` 的返回值落在 `signedOrbit` 里。 -/
theorem permAt_mem_signedOrbit {n rank mask : Nat} (hr : rank < fact n)
    (_hm : mask < 2 ^ n) :
    (permAt n rank, maskBits n mask) ∈ signedOrbit (List.range n) := by
  apply mem_signedOrbit.mpr
  constructor
  · exact permAt_perm hr
  · rw [maskBits_length]
    exact (List.length_range (n := n)).symm

end GaugeIndex
end WSP
end TritFormal









