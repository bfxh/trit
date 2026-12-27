/-
trit-formal / F3Mod3Refines.lean

`crates/trit-core/src/f3.rs` 的 GF(3) 双位平面接口 refinement：
- `sum_mod3`：把 `ones` / `unknowns` 位平面的 popcount 按 `1 + 2` 权重合成，
  证明等于逐字逐 bit 的 GF(3) 标量数字和；
- `dot_mod3`：把逐字 `(x1 & w1) | (x2 & w2)` 与 `(x1 & w2) | (x2 & w1)` 的
  popcount 按 `1 + 2` 权重合成，证明等于逐 bit 的 `digit(x) * digit(w)` 标量点积。
-/
import TritFormal.Spec.F3Mod3Spec

namespace TritFormal
namespace F3Mod3Refines

open TriPlane
open F3Mod3Spec

/-! ### 基础求和与模 3 辅助 -/

/-- `countP` 转成 0/1 指示函数之和。 -/
theorem countP_eq_sum_ite (l : List Nat) (p : Nat → Bool) :
    l.countP p = (l.map fun x => if p x then 1 else 0).sum := by
  induction l with
  | nil => rfl
  | cons a t ih =>
      rw [List.countP_cons, List.map_cons, List.sum_cons]
      cases hp : p a with
      | false => simp [ih]
      | true =>
          simp [ih]
          omega

/-- 单个 `u64` 字的 `countOnes` 等于 64 个 bit 的 0/1 指示函数之和。 -/
theorem countOnes_eq_sum_ite (w : Word64) :
    WordBits.countOnes w =
      ((List.range 64).map fun j => if w.getLsbD j then 1 else 0).sum := by
  unfold WordBits.countOnes
  exact countP_eq_sum_ite (List.range 64) (fun j => w.getLsbD j)

/-- 逐项和的求和可拆分。 -/
theorem sum_map_add (l : List Nat) (f g : Nat → Nat) :
    ((l.map fun x => f x + g x).sum) = (l.map f).sum + (l.map g).sum := by
  induction l with
  | nil => rfl
  | cons a t ih =>
      simp only [List.map_cons, List.sum_cons, ih]
      omega

/-- 常数倍可提到求和外。 -/
theorem sum_map_mul_left (l : List Nat) (c : Nat) (f : Nat → Nat) :
    ((l.map fun x => c * f x).sum) = c * (l.map f).sum := by
  induction l with
  | nil => simp
  | cons a t ih =>
      simp only [List.map_cons, List.sum_cons, ih]
      rw [Nat.mul_add]

/-- 尾部恒为零的求和可截断。 -/
theorem sum_map_eq_zero (l : List Nat) (f : Nat → Nat)
    (h : ∀ x ∈ l, f x = 0) : (l.map f).sum = 0 := by
  induction l with
  | nil => rfl
  | cons a t ih =>
      rw [List.map_cons, List.sum_cons, h a (by simp),
        ih (fun x hx => h x (by simp [hx]))]

/-- 若 `[m, n)` 上函数恒为零，则 `range n` 的求和等于 `range m` 的求和。 -/
theorem sum_range_eq_of_zero_beyond (n m : Nat) (f : Nat → Nat)
    (hmn : m ≤ n) (hzero : ∀ i, m ≤ i → i < n → f i = 0) :
    ((List.range n).map f).sum = ((List.range m).map f).sum := by
  have hn : n = m + (n - m) := (Nat.add_sub_of_le hmn).symm
  rw [hn, List.range_add, List.map_append, List.sum_append]
  have htail : ((List.map (fun x => m + x) (List.range (n - m))).map f).sum = 0 := by
    have hmap : ((List.map (fun x => m + x) (List.range (n - m))).map f) =
        (List.range (n - m)).map (fun x => f (m + x)) := by
      rw [List.map_map]
      rfl
    rw [hmap]
    apply sum_map_eq_zero
    intro x hx
    have hxlt : x < n - m := List.mem_range.mp hx
    exact hzero (m + x) (Nat.le_add_right m x) (by omega)
  rw [htail, Nat.add_zero]

