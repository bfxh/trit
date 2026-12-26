/-
trit-formal / TritMod3.lean

**「n 个 trit 之和 mod 3」的 F₂ 代数分离定理**：同一个计算，
在 trit（F₃）侧是一个线性式，在布尔位（双轨 2 bit/trit）侧的多线性多项式
却是满次数、指数级稠密。

背景与记号
----
- `crates/trit-core` 的双轨表示：每个 trit 占两位 `(a, b)`，合法码为
  `(0,0) = False`、`(1,0) = True`、`(0,1) = Unknown`，`(1,1)` 是非法码。
  取自然的零延拓 `(1,1) ↦ 0`：`tritValue a b = a − b (mod 3)`，
  即全体比特上都合法的三值线性式 `Σᵢ (aᵢ − bᵢ) mod 3 = card a + 2·card b mod 3`。
- `valEq a b c`：`n` 个 trit 之和 `≡ c (mod 3)` 的指示函数（`c ∈ {0,1,2}`），
  是 `2n` 个布尔位上的布尔函数。
- `anf2 f Sa Sb`：`f` 关于全部 `2n` 个位的 F₂ 代数正规形（ANF）的 Möbius 系数：
  `anf(S) = Σ_{T⊆S} f(T) mod 2`。`(Sa, Sb)` 是选中变量集合的指示向量。
- `card`：指示向量里 `true` 的个数。

已证（全零 sorry，纯核心 Lean、零 Mathlib 依赖）
----
- `valEq_full_coeff`：`c = 1`（及 `c = 2`）时，满单项（全部 `2n` 个变量）的 ANF
  系数为 `1` —— ANF 次数是满次数 `2n`；而 F₃ 侧 `val3` 是次数 1 的线性式。
- `valEq_sparsity_ge`：`c = 1` 时 ANF 非零小项数至少 `2^(n-1) - 1`（指数级）；
  对 `c = 2` 同法（只需把 `b` 侧对称翻转，见文末）。
- `valEq_full_coeff_zero`：`c = 0` 时满单项 ANF 系数为 `0`（次数 ≤ `2n − 1`）。
- `indicator_quadratic`：F₃ 侧指示函数 `[val3 = c]` 是 `val3` 的次数 ≤ 2 多项式
  （`1 + 2t²` / `2t² + 2t` / `2t² + t` mod 3）。
- `valEq_quadratic`：同一谓词 `valEq` 等于把 `val3` 代入上述二次指示多项式
  （同样的 `2n` 个布尔位按 F₃ 读，次数 ≤ 2）。
- 对照读数（见 `docs/research/TRIT-MOD3-DEGREE.md`）：精确小项数为
  `(2/3)(4^n − 1)`（`c=1,2`）与 `(2·4^n + 1)/3`（`c=0`）——这是 Python 复算
  （`scripts/trit_mod3_repro.py`，n ≤ 4）的数值；Lean 证明的是其中的满次数与指数下界
  （不依赖任何数值外推）。

边界：满次数依赖 `(1,1)` 的延拓。`n=1,c=1` 在合法码上可直接取 `a`，
延拓为 `a` 后次数仅为 1。合法域查询下界另见 `TritParity.lean`；不建模
`trit-num` / `trit-ops` 的具体 Rust 实现。
-/

import Init.Data.AC
import TritFormal.Trit
import Init.RCases
import Init.Data.Fin.Basic
import Init.Data.Nat.Lemmas
import Init.NotationExtra
import Init.Data.Fin.Lemmas
import TritFormal.TritMod3Core

namespace TritFormal
namespace TritMod3

/-! ### F₂ 代数正规形（Möbius 系数） -/

/-- `empty` 向量的 `card` 为 0。 -/
theorem card_empty (n : Nat) : card (empty n) = 0 := by
  induction n with
  | zero => rfl
  | succ k ih => rw [empty_succ, card_cons_false, ih]

/-- 对 `S` 的所有子集 `T` 求 `f T` 之和（尚未 mod 2 的计数）。 -/
def subSum : {n : Nat} → (BV n → Bool) → BV n → Nat
  | 0, f, _ => if f Fin.elim0 then 1 else 0
  | _ + 1, f, S =>
      subSum (fun v => f (cons false v)) (tail S) +
      (if S 0 then subSum (fun v => f (cons true v)) (tail S) else 0)

