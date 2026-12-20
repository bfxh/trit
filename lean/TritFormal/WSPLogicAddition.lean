/-
trit-formal / WSPLogicAddition.lean

`#11 隐性推理最小实验（三位数加法）` 的 Lean 语义锚点（模型级）。

对应 `benchmarks/wsp-internal-logic/src/addition.rs` 的**行族方程**，不是 21,614
个三值权重的逐位 refinement：

- 输入/输出：每位十进制数字用 9 位 unary 编码（`k ≤ d` 为 `True`，否则 `False`）；
- 阈值行 `q m s`：`sign(2 * (s - m) + 1)`，正 iff `m ≤ s`；
- 门行：`g = sign(q_k - q_10 - 1)`（`AND(q_k, ¬q_10)`），
  `o = sign(g + q_{10+k} + 1)`（`OR(g, q_{10+k})`），合起来就是输出位
  `o_k = (k ≤ s) ∧ ¬(10 ≤ s) ∨ (10+k ≤ s)`；
- 逐列进位链 `c1/c2/c3`：`c = 1` iff 当前列和 `s ≥ 10`；由于编码把 18 个输入位
  的和压成 `2*(a+b)-18`，阈值行/进位行在 `s ∈ 0..19` 上恰好就是十进制加法的
  `digit = s % 10`、`carry = s / 10`。

证明覆盖：
- positive：三列组合的输出 = 显式逐列参考加法（`addition_net_eq_ref`）；
- negative：强制 `c1=1` 与 `c1=0` 在具体输入上确实给出不同输出
  （`forced_carry_changes_output`）；
- hardened：任意列 `c1/c2/c3` 强制为 0/1 后，尾部传播仍等于强制进位后的显式
  参考加法（`addition_forced_eq_ref`）；隐藏进位读数也与参考进位一致
  （`addition_carries_eq_ref`）。

边界：不主张 75×75 稠密三值权重与 `addition.rs` 的逐位 refinement；Rust 侧
1,000,000 对穷举读数见 `docs/research/WSP-INTERNAL-LOGIC-RESULTS.md` §16。

零依赖：只用 Lean 核心库。
-/

import Init.Data.List.Nat.Range
import TritFormal.WSPLogic
import Init.RCases
import Init.Omega

namespace TritFormal
namespace WSP
namespace LogicAdd

open Trit

/-- Bool → 三值：`true = Pos`、`false = Neg`（unary 位不经过 `Unknown`）。 -/
def tritOfBool : Bool → Trit
  | true => .True
  | false => .False

/-- 一位十进制数字的 9 位 unary 编码。 -/
def unaryDigit (d : Nat) : List Trit :=
  (List.range 9).map fun i => tritOfBool (decide (i + 1 ≤ d))

/-- 阈值行在整数层的值：`2 * (s - m) + 1`。 -/
def qPre (m s : Nat) : Int :=
  2 * ((s : Int) - (m : Int)) + 1

/-- 阈值行：`q m s = Pos` iff `m ≤ s`。 -/
def q (m s : Nat) : Trit := tritOfBool (decide (m ≤ s))

/-- 阈值行在 `addition.rs` 里的真实前激活恰好是 `qPre`。 -/
theorem qPre_sign_eq (m s : Nat) : signOf (qPre m s) = q m s := by
  unfold qPre q signOf tritOfBool
  by_cases h : m ≤ s
  · have hpos : 0 < 2 * ((s : Int) - (m : Int)) + 1 := by omega
    have hnotneg : ¬ (2 * ((s : Int) - (m : Int)) + 1 < 0) := by omega
    simp [h, hpos, hnotneg]
  · have hneg : 2 * ((s : Int) - (m : Int)) + 1 < 0 := by omega
    simp [h, hneg]

/-- 正 iff `m ≤ s`。 -/
theorem q_eq_true_iff (m s : Nat) : q m s = .True ↔ m ≤ s := by
  unfold q tritOfBool
  by_cases h : m ≤ s <;> simp [h]

/-- AND-NOT 门行：`sign(x - y - 1)`。 -/
def andNot (x y : Trit) : Trit :=
  signOf (x.toInt - y.toInt - 1)

