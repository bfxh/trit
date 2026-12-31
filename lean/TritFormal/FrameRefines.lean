/-
trit-formal / FrameRefines.lean

**`trit-ops::frame` 的隔离 refinement 证明**
（对应 `crates/trit-ops/src/frame.rs`、`frame/checksum.rs`、`frame/decode.rs`）。

证明口径：
- 字节 6-trit base-3 往返、越界组拒绝、hex ASCII 编解码往返与奇数/非 ASCII 拒绝；
- m-序列 6 路加权和的加法分解、零补齐不变、输出范围与零输入输出；
- 块级解码器：清码全块往返、单错修一条链、Golay 同块双错拒绝；
- 帧级控制流：清码编码→解码往返得到 `Clean`，块级拒绝优先、帧校验失败
  返回 `Checksum`、字节越界返回 `ByteRange`、有修错返回 `Healed`；
- 块码代数本身（Golay / q-ary Hamming 列构造、伴随式双射）由 `golay.rs` /
  `gf3.rs` / `ecc_packed.rs` 与 Rust 锚点承接，本文件只依赖
  `BlockCodecSpec` 的接口契约。
-/

import TritFormal.Spec.FrameSpec

namespace TritFormal
namespace FrameRefines

open FrameSpec

/-! ### 字节 6-trit 编码 -/

theorem div3_eq (b : Nat) : (b / 3) / 3 = b / 9 := by
  rw [Nat.div_div_eq_div_mul]

theorem div9_eq (b : Nat) : (b / 9) / 3 = b / 27 := by
  rw [Nat.div_div_eq_div_mul]

theorem div27_eq (b : Nat) : (b / 27) / 3 = b / 81 := by
  rw [Nat.div_div_eq_div_mul]

theorem div81_eq (b : Nat) : (b / 81) / 3 = b / 243 := by
  rw [Nat.div_div_eq_div_mul]

theorem groupValue_digits (b : Nat) (hb : b < 256) :
    groupValue (b % 3) ((b / 3) % 3) ((b / 9) % 3) ((b / 27) % 3)
      ((b / 81) % 3) ((b / 243) % 3) = b := by
  have h0 : 3 * (b / 3) + b % 3 = b := Nat.div_add_mod b 3
  have h1 : 3 * (b / 9) + (b / 3) % 3 = b / 3 := by
    have := Nat.div_add_mod (b / 3) 3
    rw [div3_eq] at this
    exact this
  have h2 : 3 * (b / 27) + (b / 9) % 3 = b / 9 := by
    have := Nat.div_add_mod (b / 9) 3
    rw [div9_eq] at this
    exact this
  have h3 : 3 * (b / 81) + (b / 27) % 3 = b / 27 := by
    have := Nat.div_add_mod (b / 27) 3
    rw [div27_eq] at this
    exact this
  have h4 : 3 * (b / 243) + (b / 81) % 3 = b / 81 := by
    have := Nat.div_add_mod (b / 81) 3
    rw [div81_eq] at this
    exact this
  have h5 : b / 243 < 3 := by omega
  have h5' : (b / 243) % 3 = b / 243 := Nat.mod_eq_of_lt h5
  unfold groupValue
  omega

theorem byte_digits_len_proof (b : Nat) :
    (byteDigits b).length = tritsPerByte := by
  simp [byteDigits, tritsPerByte]

theorem byte_digits_lt_proof (b d : Nat) (hd : d ∈ byteDigits b) :
    d < 3 := by
  have hlt : ∀ x : Nat, x % 3 < 3 := fun x => Nat.mod_lt x (by decide)
  simp [byteDigits] at hd
  rcases hd with rfl | rfl | rfl | rfl | rfl | rfl <;> exact hlt _

theorem byte_roundtrip_proof (b : Nat) (hb : b < 256) :
    decodeGroups6 (byteDigits b) = some [b] := by
  have hv := groupValue_digits b hb
  have hnot : ¬ b > 255 := by omega
  simp [byteDigits, decodeGroups6, hv, hnot]

theorem byte_out_of_range_proof :
    groupValue 2 2 2 2 2 2 = 728 ∧
    decodeGroups6 [2, 2, 2, 2, 2, 2] = none := by
  decide

/-! ### hex 编解码 -/

