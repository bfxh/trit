/-
trit-formal / TritMod3Core.lean

**`TritMod3` 的基础层**：布尔向量、逐位子集、`card`/`cnt`/`cnt2` 计数、
双轨 `mod 3` 线性式与单步递推 `W`。主文件 `TritMod3.lean` 在此之上展开
F₂ ANF 分离定理。
-/

import Init.Data.AC
import TritFormal.Trit
import Init.RCases
import Init.Data.Fin.Basic
import Init.Data.Nat.Lemmas
import Init.NotationExtra
import Init.Data.Fin.Lemmas

namespace TritFormal
namespace TritMod3

/-! ### 布尔向量与拆分 -/

/-- `m` 个布尔变量的一次赋值。 -/
abbrev BV (m : Nat) := Fin m → Bool

/-- 在赋值最前面补一个布尔位（当前变量的值）。 -/
def cons {n : Nat} (b : Bool) (x : BV n) : BV (n + 1) := Fin.cases b x

/-- 去掉第一个变量留下的尾部赋值。 -/
def tail {n : Nat} (x : BV (n + 1)) : BV n := fun i => x i.succ

@[simp] theorem cons_zero {n : Nat} (b : Bool) (x : BV n) : cons b x 0 = b := by
  simp [cons]

@[simp] theorem cons_succ {n : Nat} (b : Bool) (x : BV n) (i : Fin n) :
    cons b x i.succ = x i := by
  simp [cons]

@[simp] theorem tail_cons {n : Nat} (b : Bool) (x : BV n) : tail (cons b x) = x := by
  funext i
  simp [tail]

theorem cons_head_tail {n : Nat} (x : BV (n + 1)) : cons (x 0) (tail x) = x := by
  funext i
  refine Fin.cases ?_ ?_ i
  · simp
  · intro j
    simp [tail]

/-- 全 1 向量。 -/
def full (m : Nat) : BV m := fun _ => true

/-- 全 0 向量。 -/
def empty (m : Nat) : BV m := fun _ => false

theorem full_succ {n : Nat} : full (n + 1) = cons true (full n) := by
  funext i
  refine Fin.cases ?_ ?_ i <;> simp [full]

theorem empty_succ {n : Nat} : empty (n + 1) = cons false (empty n) := by
  funext i
  refine Fin.cases ?_ ?_ i <;> simp [empty]

/-! ### 子集关系（逐位 `S ≤ T`） -/

/-- 逐位子集判定：`subset S T = true ↔ ∀ i, S i = true → T i = true`。 -/
def subset : {m : Nat} → BV m → BV m → Bool
  | 0, _, _ => true
  | _ + 1, S, T => (!S 0 || T 0) && subset (tail S) (tail T)

theorem subset_cons_false_false {n : Nat} (S T : BV n) :
    subset (cons false S) (cons false T) = subset S T := by
  simp [subset]

theorem subset_cons_false_true {n : Nat} (S T : BV n) :
    subset (cons false S) (cons true T) = subset S T := by
  simp [subset]

theorem subset_cons_true_true {n : Nat} (S T : BV n) :
    subset (cons true S) (cons true T) = subset S T := by
  simp [subset]

theorem subset_cons_true_false {n : Nat} (S T : BV n) :
    subset (cons true S) (cons false T) = false := by
  simp [subset]

@[simp] theorem subset_full (m : Nat) (S : BV m) : subset S (full m) = true := by
  induction m with
  | zero => rfl
  | succ k ih =>
      rw [full_succ, show S = cons (S 0) (tail S) from (cons_head_tail S).symm]
      cases S 0
      · rw [subset_cons_false_true]; exact ih _
      · rw [subset_cons_true_true]; exact ih _

theorem subset_empty_true {m : Nat} : {S : BV m} → subset S (empty m) = true → S = empty m := by
  induction m with
  | zero =>
      intro S _
      funext i
      exact Fin.elim0 i
  | succ k ih =>
      intro S h
      have h' : subset (cons (S 0) (tail S)) (empty (k + 1)) = true := by
        rwa [cons_head_tail S]
      rw [empty_succ] at h'
      cases h0 : S 0 with
      | false =>
          rw [← cons_head_tail S, h0]
          have h2 : subset (tail S) (empty k) = true := by
            have hh := h'
            rw [show cons (S 0) (tail S) = cons false (tail S) from by rw [h0],
              subset_cons_false_false] at hh
            exact hh
          rw [empty_succ, ih h2]
      | true =>
          have hh := h'
          rw [show cons (S 0) (tail S) = cons true (tail S) from by rw [h0],
            subset_cons_true_false] at hh
          exact absurd hh (by decide)

