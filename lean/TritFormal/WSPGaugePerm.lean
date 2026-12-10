/-
trit-formal / WSPGaugePerm.lean

`WSPGaugeRow` 的相邻换位是 `swapTwoAt i`。本文件回答一个结构性问题：
**任意行置换都能写成有限个相邻换位的复合**。精确地说，`List.Perm l l'` 蕴含存在
下标表 `idxs`，把 `swapTwoAt` 逐个折起来作用到 `l` 上得到 `l'`。

这是 `gauge::canonicalize` 的一条隐含前提：Rust 用 `swap-adjacent-row` 规则序列
（`signed_permutation_rules`）复现任意行置换与符号模式，本文件证明“置换这一半”
在模型侧总是做得到——符号位由 `negate-row` 逐行取反直接给出。

证明按 `List.Perm` 的构造子归纳：
- `nil`：空表，零次换位；
- `cons`：表头不动，尾部下标整体右移一位（`swapTwoAt_succ_cons`）；
- `swap`：一次 `swapTwoAt 0`；
- `trans`：两段下标表拼接（`List.foldl_append`）。

后两节把 `signed_permutation_rules` 依赖的候选表本身也建模：§3 用插入法
（`inserts` / `permsOf`）与按长度的掩码表（`allMasks`）数出候选数 `n! · 2^n`，
§5 反过来证不遗漏——每个 `List.Perm p l` 都出现在 `permsOf l` 里，于是
`signedOrbit` 的成员恰好是“原表的排列 × 长度正确的符号模式”。
-/

import TritFormal.WSPGaugeRow

namespace TritFormal
namespace WSP

/-! ## 1. 下标表驱动的相邻换位 -/

/-- 依次按 `idxs` 的每个下标做一次相邻换位。 -/
def applySwaps (idxs : List Nat) (l : List α) : List α :=
  idxs.foldl (fun acc i => swapTwoAt i acc) l

/-- 单步展开：先做第 `i` 个换位，再执行余下下标。 -/
theorem applySwaps_cons (i : Nat) (is : List Nat) (l : List α) :
    applySwaps (i :: is) l = applySwaps is (swapTwoAt i l) := rfl

/-- 下标表拼接 = 先后作用。 -/
theorem applySwaps_append (idxs₁ idxs₂ : List Nat) (l : List α) :
    applySwaps (idxs₁ ++ idxs₂) l = applySwaps idxs₂ (applySwaps idxs₁ l) := by
  simp [applySwaps, List.foldl_append]

/-- 表头不动时，尾部下标整体右移一位。 -/
theorem applySwaps_succ_cons (idxs : List Nat) (x : α) (l : List α) :
    applySwaps (idxs.map (· + 1)) (x :: l) = x :: applySwaps idxs l := by
  induction idxs generalizing l with
  | nil => rfl
  | cons i is ih =>
      simp only [List.map_cons, applySwaps, List.foldl_cons, swapTwoAt_succ_cons]
      exact ih (swapTwoAt i l)

/-! ## 2. 任意置换 = 相邻换位的复合 -/

/-- **任意置换都能由相邻换位复现**：`List.Perm l l'` 蕴含存在下标表把 `l` 换成 `l'`。
这正是 `swap-adjacent-row` 规则序列能覆盖整条行置换轨道的形式化内容。 -/
theorem perm_reachable_by_adjacent_swaps {l l' : List α} (h : List.Perm l l') :
    ∃ idxs : List Nat, applySwaps idxs l = l' := by
  induction h with
  | nil => exact ⟨[], rfl⟩
  | cons x _ ih =>
      obtain ⟨idxs, hidx⟩ := ih
      exact ⟨idxs.map (· + 1), by rw [applySwaps_succ_cons, hidx]⟩
  | swap x y l =>
      refine ⟨[0], ?_⟩
      show swapTwoAt 0 (y :: x :: l) = x :: y :: l
      rw [swapTwoAt_zero]
      rfl
  | trans _ _ ih₁ ih₂ =>
      obtain ⟨idxs₁, h₁⟩ := ih₁
      obtain ⟨idxs₂, h₂⟩ := ih₂
      exact ⟨idxs₁ ++ idxs₂, by rw [applySwaps_append, h₁, h₂]⟩

