/-
trit-formal / Spec/FrameSpec.lean

**规格隔离层**：`crates/trit-ops/src/frame.rs`、`frame/checksum.rs`、
`frame/decode.rs` 的隔离契约。

模型口径：
- `FrameCode` 对应 `G11/H13/H41` 三种块码与 `(k,n)` 参数；帧规模模型
  复用 `tritsPerByte = 6`、`checkTrits = 6` 与 `3^5 = 243` 的 tryte 打包；
- `byteDigits` / `decodeGroups6` 建模 6 trit/字节的 base-3 转换，越界组
  （`> 255`）返回 `none`（Rust `ByteRange` 分支）；
- `hexNibble` / `hexEncodeBytes` / `hexDecodeChars` 建模 ASCII 十六进制
  编解码与奇数长度/非 ASCII 拒绝；宽松 `from_str_radix` 兼容路径只由
  Rust 测试承接；
- `laneSumRaw` / `checksumModel` 建模 6 路 m-序列加权和：`seq` 是周期
  728 的权重函数（具体 SEQ 常量与 Krylov 秩由 Rust 测试/锚点钉住）；Lean
  证明加法分解、零补齐不变与 6 路输出范围；
- `BlockCodec` 抽象块码的 `encodeBlock` / `decodeBlock`，`BlockCodecSpec`
  约束清码往返、单错纠正与 Golay 同块双错拒绝（真实块码的代数构造由
  `golay.rs` / `gf3.rs` / `ecc_packed.rs` 与 Rust 锚点承接）；
- `decodeBlocksAux` / `decodeFrameBlocksModel` 逐分支镜像 `decode_blocks`：
  块拒绝原因优先、修错计数、帧校验比较、字节范围检查与 `Clean/Healed`；
  `padToK` / `blocksOf` 建模补零与 k 分块。
-/

import Init.Omega
import Init.Data.List.Nat.TakeDrop
import Init.Data.String.Legacy

namespace TritFormal
namespace FrameSpec

/-- 每负载字节的 trit 数（`3^6 = 729 ≥ 256`）。 -/
def tritsPerByte : Nat := 6

/-- 帧校验 trit 数。 -/
def checkTrits : Nat := 6

/-- m-序列周期（`3^6 - 1`）。 -/
def seqLen : Nat := 728

/-- 帧行前缀。 -/
def magic : String := "TRE1"

/-- 帧块码选择。 -/
inductive FrameCode where
  | golay11
  | hamming13
  | hamming41
  deriving DecidableEq, Repr

/-- 帧行里的码 tag。 -/
def FrameCode.tag : FrameCode → String
  | .golay11 => "G11"
  | .hamming13 => "H13"
  | .hamming41 => "H41"

/-- 从 tag 解析块码。 -/
def FrameCode.fromTag : String → Option FrameCode
  | "G11" => some .golay11
  | "H13" => some .hamming13
  | "H41" => some .hamming41
  | _ => none

/-- 消息 trit 数 k。 -/
def FrameCode.k : FrameCode → Nat
  | .golay11 => 6
  | .hamming13 => 10
  | .hamming41 => 36

/-- 码字 trit 数 n。 -/
def FrameCode.n : FrameCode → Nat
  | .golay11 => 11
  | .hamming13 => 14
  | .hamming41 => 41

/-- `ceil(a / b)`。 -/
def divCeil (a b : Nat) : Nat := (a + b - 1) / b

/-- 负载 trit 数。 -/
def payloadTritsLen (payloadLen : Nat) : Nat := payloadLen * tritsPerByte

/-- 流长度：负载 trit + 6 个帧校验 trit。 -/
def streamLen (payloadLen : Nat) : Nat := payloadTritsLen payloadLen + checkTrits

/-- 补零后的块数。 -/
def blocksFor (code : FrameCode) (payloadLen : Nat) : Nat :=
  divCeil (streamLen payloadLen) code.k

/-- 全部码字 trit 数。 -/
def totalTrits (code : FrameCode) (payloadLen : Nat) : Nat :=
  blocksFor code payloadLen * code.n

/-- 线格式 tryte 字节数。 -/
def expectedBytes (code : FrameCode) (payloadLen : Nat) : Nat :=
  divCeil (totalTrits code payloadLen) 5