/-! ### 权重与计数 -/

/-- 指示向量里 `true` 的个数。 -/
def card : {m : Nat} → BV m → Nat
  | 0, _ => 0
  | _ + 1, v => (if v 0 then 1 else 0) + card (tail v)

@[simp] theorem card_cons_false {n : Nat} (v : BV n) : card (cons false v) = card v := by
  simp [card]

@[simp] theorem card_cons_true {n : Nat} (v : BV n) :
    card (cons true v) = card v + 1 := by
  simp [card, Nat.add_comm]

theorem card_le (m : Nat) : ∀ v : BV m, card v ≤ m := by
  induction m with
  | zero => intro v; exact Nat.zero_le _
  | succ k ih =>
      intro v
      rw [show v = cons (v 0) (tail v) from (cons_head_tail v).symm]
      cases v 0
      · rw [card_cons_false]
        exact Nat.le_trans (ih (tail v)) (Nat.le_succ k)
      · rw [card_cons_true]
        exact Nat.succ_le_succ (ih (tail v))

theorem card_full (m : Nat) : card (full m) = m := by
  induction m with
  | zero => rfl
  | succ k ih =>
      rw [show full (k + 1) = cons true (full k) from full_succ, card_cons_true, ih]

/-- 对任意 `Nat` 值函数在布尔向量上求和。 -/
def sumNat : {m : Nat} → (BV m → Nat) → Nat
  | 0, g => g Fin.elim0
  | _ + 1, g => sumNat (fun v => g (cons false v)) + sumNat (fun v => g (cons true v))

@[simp] theorem sumNat_zero (g : BV 0 → Nat) : sumNat g = g Fin.elim0 := rfl

@[simp] theorem sumNat_succ {n : Nat} (g : BV (n + 1) → Nat) :
    sumNat g = sumNat (fun v => g (cons false v)) + sumNat (fun v => g (cons true v)) := rfl

theorem sumNat_add {m : Nat} (g h : BV m → Nat) :
    sumNat (fun v => g v + h v) = sumNat g + sumNat h := by
  induction m with
  | zero => rfl
  | succ k ih =>
      simp only [sumNat_succ]
      rw [ih (fun v => g (cons false v)) (fun v => h (cons false v)),
          ih (fun v => g (cons true v)) (fun v => h (cons true v))]
      ac_rfl

/-- 满足谓词 `p` 的赋值个数。 -/
def cnt {m : Nat} (p : BV m → Bool) : Nat := sumNat (fun v => if p v then 1 else 0)

@[simp] theorem cnt_zero (p : BV 0 → Bool) :
    cnt p = if p Fin.elim0 then 1 else 0 := rfl

@[simp] theorem cnt_succ {n : Nat} (p : BV (n + 1) → Bool) :
    cnt p = cnt (fun v => p (cons false v)) + cnt (fun v => p (cons true v)) := rfl

theorem cnt_true (m : Nat) : cnt (fun _ : BV m => true) = 2 ^ m := by
  induction m with
  | zero => rfl
  | succ k ih =>
      simp only [cnt_succ, ih]
      rw [Nat.pow_succ, Nat.mul_comm, Nat.two_mul]

theorem sumNat_mono {m : Nat} {g h : BV m → Nat} (H : ∀ v, g v ≤ h v) :
    sumNat g ≤ sumNat h := by
  induction m with
  | zero => exact H Fin.elim0
  | succ k ih =>
      simp only [sumNat_succ]
      exact Nat.add_le_add (ih (fun v => H (cons false v))) (ih (fun v => H (cons true v)))

/-- 奇偶（模 2 余 1）。 -/
def parity (n : Nat) : Bool := n % 2 == 1

@[simp] theorem parity_zero : parity 0 = false := rfl
@[simp] theorem parity_one : parity 1 = true := rfl