/-- `2 * b` 模 3 可先把 `b` 归约到模 3。 -/
theorem mul_two_mod3 (b : Nat) : (2 * b) % 3 = (2 * (b % 3)) % 3 := by
  rw [Nat.mul_mod 2 b 3]

/-- 模 3 合并律：`(a % 3 + 2 * (b % 3)) % 3 = (a + 2 * b) % 3`。 -/
theorem combine_mod3 (a b : Nat) :
    (a % 3 + 2 * (b % 3)) % 3 = (a + 2 * b) % 3 := by
  have hm := mul_two_mod3 b
  calc
    (a % 3 + 2 * (b % 3)) % 3
        = (a % 3 + (2 * (b % 3)) % 3) % 3 := by
            rw [Nat.add_mod]
            simp
    _ = (a % 3 + (2 * b) % 3) % 3 := by rw [← hm]
    _ = (a + 2 * b) % 3 := (Nat.add_mod a (2 * b) 3).symm

/-- 逐项模 3 相等的两个列表，其和模 3 也相等。 -/
theorem sum_mod3_congr {l : List Nat} {f g : Nat → Nat}
    (h : ∀ x ∈ l, f x % 3 = g x % 3) :
    ((l.map f).sum) % 3 = ((l.map g).sum) % 3 := by
  induction l with
  | nil => rfl
  | cons a t ih =>
      rw [List.map_cons, List.map_cons, List.sum_cons, List.sum_cons]
      have hhead : f a % 3 = g a % 3 := h a (by simp)
      have htail : ((t.map f).sum) % 3 = ((t.map g).sum) % 3 :=
        ih (fun x hx => h x (by simp [hx]))
      calc
        (f a + (t.map f).sum) % 3
            = (f a % 3 + ((t.map f).sum) % 3) % 3 := Nat.add_mod _ _ 3
        _ = (g a % 3 + ((t.map g).sum) % 3) % 3 := by rw [hhead, htail]
        _ = (g a + (t.map g).sum) % 3 := (Nat.add_mod _ _ 3).symm

/-! ### `sum_mod3` 的逐字与逐 bit 等价 -/

/-- 单字内逐 bit 的权重和等于两平面的 popcount 线性组合。 -/
theorem wordSumScalar_eq (one two : Word64) :
    wordSumScalar one two =
      WordBits.countOnes one + 2 * WordBits.countOnes two := by
  unfold wordSumScalar bitWeight
  have hsplit : ((List.range 64).map fun j =>
      (if one.getLsbD j then 1 else 0) +
        2 * (if two.getLsbD j then 1 else 0)).sum =
      ((List.range 64).map fun j =>
        (if one.getLsbD j then 1 else 0)).sum +
      ((List.range 64).map fun j =>
        2 * (if two.getLsbD j then 1 else 0)).sum := by
    exact sum_map_add (List.range 64)
      (fun j => if one.getLsbD j then 1 else 0)
      (fun j => 2 * (if two.getLsbD j then 1 else 0))
  rw [hsplit, sum_map_mul_left, ← countOnes_eq_sum_ite one,
    ← countOnes_eq_sum_ite two]

/-- 把 `range n` 上的逐字 popcount 求和截断回位平面自身的字数。 -/
theorem sumCountOnes_range_eq (ws : List Word64) (n : Nat) (hlen : ws.length ≤ n) :
    ((List.range n).map fun w =>
      WordBits.countOnes (RailSpec.wordAt ws w)).sum = sumCountOnes ws := by
  unfold sumCountOnes
  rw [sum_range_eq_of_zero_beyond n ws.length
    (fun w => WordBits.countOnes (RailSpec.wordAt ws w)) hlen ?_]
  intro w hge _hlt
  have hnone : ws[w]? = none := List.getElem?_eq_none (by omega)
  simp [RailSpec.wordAt, List.getD_eq_getElem?_getD, hnone, WordBits.countOnes_zero]

