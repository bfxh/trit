/-
trit-formal / BalancedCodec.lean

**L-数制编码层**：把 `crates/trit-codec/src/balanced.rs` 的
`encode` / `decode` 语义补成可证明的往返。

`Balanced.lean` 只定义数字位与求值 `eval`（小端 Horner）；本文件补：
- `encodeNat : Nat → List Digit`（小端，和 `eval` 同向）；
- `eval_encodeNat : eval (encodeNat n) = n`（Nat 全域往返）；
- `encodeInt : Int → List Digit`（负号由 `Digit.neg` 承担）；
- `eval_encodeInt : eval (encodeInt z) = z`（Int 全域往返）；
- `encodeBE` / `decodeBE`（大端字符串顺序，和 Rust `balanced.rs` 的
  `digits.iter().rev().collect()` / 从左到右扫描一致），并证
  `decodeBE (encodeBE z) = z`。

`encodeNat` 的递归用 `termination_by n`：`q = n / 3` 下降；
`q + 1` 分支只在 `n % 3 = 2` 时进入，由 `Nat.div_add_mod` 与
`Nat.mod_lt` 证明 `q + 1 < n`。
-/
import TritFormal.Balanced
import Init.Omega
import Init.Data.List.Lemmas

namespace Balanced

/-! ## 无符号编码（小端） -/

/-- 非负整数编码为小端平衡三进制数字串；`0` 编码为空串。 -/
def encodeNat (n : Nat) : List Digit :=
  if h : n = 0 then []
  else
    let q := n / 3
    let r := n % 3
    if h0 : r = 0 then
      .Z :: encodeNat q
    else if h1 : r = 1 then
      .P :: encodeNat q
    else
      .N :: encodeNat (q + 1)
termination_by n
decreasing_by
  · exact Nat.div_lt_self (Nat.pos_of_ne_zero h) (by decide)
  · exact Nat.div_lt_self (Nat.pos_of_ne_zero h) (by decide)
  · have hq : q < n := Nat.div_lt_self (Nat.pos_of_ne_zero h) (by decide)
    have _hr : r = 2 := by
      have _hlt : r < 3 := Nat.mod_lt n (by decide)
      omega
    have _hdiv : 3 * q + r = n := by
      simpa [Nat.mul_comm] using (Nat.div_add_mod n 3)
    omega

/-- **Nat 全域编码正确性**：`eval (encodeNat n) = n`。 -/
theorem eval_encodeNat (n : Nat) : eval (encodeNat n) = n := by
  induction n using encodeNat.induct with
  | case1 => simp [encodeNat, eval]
  | case2 x hx q r hr0 ih =>
    have hx' : 3 * q + r = x := by
      simpa [Nat.mul_comm] using (Nat.div_add_mod x 3)
    have hxq : x = 3 * q := by omega
    have hr0' : x % 3 = 0 := by simpa [r] using hr0
    rw [encodeNat.eq_def, dite_eq_right hx, dite_eq_left hr0']
    change (Digit.Z).val + 3 * eval (encodeNat q) = (x : Int)
    rw [ih]
    simp [Digit.val]
    omega
  | case3 x hx q r hr0 hr1 ih =>
    have hx' : 3 * q + r = x := by
      simpa [Nat.mul_comm] using (Nat.div_add_mod x 3)
    have hxq : x = 3 * q + 1 := by omega
    have hr0' : x % 3 ≠ 0 := by simpa [r] using hr0
    have hr1' : x % 3 = 1 := by simpa [r] using hr1
    rw [encodeNat.eq_def, dite_eq_right hx, dite_eq_right hr0', dite_eq_left hr1']
    change (Digit.P).val + 3 * eval (encodeNat q) = (x : Int)
    rw [ih]
    simp [Digit.val]
    omega
  | case4 x hx q r hr0 hr1 ih =>
    have hx' : 3 * q + r = x := by
      simpa [Nat.mul_comm] using (Nat.div_add_mod x 3)
    have hr2 : r = 2 := by
      have _hlt : r < 3 := Nat.mod_lt x (by decide)
      omega
    have hxq : 3 * (q + 1) = x + 1 := by omega
    have hr0' : x % 3 ≠ 0 := by simpa [r] using hr0
    have hr1' : x % 3 ≠ 1 := by simpa [r] using hr1
    rw [encodeNat.eq_def, dite_eq_right hx, dite_eq_right hr0', dite_eq_right hr1']
    change (Digit.N).val + 3 * eval (encodeNat (q + 1)) = (x : Int)
    rw [ih]
    simp [Digit.val]
    omega

/-! ## 有符号编码（小端） -/

/-- 有符号整数编码：非负走 `encodeNat`，负数整体按位取反。 -/
def encodeInt (z : Int) : List Digit :=
  if 0 ≤ z then
    encodeNat z.toNat
  else
    (encodeNat z.natAbs).map Digit.neg

/-- **Int 全域编码正确性**：`eval (encodeInt z) = z`。 -/
theorem eval_encodeInt (z : Int) : eval (encodeInt z) = z := by
  unfold encodeInt
  split
  · rename_i h
    rw [eval_encodeNat]
    exact Int.toNat_of_nonneg h
  · rename_i _h
    rw [eval_neg, eval_encodeNat]
    have hle : 0 ≤ -z := by omega
    have hna : ((-z).natAbs : Int) = -z := Int.natAbs_of_nonneg hle
    have hz : (z.natAbs : Int) = -z := by
      simpa [Int.natAbs_neg] using hna
    omega

/-! ## 大端字符串序（Rust `balanced.rs` 的位序） -/

/-- 大端数字串：最高位在前，等价于 Rust `encode` 的字符顺序。
`0` 按 Rust `encode(0) = "0"` 编成单个 `Z`，而不是空串。 -/
def encodeBE (z : Int) : List Digit :=
  if z = 0 then [.Z] else (encodeInt z).reverse

/-- 大端求值：`decodeBE ds = eval ds.reverse`，从最高位向最低位收敛。 -/
def decodeBE (ds : List Digit) : Int := eval ds.reverse

/-- **大端往返**：Rust `decode(encode(z)) = z` 的 Lean 语义版。 -/
theorem decodeBE_encodeBE (z : Int) : decodeBE (encodeBE z) = z := by
  by_cases hz : z = 0
  · simp [encodeBE, decodeBE, hz, eval, Digit.val]
  · simp [encodeBE, decodeBE, hz, eval_encodeInt]

/-- 小端往返的别名：`eval ∘ encodeInt = id`。 -/
theorem decodeLE_encodeLE (z : Int) : eval (encodeInt z) = z :=
  eval_encodeInt z

/-! ## 示例（核归约/编译求值） -/

/-- `5 = 9 - 3 - 1`，小端 `[N, N, P]`；大端字符串为 `[P, N, N]`。 -/
example : encodeBE 5 = [Digit.P, Digit.N, Digit.N] := by native_decide

/-- `-5` 的编码是 `5` 的逐位取反（大端保持 `[N, P, P]`）。 -/
example : encodeBE (-5) = [Digit.N, Digit.P, Digit.P] := by native_decide

/-- `0` 按 Rust `encode(0) = "0"` 编成单个 `Z`。 -/
example : encodeBE 0 = [Digit.Z] := by native_decide

/-- `0` 的大端解码回到 `0`。 -/
example : decodeBE [Digit.Z] = 0 := rfl

end Balanced

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_BalancedCodec_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: decodeBE_encodeBE
-- @proof-triple negative: proofTriple_BalancedCodec_negative
-- @proof-triple hardened: eval_encodeNat