/-- 帧行 hex 字符数。 -/
def expectedHexLen (code : FrameCode) (payloadLen : Nat) : Nat :=
  expectedBytes code payloadLen * 2

/-! ## 字节 ↔ 6 trit -/

/-- 一个字节的 6 个 little-endian base-3 数字。 -/
def byteDigits (b : Nat) : List Nat :=
  [b % 3, (b / 3) % 3, (b / 9) % 3, (b / 27) % 3, (b / 81) % 3, (b / 243) % 3]

/-- 6 个低位在前的 base-3 数字的数值。 -/
def groupValue (a b c d e f : Nat) : Nat :=
  a + 3 * (b + 3 * (c + 3 * (d + 3 * (e + 3 * f))))

/-- trit 流按 6 个一组还原字节；非 6 倍数或值 >255 返回 `none`。 -/
def decodeGroups6 : List Nat → Option (List Nat)
  | [] => some []
  | a :: b :: c :: d :: e :: f :: rest =>
      let v := groupValue a b c d e f
      if v > 255 then none
      else match decodeGroups6 rest with
        | none => none
        | some bytes => some (v :: bytes)
  | _ => none

/-- 负载字节串 → trit 流。 -/
def payloadTrits (payload : List Nat) : List Nat :=
  payload.flatMap byteDigits

/-! ## hex 编解码 -/

/-- ASCII 十六进制字符（char code）→ nibble。 -/
def hexNibble (c : Nat) : Option Nat :=
  if 48 ≤ c ∧ c ≤ 57 then some (c - 48)
  else if 97 ≤ c ∧ c ≤ 102 then some (c - 87)
  else if 65 ≤ c ∧ c ≤ 70 then some (c - 55)
  else none

/-- nibble → 小写 ASCII 十六进制字符。 -/
def hexChar (d : Nat) : Nat :=
  if d < 10 then 48 + d else 87 + d

/-- 一个字节 → 两个 hex 字符。 -/
def hexEncodeByte (b : Nat) : List Nat :=
  [hexChar (b / 16 % 16), hexChar (b % 16)]

/-- 字节串 → hex 字符流。 -/
def hexEncodeBytes (bytes : List Nat) : List Nat :=
  bytes.flatMap hexEncodeByte

/-- hex 字符流两两解码的递归体；奇数长度或非法字符返回 `none`。 -/
def hexDecodeGo : List Nat → Option (List Nat)
  | [] => some []
  | hi :: lo :: rest =>
      match hexNibble hi, hexNibble lo with
      | some a, some b =>
          match hexDecodeGo rest with
          | none => none
          | some bytes => some ((a * 16 + b) :: bytes)
      | _, _ => none
  | [_] => none

/-- hex 字符流两两解码；奇数长度或非法字符返回 `none`。 -/
def hexDecodeChars (chars : List Nat) : Option (List Nat) :=
  match chars with
  | [] => some []
  | _ =>
      if chars.length % 2 = 1 then none
      else hexDecodeGo chars

/-! ## 帧校验（m-序列加权） -/

/-- 第 `j` 路加权和（未取模）；`off` 是当前 trit 在周期中的相位。 -/
def laneSumRaw (seq : Nat → Nat) (j : Nat) : Nat → List Nat → Nat
  | _, [] => 0
  | off, d :: ds =>
      d * seq ((off + j) % seqLen) + laneSumRaw seq j (off + 1) ds

/-- 6 路帧校验输出（标准位域 mod 3）。 -/
def checksumModel (seq : Nat → Nat) (trits : List Nat) : List Nat :=
  [ laneSumRaw seq 0 0 trits % 3
  , laneSumRaw seq 1 0 trits % 3
  , laneSumRaw seq 2 0 trits % 3
  , laneSumRaw seq 3 0 trits % 3
  , laneSumRaw seq 4 0 trits % 3
  , laneSumRaw seq 5 0 trits % 3 ]

/-! ## 行头解析 -/

/-- 四段行头解析：`[MAGIC, tag, len, hex]`；`lenOf` 抽象整数解析。 -/
def parseTokens (tokens : List String) (lenOf : String → Option Nat) :
    Option (FrameCode × Nat × String) :=
  match tokens with
  | [m, tag, lenStr, hex] =>
      if m = magic then
        match FrameCode.fromTag tag, lenOf lenStr with
        | some code, some len => some (code, len, hex)
        | _, _ => none
      else none
  | _ => none