/-- 单轨布尔函数的 ANF（Möbius）系数。 -/
def anf {n : Nat} (f : BV n → Bool) (S : BV n) : Bool := parity (subSum f S)

theorem subSum_congr {n : Nat} {f g : BV n → Bool} (h : ∀ T, f T = g T) (S : BV n) :
    subSum f S = subSum g S := by
  induction n with
  | zero => simp only [subSum]; rw [h]
  | succ k ih =>
      rw [show S = cons (S 0) (tail S) from (cons_head_tail S).symm]
      simp only [subSum, cons_zero, tail_cons]
      rw [ih (fun v => h (cons false v)) (tail S), ih (fun v => h (cons true v)) (tail S)]

theorem subSum_cons_false {n : Nat} (f : BV (n + 1) → Bool) (S : BV n) :
    subSum f (cons false S) = subSum (fun v => f (cons false v)) S := by
  simp [subSum]

theorem subSum_cons_true {n : Nat} (f : BV (n + 1) → Bool) (S : BV n) :
    subSum f (cons true S) =
      subSum (fun v => f (cons false v)) S + subSum (fun v => f (cons true v)) S := by
  simp [subSum]

/-- 双轨（`2n` 个布尔变量）函数的 Möbius 系数求和：`Sa` / `Sb` 是两条轨的变量集。 -/
def subSum2 : {n : Nat} → (BV n → BV n → Bool) → BV n → BV n → Nat
  | 0, f, _, _ => if f Fin.elim0 Fin.elim0 then 1 else 0
  | _ + 1, f, Sa, Sb =>
      subSum2 (fun a b => f (cons false a) (cons false b)) (tail Sa) (tail Sb) +
      (if Sb 0 then subSum2 (fun a b => f (cons false a) (cons true b)) (tail Sa) (tail Sb) else 0) +
      (if Sa 0 then subSum2 (fun a b => f (cons true a) (cons false b)) (tail Sa) (tail Sb) else 0) +
      (if Sa 0 && Sb 0 then subSum2 (fun a b => f (cons true a) (cons true b)) (tail Sa) (tail Sb) else 0)

/-- 双轨函数的 ANF 系数（满 `2n` 变量的 Möbius 系数）。 -/
def anf2 {n : Nat} (f : BV n → BV n → Bool) (Sa Sb : BV n) : Bool :=
  parity (subSum2 f Sa Sb)

theorem subSum2_full {n : Nat} (f : BV n → BV n → Bool) :
    subSum2 f (full n) (full n) = cnt2 f := by
  induction n with
  | zero => rfl
  | succ k ih =>
      rw [full_succ]
      simp only [subSum2, cons_zero, tail_cons, ite_true, Bool.true_and]
      rw [ih (fun a b => f (cons false a) (cons false b)),
          ih (fun a b => f (cons false a) (cons true b)),
          ih (fun a b => f (cons true a) (cons false b)),
          ih (fun a b => f (cons true a) (cons true b))]
      rw [cnt2_succ f]

theorem empty_zero : empty 0 = Fin.elim0 := by
  funext i
  exact Fin.elim0 i

theorem subSum2_empty {n : Nat} (f : BV n → BV n → Bool) (Sa : BV n) :
    subSum2 f Sa (empty n) = subSum (fun Ta => f Ta (empty n)) Sa := by
  induction n with
  | zero =>
      rw [empty_zero]
      rfl
  | succ k ih =>
      rw [show Sa = cons (Sa 0) (tail Sa) from (cons_head_tail Sa).symm, empty_succ]
      simp only [subSum2, subSum, cons_zero, tail_cons, Bool.false_eq_true, ite_false,
        Bool.and_false, Nat.add_zero]
      rw [ih (fun a b => f (cons false a) (cons false b)) (tail Sa),
          ih (fun a b => f (cons true a) (cons false b)) (tail Sa)]

theorem val3_empty {n : Nat} (a : BV n) : val3 a (empty n) = card a % 3 := by
  unfold val3
  rw [card_empty]
  rfl

theorem valEq_empty {n : Nat} (a : BV n) (c : Nat) :
    valEq a (empty n) c = (card a % 3 == c) := by
  unfold valEq
  rw [val3_empty]

theorem subSum2_valEq_empty {n : Nat} (Sa : BV n) (c : Nat) :
    subSum2 (fun a b => valEq a b c) Sa (empty n)
      = subSum (fun T : BV n => card T % 3 == c) Sa := by
  rw [subSum2_empty]
  apply subSum_congr
  intro T
  rw [valEq_empty]