/-- **主定理（sum_mod3）**：字级 popcount 加权和等于逐字逐 bit 的 GF(3) 标量数字和。 -/
theorem sumMod3_refines (ones twos : List Word64) : F3SumRefines ones twos := by
  have hres : sumMod3Words ones twos = sumMod3Scalar ones twos := by
    unfold sumMod3Words sumMod3Scalar
    dsimp only
    have h1 : ones.length ≤ max ones.length twos.length := Nat.le_max_left _ _
    have h2 : twos.length ≤ max ones.length twos.length := Nat.le_max_right _ _
    have hword : ((List.range (max ones.length twos.length)).map fun w =>
        wordSumScalar (RailSpec.wordAt ones w) (RailSpec.wordAt twos w)).sum =
        sumCountOnes ones + 2 * sumCountOnes twos := by
      have hstep : ((List.range (max ones.length twos.length)).map fun w =>
          wordSumScalar (RailSpec.wordAt ones w) (RailSpec.wordAt twos w)).sum =
          ((List.range (max ones.length twos.length)).map fun w =>
            WordBits.countOnes (RailSpec.wordAt ones w) + 2 *
              WordBits.countOnes (RailSpec.wordAt twos w)).sum := by
        apply congrArg List.sum
        apply List.map_congr_left
        intro w _hw
        exact wordSumScalar_eq (RailSpec.wordAt ones w) (RailSpec.wordAt twos w)
      rw [hstep, sum_map_add, sum_map_mul_left,
        sumCountOnes_range_eq ones (max ones.length twos.length) h1,
        sumCountOnes_range_eq twos (max ones.length twos.length) h2]
    have hcombine := combine_mod3 (sumCountOnes ones) (sumCountOnes twos)
    rw [hword]
    exact hcombine
  refine ⟨hres, ?_⟩
  unfold ternarySumMod3
  rw [hres]

/-! ### `dot_mod3` 的逐 bit 与逐字等价 -/

/-- 逐 bit 的 GF(3) 乘积与乘积平面权重和同余模 3（全 16 种 bit 组合）。 -/
theorem bitDotMod3_eq (a b c d : Bool) :
    ((if ((a && c) || (b && d)) then 1 else 0) +
      2 * (if ((a && d) || (b && c)) then 1 else 0)) % 3 =
    (digitMod3 a b * digitMod3 c d) % 3 := by
  cases a <;> cases b <;> cases c <;> cases d <;> decide

/-- 单字的 `dot_mod3` 合成式等于逐 bit 标量点积的模 3 结果。 -/
theorem wordDotMod_eq (x1 x2 w1 w2 : Word64) :
    (WordBits.countOnes (productOneWord x1 x2 w1 w2) % 3 +
      2 * (WordBits.countOnes (productTwoWord x1 x2 w1 w2) % 3)) % 3 =
    wordDotScalar x1 x2 w1 w2 % 3 := by
  let p1 := productOneWord x1 x2 w1 w2
  let p2 := productTwoWord x1 x2 w1 w2
  have hmarker : ((List.range 64).map fun j =>
      (if p1.getLsbD j then 1 else 0) +
        2 * (if p2.getLsbD j then 1 else 0)).sum =
      WordBits.countOnes p1 + 2 * WordBits.countOnes p2 := by
    have h := wordSumScalar_eq p1 p2
    simpa [wordSumScalar, bitWeight] using h
  have hcongr : (((List.range 64).map fun j =>
      (if p1.getLsbD j then 1 else 0) +
        2 * (if p2.getLsbD j then 1 else 0)).sum) % 3 =
      wordDotScalar x1 x2 w1 w2 % 3 := by
    unfold wordDotScalar
    apply sum_mod3_congr
    intro j _hj
    have hp1 : p1.getLsbD j =
        ((x1.getLsbD j && w1.getLsbD j) ||
          (x2.getLsbD j && w2.getLsbD j)) := by
      simp [p1, productOneWord, BitVec.getLsbD_or, BitVec.getLsbD_and]
    have hp2 : p2.getLsbD j =
        ((x1.getLsbD j && w2.getLsbD j) ||
          (x2.getLsbD j && w1.getLsbD j)) := by
      simp [p2, productTwoWord, BitVec.getLsbD_or, BitVec.getLsbD_and]
    simp only [hp1, hp2]
    exact bitDotMod3_eq _ _ _ _
  rw [combine_mod3]
  rw [← hmarker]
  exact hcongr