theorem parity_add (a b : Nat) : parity (a + b) = (parity a ^^ parity b) := by
  have ha : a % 2 = 0 ∨ a % 2 = 1 := Nat.mod_two_eq_zero_or_one a
  have hb : b % 2 = 0 ∨ b % 2 = 1 := Nat.mod_two_eq_zero_or_one b
  rw [parity, parity, parity, Nat.add_mod]
  rcases ha with ha | ha <;> rcases hb with hb | hb <;> simp [ha, hb]

theorem parity_mod2 (n : Nat) : parity (n % 2) = parity n := by
  simp only [parity, Nat.mod_mod]

/-- 若谓词在某点成立，则其计数至少为 1。 -/
theorem cnt_pos {m : Nat} {p : BV m → Bool} {v : BV m} (h : p v = true) : 1 ≤ cnt p := by
  induction m with
  | zero =>
      simp only [cnt_zero]
      rw [show Fin.elim0 = v from funext (fun i => Fin.elim0 i)]
      simp [h]
  | succ k ih =>
      rw [show v = cons (v 0) (tail v) from (cons_head_tail v).symm] at h
      simp only [cnt_succ]
      cases h0 : v 0 with
      | false =>
          have hfalse : p (cons false (tail v)) = true := by
            rw [show cons false (tail v) = cons (v 0) (tail v) from by rw [h0]]; exact h
          have := ih (p := fun w => p (cons false w)) hfalse
          exact Nat.le_trans this (Nat.le_add_right _ _)
      | true =>
          have htrue : p (cons true (tail v)) = true := by
            rw [show cons true (tail v) = cons (v 0) (tail v) from by rw [h0]]; exact h
          have := ih (p := fun w => p (cons true w)) htrue
          exact Nat.le_trans this (Nat.le_add_left _ _)

/-! ### 成对计数（`n` 个 trit 的 `a` / `b` 两条轨） -/

/-- 对所有 `(a, b) : BV n × BV n` 计数满足 `p` 的对数。 -/
def cnt2 : {n : Nat} → (BV n → BV n → Bool) → Nat
  | 0, p => if p Fin.elim0 Fin.elim0 then 1 else 0
  | _ + 1, p =>
      cnt2 (fun a b => p (cons false a) (cons false b)) +
      cnt2 (fun a b => p (cons false a) (cons true b)) +
      cnt2 (fun a b => p (cons true a) (cons false b)) +
      cnt2 (fun a b => p (cons true a) (cons true b))

@[simp] theorem cnt2_zero (p : BV 0 → BV 0 → Bool) :
    cnt2 p = if p Fin.elim0 Fin.elim0 then 1 else 0 := rfl

@[simp] theorem cnt2_succ {n : Nat} (p : BV (n + 1) → BV (n + 1) → Bool) :
    cnt2 p =
      cnt2 (fun a b => p (cons false a) (cons false b)) +
      cnt2 (fun a b => p (cons false a) (cons true b)) +
      cnt2 (fun a b => p (cons true a) (cons false b)) +
      cnt2 (fun a b => p (cons true a) (cons true b)) := rfl

theorem cnt2_eq_sumNat {n : Nat} (p : BV n → BV n → Bool) :
    cnt2 p = sumNat (fun a => cnt (fun b => p a b)) := by
  induction n with
  | zero =>
      simp only [cnt2_zero, sumNat_zero, cnt_zero]
  | succ k ih =>
      rw [cnt2_succ p,
          ih (fun a b => p (cons false a) (cons false b)),
          ih (fun a b => p (cons false a) (cons true b)),
          ih (fun a b => p (cons true a) (cons false b)),
          ih (fun a b => p (cons true a) (cons true b))]
      simp only [cnt_succ, sumNat_succ, sumNat_add]
      ac_rfl

/-- `n` 个 trit 求和 `mod 3`：每个 trit 的值为 `aᵢ − bᵢ ≡ aᵢ + 2bᵢ (mod 3)`，
`(1,1)` 非法码按零延拓（贡献 0）。 -/
def val3 {n : Nat} (a b : BV n) : Nat := (card a + 2 * card b) % 3

/-- 和 `≡ c (mod 3)` 的指示布尔函数。 -/
def valEq {n : Nat} (a b : BV n) (c : Nat) : Bool := val3 a b == c