/-- OR 门行：`sign(x + y + 1)`。 -/
def orGate (x y : Trit) : Trit :=
  signOf (x.toInt + y.toInt + 1)

/-- Bool 输入上，AND-NOT 门就是 `x && !y`。 -/
theorem andNot_tritOfBool (x y : Bool) :
    andNot (tritOfBool x) (tritOfBool y) = tritOfBool (x && !y) := by
  cases x <;> cases y <;> decide

/-- Bool 输入上，OR 门就是 `x || y`。 -/
theorem orGate_tritOfBool (x y : Bool) :
    orGate (tritOfBool x) (tritOfBool y) = tritOfBool (x || y) := by
  cases x <;> cases y <;> decide

/-- 输出位行：`OR(AND(q_k, ¬q_10), q_{10+k})`。 -/
def outBit (s k : Nat) : Trit :=
  orGate (andNot (q k s) (q 10 s)) (q (10 + k) s)

/-- 一列和 `s` 的 9 位 unary 输出。 -/
def outBits (s : Nat) : List Trit :=
  (List.range 9).map fun i => outBit s (i + 1)

/-- 逐列网络一步：输出当前位 unary 与进位（0/1）。 -/
def netStep (a b c : Nat) : List Trit × Nat :=
  let s := a + b + c
  (outBits s, if q 10 s = .True then 1 else 0)

/-- 显式参考加法一步：十进制数字 `(a+b+c) % 10` 与进位 `(a+b+c) / 10`。 -/
def refStep (a b c : Nat) : List Trit × Nat :=
  let s := a + b + c
  (unaryDigit (s % 10), s / 10)

/-- 0..19 上 `outBits` 就是 `(s % 10)` 的 unary 编码。 -/
theorem outBits_eq_unary_of_mem :
    ∀ s ∈ List.range 20, outBits s = unaryDigit (s % 10) := by decide

theorem outBits_eq_unary (s : Nat) (hs : s < 20) :
    outBits s = unaryDigit (s % 10) :=
  outBits_eq_unary_of_mem s (List.mem_range.mpr hs)

/-- 0..19 上进位阈值 `q 10 s` 就是 `s / 10`（取值 0/1）。 -/
theorem carry_eq_div_of_mem :
    ∀ s ∈ List.range 20,
      (if q 10 s = .True then 1 else 0) = s / 10 := by decide

theorem carry_eq_div (s : Nat) (hs : s < 20) :
    (if q 10 s = .True then 1 else 0) = s / 10 :=
  carry_eq_div_of_mem s (List.mem_range.mpr hs)

/-- 显式一步的进位一定小于 2。 -/
theorem refStep_snd_lt_two (a b c : Nat)
    (ha : a < 10) (hb : b < 10) (hc : c < 2) :
    (refStep a b c).2 < 2 := by
  unfold refStep
  exact Nat.div_lt_of_lt_mul (n := 10) (k := 2) (m := a + b + c) (by omega)

/-- 一步网络 = 一步显式十进制加法。 -/
theorem netStep_eq_refStep (a b c : Nat)
    (ha : a < 10) (hb : b < 10) (hc : c < 2) :
    netStep a b c = refStep a b c := by
  have hs : a + b + c < 20 := by omega
  simp only [netStep, refStep, outBits_eq_unary (a + b + c) hs,
    carry_eq_div (a + b + c) hs]

/-- 三位数的十进制数字（个/十/百）。 -/
def a0 (n : Nat) : Nat := n % 10
def a1 (n : Nat) : Nat := (n / 10) % 10
def a2 (n : Nat) : Nat := (n / 100) % 10

theorem a0_lt (n : Nat) : a0 n < 10 := by
  unfold a0
  exact Nat.mod_lt n (by decide)

theorem a1_lt (n : Nat) : a1 n < 10 := by
  unfold a1
  exact Nat.mod_lt (n / 10) (by decide)

theorem a2_lt (n : Nat) : a2 n < 10 := by
  unfold a2
  exact Nat.mod_lt (n / 100) (by decide)