/-! ## 块码抽象与帧编解码模型 -/

/-- 块内译码结果。 -/
inductive BlockOutcome where
  | clean (msg : List Nat)
  | corrected (msg : List Nat)
  | doubleError
  | suspect
  deriving DecidableEq, Repr

/-- 抽象块码：真实实现为 Golay11 / PackedHamming。 -/
structure BlockCodec where
  k : Nat
  n : Nat
  encodeBlock : List Nat → List Nat
  decodeBlock : List Nat → BlockOutcome

/-- 在块的 `pos` 位置叠加一个 `mag` 错（mod 3）。 -/
def addErrorAt : List Nat → Nat → Nat → List Nat
  | [], _, _ => []
  | d :: ds, 0, mag => (d + mag) % 3 :: ds
  | d :: ds, pos + 1, mag => d :: addErrorAt ds pos mag

/-- 块码行为契约（代数构造由 `golay.rs` / `gf3.rs` / Rust 锚点承接）。 -/
structure BlockCodecSpec (bc : BlockCodec) (code : FrameCode) : Prop where
  k_eq : bc.k = code.k
  n_eq : bc.n = code.n
  encode_len : ∀ msg, msg.length = bc.k → (bc.encodeBlock msg).length = bc.n
  clean_roundtrip : ∀ msg, msg.length = bc.k →
    bc.decodeBlock (bc.encodeBlock msg) = .clean msg
  single_roundtrip : ∀ msg pos mag,
    msg.length = bc.k → pos < bc.n → (mag = 1 ∨ mag = 2) →
    bc.decodeBlock (addErrorAt (bc.encodeBlock msg) pos mag) = .corrected msg
  golay_double_reject : code = .golay11 → ∀ msg p q a b,
    msg.length = bc.k → p < bc.n → q < bc.n → p ≠ q →
    (a = 1 ∨ a = 2) → (b = 1 ∨ b = 2) →
    bc.decodeBlock (addErrorAt (addErrorAt (bc.encodeBlock msg) p a) q b) =
      .doubleError

/-- 拒帧原因（对应 Rust `FrameReject`）。 -/
inductive FrameReject where
  | malformed
  | doubleErrorBlock (block : Nat)
  | multiErrorBlock (block : Nat)
  | checksum
  | byteRange
  deriving DecidableEq, Repr

/-- 帧解码结果（对应 Rust `FrameResult`）。 -/
inductive FrameResult where
  | clean (payload : List Nat)
  | healed (payload : List Nat) (repairs : Nat)
  | rejected (reason : FrameReject)
  deriving DecidableEq, Repr

/-- 负载 + 校验 trit 流（尚未补零）。 -/
def streamBeforePad (seq : Nat → Nat) (payload : List Nat) : List Nat :=
  let ts := payloadTrits payload
  ts ++ checksumModel seq ts

/-- 补齐到 `k` 倍数的零 trit 数量。 -/
def padCount (k len : Nat) : Nat :=
  (k - len % k) % k

/-- 末尾补零到 `k` 的倍数。 -/
def padToK (k : Nat) (xs : List Nat) : List Nat :=
  xs ++ List.replicate (padCount k xs.length) 0

/-- 按 `k` 切 `n` 块（`xs.length = n * k`）。 -/
def blocksOf (k : Nat) : Nat → List Nat → List (List Nat)
  | 0, _ => []
  | n + 1, xs => xs.take k :: blocksOf k n (xs.drop k)

/-- 完整帧编码模型：返回按块编码后的码字列表。 -/
def encodeFrameModel (bc : BlockCodec) (seq : Nat → Nat)
    (payload : List Nat) : List (List Nat) :=
  let padded := padToK bc.k (streamBeforePad seq payload)
  (blocksOf bc.k (padded.length / bc.k) padded).map bc.encodeBlock

/-- 逐块译码，返回拼接后的消息或首个块级拒绝。 -/
def decodeBlocksAux (bc : BlockCodec) :
    List (List Nat) → Nat → List Nat → Nat →
      Except FrameReject (List Nat × Nat)
  | [], _, msgs, repairs => .ok (msgs, repairs)
  | blk :: rest, i, msgs, repairs =>
      match bc.decodeBlock blk with
      | .clean m => decodeBlocksAux bc rest (i + 1) (msgs ++ m) repairs
      | .corrected m => decodeBlocksAux bc rest (i + 1) (msgs ++ m) (repairs + 1)
      | .doubleError => .error (.doubleErrorBlock i)
      | .suspect => .error (.multiErrorBlock i)