/-! ### 子集大小 `mod 3` 的奇偶向量（周期 3） -/

structure Par3 where
  p0 : Bool
  p1 : Bool
  p2 : Bool
deriving DecidableEq

/-- 加一个可选位后的奇偶转移 `(a,b,c) ↦ (a⊕c, b⊕a, c⊕b)`。 -/
def pstep (v : Par3) : Par3 := ⟨v.p0 ^^ v.p2, v.p1 ^^ v.p0, v.p2 ^^ v.p1⟩

/-- 只依赖位数 `p` 的奇偶向量。 -/
def pvec : Nat → Par3
  | 0 => ⟨true, false, false⟩
  | k + 1 => pstep (pvec k)

@[simp] theorem pvec_zero : pvec 0 = ⟨true, false, false⟩ := rfl

@[simp] theorem pvec_succ (k : Nat) : pvec (k + 1) = pstep (pvec k) := rfl

/-- 子集大小 `mod 3` 计数的奇偶向量：`bvec S` 第 `c` 位 = `#{T ⊆ S : |T| ≡ c}` 的奇偶。 -/
def bvec : {n : Nat} → BV n → Par3
  | 0, _ => ⟨true, false, false⟩
  | _ + 1, S => if S 0 then pstep (bvec (tail S)) else bvec (tail S)

theorem bvec_eq_pvec_card {n : Nat} (S : BV n) : bvec S = pvec (card S) := by
  induction n with
  | zero => rfl
  | succ k ih =>
      cases h : S 0 with
      | false =>
          have hS : S = cons false (tail S) := by
            calc S = cons (S 0) (tail S) := (cons_head_tail S).symm
              _ = cons false (tail S) := by rw [h]
          rw [hS]
          simp only [bvec, cons_zero, tail_cons, Bool.false_eq_true, ite_false, card_cons_false]
          exact ih (tail S)
      | true =>
          have hS : S = cons true (tail S) := by
            calc S = cons (S 0) (tail S) := (cons_head_tail S).symm
              _ = cons true (tail S) := by rw [h]
          rw [hS]
          simp only [bvec, cons_zero, tail_cons, ite_true, card_cons_true]
          rw [ih (tail S), pvec_succ]

theorem mod3_cases (r : Nat) (h : r < 3) : r = 0 ∨ r = 1 ∨ r = 2 := by
  match r with
  | 0 => exact Or.inl rfl
  | 1 => exact Or.inr (Or.inl rfl)
  | 2 => exact Or.inr (Or.inr rfl)
  | k + 3 => exact absurd h (Nat.not_lt.mpr (Nat.le_add_left 3 k))

theorem mod3_add_one_eq (k c : Nat) (hc : c < 3) :
    ((k + 1) % 3 == c) = (k % 3 == (c + 2) % 3) := by
  rw [Nat.add_mod, show (1 : Nat) % 3 = 1 from rfl]
  have hk := Nat.mod_lt k (show 0 < 3 by decide)
  match c with
  | 0 => rcases mod3_cases (k % 3) hk with h | h | h <;> rw [h] <;> decide
  | 1 => rcases mod3_cases (k % 3) hk with h | h | h <;> rw [h] <;> decide
  | 2 => rcases mod3_cases (k % 3) hk with h | h | h <;> rw [h] <;> decide
  | c + 3 => exact absurd hc (Nat.not_lt.mpr (Nat.le_add_left 3 c))

theorem subSum_card_cons_false {n : Nat} (c : Nat) (S : BV n) :
    subSum (fun T : BV (n + 1) => card T % 3 == c) (cons false S)
      = subSum (fun T : BV n => card T % 3 == c) S := by
  rw [subSum_cons_false]
  apply subSum_congr
  intro T
  rw [card_cons_false]

theorem subSum_card0_cons_true {n : Nat} (S : BV n) :
    subSum (fun T : BV (n + 1) => card T % 3 == 0) (cons true S)
      = subSum (fun T : BV n => card T % 3 == 0) S +
        subSum (fun T : BV n => card T % 3 == 2) S := by
  rw [subSum_cons_true]
  congr 1
  · apply subSum_congr
    intro T
    rw [card_cons_false]
  · apply subSum_congr
    intro T
    rw [card_cons_true, mod3_add_one_eq (card T) 0 (by decide)]