/-- 网络符号前向：三列进位链 + 千位进位。 -/
def netOutput (a b : Nat) : List Trit :=
  let s0 := netStep (a0 a) (a0 b) 0
  let s1 := netStep (a1 a) (a1 b) s0.2
  let s2 := netStep (a2 a) (a2 b) s1.2
  s0.1 ++ s1.1 ++ s2.1 ++ [tritOfBool (decide (s2.2 = 1))]

/-- 显式参考程序：三列十进制加法 + 千位进位。 -/
def refOutput (a b : Nat) : List Trit :=
  let s0 := refStep (a0 a) (a0 b) 0
  let s1 := refStep (a1 a) (a1 b) s0.2
  let s2 := refStep (a2 a) (a2 b) s1.2
  s0.1 ++ s1.1 ++ s2.1 ++ [tritOfBool (decide (s2.2 = 1))]

/-- 隐藏进位读数：`(c1, c2, c3)`。 -/
def netCarries (a b : Nat) : Nat × Nat × Nat :=
  let s0 := netStep (a0 a) (a0 b) 0
  let s1 := netStep (a1 a) (a1 b) s0.2
  let s2 := netStep (a2 a) (a2 b) s1.2
  (s0.2, s1.2, s2.2)

/-- 参考进位。 -/
def refCarries (a b : Nat) : Nat × Nat × Nat :=
  let s0 := refStep (a0 a) (a0 b) 0
  let s1 := refStep (a1 a) (a1 b) s0.2
  let s2 := refStep (a2 a) (a2 b) s1.2
  (s0.2, s1.2, s2.2)

-- @proof-triple positive: addition_net_eq_ref
/-- **L-C 正向**：任意三位数输入上，三列网络符号前向 = 显式十进制加法。 -/
theorem addition_net_eq_ref (a b : Nat) (_ha : a < 1000) (_hb : b < 1000) :
    netOutput a b = refOutput a b := by
  unfold netOutput refOutput
  have h0 : netStep (a0 a) (a0 b) 0 = refStep (a0 a) (a0 b) 0 :=
    netStep_eq_refStep _ _ _ (a0_lt a) (a0_lt b) (by decide)
  simp only [h0]
  have hc1 : (refStep (a0 a) (a0 b) 0).2 < 2 := by
    unfold refStep
    have hsum : a0 a + a0 b < 19 := by
      have := a0_lt a; have := a0_lt b; omega
    exact Nat.div_lt_of_lt_mul (n := 10) (k := 2) (m := a0 a + a0 b) (by omega)
  have h1 : netStep (a1 a) (a1 b) (refStep (a0 a) (a0 b) 0).2 =
      refStep (a1 a) (a1 b) (refStep (a0 a) (a0 b) 0).2 :=
    netStep_eq_refStep _ _ _ (a1_lt a) (a1_lt b) hc1
  simp only [h1]
  have hc2 : (refStep (a1 a) (a1 b) (refStep (a0 a) (a0 b) 0).2).2 < 2 := by
    unfold refStep
    have hsum : a1 a + a1 b + (refStep (a0 a) (a0 b) 0).2 < 20 := by
      have := a1_lt a; have := a1_lt b
      have hc : (refStep (a0 a) (a0 b) 0).2 < 2 := by
        unfold refStep
        exact Nat.div_lt_of_lt_mul (n := 10) (k := 2) (m := a0 a + a0 b) (by
          have := a0_lt a; have := a0_lt b; omega)
      omega
    exact Nat.div_lt_of_lt_mul (n := 10) (k := 2) (m := a1 a + a1 b + (refStep (a0 a) (a0 b) 0).2) (by omega)
  have h2 : netStep (a2 a) (a2 b)
        (refStep (a1 a) (a1 b) (refStep (a0 a) (a0 b) 0).2).2 =
      refStep (a2 a) (a2 b)
        (refStep (a1 a) (a1 b) (refStep (a0 a) (a0 b) 0).2).2 :=
    netStep_eq_refStep _ _ _ (a2_lt a) (a2_lt b) hc2
  simp only [h2]