/-! ## 3. 枚举的基数：`n! · 2^n` -/

/-- 阶乘（core 里没有 `Nat.factorial`，自己定义一份）。 -/
def fact : Nat → Nat
  | 0 => 1
  | n + 1 => (n + 1) * fact n

theorem fact_succ (n : Nat) : fact (n + 1) = (n + 1) * fact n := rfl


/-- 把 `a` 插到 `l` 的每个位置（含首尾）。 -/
def inserts (a : α) : List α → List (List α)
  | [] => [[a]]
  | x :: xs => (a :: x :: xs) :: (inserts a xs).map (fun ys => x :: ys)

/-- 插入法枚举所有排列。 -/
def permsOf : List α → List (List α)
  | [] => [[]]
  | x :: xs => (permsOf xs).flatMap (inserts x)

/-- 长度 `n` 的全部符号模式。 -/
def allMasks : Nat → List (List Bool)
  | 0 => [[]]
  | n + 1 => (allMasks n).flatMap (fun s => [false :: s, true :: s])

/-- 行置换 × 符号模式的完整候选表（对应 Rust 的编号枚举）。 -/
def signedOrbit (xs : List α) : List (List α × List Bool) :=
  (permsOf xs).flatMap (fun p => (allMasks xs.length).map (fun s => (p, s)))

/-- 固定长度的 `flatMap` 计数。 -/
theorem flatMap_len_eq (l : List α) (f : α → List β) (n : Nat)
    (h : ∀ a ∈ l, (f a).length = n) : (l.flatMap f).length = l.length * n := by
  induction l with
  | nil => simp
  | cons a as ih =>
      rw [List.flatMap_cons, List.length_append, h a List.mem_cons_self,
        ih (fun b hb => h b (List.mem_cons_of_mem a hb)), List.length_cons, Nat.succ_mul]
      omega

/-- 每个位置插一次，长度恰好 +1。 -/
theorem inserts_len (a : α) (l : List α) : (inserts a l).length = l.length + 1 := by
  induction l with
  | nil => rfl
  | cons x xs ih =>
      simp only [inserts, List.length_cons, List.length_map, ih]

/-- `inserts` 只产出原表的排列。 -/
theorem perm_of_mem_inserts {a : α} : ∀ {l p : List α}, p ∈ inserts a l → List.Perm p (a :: l)
  | [], p, hp => by
      simp only [inserts, List.mem_singleton] at hp
      rw [hp]
  | x :: xs, p, hp => by
      simp only [inserts, List.mem_cons, List.mem_map] at hp
      rcases hp with rfl | ⟨q, hq, rfl⟩
      · exact List.Perm.refl _
      · exact (List.Perm.cons x (perm_of_mem_inserts hq)).trans (List.Perm.swap a x xs)

/-- `permsOf` 只产出原表的排列。 -/
theorem perm_of_mem_permsOf : ∀ {l p : List α}, p ∈ permsOf l → List.Perm p l
  | [], p, hp => by
      simp only [permsOf, List.mem_singleton] at hp
      rw [hp]
  | x :: xs, p, hp => by
      simp only [permsOf, List.mem_flatMap] at hp
      obtain ⟨q, hq, hpq⟩ := hp
      exact (perm_of_mem_inserts hpq).trans (List.Perm.cons x (perm_of_mem_permsOf hq))

/-- 插入法枚举恰好 `n!` 个排列。 -/
theorem permsOf_len (l : List α) : (permsOf l).length = fact l.length := by
  induction l with
  | nil => rfl
  | cons x xs ih =>
      have hlen : ∀ p ∈ permsOf xs, (inserts x p).length = xs.length + 1 := by
        intro p hp
        rw [inserts_len, (perm_of_mem_permsOf hp).length_eq]
      rw [permsOf, flatMap_len_eq _ _ _ hlen, ih, List.length_cons, fact_succ]
      exact Nat.mul_comm _ _