/-- **主定理（dot_mod3）**：字级 `same/diff` popcount 合成等于逐 bit 标量点积。 -/
theorem dotMod3_refines (x1 x2 w1 w2 : List Word64)
    (_hlen : x1.length = w1.length) : F3DotRefines x1 x2 w1 w2 := by
  have hres : dotMod3Words x1 x2 w1 w2 =
      dotMod3Scalar x1 x2 w1 w2 x1.length := by
    unfold dotMod3Words dotMod3Scalar
    let n := x1.length
    let oneWord : Nat → Nat := fun w =>
      WordBits.countOnes (productOneWord
        (RailSpec.wordAt x1 w) (RailSpec.wordAt x2 w)
        (RailSpec.wordAt w1 w) (RailSpec.wordAt w2 w))
    let twoWord : Nat → Nat := fun w =>
      WordBits.countOnes (productTwoWord
        (RailSpec.wordAt x1 w) (RailSpec.wordAt x2 w)
        (RailSpec.wordAt w1 w) (RailSpec.wordAt w2 w))
    let scalar : Nat → Nat := fun w =>
      wordDotScalar (RailSpec.wordAt x1 w) (RailSpec.wordAt x2 w)
        (RailSpec.wordAt w1 w) (RailSpec.wordAt w2 w)
    change (((List.range n).map oneWord).sum % 3 +
      2 * (((List.range n).map twoWord).sum % 3)) % 3 =
      ((List.range n).map scalar).sum % 3
    have hpoint : ∀ w ∈ List.range n,
        (oneWord w + 2 * twoWord w) % 3 = scalar w % 3 := by
      intro w _hw
      rw [← combine_mod3]
      exact wordDotMod_eq _ _ _ _
    have hsum := sum_mod3_congr hpoint
    have hdecomp : ((List.range n).map fun w =>
        oneWord w + 2 * twoWord w).sum =
        ((List.range n).map oneWord).sum +
          2 * ((List.range n).map twoWord).sum := by
      rw [sum_map_add, sum_map_mul_left]
    calc
      (((List.range n).map oneWord).sum % 3 +
          2 * (((List.range n).map twoWord).sum % 3)) % 3
          = (((List.range n).map oneWord).sum +
              2 * ((List.range n).map twoWord).sum) % 3 :=
                combine_mod3 _ _
      _ = ((List.range n).map fun w =>
            oneWord w + 2 * twoWord w).sum % 3 := by rw [← hdecomp]
      _ = ((List.range n).map scalar).sum % 3 := hsum
  refine ⟨hres, ?_⟩
  unfold ternaryDotMod3
  rw [hres]

/-! ### 证明三件套锚点 -/

/-- 正例锚点：`True + False + Unknown` 在 GF(3) 下为 `1+0+2 = 0`。 -/
theorem f3Mod3_positive :
    sumMod3Words [1#64] [4#64] = 0 ∧
    dotMod3Words [1#64] [4#64] [1#64] [4#64] = 2 ∧
    residueToTernary 2 = .Unknown := by
  decide

/-- 反例锚点：混合 `True`/`Unknown` 的点积不是纯 `True` 的平方，且 2 映射到 `Unknown`。 -/
theorem f3Mod3_negative :
    dotMod3Words [1#64] [4#64] [1#64] [4#64] ≠
      dotMod3Words [1#64] [0#64] [1#64] [0#64] ∧
    residueToTernary 1 ≠ .Unknown := by
  decide

/-- 三件套加固定理：同时给出 sum/dot 的 refinement 与两平面缺失时的边界。 -/
theorem f3Mod3_refines :
    (∀ ones twos, F3SumRefines ones twos) ∧
    (∀ x1 x2 w1 w2, x1.length = w1.length →
      F3DotRefines x1 x2 w1 w2) := by
  refine ⟨sumMod3_refines, ?_⟩
  intro x1 x2 w1 w2 hlen
  exact dotMod3_refines x1 x2 w1 w2 hlen

-- @proof-triple positive: f3Mod3_positive
-- @proof-triple negative: f3Mod3_negative
-- @proof-triple hardened: f3Mod3_refines

end F3Mod3Refines
end TritFormal