/-- 隐藏进位读数与参考进位一致（L-D 的自然轨迹）。 -/
theorem addition_carries_eq_ref (a b : Nat) (_ha : a < 1000) (_hb : b < 1000) :
    netCarries a b = refCarries a b := by
  unfold netCarries refCarries
  have h0 : netStep (a0 a) (a0 b) 0 = refStep (a0 a) (a0 b) 0 :=
    netStep_eq_refStep _ _ _ (a0_lt a) (a0_lt b) (by decide)
  simp only [h0]
  have hc1 : (refStep (a0 a) (a0 b) 0).2 < 2 := by
    unfold refStep
    have hsum : a0 a + a0 b < 19 := by
      have := a0_lt a; have := a0_lt b; omega
    exact Nat.div_lt_iff_lt_mul (by decide : 0 < 10) |>.mpr (by omega)
  have h1 : netStep (a1 a) (a1 b) (refStep (a0 a) (a0 b) 0).2 =
      refStep (a1 a) (a1 b) (refStep (a0 a) (a0 b) 0).2 :=
    netStep_eq_refStep _ _ _ (a1_lt a) (a1_lt b) hc1
  simp only [h1]
  have hc2 : (refStep (a1 a) (a1 b) (refStep (a0 a) (a0 b) 0).2).2 < 2 := by
    unfold refStep
    have hsum : a1 a + a1 b + (refStep (a0 a) (a0 b) 0).2 < 20 := by
      have := a1_lt a; have := a1_lt b
      have hc : (refStep (a0 a) (a0 b) 0).2 < 2 := by
        unfold refStep
        exact Nat.div_lt_of_lt_mul (n := 10) (k := 2) (m := a0 a + a0 b) (by
          have := a0_lt a; have := a0_lt b; omega)
      omega
    exact Nat.div_lt_of_lt_mul (n := 10) (k := 2) (m := a1 a + a1 b + (refStep (a0 a) (a0 b) 0).2) (by omega)
  have h2 : netStep (a2 a) (a2 b)
        (refStep (a1 a) (a1 b) (refStep (a0 a) (a0 b) 0).2).2 =
      refStep (a2 a) (a2 b)
        (refStep (a1 a) (a1 b) (refStep (a0 a) (a0 b) 0).2).2 :=
    netStep_eq_refStep _ _ _ (a2_lt a) (a2_lt b) hc2
  simp only [h2]

/-- 强制某列进位后的网络符号前向：`col = 1/2/3` 分别覆盖 `c1/c2/c3`。 -/
def netOutputForced (a b : Nat) (col : Nat) (forced : Nat) : List Trit :=
  let s0 := netStep (a0 a) (a0 b) 0
  let c1 := if col = 1 then forced else s0.2
  let s1 := netStep (a1 a) (a1 b) c1
  let c2 := if col = 2 then forced else s1.2
  let s2 := netStep (a2 a) (a2 b) c2
  let c3 := if col = 3 then forced else s2.2
  s0.1 ++ s1.1 ++ s2.1 ++ [tritOfBool (decide (c3 = 1))]

/-- 强制某列进位后的显式参考加法。 -/
def refOutputForced (a b : Nat) (col : Nat) (forced : Nat) : List Trit :=
  let s0 := refStep (a0 a) (a0 b) 0
  let c1 := if col = 1 then forced else s0.2
  let s1 := refStep (a1 a) (a1 b) c1
  let c2 := if col = 2 then forced else s1.2
  let s2 := refStep (a2 a) (a2 b) c2
  let c3 := if col = 3 then forced else s2.2
  s0.1 ++ s1.1 ++ s2.1 ++ [tritOfBool (decide (c3 = 1))]