/-- 长度 `n` 的符号模式恰好 `2^n` 个。 -/
theorem allMasks_len : ∀ n : Nat, (allMasks n).length = 2 ^ n
  | 0 => rfl
  | n + 1 => by
      rw [allMasks, flatMap_len_eq (allMasks n) (fun s => [false :: s, true :: s]) 2 (by
        intro s _
        rfl), allMasks_len n, Nat.pow_succ]

/-- 完整候选表的大小是 `n! · 2^n`——与 Rust `signed_permutation_count` 的公式一致。 -/
theorem signedOrbit_len (xs : List α) :
    (signedOrbit xs).length = fact xs.length * 2 ^ xs.length := by
  rw [signedOrbit, flatMap_len_eq (permsOf xs) (fun p => (allMasks xs.length).map (fun s => (p, s)))
    (2 ^ xs.length) (by
      intro p _
      simp [allMasks_len]), permsOf_len]

/-- 符号模式表的成员恰好是“长度 = n”的那些。 -/
theorem mem_allMasks {s : List Bool} : ∀ {n : Nat}, s ∈ allMasks n ↔ s.length = n
  | 0 => by
      constructor
      · intro h
        simp only [allMasks, List.mem_singleton] at h
        rw [h]
        rfl
      · intro h
        have hs : s = [] := List.length_eq_zero_iff.mp h
        simp only [allMasks, List.mem_singleton]
        exact hs
  | n + 1 => by
      constructor
      · intro h
        simp only [allMasks, List.mem_flatMap, List.mem_cons, List.not_mem_nil, or_false] at h
        obtain ⟨t, ht, rfl | rfl⟩ := h
        · rw [List.length_cons, (mem_allMasks.mp ht)]
        · rw [List.length_cons, (mem_allMasks.mp ht)]
      · intro h
        cases s with
        | nil => exact Nat.noConfusion h
        | cons b t =>
            have hlen : t.length = n := by simpa using h
            cases b with
            | false =>
                simp only [allMasks, List.mem_flatMap]
                exact ⟨t, mem_allMasks.mpr hlen, by simp⟩
            | true =>
                simp only [allMasks, List.mem_flatMap]
                exact ⟨t, mem_allMasks.mpr hlen, by simp⟩

/-- 枚举出的每个候选都是真候选：置换是原表的排列，符号模式长度等于行数。 -/
theorem signedOrbit_sound {xs p : List α} {s : List Bool}
    (h : (p, s) ∈ signedOrbit xs) : List.Perm p xs ∧ s.length = xs.length := by
  simp only [signedOrbit, List.mem_flatMap, List.mem_map] at h
  obtain ⟨q, hq, r, hr, hqr⟩ := h
  obtain ⟨rfl, rfl⟩ := Prod.mk.inj hqr
  exact ⟨perm_of_mem_permsOf hq, mem_allMasks.mp hr⟩

/-! ## 5. 枚举不遗漏：每个排列都出现在 `permsOf` 里 -/

/-- 去掉 `l` 中第一次出现的 `a`。 -/
def eraseFirst [DecidableEq α] (a : α) : List α → List α
  | [] => []
  | x :: xs => if x = a then xs else x :: eraseFirst a xs

theorem eraseFirst_self [DecidableEq α] (a : α) (l : List α) :
    eraseFirst a (a :: l) = l := by
  simp [eraseFirst]

/-- 去掉首个 `a` 只在表头不同，其余逐位保留。 -/
theorem eraseFirst_cons_of_ne [DecidableEq α] {a x : α} (h : x ≠ a) (xs : List α) :
    eraseFirst a (x :: xs) = x :: eraseFirst a xs := by
  simp [eraseFirst, h]

/-- 每个位置插一次 `a`，结果里一定含 `a :: l`。 -/
theorem mem_cons_inserts (a : α) (l : List α) : a :: l ∈ inserts a l := by
  induction l with
  | nil => simp [inserts]
  | cons x xs _ => simp [inserts]