/-- 和 `≡ c` 的赋值个数。 -/
def W (n c : Nat) : Nat := cnt2 (n := n) (fun a b => valEq (n := n) a b c)

/-! ### 单步加一个 trit 的 `mod 3` 算术 -/

theorem val3_zero {n : Nat} (a b : BV n) : val3 a b < 3 := Nat.mod_lt _ (by decide)

theorem val3_cons_false_false {n : Nat} (a b : BV n) :
    val3 (cons false a) (cons false b) = val3 a b := by
  unfold val3
  simp only [card_cons_false]

theorem val3_cons_true_false {n : Nat} (a b : BV n) :
    val3 (cons true a) (cons false b) = (val3 a b + 1) % 3 := by
  unfold val3
  simp only [card_cons_true, card_cons_false]
  have h : card a + 1 + 2 * card b = (card a + 2 * card b) + 1 := by ac_rfl
  rw [h, Nat.add_mod]

theorem val3_cons_false_true {n : Nat} (a b : BV n) :
    val3 (cons false a) (cons true b) = (val3 a b + 2) % 3 := by
  unfold val3
  simp only [card_cons_false, card_cons_true]
  have h : card a + 2 * (card b + 1) = (card a + 2 * card b) + 2 := by
    rw [Nat.mul_add]; ac_rfl
  rw [h, Nat.add_mod]

theorem val3_cons_true_true {n : Nat} (a b : BV n) :
    val3 (cons true a) (cons true b) = val3 a b := by
  unfold val3
  simp only [card_cons_true]
  have h : 1 + 2 * (card b + 1) = 2 * card b + 3 := by
    rw [Nat.mul_add, Nat.mul_one, ← Nat.add_assoc 1 (2 * card b) 2,
      Nat.add_comm 1 (2 * card b), Nat.add_assoc]
  have h2 : card a + 1 + 2 * (card b + 1) = (card a + 2 * card b) + 3 := by
    rw [Nat.add_assoc, h, ← Nat.add_assoc]
  rw [h2, Nat.add_mod]
  simp

/-- `mod 3` 平移的布尔相等重写：`(x + d) % 3 == c ↔ x == (c + 3 − d) % 3`（`x,d,c < 3`）。 -/
theorem mod3_shift_eq (x d c : Nat) (hx : x < 3) (hd : d < 3) (hc : c < 3) :
    ((x + d) % 3 == c) = (x == (c + 3 - d) % 3) := by
  match x, d, c with
  | 0, 0, 0 => decide
  | 0, 0, 1 => decide
  | 0, 0, 2 => decide
  | 0, 1, 0 => decide
  | 0, 1, 1 => decide
  | 0, 1, 2 => decide
  | 0, 2, 0 => decide
  | 0, 2, 1 => decide
  | 0, 2, 2 => decide
  | 1, 0, 0 => decide
  | 1, 0, 1 => decide
  | 1, 0, 2 => decide
  | 1, 1, 0 => decide
  | 1, 1, 1 => decide
  | 1, 1, 2 => decide
  | 1, 2, 0 => decide
  | 1, 2, 1 => decide
  | 1, 2, 2 => decide
  | 2, 0, 0 => decide
  | 2, 0, 1 => decide
  | 2, 0, 2 => decide
  | 2, 1, 0 => decide
  | 2, 1, 1 => decide
  | 2, 1, 2 => decide
  | 2, 2, 0 => decide
  | 2, 2, 1 => decide
  | 2, 2, 2 => decide

theorem mod3_sub2 (c : Nat) (hc : c < 3) : (c + 3 - 2) % 3 = (c + 1) % 3 := by
  match c with
  | 0 => decide
  | 1 => decide
  | 2 => decide
  | k + 3 => exact absurd hc (Nat.not_lt.mpr (Nat.le_add_left 3 k))

theorem mod3_sub1 (c : Nat) (hc : c < 3) : (c + 3 - 1) % 3 = (c + 2) % 3 := by
  match c with
  | 0 => decide
  | 1 => decide
  | 2 => decide
  | k + 3 => exact absurd hc (Nat.not_lt.mpr (Nat.le_add_left 3 k))