-- @proof-triple hardened: addition_forced_eq_ref
/-- **L-D 加固**：强制 `c1/c2/c3` 为 0/1 后，网络尾部输出 = 强制进位后的参考输出。 -/
theorem addition_forced_eq_ref (a b : Nat) (_ha : a < 1000) (_hb : b < 1000)
    (col : Nat) (hcol : col = 1 ∨ col = 2 ∨ col = 3)
    (forced : Nat) (hf : forced < 2) :
    netOutputForced a b col forced = refOutputForced a b col forced := by
  have h0 : netStep (a0 a) (a0 b) 0 = refStep (a0 a) (a0 b) 0 :=
    netStep_eq_refStep _ _ _ (a0_lt a) (a0_lt b) (by decide)
  rcases hcol with rfl | rfl | rfl
  · unfold netOutputForced refOutputForced
    simp only [show (1 : Nat) ≠ 2 by decide,
      show (1 : Nat) ≠ 3 by decide, ↓reduceIte, h0]
    have h1 : netStep (a1 a) (a1 b) forced =
        refStep (a1 a) (a1 b) forced :=
      netStep_eq_refStep _ _ _ (a1_lt a) (a1_lt b) hf
    simp only [h1]
    have hc2 : (refStep (a1 a) (a1 b) forced).2 < 2 :=
      refStep_snd_lt_two _ _ _ (a1_lt a) (a1_lt b) hf
    have h2 : netStep (a2 a) (a2 b) (refStep (a1 a) (a1 b) forced).2 =
        refStep (a2 a) (a2 b) (refStep (a1 a) (a1 b) forced).2 :=
      netStep_eq_refStep _ _ _ (a2_lt a) (a2_lt b) hc2
    simp only [h2]
  · unfold netOutputForced refOutputForced
    simp only [show (2 : Nat) ≠ 1 by decide, show (2 : Nat) ≠ 3 by decide, ↓reduceIte, h0]
    have hc1 : (refStep (a0 a) (a0 b) 0).2 < 2 :=
      refStep_snd_lt_two _ _ _ (a0_lt a) (a0_lt b) (by decide)
    have h1 : netStep (a1 a) (a1 b) (refStep (a0 a) (a0 b) 0).2 =
        refStep (a1 a) (a1 b) (refStep (a0 a) (a0 b) 0).2 :=
      netStep_eq_refStep _ _ _ (a1_lt a) (a1_lt b) hc1
    simp only [h1]
    have h2 : netStep (a2 a) (a2 b) forced =
        refStep (a2 a) (a2 b) forced :=
      netStep_eq_refStep _ _ _ (a2_lt a) (a2_lt b) hf
    simp only [h2]
  · unfold netOutputForced refOutputForced
    simp only [show (3 : Nat) ≠ 1 by decide, show (3 : Nat) ≠ 2 by decide,
      ↓reduceIte, h0]
    have hc1 : (refStep (a0 a) (a0 b) 0).2 < 2 :=
      refStep_snd_lt_two _ _ _ (a0_lt a) (a0_lt b) (by decide)
    have h1 : netStep (a1 a) (a1 b) (refStep (a0 a) (a0 b) 0).2 =
        refStep (a1 a) (a1 b) (refStep (a0 a) (a0 b) 0).2 :=
      netStep_eq_refStep _ _ _ (a1_lt a) (a1_lt b) hc1
    simp only [h1]
    have hc2 : (refStep (a1 a) (a1 b) (refStep (a0 a) (a0 b) 0).2).2 < 2 :=
      refStep_snd_lt_two _ _ _ (a1_lt a) (a1_lt b) hc1
    have h2 : netStep (a2 a) (a2 b)
          (refStep (a1 a) (a1 b) (refStep (a0 a) (a0 b) 0).2).2 =
        refStep (a2 a) (a2 b)
          (refStep (a1 a) (a1 b) (refStep (a0 a) (a0 b) 0).2).2 :=
      netStep_eq_refStep _ _ _ (a2_lt a) (a2_lt b) hc2
    simp only [h2]

-- @proof-triple negative: forced_carry_changes_output
/-- **负结果**：`0 + 4` 在强制 `c1=1` 与 `c1=0` 时输出确实不同
（强制进位会把十位从 0 改成 1）。 -/
theorem forced_carry_changes_output :
    netOutputForced 0 4 1 1 ≠ netOutputForced 0 4 1 0 := by
  decide

end LogicAdd
end WSP
end TritFormal