theorem subSum_card1_cons_true {n : Nat} (S : BV n) :
    subSum (fun T : BV (n + 1) => card T % 3 == 1) (cons true S)
      = subSum (fun T : BV n => card T % 3 == 1) S +
        subSum (fun T : BV n => card T % 3 == 0) S := by
  rw [subSum_cons_true]
  congr 1
  · apply subSum_congr
    intro T
    rw [card_cons_false]
  · apply subSum_congr
    intro T
    rw [card_cons_true, mod3_add_one_eq (card T) 1 (by decide)]

theorem subSum_card2_cons_true {n : Nat} (S : BV n) :
    subSum (fun T : BV (n + 1) => card T % 3 == 2) (cons true S)
      = subSum (fun T : BV n => card T % 3 == 2) S +
        subSum (fun T : BV n => card T % 3 == 1) S := by
  rw [subSum_cons_true]
  congr 1
  · apply subSum_congr
    intro T
    rw [card_cons_false]
  · apply subSum_congr
    intro T
    rw [card_cons_true, mod3_add_one_eq (card T) 2 (by decide)]

theorem parity_subSum_card_eq_bvec {n : Nat} (S : BV n) :
    (parity (subSum (fun T : BV n => card T % 3 == 0) S) = (bvec S).p0 ∧
     parity (subSum (fun T : BV n => card T % 3 == 1) S) = (bvec S).p1 ∧
     parity (subSum (fun T : BV n => card T % 3 == 2) S) = (bvec S).p2) := by
  induction n with
  | zero =>
      have hS : S = Fin.elim0 := funext (fun i => Fin.elim0 i)
      rw [hS]
      decide
  | succ k ih =>
      obtain ⟨h0, h1, h2⟩ := ih (tail S)
      cases hb : S 0 with
      | false =>
          have hS : S = cons false (tail S) := by
            calc S = cons (S 0) (tail S) := (cons_head_tail S).symm
              _ = cons false (tail S) := by rw [hb]
          rw [hS]
          simp only [bvec, cons_zero, tail_cons, Bool.false_eq_true, ite_false]
          rw [subSum_card_cons_false 0 (tail S), subSum_card_cons_false 1 (tail S),
            subSum_card_cons_false 2 (tail S)]
          exact ⟨h0, h1, h2⟩
      | true =>
          have hS : S = cons true (tail S) := by
            calc S = cons (S 0) (tail S) := (cons_head_tail S).symm
              _ = cons true (tail S) := by rw [hb]
          rw [hS]
          simp only [bvec, cons_zero, tail_cons, ite_true, pstep]
          rw [subSum_card0_cons_true (tail S), parity_add, h0, h2]
          rw [subSum_card1_cons_true (tail S), parity_add, h1, h0]
          rw [subSum_card2_cons_true (tail S), parity_add, h2, h1]
          exact ⟨rfl, rfl, rfl⟩

/-- `pvec` 的周期 3：`p ≥ 1` 时按 `p mod 3` 取三个常向量。 -/
theorem pvec_period (q : Nat) :
    pvec (3 * q + 1) = ⟨true, true, false⟩ ∧
    pvec (3 * q + 2) = ⟨true, false, true⟩ ∧
    pvec (3 * q + 3) = ⟨false, true, true⟩ := by
  induction q with
  | zero => decide
  | succ q ih =>
      obtain ⟨e1, e2, e3⟩ := ih
      have h1 : pvec (3 * (q + 1) + 1) = ⟨true, true, false⟩ := by
        rw [show 3 * (q + 1) + 1 = (3 * q + 3) + 1 by rw [Nat.mul_add, Nat.mul_one]]
        rw [pvec_succ, e3]
        decide
      have h2 : pvec (3 * (q + 1) + 2) = ⟨true, false, true⟩ := by
        rw [show 3 * (q + 1) + 2 = (3 * (q + 1) + 1) + 1 by rw [Nat.add_assoc]]
        rw [pvec_succ, h1]
        decide
      have h3 : pvec (3 * (q + 1) + 3) = ⟨false, true, true⟩ := by
        rw [show 3 * (q + 1) + 3 = (3 * (q + 1) + 2) + 1 by rw [Nat.add_assoc]]
        rw [pvec_succ, h2]
        decide
      exact ⟨h1, h2, h3⟩

