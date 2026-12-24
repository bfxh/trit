/-
trit-formal / Spec/CorePackSpec.lean

**规格隔离层**：`crates/trit-core/src/pack.rs` 与 `crates/trit-core/src/pack/pack_alloc.rs`
中 5-trit/byte 线格式的纯契约。这里只放定义、数据结构和接口契约，不放任何
`theorem`、`lemma`、`axiom`、`partial` 或证明脚本。

规格口径（与 Rust 模块文档一致）：
- 数字映射 `False = 0`、`Unknown = 1`、`True = 2`，即 `TrytesSpec.digitOf`；
- 一个字节装 `tritsPerByte = 5` 个 trit，低位 trit 在前，`byte = Σ digit_i * 3^i`；
- 合法字节 `0..=242`，`243..=255` 报 `InvalidByte`；
- 尾部未用槽位必须是 `False`，严格入口 `unpack_canonical` 拒绝非规范 padding；
- `pack` / `unpack` / `unpack_into` 是宽松路径，`Packed5` / `Packed5Vec` 是严格路径。
-/
import TritFormal.Spec.TrytesSpec

namespace TritFormal
namespace CorePackSpec

open TrytesSpec

/-- 每字节 trit 数，对应 `TRITS_PER_BYTE = 5`。 -/
def tritsPerByte : Nat := 5

/-- 合法 tryte 状态数，对应 `COMBINATIONS = 243`。 -/
def tryteStates : Nat := 243

/-- 与 `tryteStates` 同值的显式常量，对应 `COMBINATIONS`。 -/
def combinations : Nat := 243

/-- `len` 个 trit 的 canonical 字节数 `ceil(len / 5)`。 -/
def byteCount (len : Nat) : Nat := (len + tritsPerByte - 1) / tritsPerByte

/-- 双导轨表示（2 bit/trit）所需字节数 `ceil(len / 4)`。 -/
def dualRailBytes (len : Nat) : Nat := (len + 3) / 4

/-- 对应 Rust `PackError` 的四个变体（字节宽度统一为 `Nat`）。 -/
inductive PackErr where
  | invalidByte (byte : Nat)
  | nonCanonicalPadding (byte : Nat)
  | wrongByteCount (expected actual : Nat)
  | length (expected available : Nat)
  deriving DecidableEq, Repr

/-- `pack` 输出的 canonical 字节序列：复用 `TrytesSpec.fromTritsCodes`。 -/
def packBytesModel (values : List Int) : List Nat :=
  fromTritsCodes values

/-- 所有字节都落在 `0..=242`。 -/
def allBytesValid (bytes : List Nat) : Prop :=
  ∀ b ∈ bytes, b < tryteStates

/-- 扫描首个非法字节。 -/
def findInvalid? (bytes : List Nat) : Option Nat :=
  bytes.find? (fun b => decide (tryteStates ≤ b))

/-- 宽松打包 `pack_into` / `pack` 的模型结果。 -/
def packIntoResult (values : List Int) (outCap : Nat) : Except PackErr (List Nat) :=
  if outCap < byteCount values.length then
    .error (.wrongByteCount (byteCount values.length) outCap)
  else
    .ok (packBytesModel values)

/-- 宽松解码 `unpack_into` 的模型结果；`outCap` 是输出缓冲区长度。 -/
def unpackIntoResult (bytes : List Nat) (len outCap : Nat) : Except PackErr (List Int) :=
  if len > bytes.length * tritsPerByte then
    .error (.length len (bytes.length * tritsPerByte))
  else if outCap < len then
    .error (.length len outCap)
  else
    match findInvalid? bytes with
    | some b => .error (.invalidByte b)
    | none => .ok (toTrits bytes len)

/-- 宽松解码 `unpack` 的模型结果（输出缓冲区长度恰好为 `len`）。 -/
def unpackResult (bytes : List Nat) (len : Nat) : Except PackErr (List Int) :=
  unpackIntoResult bytes len len

/-- 严格入口的尾部 padding 校验：最后一个字节中未用槽位必须全为 `False`（trit `-1`）。 -/
def paddingOKBool (bytes : List Nat) (len : Nat) : Bool :=
  if len % tritsPerByte = 0 then
    true
  else
    let last := bytes.getD (byteCount len - 1) 0
    let digits := decodeDigitList last tritsPerByte
    (List.range tritsPerByte).all fun i =>
      decide (i < len % tritsPerByte) || decide (digits.getD i (-1) = -1)

/-- padding 校验的命题形式。 -/
def paddingOK (bytes : List Nat) (len : Nat) : Prop :=
  paddingOKBool bytes len = true

/-- canonical 字节序列的完整条件：长度精确、全字节合法、尾部填充规范。 -/
def canonicalBytes (bytes : List Nat) (len : Nat) : Prop :=
  bytes.length = byteCount len ∧ allBytesValid bytes ∧ paddingOK bytes len