/-- 置换保持“去掉首个 `a`”的结果。 -/
theorem eraseFirst_perm [DecidableEq α] {a : α} {p q : List α} (h : List.Perm p q) :
    List.Perm (eraseFirst a p) (eraseFirst a q) := by
  induction h with
  | nil => exact List.Perm.nil
  | cons b h ih =>
      by_cases hb : b = a
      · simpa [eraseFirst, hb] using h
      · simpa [eraseFirst_cons_of_ne hb] using List.Perm.cons b ih
  | swap x y l =>
      by_cases hx : x = a
      · by_cases hy : y = a
        · rw [hx, hy]
        · rw [hx]
          simp [eraseFirst_cons_of_ne hy, eraseFirst_self]
      · by_cases hy : y = a
        · rw [hy]
          simp [eraseFirst_cons_of_ne hx, eraseFirst_self]
        · simp only [eraseFirst_cons_of_ne hy, eraseFirst_cons_of_ne hx]
          exact List.Perm.swap x y (eraseFirst a l)
  | trans _ _ ih₁ ih₂ => exact ih₁.trans ih₂

/-- 把 `a` 插回它被删掉的那个位置，正好复现原表。 -/
theorem eraseFirst_mem_inserts [DecidableEq α] {a : α} :
    ∀ {p : List α}, a ∈ p → p ∈ inserts a (eraseFirst a p)
  | [], ha => by simp at ha
  | x :: xs, ha => by
      by_cases hx : x = a
      · rw [hx, eraseFirst_self]
        exact mem_cons_inserts a xs
      · have hax : a ∈ xs := by
          rcases List.mem_cons.mp ha with h | h
          · exact absurd h.symm hx
          · exact h
        rw [eraseFirst_cons_of_ne hx]
        exact List.mem_cons_of_mem _
          (List.mem_map.mpr ⟨xs, eraseFirst_mem_inserts hax, rfl⟩)

/-- 枚举不遗漏：每个 `List.Perm p l` 都在 `permsOf l` 里。
证明对 `l` 归纳：`a :: l` 的任一排列删掉首个 `a` 后是 `l` 的排列，
按归纳假设落在 `permsOf l`，再把 `a` 插回原位即得。 -/
theorem perm_mem_permsOf [DecidableEq α] {l : List α} :
    ∀ {p : List α}, List.Perm p l → p ∈ permsOf l := by
  induction l with
  | nil =>
      intro p h
      have hp : p = [] := List.perm_nil.mp h
      subst hp
      simp [permsOf]
  | cons a l ih =>
      intro p h
      have ha : a ∈ p := h.mem_iff.mpr List.mem_cons_self
      have hdel : List.Perm (eraseFirst a p) l := by
        have h' := eraseFirst_perm (a := a) h
        rwa [eraseFirst_self] at h'
      exact List.mem_flatMap.mpr ⟨eraseFirst a p, ih hdel, eraseFirst_mem_inserts ha⟩

/-- `permsOf l` 的成员恰好是 `l` 的排列：不重（上一条）也不漏（本条）。 -/
theorem mem_permsOf [DecidableEq α] {l p : List α} :
    p ∈ permsOf l ↔ List.Perm p l :=
  ⟨perm_of_mem_permsOf, perm_mem_permsOf⟩

/-- `signedOrbit` 的成员恰好是“原表的排列 × 长度正确的符号模式”。 -/
theorem mem_signedOrbit [DecidableEq α] {xs p : List α} {s : List Bool} :
    (p, s) ∈ signedOrbit xs ↔ List.Perm p xs ∧ s.length = xs.length := by
  constructor
  · exact signedOrbit_sound
  · rintro ⟨hp, hs⟩
    simp only [signedOrbit, List.mem_flatMap, List.mem_map]
    exact ⟨p, mem_permsOf.mpr hp, s, mem_allMasks.mpr hs, rfl⟩

end WSP
end TritFormal