theorem pvec_pos_cases (p : Nat) (h : 1 ≤ p) :
    (p % 3 = 1 ∧ pvec p = ⟨true, true, false⟩) ∨
    (p % 3 = 2 ∧ pvec p = ⟨true, false, true⟩) ∨
    (p % 3 = 0 ∧ pvec p = ⟨false, true, true⟩) := by
  have hdm := Nat.div_add_mod p 3
  have hr := Nat.mod_lt p (show 0 < 3 by decide)
  rcases mod3_cases (p % 3) hr with hr0 | hr1 | hr2
  · right
    right
    refine ⟨hr0, ?_⟩
    have hp : p = 3 * (p / 3) := by
      calc p = 3 * (p / 3) + p % 3 := hdm.symm
        _ = 3 * (p / 3) + 0 := by rw [hr0]
        _ = 3 * (p / 3) := Nat.add_zero _
    cases hq : p / 3 with
    | zero =>
        have hpz : p = 0 := by
          calc p = 3 * (p / 3) := hp
            _ = 3 * 0 := by rw [hq]
            _ = 0 := rfl
        rw [hpz] at h
        exact absurd h (by decide)
    | succ q =>
        have hp' : p = 3 * q + 3 := by
          calc p = 3 * (p / 3) := hp
            _ = 3 * (q + 1) := by rw [hq]
            _ = 3 * q + 3 := by rw [Nat.mul_add, Nat.mul_one]
        calc pvec p = pvec (3 * q + 3) := congrArg pvec hp'
          _ = ⟨false, true, true⟩ := (pvec_period q).2.2
  · left
    refine ⟨hr1, ?_⟩
    have hp : p = 3 * (p / 3) + 1 := by
      calc p = 3 * (p / 3) + p % 3 := hdm.symm
        _ = 3 * (p / 3) + 1 := by rw [hr1]
    calc pvec p = pvec (3 * (p / 3) + 1) := congrArg pvec hp
      _ = ⟨true, true, false⟩ := (pvec_period (p / 3)).1
  · right
    left
    refine ⟨hr2, ?_⟩
    have hp : p = 3 * (p / 3) + 2 := by
      calc p = 3 * (p / 3) + p % 3 := hdm.symm
        _ = 3 * (p / 3) + 2 := by rw [hr2]
    calc pvec p = pvec (3 * (p / 3) + 2) := congrArg pvec hp
      _ = ⟨true, false, true⟩ := (pvec_period (p / 3)).2.1

theorem pvec_p1_iff (p : Nat) (h : 1 ≤ p) :
    (pvec p).p1 = true ↔ p % 3 = 0 ∨ p % 3 = 1 := by
  rcases pvec_pos_cases p h with ⟨hr, hv⟩ | ⟨hr, hv⟩ | ⟨hr, hv⟩
  · rw [hv, hr]; decide
  · rw [hv, hr]; decide
  · rw [hv, hr]; decide

/-! ### 按 `card` 模 3 的计数与指数下界 -/

theorem cnt_false (m : Nat) : cnt (fun _ : BV m => false) = 0 := by
  induction m with
  | zero => rfl
  | succ k ih =>
      simp only [cnt_succ, ih]

/-- `A n r`：`n` 位向量中 `card` 模 3 余 `r` 的个数。 -/
def A (n r : Nat) : Nat := cnt (fun v : BV n => card v % 3 == r)

theorem A_succ0 (n : Nat) : A (n + 1) 0 = A n 0 + A n 2 := by
  unfold A
  rw [cnt_succ]
  congr 1
  · apply congrArg cnt
    funext v
    rw [card_cons_false]
  · apply congrArg cnt
    funext v
    rw [card_cons_true, mod3_add_one_eq (card v) 0 (by decide)]

theorem A_succ1 (n : Nat) : A (n + 1) 1 = A n 1 + A n 0 := by
  unfold A
  rw [cnt_succ]
  congr 1
  · apply congrArg cnt
    funext v
    rw [card_cons_false]
  · apply congrArg cnt
    funext v
    rw [card_cons_true, mod3_add_one_eq (card v) 1 (by decide)]

theorem A_succ2 (n : Nat) : A (n + 1) 2 = A n 2 + A n 1 := by
  unfold A
  rw [cnt_succ]
  congr 1
  · apply congrArg cnt
    funext v
    rw [card_cons_false]
  · apply congrArg cnt
    funext v
    rw [card_cons_true, mod3_add_one_eq (card v) 2 (by decide)]