/-- 加一个 trit 后，和为 `c` 的方案数递推（4 种 `(a₀,b₀)` 的贡献 `0,1,2,0`）。 -/
theorem W_succ (n c : Nat) (hc : c < 3) :
    W (n + 1) c = W n c + W n ((c + 1) % 3) + W n ((c + 2) % 3) + W n c := by
  rw [W, cnt2_succ (n := n)]
  have e00 : cnt2 (n := n) (fun (a b : BV n) => valEq (cons false a) (cons false b) c) = W n c := by
    rw [W]
    congr 1
    funext a b
    simp only [valEq, val3_cons_false_false]
  have e01 : cnt2 (n := n) (fun (a b : BV n) => valEq (cons false a) (cons true b) c) =
      W n ((c + 1) % 3) := by
    rw [W]
    congr 1
    funext a b
    simp only [valEq, val3_cons_false_true]
    rw [mod3_shift_eq (val3 a b) 2 c (val3_zero a b) (by decide) hc, mod3_sub2 c hc]
  have e10 : cnt2 (n := n) (fun (a b : BV n) => valEq (cons true a) (cons false b) c) =
      W n ((c + 2) % 3) := by
    rw [W]
    congr 1
    funext a b
    simp only [valEq, val3_cons_true_false]
    rw [mod3_shift_eq (val3 a b) 1 c (val3_zero a b) (by decide) hc, mod3_sub1 c hc]
  have e11 : cnt2 (n := n) (fun (a b : BV n) => valEq (cons true a) (cons true b) c) = W n c := by
    rw [W]
    congr 1
    funext a b
    simp only [valEq, val3_cons_true_true]
  rw [e00, e01, e10, e11]

theorem W_succ_zero (n : Nat) : W (n + 1) 0 = 2 * W n 0 + W n 1 + W n 2 := by
  have h := W_succ n 0 (by decide)
  have h1 : (0 + 1) % 3 = 1 := by decide
  have h2 : (0 + 2) % 3 = 2 := by decide
  rw [h, h1, h2, Nat.two_mul]; ac_rfl

theorem W_succ_one (n : Nat) : W (n + 1) 1 = 2 * W n 1 + W n 2 + W n 0 := by
  have h := W_succ n 1 (by decide)
  have h1 : (1 + 1) % 3 = 2 := by decide
  have h2 : (1 + 2) % 3 = 0 := by decide
  rw [h, h1, h2, Nat.two_mul]; ac_rfl

theorem W_succ_two (n : Nat) : W (n + 1) 2 = 2 * W n 2 + W n 0 + W n 1 := by
  have h := W_succ n 2 (by decide)
  have h1 : (2 + 1) % 3 = 0 := by decide
  have h2 : (2 + 2) % 3 = 1 := by decide
  rw [h, h1, h2, Nat.two_mul]; ac_rfl

theorem W_parity (n : Nat) (h : 1 ≤ n) :
    parity (W n 0) = false ∧ parity (W n 1) = true ∧ parity (W n 2) = true := by
  obtain ⟨k, rfl⟩ : ∃ k, n = k + 1 := ⟨n - 1, by
    have hh := Nat.add_sub_cancel' h
    rw [Nat.add_comm]
    exact hh.symm⟩
  clear h
  induction k with
  | zero => decide
  | succ j ih =>
      obtain ⟨h0, h1, h2⟩ := ih
      refine ⟨?_, ?_, ?_⟩
      · rw [W_succ_zero (j + 1), Nat.two_mul]
        rw [parity_add, parity_add, parity_add, h0, h1, h2]
        decide
      · rw [W_succ_one (j + 1), Nat.two_mul]
        rw [parity_add, parity_add, parity_add, h0, h1, h2]
        decide
      · rw [W_succ_two (j + 1), Nat.two_mul]
        rw [parity_add, parity_add, parity_add, h0, h1, h2]
        decide


/-- 反例锚点：`true` 位不被 `false` 位逐位包含。 -/
theorem proofTriple_TritMod3Core_negative (S T : BV 0) :
    subset (cons true S) (cons false T) ≠ true := by
  rw [subset_cons_true_false]
  decide

-- @proof-triple positive: subset_full
-- @proof-triple negative: proofTriple_TritMod3Core_negative
-- @proof-triple hardened: W_parity

end TritMod3
end TritFormal