theorem hexNibble_hexChar (d : Nat) (hd : d < 16) :
    hexNibble (hexChar d) = some d := by
  unfold hexChar hexNibble
  by_cases h10 : d < 10
  · have c1 : 48 ≤ 48 + d := by omega
    have c2 : 48 + d ≤ 57 := by omega
    have e1 : 48 + d - 48 = d := by omega
    simp [h10, c1, c2, e1]
  · have h1 : ¬ (48 ≤ 87 + d ∧ 87 + d ≤ 57) := by omega
    have c1 : 97 ≤ 87 + d := by omega
    have c2 : 87 + d ≤ 102 := by omega
    have e1 : 87 + d - 87 = d := by omega
    simp [h10, h1, c1, c2, e1]

theorem hex_value_roundtrip (b : Nat) (hb : b < 256) :
    ((b / 16 % 16) * 16 + b % 16) = b := by
  have hq : b / 16 < 16 := by omega
  have hmod : b / 16 % 16 = b / 16 := Nat.mod_eq_of_lt hq
  have hd := Nat.div_add_mod b 16
  rw [Nat.mul_comm 16 (b / 16)] at hd
  omega

theorem hex_one_char (c : Nat) : hexEncodeByte c = [hexChar (c / 16 % 16), hexChar (c % 16)] := rfl

theorem hex_roundtrip_proof (b : Nat) (hb : b < 256) :
    hexDecodeChars (hexEncodeBytes [b]) = some [b] := by
  have hhi := hexNibble_hexChar (b / 16 % 16) (Nat.mod_lt _ (by decide))
  have hlo := hexNibble_hexChar (b % 16) (Nat.mod_lt _ (by decide))
  have hval := hex_value_roundtrip b hb
  simp [hexEncodeBytes, hexEncodeByte, hexDecodeChars, hexDecodeGo, hhi, hlo, hval]

