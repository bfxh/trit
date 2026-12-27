/-
trit-formal / BalancedString.lean

**平衡三进制字符串/错误层**：对应
`crates/trit-codec/src/balanced.rs::decode` 的字符扫描与错误分支。

`BalancedCodec` 证的是数字串 `encodeBE` / `decodeBE` 的数学往返；本文件补：

- `charToDigit?` / `digitToChar`：`+` / `0` / `-` 与 `Digit` 的字符映射；
- `parseDigits?`：空串成功、非法字符返回 `InvalidDigit`；
- `encodeChars`：`encodeBE` 的字符形式；
- `decodeBE?`：空串返回 `Empty`，字符解析后做 i64 范围检查；
- `decodeBE?_encodeBE`：i64 范围内的值成功往返。

边界：不建模 `String` 的 UTF-8/堆布局、前导零剥离的线性工作上限、41 位
字符计数上限，也不建模 `i128` 中间溢出；这些仍是 `balanced.rs` 的实现层
断言（由单测覆盖）。`decodeBE?` 用最终值是否落在 i64 范围判断 `Overflow`，
与 Rust 的“剥零后 >41 位直接拒绝”在语义上对应，但不复刻其扫描顺序。
-/

import TritFormal.BalancedCodec
import Init.Omega

namespace Balanced

/-- 平衡三进制字符串错误（对应 `CodecError` 的 `Empty` / `InvalidDigit` / `Overflow`）。 -/
inductive CodecError where
  /-- 空字符串。 -/
  | empty
  /-- 非法字符。 -/
  | invalidDigit (c : Char)
  /-- 超出 i64 范围。 -/
  | overflow
  deriving DecidableEq, Repr

/-- 字符到数字位：`+` / `0` / `-`。 -/
def charToDigit? : Char → Option Digit
  | '+' => some .P
  | '0' => some .Z
  | '-' => some .N
  | _ => none

/-- 数字位到字符。 -/
def digitToChar : Digit → Char
  | .P => '+'
  | .Z => '0'
  | .N => '-'

/-- 字符映射互逆：`charToDigit? (digitToChar d) = some d`。 -/
theorem charToDigit?_digitToChar (d : Digit) :
    charToDigit? (digitToChar d) = some d := by
  cases d <;> rfl

/-- 解析字符列表；空串成功，非法字符返回 `InvalidDigit`。 -/
def parseDigits? : List Char → Except CodecError (List Digit)
  | [] => .ok []
  | c :: cs =>
      match charToDigit? c with
      | none => .error (.invalidDigit c)
      | some d =>
          match parseDigits? cs with
          | .ok ds => .ok (d :: ds)
          | .error e => .error e

/-- `encodeBE` 的字符形式。 -/
def encodeChars (z : Int) : List Char :=
  (encodeBE z).map digitToChar

/-- i64 下界（Rust `i64::MIN`）。 -/
def i64Min : Int := -9223372036854775808

/-- i64 上界（Rust `i64::MAX`）。 -/
def i64Max : Int := 9223372036854775807

/-- 字符串解码：空串返回 `Empty`，非法字符返回 `InvalidDigit`，
解析后若值不在 i64 范围返回 `Overflow`。 -/
def decodeBE? (cs : List Char) : Except CodecError Int :=
  if cs = [] then
    .error .empty
  else
    match parseDigits? cs with
    | .error e => .error e
    | .ok ds =>
        let z := decodeBE ds
        if i64Min ≤ z ∧ z ≤ i64Max then .ok z else .error .overflow

/-! ## 编码非空 -/

/-- 非零 `Nat` 的 `encodeNat` 非空。 -/
theorem encodeNat_ne_nil {n : Nat} (h : n ≠ 0) : encodeNat n ≠ [] := by
  rw [encodeNat.eq_def]
  by_cases h0 : n % 3 = 0
  · simp [h, h0]
  · by_cases h1 : n % 3 = 1
    · simp [h, h1]
    · simp [h, h0, h1]

/-- 非零 `Int` 的 `encodeInt` 非空。 -/
theorem encodeInt_ne_nil {z : Int} (h : z ≠ 0) : encodeInt z ≠ [] := by
  rw [encodeInt.eq_def]
  by_cases hz : 0 ≤ z
  · have hn : z.toNat ≠ 0 := by omega
    simp [hz, encodeNat_ne_nil hn]
  · have hn : z.natAbs ≠ 0 := by omega
    simp [hz, List.map_eq_nil_iff, encodeNat_ne_nil hn]