theorem A_sum (n : Nat) : A n 0 + A n 1 + A n 2 = 2 ^ n := by
  induction n with
  | zero => decide
  | succ k ih =>
      rw [A_succ0, A_succ1, A_succ2]
      have h : (A k 0 + A k 2) + (A k 1 + A k 0) + (A k 2 + A k 1)
          = (A k 0 + A k 1 + A k 2) + (A k 0 + A k 1 + A k 2) := by ac_rfl
      rw [h, ih, Nat.pow_succ, Nat.mul_comm, Nat.two_mul]

theorem A_succ01 (n : Nat) : A (n + 1) 0 + A (n + 1) 1 = 2 ^ n + A n 0 := by
  rw [A_succ0, A_succ1]
  have h : (A n 0 + A n 2) + (A n 1 + A n 0) = (A n 0 + A n 1 + A n 2) + A n 0 := by
    ac_rfl
  rw [h, A_sum]

theorem A01_ge (n : Nat) : 2 ^ n ≤ A (n + 1) 0 + A (n + 1) 1 := by
  rw [A_succ01]
  exact Nat.le_add_right (2 ^ n) (A n 0)

theorem two_pow_sub_one_le_A01 (n : Nat) (h : 1 ≤ n) :
    2 ^ (n - 1) ≤ A n 0 + A n 1 := by
  obtain ⟨k, rfl⟩ : ∃ k, n = k + 1 := ⟨n - 1, by
    have hh := Nat.add_sub_cancel' h
    rw [Nat.add_comm]
    exact hh.symm⟩
  exact A01_ge k

theorem sub_one_le_of_le_add_one {a b : Nat} (h : a ≤ b + 1) : a - 1 ≤ b := by
  cases a with
  | zero => exact Nat.zero_le b
  | succ k => exact Nat.succ_le_succ_iff.mp h

theorem cnt_mono {m : Nat} {p q : BV m → Bool} (h : ∀ v, p v = true → q v = true) :
    cnt p ≤ cnt q := by
  unfold cnt
  apply sumNat_mono
  intro v
  cases hp : p v with
  | false => exact Nat.zero_le _
  | true =>
      rw [h v hp]
      exact Nat.le_refl _

theorem cnt_or_le {m : Nat} (p q : BV m → Bool) :
    cnt (fun v => p v || q v) ≤ cnt p + cnt q := by
  calc cnt (fun v => p v || q v) = sumNat (fun v => if p v || q v then 1 else 0) := rfl
    _ ≤ sumNat (fun v => (if p v then 1 else 0) + (if q v then 1 else 0)) := by
        apply sumNat_mono
        intro v
        change (if (p v || q v) = true then (1 : Nat) else 0)
          ≤ (if p v = true then 1 else 0) + (if q v = true then 1 else 0)
        cases p v <;> cases q v <;> decide
    _ = cnt p + cnt q := sumNat_add _ _

theorem cnt_or_add_and {m : Nat} (p q : BV m → Bool) :
    cnt (fun v => p v || q v) + cnt (fun v => p v && q v) = cnt p + cnt q := by
  calc cnt (fun v => p v || q v) + cnt (fun v => p v && q v)
      = sumNat (fun v => (if p v || q v then 1 else 0) + (if p v && q v then 1 else 0)) :=
        (sumNat_add _ _).symm
    _ = sumNat (fun v => (if p v then 1 else 0) + (if q v then 1 else 0)) := by
        apply congrArg sumNat
        funext v
        cases p v <;> cases q v <;> decide
    _ = cnt p + cnt q := sumNat_add _ _

theorem cnt_card_zero (m : Nat) : cnt (fun S : BV m => card S == 0) = 1 := by
  induction m with
  | zero => rfl
  | succ k ih =>
      simp only [cnt_succ]
      have e1 : (fun v : BV k => card (cons false v) == 0) = (fun v => card v == 0) := by
        funext v
        rw [card_cons_false]
      have e2 : (fun v : BV k => card (cons true v) == 0) = (fun _ => false) := by
        funext v
        rw [card_cons_true]
        cases h : (card v + 1 == 0) with
        | false => rfl
        | true => exact absurd (beq_iff_eq.mp h) (Nat.succ_ne_zero (card v))
      rw [e1, e2, ih, cnt_false]