theorem hex_encode_len_proof (bytes : List Nat) :
    (hexEncodeBytes bytes).length = 2 * bytes.length := by
  induction bytes with
  | nil => rfl
  | cons b bs ih =>
      have hb : (hexEncodeByte b).length = 2 := rfl
      have ih' : (List.flatMap hexEncodeByte bs).length = 2 * bs.length := by
        simpa [hexEncodeBytes] using ih
      rw [hexEncodeBytes, List.flatMap_cons, List.length_append, hb, ih']
      simp
      omega

theorem hex_reject_odd_proof : hexDecodeChars [48] = none := by decide

theorem hex_reject_nonascii_proof : hexDecodeChars [0x00E9, 48] = none := by decide

/-! ### 帧校验 -/

theorem laneSumRaw_lt_mod (seq : Nat → Nat) (j : Nat) :
    ∀ off xs, laneSumRaw seq j off xs % 3 < 3 := by
  intro off xs
  exact Nat.mod_lt _ (by decide)

theorem laneSumRaw_zeros (seq : Nat → Nat) (j : Nat) :
    ∀ n off, laneSumRaw seq j off (List.replicate n 0) = 0 := by
  intro n
  induction n with
  | zero => intro off; rfl
  | succ n ih =>
      intro off
      simp [List.replicate, laneSumRaw, ih]

theorem laneSumRaw_append (seq : Nat → Nat) (j : Nat) :
    ∀ off xs ys,
      laneSumRaw seq j off (xs ++ ys) =
        laneSumRaw seq j off xs + laneSumRaw seq j (off + xs.length) ys := by
  intro off xs ys
  induction xs generalizing off with
  | nil => simp [laneSumRaw]
  | cons x xs ih =>
      have hoff2 : off + (1 + xs.length) = off + (xs.length + 1) := by omega
      simp [laneSumRaw, ih (off + 1), hoff2, Nat.add_assoc]

theorem laneSumRaw_append_zeros (seq : Nat → Nat) (j : Nat) :
    ∀ off xs n,
      laneSumRaw seq j off (xs ++ List.replicate n 0) =
        laneSumRaw seq j off xs := by
  intro off xs n
  rw [laneSumRaw_append, laneSumRaw_zeros, Nat.add_zero]

theorem checksum_len_proof (seq : Nat → Nat) (trits : List Nat) :
    (checksumModel seq trits).length = checkTrits := rfl

theorem checksum_lt_proof (seq : Nat → Nat) (trits : List Nat)
    (v : Nat) (hv : v ∈ checksumModel seq trits) : v < 3 := by
  have hlt : ∀ x : Nat, x % 3 < 3 := fun x => Nat.mod_lt x (by decide)
  simp [checksumModel] at hv
  rcases hv with rfl | rfl | rfl | rfl | rfl | rfl <;> exact hlt _

theorem checksum_zero_proof (seq : Nat → Nat) (n : Nat) :
    checksumModel seq (List.replicate n 0) = [0, 0, 0, 0, 0, 0] := by
  simp [checksumModel, laneSumRaw_zeros]

/-! ### 负载 trit 流与分块补齐 -/

theorem payload_trits_len_proof (payload : List Nat) :
    (payloadTrits payload).length = payload.length * tritsPerByte := by
  induction payload with
  | nil => rfl
  | cons b bs ih =>
      have hb : (byteDigits b).length = tritsPerByte := byte_digits_len_proof b
      have ih' : (List.flatMap byteDigits bs).length = bs.length * tritsPerByte := by
        simpa [payloadTrits] using ih
      rw [payloadTrits, List.flatMap_cons, List.length_append, hb, ih']
      simp [Nat.add_mul]
      omega

theorem decodeGroups6_append_byte (b : Nat) (hb : b < 256) (rest : List Nat) :
    decodeGroups6 (byteDigits b ++ rest) =
      match decodeGroups6 rest with
      | none => none
      | some bytes => some (b :: bytes) := by
  have hv := groupValue_digits b hb
  have hnot : ¬ b > 255 := by omega
  simp [byteDigits, decodeGroups6, hv, hnot]
  try rfl

theorem payload_decode_proof (payload : List Nat)
    (h : ∀ b ∈ payload, b < 256) :
    decodeGroups6 (payloadTrits payload) = some payload := by
  induction payload with
  | nil => rfl
  | cons b bs ih =>
      have hb : b < 256 := h b (by simp)
      have hr : ∀ x ∈ bs, x < 256 := by
        intro x hx
        exact h x (by simp [hx])
      have hrec := decodeGroups6_append_byte b hb (payloadTrits bs)
      have hpt : payloadTrits (b :: bs) = byteDigits b ++ payloadTrits bs := by
        simp [payloadTrits, List.flatMap_cons]
      rw [hpt, hrec, ih hr]

theorem padToK_length_mod (k : Nat) (hk : 0 < k) (xs : List Nat) :
    (padToK k xs).length % k = 0 := by
  have hlt : xs.length % k < k := Nat.mod_lt xs.length hk
  have hdiv := Nat.div_add_mod xs.length k
  by_cases hr : xs.length % k = 0
  · simp [padToK, padCount, hr]
  · have hpos : 0 < xs.length % k := Nat.pos_of_ne_zero hr
    have hpad : (k - xs.length % k) % k = k - xs.length % k :=
      Nat.mod_eq_of_lt (by omega)
    have hlen : (padToK k xs).length = xs.length + (k - xs.length % k) := by
      simp [padToK, padCount, hpad]
    have hmul : k * (xs.length / k + 1) = k * (xs.length / k) + k := by
      rw [Nat.mul_add, Nat.mul_one]
    have hprod : xs.length + (k - xs.length % k) = k * (xs.length / k + 1) := by
      rw [hmul]
      omega
    rw [hlen, hprod]
    exact Nat.mul_mod_right k (xs.length / k + 1)

theorem pad_length_mul_proof (k : Nat) (hk : 0 < k) (xs : List Nat) :
    (padToK k xs).length / k * k = (padToK k xs).length := by
  have hmod := padToK_length_mod k hk xs
  have h := Nat.div_add_mod (padToK k xs).length k
  rw [Nat.mul_comm k ((padToK k xs).length / k), hmod, Nat.add_zero] at h
  exact h

theorem blocksOf_flatten (k : Nat) (_hk : 0 < k) : ∀ n (xs : List Nat),
    xs.length = n * k → (blocksOf k n xs).flatten = xs := by
  intro n
  induction n with
  | zero =>
      intro xs h
      have hnil : xs = [] := List.length_eq_zero_iff.mp (by omega)
      simp [blocksOf, hnil]
  | succ n ih =>
      intro xs hlen
      rw [Nat.add_mul, Nat.one_mul] at hlen
      have hle : k ≤ xs.length := by omega
      have hdrop : (xs.drop k).length = n * k := by
        rw [List.length_drop]
        omega
      calc
        (blocksOf k (n + 1) xs).flatten
            = (xs.take k ++ (blocksOf k n (xs.drop k)).flatten) := by
                simp [blocksOf, List.flatten_cons]
        _ = xs.take k ++ xs.drop k := by rw [ih (xs.drop k) hdrop]
        _ = xs := List.take_append_drop k xs

theorem blocksOf_length (k : Nat) : ∀ n (xs : List Nat),
    xs.length = n * k →
    ∀ blk ∈ blocksOf k n xs, blk.length = k := by
  intro n
  induction n with
  | zero =>
      intro xs h blk hmem
      simp [blocksOf] at hmem
  | succ n ih =>
      intro xs hlen blk hmem
      rw [Nat.add_mul, Nat.one_mul] at hlen
      have hle : k ≤ xs.length := by omega
      simp [blocksOf] at hmem
      rcases hmem with rfl | hmem
      · rw [List.length_take, Nat.min_eq_left hle]
      · apply ih (xs.drop k)
        · rw [List.length_drop]
          omega
        · exact hmem

theorem padded_blocks_flatten_proof (k : Nat) (hk : 0 < k) (xs : List Nat) :
    (blocksOf k ((padToK k xs).length / k) (padToK k xs)).flatten =
      padToK k xs :=
  blocksOf_flatten k hk _ _ (pad_length_mul_proof k hk xs).symm

theorem padded_blocks_length_proof (k : Nat) (hk : 0 < k) (xs : List Nat) :
    ∀ blk ∈ blocksOf k ((padToK k xs).length / k) (padToK k xs),
      blk.length = k :=
  blocksOf_length k _ _ (pad_length_mul_proof k hk xs).symm

/-! ### 块级译码 -/

theorem decodeBlocksAux_map_clean (bc : BlockCodec) (code : FrameCode)
    (hcodec : BlockCodecSpec bc code) :
    ∀ (blocks : List (List Nat)) (i : Nat) (msgs : List Nat) (repairs : Nat),
      (∀ m ∈ blocks, m.length = bc.k) →
      decodeBlocksAux bc (blocks.map bc.encodeBlock) i msgs repairs =
        .ok (msgs ++ blocks.flatten, repairs) := by
  intro blocks
  induction blocks with
  | nil =>
      intro i msgs repairs _
      simp [decodeBlocksAux]
  | cons m rest ih =>
      intro i msgs repairs hm
      have hm' : m.length = bc.k := hm m (by simp)
      have hrest : ∀ x ∈ rest, x.length = bc.k := by
        intro x hx
        exact hm x (by simp [hx])
      simp [List.map, decodeBlocksAux, hcodec.clean_roundtrip m hm',
        ih (i + 1) (msgs ++ m) repairs hrest, List.append_assoc]

theorem decode_clean_blocks_proof (bc : BlockCodec) (code : FrameCode)
    (hcodec : BlockCodecSpec bc code) : ∀ (blocks : List (List Nat)),
    (∀ m ∈ blocks, m.length = bc.k) →
    decodeBlocksAux bc (blocks.map bc.encodeBlock) 0 [] 0 =
      .ok (blocks.flatten, 0) := by
  intro blocks h
  simpa using decodeBlocksAux_map_clean bc code hcodec blocks 0 [] 0 h

theorem decode_single_block_proof (bc : BlockCodec) (code : FrameCode)
    (hcodec : BlockCodecSpec bc code) : ∀ (msg : List Nat) (pos mag : Nat),
    msg.length = bc.k → pos < bc.n → (mag = 1 ∨ mag = 2) →
    decodeBlocksAux bc [addErrorAt (bc.encodeBlock msg) pos mag] 0 [] 0 =
      .ok (msg, 1) := by
  intro msg pos mag hm hpos hmag
  simp [decodeBlocksAux, hcodec.single_roundtrip msg pos mag hm hpos hmag]

theorem decode_double_block_proof (bc : BlockCodec) (code : FrameCode)
    (hcodec : BlockCodecSpec bc code) :
    code = .golay11 → ∀ (msg : List Nat) (p q a b : Nat),
    msg.length = bc.k → p < bc.n → q < bc.n → p ≠ q →
    (a = 1 ∨ a = 2) → (b = 1 ∨ b = 2) →
    decodeBlocksAux bc
      [addErrorAt (addErrorAt (bc.encodeBlock msg) p a) q b] 0 [] 0 =
      .error (.doubleErrorBlock 0) := by
  intro hg msg p q a b hm hp hq hpq ha hb
  have hdec := hcodec.golay_double_reject hg msg p q a b hm hp hq hpq ha hb
  simp [decodeBlocksAux, hdec]

/-! ### 帧级编解码 -/

theorem take_append_left (xs ys : List Nat) :
    (xs ++ ys).take xs.length = xs := by
  induction xs with
  | nil => rfl
  | cons x xs ih => simp [ih]

theorem drop_append_left (xs ys : List Nat) :
    (xs ++ ys).drop xs.length = ys := by
  induction xs with
  | nil => rfl
  | cons x xs ih => simp [ih]

theorem decodeFrameBlocksModel_encode_clean (bc : BlockCodec) (code : FrameCode)
    (seq : Nat → Nat) (hcodec : BlockCodecSpec bc code) :
    ∀ payload, (∀ b ∈ payload, b < 256) →
    decodeFrameBlocksModel bc seq payload.length
      (encodeFrameModel bc seq payload) = .clean payload := by
  intro payload hbytes
  unfold encodeFrameModel decodeFrameBlocksModel
  have hk : 0 < bc.k := by
    rw [hcodec.k_eq]
    cases code <;> decide
  have hblen := padded_blocks_length_proof bc.k hk (streamBeforePad seq payload)
  have hdec := decode_clean_blocks_proof bc code hcodec
      (blocksOf bc.k ((padToK bc.k (streamBeforePad seq payload)).length / bc.k)
        (padToK bc.k (streamBeforePad seq payload))) hblen
  rw [hdec, padded_blocks_flatten_proof bc.k hk (streamBeforePad seq payload)]
  dsimp only
  have hts_len : payloadTritsLen payload.length = (payloadTrits payload).length :=
    (payload_trits_len_proof payload).symm
  have hpad : padToK bc.k (streamBeforePad seq payload) =
      payloadTrits payload ++
        (checksumModel seq (payloadTrits payload) ++
          List.replicate (padCount bc.k (streamBeforePad seq payload).length) 0) := by
    simp [padToK, streamBeforePad, List.append_assoc]
  have htake : (padToK bc.k (streamBeforePad seq payload)).take
      (payloadTritsLen payload.length) = payloadTrits payload := by
    rw [hts_len, hpad]
    exact take_append_left _ _
  have hstored : ((padToK bc.k (streamBeforePad seq payload)).drop
      (payloadTritsLen payload.length)).take checkTrits =
      checksumModel seq (payloadTrits payload) := by
    rw [hts_len, hpad, drop_append_left]
    have hclen : (checksumModel seq (payloadTrits payload)).length = checkTrits :=
      checksum_len_proof seq _
    rw [← hclen]
    exact take_append_left _ _
  rw [htake, hstored]
  simp [payload_decode_proof payload hbytes]

theorem frame_refines (code : FrameCode) (bc : BlockCodec) (seq : Nat → Nat)
    (hcodec : BlockCodecSpec bc code) : FrameRefines code bc seq := by
  refine
    { bytes := ?_
      checksum := ?_
      codec := ?_
      flow := ?_ }
  · refine
      { byte_digits_len := byte_digits_len_proof
        byte_digits_lt := byte_digits_lt_proof
        byte_value := groupValue_digits
        byte_roundtrip := byte_roundtrip_proof
        byte_out_of_range := byte_out_of_range_proof
        hex_encode_len := hex_encode_len_proof
        hex_roundtrip := hex_roundtrip_proof
        hex_reject_odd := hex_reject_odd_proof
        hex_reject_nonascii := hex_reject_nonascii_proof
        payload_trits_len := payload_trits_len_proof
        payload_decode := payload_decode_proof }
  · refine
      { checksum_len := checksum_len_proof seq
        checksum_lt := checksum_lt_proof seq
        checksum_zero := checksum_zero_proof seq
        checksum_append_raw := laneSumRaw_append seq
        checksum_padding_raw := laneSumRaw_append_zeros seq
        pad_length_mul := pad_length_mul_proof
        padded_blocks_flatten := padded_blocks_flatten_proof
        padded_blocks_length := padded_blocks_length_proof }
  · refine
      { codec := hcodec
        tag_roundtrip := ?_
        tag_unknown := ?_
        k_pos := ?_
        n_gt_k := ?_
        blocks_positive := ?_
        parse_requires_four := ?_
        parse_bad_magic := ?_
        parse_bad_tag := ?_
        parse_missing_field := ?_
        decode_clean_blocks := decode_clean_blocks_proof bc code hcodec
        decode_single_block := decode_single_block_proof bc code hcodec
        decode_double_block := decode_double_block_proof bc code hcodec }
    · intro c; cases c <;> rfl
    · rfl
    · cases code <;> decide
    · cases code <;> decide
    · intro payloadLen
      cases code <;>
        simp [blocksFor, divCeil, streamLen, payloadTritsLen, tritsPerByte,
          checkTrits, FrameCode.k] <;> omega
    · intro tokens lenOf out h
      cases tokens with
      | nil => simp [parseTokens] at h
      | cons m rest =>
          cases rest with
          | nil => simp [parseTokens] at h
          | cons tag rest =>
              cases rest with
              | nil => simp [parseTokens] at h
              | cons lenStr rest =>
                  cases rest with
                  | nil => simp [parseTokens] at h
                  | cons hex rest =>
                      cases rest with
                      | nil => rfl
                      | cons extra rest => simp [parseTokens] at h
    · intro tag lenStr hex lenOf
      simp [parseTokens, magic]
    · intro lenStr hex lenOf
      simp [parseTokens, magic, FrameCode.fromTag]
    · intro tag lenStr lenOf
      simp [parseTokens]
  · refine
      { frame_clean_roundtrip := decodeFrameBlocksModel_encode_clean bc code seq hcodec
        frame_checksum_reject := ?_
        frame_byte_range_reject := ?_
        frame_healed_shape := ?_ }
    · intro payloadLen blocks msgs repairs hdec hne
      unfold decodeFrameBlocksModel
      rw [hdec]
      simp [hne]
    · intro payloadLen blocks msgs repairs bytes hdec hchk hbyte
      unfold decodeFrameBlocksModel
      rw [hdec]
      simp [hchk, hbyte]
    · intro payloadLen blocks msgs repairs bytes hdec hchk hsat hr
      unfold decodeFrameBlocksModel
      rw [hdec]
      simp [hchk, hsat, hr]

/-! ### 证明三件套锚点 -/

/-- 正例锚点：tag 解析、块参数、255 字节往返、hex 单字节往返、常权校验零和。 -/
theorem frame_positive :
    FrameCode.fromTag (FrameCode.golay11.tag) = some .golay11 ∧
    FrameCode.hamming13.k = 10 ∧
    FrameCode.hamming41.n = 41 ∧
    groupValue (255 % 3) ((255 / 3) % 3) ((255 / 9) % 3) ((255 / 27) % 3)
      ((255 / 81) % 3) ((255 / 243) % 3) = 255 ∧
    decodeGroups6 (byteDigits 255) = some [255] ∧
    hexDecodeChars (hexEncodeBytes [42]) = some [42] ∧
    checksumModel (fun _ => 1) [1, 2, 0] = [0, 0, 0, 0, 0, 0] := by
  decide

/-- 反例锚点：未知 tag 不是合法块码、728 越界不能当字节、奇数 hex 必须拒绝、补零必须补齐。 -/
theorem frame_negative :
    FrameCode.fromTag "X99" ≠ some .golay11 ∧
    decodeGroups6 [2, 2, 2, 2, 2, 2] ≠ some [728] ∧
    hexDecodeChars [48] ≠ some [0] ∧
    (padToK 6 [1]).length ≠ 1 := by
  decide

-- @proof-triple positive: frame_positive
-- @proof-triple negative: frame_negative
-- @proof-triple hardened: frame_refines

end FrameRefines
end TritFormal