/-- 帧块解码模型：块级拒绝 → 帧校验 → 字节范围 → Clean/Healed。 -/
def decodeFrameBlocksModel (bc : BlockCodec) (seq : Nat → Nat)
    (payloadLen : Nat) (blocks : List (List Nat)) : FrameResult :=
  match decodeBlocksAux bc blocks 0 [] 0 with
  | .error reason => .rejected reason
  | .ok (msgs, repairs) =>
      let plen := payloadTritsLen payloadLen
      let payload := msgs.take plen
      let stored := (msgs.drop plen).take checkTrits
      if checksumModel seq payload ≠ stored then
        .rejected .checksum
      else
        match decodeGroups6 payload with
        | none => .rejected .byteRange
        | some bytes =>
            if repairs = 0 then .clean bytes else .healed bytes repairs

/-- 字节/hex 编码与负载 trit 流契约。 -/
structure FrameByteSpec : Prop where
  byte_digits_len : ∀ b, (byteDigits b).length = tritsPerByte
  byte_digits_lt : ∀ b d, d ∈ byteDigits b → d < 3
  byte_value : ∀ b, b < 256 →
    groupValue (b % 3) ((b / 3) % 3) ((b / 9) % 3) ((b / 27) % 3)
      ((b / 81) % 3) ((b / 243) % 3) = b
  byte_roundtrip : ∀ b, b < 256 →
    decodeGroups6 (byteDigits b) = some [b]
  byte_out_of_range :
    groupValue 2 2 2 2 2 2 = 728 ∧
    decodeGroups6 [2, 2, 2, 2, 2, 2] = none
  hex_encode_len : ∀ bytes,
    (hexEncodeBytes bytes).length = 2 * bytes.length
  hex_roundtrip : ∀ b, b < 256 →
    hexDecodeChars (hexEncodeBytes [b]) = some [b]
  hex_reject_odd : hexDecodeChars [48] = none
  hex_reject_nonascii : hexDecodeChars [0x00E9, 48] = none
  payload_trits_len : ∀ payload,
    (payloadTrits payload).length = payload.length * tritsPerByte
  payload_decode : ∀ payload, (∀ b ∈ payload, b < 256) →
    decodeGroups6 (payloadTrits payload) = some payload

/-- 帧校验与补零分块契约。 -/
structure FrameChecksumSpec (seq : Nat → Nat) : Prop where
  checksum_len : ∀ trits, (checksumModel seq trits).length = checkTrits
  checksum_lt : ∀ trits v, v ∈ checksumModel seq trits → v < 3
  checksum_zero : ∀ n, checksumModel seq (List.replicate n 0) =
    [0, 0, 0, 0, 0, 0]
  checksum_append_raw : ∀ j off xs ys,
    laneSumRaw seq j off (xs ++ ys) =
      laneSumRaw seq j off xs +
        laneSumRaw seq j (off + xs.length) ys
  checksum_padding_raw : ∀ j off xs n,
    laneSumRaw seq j off (xs ++ List.replicate n 0) =
      laneSumRaw seq j off xs
  pad_length_mul : ∀ k, 0 < k → ∀ xs,
    (padToK k xs).length / k * k = (padToK k xs).length
  padded_blocks_flatten : ∀ k, 0 < k → ∀ xs,
    (blocksOf k ((padToK k xs).length / k) (padToK k xs)).flatten =
      padToK k xs
  padded_blocks_length : ∀ k, 0 < k → ∀ xs,
    ∀ blk ∈ blocksOf k ((padToK k xs).length / k) (padToK k xs),
      blk.length = k