/-- 严格解码 `unpack_canonical` 的模型结果。 -/
def unpackCanonicalResult (bytes : List Nat) (len : Nat) : Except PackErr (List Int) :=
  if bytes.length = byteCount len then
    match findInvalid? bytes with
    | some b => .error (.invalidByte b)
    | none =>
      if paddingOKBool bytes len then
        .ok (toTrits bytes len)
      else
        .error (.nonCanonicalPadding (bytes.getD (byteCount len - 1) 0))
  else
    .error (.wrongByteCount (byteCount len) bytes.length)

/-- `Packed5::try_new`：拒绝 `>= 243` 的字节。 -/
def packed5TryNew (code : Nat) : Except PackErr Nat :=
  if code < tryteStates then
    .ok code
  else
    .error (.invalidByte code)

/-- `Packed5` 合法字节不变量。 -/
def packed5Valid (code : Nat) : Prop :=
  code < tryteStates

/-- `Packed5::from_digits`：5 个 trit 的 base-3 编码。 -/
def packed5FromDigits (digits : List Int) : Nat :=
  encodeChunk digits

/-- `Packed5::unpack`：把合法字节展开成 5 个低位在前的 trit。 -/
def packed5Unpack (code : Nat) : List Int :=
  decodeDigitList code tritsPerByte

/-- `Packed5::digit`：取第 `index` 个 trit；超界用 `False`（`-1`）兜底。 -/
def packed5Digit (code : Nat) (index : Nat) : Int :=
  (packed5Unpack code).getD index (-1)

/-- `Packed5::as_byte`：模型直接保留合法编码值。 -/
def packed5AsByte (code : Nat) : Nat := code

/-- `Packed5Vec::get` 的模型。 -/
def packed5VecGet (bytes : List Nat) (len : Nat) (index : Nat) : Option Int :=
  match bytes[index / tritsPerByte]? with
  | none => none
  | some byte =>
      if index < len then
        some (packed5Digit byte (index % tritsPerByte))
      else
        none

/-- `Packed5Vec::unpack` 的模型。 -/
def packed5VecUnpack (bytes : List Nat) (len : Nat) : List Int :=
  (List.range len).filterMap (fun i => packed5VecGet bytes len i)

/-- `pack_into` / `pack` 的隔离契约。 -/
structure PackIntoRefines (values : List Int) (outCap : Nat)
    (result : Except PackErr (List Nat)) : Prop where
  success_iff : (∃ bytes, result = .ok bytes) ↔ byteCount values.length ≤ outCap
  wrong_iff : outCap < byteCount values.length →
    result = .error (.wrongByteCount (byteCount values.length) outCap)
  bytes_eq : ∀ bytes, result = .ok bytes → bytes = packBytesModel values
  bytes_len : ∀ bytes, result = .ok bytes → bytes.length = byteCount values.length
  bytes_lt : ∀ bytes, result = .ok bytes → allBytesValid bytes
  roundtrip : ∀ bytes, result = .ok bytes → validTrits values →
    toTrits bytes values.length = values

/-- `unpack_into` 的隔离契约。 -/
structure UnpackIntoRefines (bytes : List Nat) (len outCap : Nat)
    (result : Except PackErr (List Int)) : Prop where
  success_iff : (∃ xs, result = .ok xs) ↔
    len ≤ bytes.length * tritsPerByte ∧ len ≤ outCap ∧ allBytesValid bytes
  capacity_error : len > bytes.length * tritsPerByte →
    result = .error (.length len (bytes.length * tritsPerByte))
  output_capacity_error : len ≤ bytes.length * tritsPerByte → outCap < len →
    result = .error (.length len outCap)
  output_eq : ∀ xs, result = .ok xs → xs = toTrits bytes len

/-- `unpack_canonical` 的隔离契约。 -/
structure UnpackCanonicalRefines (bytes : List Nat) (len : Nat)
    (result : Except PackErr (List Int)) : Prop where
  ok_iff : (∃ xs, result = .ok xs) ↔ canonicalBytes bytes len
  output_eq : ∀ xs, result = .ok xs → xs = toTrits bytes len
  wrong_len : bytes.length ≠ byteCount len →
    result = .error (.wrongByteCount (byteCount len) bytes.length)
  invalid_first : bytes.length = byteCount len → ∀ b, findInvalid? bytes = some b →
    result = .error (.invalidByte b)
  padding_reject : bytes.length = byteCount len → findInvalid? bytes = none →
    paddingOKBool bytes len = false →
    result = .error (.nonCanonicalPadding (bytes.getD (byteCount len - 1) 0))

/-- `Packed5::try_new` 的隔离契约。 -/
structure Packed5TryNewRefines (code : Nat) (result : Except PackErr Nat) : Prop where
  success_iff : (∃ c, result = .ok c) ↔ packed5Valid code
  ok_value : ∀ c, result = .ok c → c = code
  reject_iff : tryteStates ≤ code → result = .error (.invalidByte code)

end CorePackSpec
end TritFormal