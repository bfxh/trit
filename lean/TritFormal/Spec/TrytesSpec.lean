/-
trit-formal / Spec/TrytesSpec.lean

**规格隔离层**：这里只放 `crates/trit-ops/src/pack.rs` 中 `Trytes` 的
基 3 编解码（`Trytes::from_trits`、`Trytes::to_trits`、`Trytes::from_codes`
以及私有 `encode`）的纯定义与契约，不放任何 `theorem`、`lemma`、`axiom`、
`partial` 或证明脚本。
`TrytesRefines.lean` 负责证明模型实现满足这里的契约。

规格口径：
- 每字节固定 5 个 trit，`3^5 = 243` 是合法状态数；
- 编码按低位在前：`Σ (t_i + 1) * 3^i`；
- 解码逐字节取 `code % 3` 再整除 3，遇到 `len` 截断；
- `from_codes` 只接受字节数等于 `ceil(len / 5)` 且每字节 `< 243` 的输入。
-/
import Init.Data.List.Nat.TakeDrop

namespace TritFormal
namespace TrytesSpec

/-- 每字节 trit 数，对应 Rust `TRITS_PER_BYTE = 5`。 -/
def tritsPerByte : Nat := 5

/-- 合法 tryte 状态数，对应 Rust `TRYTE_STATES = 243`。 -/
def tryteStates : Nat := 243

/-- `ceil(len / 5)`，对应 Rust `len.div_ceil(5)`。 -/
def byteCount (len : Nat) : Nat := (len + 4) / 5

/-- 合法 trit 取值：`-1`、`0`、`1`。 -/
def validTrit (t : Int) : Prop := t = -1 ∨ t = 0 ∨ t = 1

/-- 整个列表都只含合法 trit。 -/
def validTrits (trits : List Int) : Prop := ∀ t ∈ trits, validTrit t

/-- trit 到 base-3 数字：`-1 → 0`、`0 → 1`、`1 → 2`。 -/
def digitOf (t : Int) : Nat :=
  if t = 1 then 2 else if t = 0 then 1 else 0

/-- base-3 数字回 trit：`0 → -1`、`1 → 0`、`2 → 1`（大于 2 时取 1）。 -/
def tritOfDigit (d : Nat) : Int :=
  if d = 0 then -1 else if d = 1 then 0 else 1

/-- 低位在前的 base-3 数字串到自然数：`Σ d_i * 3^i`。 -/
def encodeDigits : List Nat → Nat
  | [] => 0
  | d :: rest => d + 3 * encodeDigits rest

/-- 一个 chunk（最多 5 个 trit）的编码，对应 Rust 私有 `encode`。 -/
def encodeChunk (chunk : List Int) : Nat :=
  encodeDigits (chunk.map digitOf)

/-- 用累加块按每 5 个 trit 切块；递归结构在 `trits` 上，不需要良基终止证明。 -/
def chunksOf5Aux (acc : List Int) (trits : List Int) : List (List Int) :=
  match trits with
  | [] => if acc = [] then [] else [acc]
  | x :: xs =>
      let acc' := acc ++ [x]
      if acc'.length = 5 then acc' :: chunksOf5Aux [] xs
      else chunksOf5Aux acc' xs

/-- 按每 5 个 trit 切成块；空列表切成空列表。 -/
def chunksOf5 (trits : List Int) : List (List Int) :=
  chunksOf5Aux [] trits

/-- `Trytes::from_trits` 编码出的字节序列。 -/
def fromTritsCodes (trits : List Int) : List Nat :=
  (chunksOf5 trits).map encodeChunk

/-- 从一个 code 取低 `count` 位 base-3 数字并回 trit。 -/
def decodeDigitList (code : Nat) : Nat → List Int
  | 0 => []
  | k + 1 => tritOfDigit (code % 3) :: decodeDigitList (code / 3) k

/-- 按字节顺序解码；每字节最多取 5 个 trit，总长度截断到 `len`。 -/
def decodeCodes : List Nat → Nat → List Int
  | [], _ => []
  | _ :: _, 0 => []
  | c :: rest, len =>
      let take := min tritsPerByte len
      decodeDigitList c take ++ decodeCodes rest (len - take)

/-- `Trytes::to_trits` 的模型解码。 -/
def toTrits (codes : List Nat) (len : Nat) : List Int :=
  decodeCodes codes len

/-- `Trytes::from_trits` 的隔离契约：编码匹配、长度、每字节 <243、合法输入可往返。 -/
structure TrytesFromTritsRefines (trits : List Int) (codes : List Nat) : Prop where
  codes_eq : codes = fromTritsCodes trits
  codes_len : codes.length = byteCount trits.length
  codes_lt : ∀ c ∈ codes, c < tryteStates
  roundtrip : validTrits trits → toTrits codes trits.length = trits

/-- `Trytes::from_codes` 的合法输入条件：字节数正确且每字节 <243。 -/
def TrytesValid (data : List Nat) (len : Nat) : Prop :=
  data.length = byteCount len ∧ ∀ b ∈ data, b < tryteStates

/-- `Trytes::from_codes` 的隔离契约：接受当且仅当输入合法，且成功后原样返回。 -/
structure TrytesFromCodesRefines (data : List Nat) (len : Nat)
    (out : Option (List Nat)) : Prop where
  some_iff : (∃ out', out = some out') ↔ TrytesValid data len
  output_eq : out.isSome = true → out = some data

end TrytesSpec
end TritFormal