/-- 块码参数、行头解析与块级译码契约。 -/
structure FrameCodecSpec (code : FrameCode) (bc : BlockCodec) : Prop where
  codec : BlockCodecSpec bc code
  tag_roundtrip : ∀ c, FrameCode.fromTag c.tag = some c
  tag_unknown : FrameCode.fromTag "X99" = none
  k_pos : 0 < code.k
  n_gt_k : code.k < code.n
  blocks_positive : ∀ payloadLen, 1 ≤ blocksFor code payloadLen
  parse_requires_four : ∀ tokens lenOf out,
    parseTokens tokens lenOf = some out → tokens.length = 4
  parse_bad_magic : ∀ tag lenStr hex lenOf,
    parseTokens ["TRE2", tag, lenStr, hex] lenOf = none
  parse_bad_tag : ∀ lenStr hex lenOf,
    parseTokens [magic, "X99", lenStr, hex] lenOf = none
  parse_missing_field : ∀ tag lenStr lenOf,
    parseTokens [magic, tag, lenStr] lenOf = none
  decode_clean_blocks : ∀ (blocks : List (List Nat)),
    (∀ m ∈ blocks, m.length = bc.k) →
    decodeBlocksAux bc (blocks.map bc.encodeBlock) 0 [] 0 =
      .ok (blocks.flatten, 0)
  decode_single_block : ∀ (msg : List Nat) (pos mag : Nat),
    msg.length = bc.k → pos < bc.n → (mag = 1 ∨ mag = 2) →
    decodeBlocksAux bc [addErrorAt (bc.encodeBlock msg) pos mag] 0 [] 0 =
      .ok (msg, 1)
  decode_double_block : code = .golay11 → ∀ (msg : List Nat) (p q a b : Nat),
    msg.length = bc.k → p < bc.n → q < bc.n → p ≠ q →
    (a = 1 ∨ a = 2) → (b = 1 ∨ b = 2) →
    decodeBlocksAux bc
      [addErrorAt (addErrorAt (bc.encodeBlock msg) p a) q b] 0 [] 0 =
      .error (.doubleErrorBlock 0)

/-- 帧级控制流契约：清码往返、帧校验拒绝、字节越界拒绝与自愈形状。 -/
structure FrameFlowSpec (code : FrameCode) (bc : BlockCodec)
    (seq : Nat → Nat) : Prop where
  frame_clean_roundtrip : ∀ payload, (∀ b ∈ payload, b < 256) →
    decodeFrameBlocksModel bc seq payload.length
      (encodeFrameModel bc seq payload) = .clean payload
  frame_checksum_reject : ∀ (payloadLen : Nat) (blocks : List (List Nat))
      (msgs : List Nat) (repairs : Nat),
    decodeBlocksAux bc blocks 0 [] 0 = .ok (msgs, repairs) →
    checksumModel seq (msgs.take (payloadTritsLen payloadLen)) ≠
      (msgs.drop (payloadTritsLen payloadLen)).take checkTrits →
    decodeFrameBlocksModel bc seq payloadLen blocks = .rejected .checksum
  frame_byte_range_reject : ∀ (payloadLen : Nat) (blocks : List (List Nat))
      (msgs : List Nat) (repairs : Nat) (_bytes : List Nat),
    decodeBlocksAux bc blocks 0 [] 0 = .ok (msgs, repairs) →
    checksumModel seq (msgs.take (payloadTritsLen payloadLen)) =
      (msgs.drop (payloadTritsLen payloadLen)).take checkTrits →
    decodeGroups6 (msgs.take (payloadTritsLen payloadLen)) = none →
    decodeFrameBlocksModel bc seq payloadLen blocks = .rejected .byteRange
  frame_healed_shape : ∀ (payloadLen : Nat) (blocks : List (List Nat))
      (msgs : List Nat) (repairs : Nat) (bytes : List Nat),
    decodeBlocksAux bc blocks 0 [] 0 = .ok (msgs, repairs) →
    checksumModel seq (msgs.take (payloadTritsLen payloadLen)) =
      (msgs.drop (payloadTritsLen payloadLen)).take checkTrits →
    decodeGroups6 (msgs.take (payloadTritsLen payloadLen)) = some bytes →
    repairs ≠ 0 →
    decodeFrameBlocksModel bc seq payloadLen blocks =
      .healed bytes repairs

/-- 帧层 refinement 契约（按字节/校验/块码/控制流拆分，单结构 ≤16 字段）。 -/
structure FrameRefines (code : FrameCode) (bc : BlockCodec)
    (seq : Nat → Nat) : Prop where
  bytes : FrameByteSpec
  checksum : FrameChecksumSpec seq
  codec : FrameCodecSpec code bc
  flow : FrameFlowSpec code bc seq

end FrameSpec
end TritFormal