/-- 任意 `Int` 的 `encodeBE` 至少一个字符（`0` 编成 `[Z]`）。 -/
theorem encodeBE_ne_nil (z : Int) : encodeBE z ≠ [] := by
  rw [encodeBE.eq_def]
  by_cases hz : z = 0
  · simp [hz]
  · have hne : encodeInt z ≠ [] := encodeInt_ne_nil hz
    simp [hz, hne]

/-- `encodeChars` 非空。 -/
theorem encodeChars_ne_nil (z : Int) : encodeChars z ≠ [] := by
  simpa [encodeChars, List.map_eq_nil_iff] using encodeBE_ne_nil z

/-! ## 字符解析往返 -/

/-- 由 `Digit` 编成的字符列表解析回原数字串。 -/
theorem parseDigits?_map_digitToChar :
    ∀ ds : List Digit, parseDigits? (ds.map digitToChar) = .ok ds := by
  intro ds
  induction ds with
  | nil => rfl
  | cons d ds ih =>
      simp [parseDigits?, charToDigit?_digitToChar, ih]

/-- `encodeChars` 解析回 `encodeBE` 的数字串。 -/
theorem parseDigits?_encodeChars (z : Int) :
    parseDigits? (encodeChars z) = .ok (encodeBE z) := by
  unfold encodeChars
  rw [parseDigits?_map_digitToChar]

/-! ## 错误分支 -/

/-- 空串返回 `Empty`。 -/
theorem decodeBE?_empty : decodeBE? [] = .error .empty := by
  simp [decodeBE?]

/-- 非法字符返回 `InvalidDigit`。 -/
theorem decodeBE?_invalid (c : Char) (cs : List Char)
    (h : charToDigit? c = none) :
    decodeBE? (c :: cs) = .error (.invalidDigit c) := by
  have hne : c :: cs ≠ [] := by simp
  simp [decodeBE?, hne, parseDigits?, h]

/-- 解析成功但值超出 i64 范围时返回 `Overflow`。 -/
theorem decodeBE?_overflow (cs : List Char) (ds : List Digit)
    (hparse : parseDigits? cs = .ok ds)
    (hlo : decodeBE ds < i64Min) :
    decodeBE? cs = .error .overflow := by
  have hne : cs ≠ [] := by
    intro hnil
    subst cs
    simp [parseDigits?] at hparse
    subst ds
    simp [decodeBE, eval, i64Min] at hlo
  simp [decodeBE?, hne, hparse]
  intro hle
  omega

/-- 解析成功但值超出 i64 上界时返回 `Overflow`。 -/
theorem decodeBE?_overflow_high (cs : List Char) (ds : List Digit)
    (hparse : parseDigits? cs = .ok ds)
    (hhi : i64Max < decodeBE ds) :
    decodeBE? cs = .error .overflow := by
  have hne : cs ≠ [] := by
    intro hnil
    subst cs
    simp [parseDigits?] at hparse
    subst ds
    simp [decodeBE, eval, i64Max] at hhi
  simp [decodeBE?, hne, hparse]
  intro hle
  omega

/-! ## 成功往返 -/

/-- i64 范围内的值：`decode(encode(z)) = z` 的字符串层版本。 -/
theorem decodeBE?_encodeBE (z : Int) (hlo : i64Min ≤ z) (hhi : z ≤ i64Max) :
    decodeBE? (encodeChars z) = .ok z := by
  have hne : encodeChars z ≠ [] := encodeChars_ne_nil z
  simp [decodeBE?, hne, parseDigits?_encodeChars, decodeBE_encodeBE, hlo, hhi]

/-! ## 示例 -/

/-- 空串错误。 -/
example : decodeBE? [] = .error .empty := by
  simp [decodeBE?]

/-- 非法字符错误。 -/
example : decodeBE? ['+', '2', '-'] = .error (.invalidDigit '2') := by
  simp [decodeBE?, parseDigits?, charToDigit?]

end Balanced

-- @proof-triple positive: decodeBE
-- @proof-triple negative: encodeNat_ne_nil
-- @proof-triple hardened: charToDigit