theorem A01_eq_or (n : Nat) :
    A n 0 + A n 1 = cnt (fun S : BV n => (card S % 3 == 0) || (card S % 3 == 1)) := by
  unfold A
  have h := cnt_or_add_and (fun S : BV n => card S % 3 == 0) (fun S : BV n => card S % 3 == 1)
  have h0 : cnt (fun S : BV n => (card S % 3 == 0) && (card S % 3 == 1)) = 0 := by
    have hf : (fun S : BV n => (card S % 3 == 0) && (card S % 3 == 1))
        = (fun _ => false) := by
      funext S
      have hr := Nat.mod_lt (card S) (show 0 < 3 by decide)
      rcases mod3_cases (card S % 3) hr with hc | hc | hc
      · rw [hc]; decide
      · rw [hc]; decide
      · rw [hc]; decide
    rw [hf, cnt_false]
  rw [h0, Nat.add_zero] at h
  exact h.symm

theorem pvec_or_zero {n : Nat} (S : BV n) :
    ((card S % 3 == 0) || (card S % 3 == 1)) =
      ((pvec (card S)).p1 || (card S == 0)) := by
  cases hc : card S with
  | zero => decide
  | succ k =>
      have hpos : 1 ≤ k + 1 := Nat.succ_le_succ (Nat.zero_le k)
      have hiff := pvec_p1_iff (k + 1) hpos
      have hz : (k + 1 == 0) = false := by
        cases hh : (k + 1 == 0) with
        | false => rfl
        | true => exact absurd (beq_iff_eq.mp hh) (Nat.succ_ne_zero k)
      rw [hz, Bool.or_false]
      cases hv : (pvec (k + 1)).p1 with
      | true =>
          have hd := hiff.mp hv
          rcases hd with h0 | h1
          · rw [h0]; decide
          · rw [h1]; decide
      | false =>
          have hn : ¬((k + 1) % 3 = 0 ∨ (k + 1) % 3 = 1) := by
            intro hd
            have hv' : (pvec (k + 1)).p1 = true := hiff.mpr hd
            rw [hv'] at hv
            exact absurd hv (by decide)
          have he0 : ((k + 1) % 3 == 0) = false := by
            cases hh : ((k + 1) % 3 == 0) with
            | false => rfl
            | true => exact absurd (Or.inl (beq_iff_eq.mp hh)) hn
          have he1 : ((k + 1) % 3 == 1) = false := by
            cases hh : ((k + 1) % 3 == 1) with
            | false => rfl
            | true => exact absurd (Or.inr (beq_iff_eq.mp hh)) hn
          rw [he0, he1]
          rfl

theorem anf2_slice_eq (n : Nat) (Sa : BV n) :
    anf2 (fun a b => valEq a b 1) Sa (empty n) = (pvec (card Sa)).p1 := by
  unfold anf2
  rw [subSum2_valEq_empty]
  rw [(parity_subSum_card_eq_bvec Sa).2.1, bvec_eq_pvec_card]

theorem cnt_anf2_slice (n : Nat) :
    cnt (fun Sa : BV n => anf2 (fun a b => valEq a b 1) Sa (empty n))
      = cnt (fun Sa : BV n => (pvec (card Sa)).p1) := by
  apply congrArg cnt
  funext Sa
  exact anf2_slice_eq n Sa

theorem cnt2_ge_cnt_empty {n : Nat} (g : BV n → BV n → Bool) :
    cnt (fun Sa => g Sa (empty n)) ≤ cnt2 g := by
  rw [cnt2_eq_sumNat]
  change sumNat (fun a => if g a (empty n) = true then 1 else 0)
    ≤ sumNat (fun a => cnt (fun b => g a b))
  apply sumNat_mono
  intro a
  cases h : g a (empty n) with
  | true =>
      have hp := cnt_pos (p := fun b => g a b) (v := empty n) h
      simpa using hp
  | false => simp

theorem anf2_slice_cnt_ge (n : Nat) (h : 1 ≤ n) :
    2 ^ (n - 1) - 1 ≤
      cnt (fun Sa : BV n => anf2 (fun a b => valEq a b 1) Sa (empty n)) := by
  rw [cnt_anf2_slice]
  have hle : A n 0 + A n 1 ≤
      cnt (fun Sa : BV n => (pvec (card Sa)).p1) + cnt (fun Sa : BV n => card Sa == 0) := by
    rw [A01_eq_or]
    calc cnt (fun Sa : BV n => (card Sa % 3 == 0) || (card Sa % 3 == 1))
        = cnt (fun Sa : BV n => (pvec (card Sa)).p1 || (card Sa == 0)) := by
            apply congrArg cnt
            funext Sa
            exact pvec_or_zero Sa
      _ ≤ _ := cnt_or_le _ _
  rw [cnt_card_zero] at hle
  exact sub_one_le_of_le_add_one (Nat.le_trans (two_pow_sub_one_le_A01 n h) hle)

/-- `c = 1` 时 ANF 的非零小项数至少 `2^(n-1) − 1`（指数级稠密）。 -/
theorem valEq_sparsity_ge (n : Nat) (h : 1 ≤ n) :
    2 ^ (n - 1) - 1 ≤
      cnt2 (n := n) (fun (Sa Sb : BV n) =>
        anf2 (n := n) (fun (a b : BV n) => valEq (n := n) a b 1) Sa Sb) :=
  Nat.le_trans (anf2_slice_cnt_ge n h)
    (cnt2_ge_cnt_empty (n := n) (fun (Sa Sb : BV n) =>
      anf2 (n := n) (fun (a b : BV n) => valEq (n := n) a b 1) Sa Sb))

/-- 满单项系数 = 全部赋值的奇偶。 -/
theorem anf2_full (n c : Nat) :
    anf2 (fun a b => valEq a b c) (full n) (full n) = parity (W n c) := by
  unfold anf2 W
  rw [subSum2_full]

/-- `c = 1, 2` 时满单项（全部 `2n` 个布尔变量）的 ANF 系数为 `1`：ANF 次数为满次数 `2n`。 -/
theorem valEq_full_coeff (n c : Nat) (h : 1 ≤ n) (hc : c = 1 ∨ c = 2) :
    anf2 (fun a b => valEq a b c) (full n) (full n) = true := by
  rw [anf2_full]
  have hp := W_parity n h
  rcases hc with rfl | rfl
  · exact hp.2.1
  · exact hp.2.2

/-- `c = 0` 时满单项系数为 `0`（次数严格小于 `2n`）。 -/
theorem valEq_full_coeff_zero (n : Nat) (h : 1 ≤ n) :
    anf2 (fun a b => valEq a b 0) (full n) (full n) = false := by
  rw [anf2_full]
  exact (W_parity n h).1

/-! ### F₃ 侧：指示函数是次数 ≤ 2 的多项式 -/

/-- `F₃` 上次数 ≤ 2 的多项式 `a₀ + a₁·t + a₂·t²`（系数按 `mod 3`）。 -/
structure F3Quad where
  c0 : Nat
  c1 : Nat
  c2 : Nat

def F3Quad.eval (q : F3Quad) (t : Nat) : Nat := (q.c0 + q.c1 * t + q.c2 * t * t) % 3

/-- `[t = c]` 的 F₃ 二次指示多项式：`1+2t²`、`2t+2t²`、`t+2t²`。 -/
def indCoeff (c : Nat) : F3Quad :=
  match c with
  | 0 => ⟨1, 0, 2⟩
  | 1 => ⟨0, 2, 2⟩
  | _ => ⟨0, 1, 2⟩

theorem indicator_quadratic (t c : Nat) (ht : t < 3) (hc : c < 3) :
    (F3Quad.eval (indCoeff c) t == 1) ↔ (t == c) := by
  rcases mod3_cases t ht with rfl | rfl | rfl <;>
    rcases mod3_cases c hc with rfl | rfl | rfl <;> decide

theorem bool_eq_of_iff {a b : Bool} (h : (a = true) ↔ (b = true)) : a = b := by
  cases a with
  | false =>
      cases b with
      | false => rfl
      | true => exact absurd (h.mpr rfl) (by decide)
  | true =>
      cases b with
      | false => exact absurd (h.mp rfl) (by decide)
      | true => rfl

/-- 同一个谓词 `valEq`：F₃ 侧是 `val3` 的二次式，F₂ 侧 ANF 却是满次数 `2n`。 -/
theorem valEq_quadratic (n : Nat) (a b : BV n) (c : Nat) (hc : c < 3) :
    valEq a b c = (F3Quad.eval (indCoeff c) (val3 a b) == 1) := by
  unfold valEq
  exact bool_eq_of_iff (indicator_quadratic (val3 a b) c (val3_zero a b) hc).symm

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_TritMod3_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: bool_eq_of_iff
-- @proof-triple negative: proofTriple_TritMod3_negative
-- @proof-triple hardened: pvec_p1_iff
