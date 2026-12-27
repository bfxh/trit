/-
trit-formal / TrytesRefines.lean

**`trit-ops::pack::Trytes` 的隔离 refinement**：把 base-3 编解码、`Trytes` 字节数
校验建模成函数式实现，证明 `from_trits`、`to_trits`、`from_codes` 满足
`TrytesSpec.TrytesFromTritsRefines` / `TrytesSpec.TrytesFromCodesRefines`。

与 Rust 对应：
- `Trytes::from_trits` 按每 5 个 trit 切块并调用私有 `encode`：
  `Σ (t_i + 1) * 3^i`；
- `Trytes::to_trits` 逐字节取 `code % 3` 再整除 3，最多取 5 位并在 `len` 截断；
- `Trytes::from_codes` 校验 `data.len() == len.div_ceil(5)` 且每个字节 `< 243`。

边界：Rust `Trit` 已保证取值 `{-1,0,1}`，模型用 `validTrits` 前提承接；
`encode` 的 `code as u8` 截断不建模，因为 `5` 个合法 trit 的编码上界是 `242 < 256`
由 `encodeChunk_lt_states` 证明；`Vec` 堆布局不建模。
-/
import TritFormal.Spec.TrytesSpec
import Init.Data.List.Lemmas
import Init.Data.List.Nat.TakeDrop
import Init.Omega

namespace TritFormal
namespace TrytesRefines

open TrytesSpec

/-! ### base-3 编解码基础引理 -/

theorem tritOfDigit_digitOf (t : Int) (h : validTrit t) :
    tritOfDigit (digitOf t) = t := by
  rcases h with h | h | h <;> subst t <;> rfl

theorem digitOf_lt_three (t : Int) : digitOf t < 3 := by
  unfold digitOf
  by_cases h1 : t = 1
  · simp [h1]
  · by_cases h0 : t = 0
    · simp [h0]
    · simp [h1, h0]

theorem decodeDigitList_zero (n : Nat) :
    decodeDigitList 0 n = List.replicate n (-1) := by
  induction n with
  | zero => rfl
  | succ n ih =>
      simp [decodeDigitList, tritOfDigit, ih, List.replicate_succ]

theorem decodeDigitList_encodeDigits (ds : List Nat)
    (hd : ∀ d ∈ ds, d < 3) (n : Nat) (hlen : ds.length ≤ n) :
    decodeDigitList (encodeDigits ds) n =
      ds.map tritOfDigit ++ List.replicate (n - ds.length) (-1) := by
  induction ds generalizing n with
  | nil =>
      simp [encodeDigits, decodeDigitList_zero]
  | cons d rest ih =>
      have hd0 : d < 3 := hd d (by simp)
      have hrest : ∀ e ∈ rest, e < 3 := by
        intro e he
        exact hd e (by simp [he])
      cases n with
      | zero =>
          simp at hlen
      | succ m =>
          have hm : rest.length ≤ m := by
            simp at hlen
            omega
          have hdec : decodeDigitList (encodeDigits (d :: rest)) (m + 1) =
              tritOfDigit d :: decodeDigitList (encodeDigits rest) m := by
            simp only [decodeDigitList, encodeDigits]
            have hmod : (d + 3 * encodeDigits rest) % 3 = d := by omega
            have hdiv : (d + 3 * encodeDigits rest) / 3 = encodeDigits rest := by omega
            rw [hmod, hdiv]
          rw [hdec, ih hrest m hm]
          simp only [List.map_cons, List.cons_append]
          have hsub : m + 1 - (d :: rest).length = m - rest.length := by
            simp
            omega
          rw [hsub]

theorem encodeDigits_lt_pow (ds : List Nat) (hd : ∀ d ∈ ds, d < 3) :
    encodeDigits ds < 3 ^ ds.length := by
  induction ds with
  | nil => simp [encodeDigits]
  | cons d rest ih =>
      have hd0 : d < 3 := hd d (by simp)
      have hrest : ∀ e ∈ rest, e < 3 := by
        intro e he
        exact hd e (by simp [he])
      have ih' := ih hrest
      simp only [encodeDigits, List.length_cons]
      rw [Nat.pow_succ]
      have hmul : 3 * encodeDigits rest < 3 * 3 ^ rest.length :=
        Nat.mul_lt_mul_of_pos_left ih' (by decide)
      have hcomm : 3 ^ rest.length * 3 = 3 * 3 ^ rest.length := Nat.mul_comm _ _
      rw [hcomm]
      omega

theorem encodeChunk_lt_states (chunk : List Int)
    (hlen : chunk.length ≤ 5) :
    encodeChunk chunk < tryteStates := by
  unfold encodeChunk
  have hd : ∀ d ∈ chunk.map digitOf, d < 3 := by
    intro d hdmem
    rcases List.mem_map.mp hdmem with ⟨t, _, rfl⟩
    exact digitOf_lt_three t
  have hlt := encodeDigits_lt_pow (chunk.map digitOf) hd
  have hlen' : (chunk.map digitOf).length ≤ 5 := by simpa using hlen
  have hpow : 3 ^ (chunk.map digitOf).length ≤ 3 ^ 5 := by
    exact Nat.pow_le_pow_right (by decide) hlen'
  have h243 : 3 ^ 5 = tryteStates := by rfl
  omega

theorem map_tritOfDigit_digitOf (ts : List Int) (hv : validTrits ts) :
    ts.map (fun t => tritOfDigit (digitOf t)) = ts := by
  induction ts with
  | nil => rfl
  | cons t rest ih =>
      have ht : validTrit t := hv t (by simp)
      have hrest : validTrits rest := fun x hx => hv x (by simp [hx])
      simp [tritOfDigit_digitOf t ht, ih hrest]

theorem decodeDigitList_encodeChunk (chunk : List Int)
    (hv : validTrits chunk) (_hlen : chunk.length ≤ 5) :
    decodeDigitList (encodeChunk chunk) chunk.length = chunk := by
  unfold encodeChunk
  have hd : ∀ d ∈ chunk.map digitOf, d < 3 := by
    intro d hdmem
    rcases List.mem_map.mp hdmem with ⟨t, _, rfl⟩
    exact digitOf_lt_three t
  have hle : (chunk.map digitOf).length ≤ chunk.length := by simp
  have := decodeDigitList_encodeDigits (chunk.map digitOf) hd chunk.length hle
  rw [this]
  have hsub : chunk.length - (chunk.map digitOf).length = 0 := by simp
  have hmap : (chunk.map digitOf).map tritOfDigit = chunk := by
    rw [List.map_map]
    simpa [Function.comp_def] using map_tritOfDigit_digitOf chunk hv
  rw [hsub, hmap]
  simp

/-! ### 切块 `chunksOf5` 的纯列表引理 -/

theorem chunksOf5Aux_flatten (acc : List Int) (ts : List Int) :
    (chunksOf5Aux acc ts).flatten = acc ++ ts := by
  induction ts generalizing acc with
  | nil =>
      unfold chunksOf5Aux
      by_cases h : acc = []
      · simp [h]
      · simp [h]
  | cons x xs ih =>
      unfold chunksOf5Aux
      dsimp only
      by_cases h : (acc ++ [x]).length = 5
      · simp only [h, ite_true, List.flatten_cons]
        rw [ih []]
        simp
      · simp only [h, ite_false]
        rw [ih (acc ++ [x])]
        simp

theorem chunksOf5_flatten (ts : List Int) :
    (chunksOf5 ts).flatten = ts := by
  unfold chunksOf5
  simpa using chunksOf5Aux_flatten [] ts

theorem list_append_singleton_length (acc : List Int) (x : Int) :
    (acc ++ [x]).length = acc.length + 1 := by simp

theorem chunksOf5Aux_length (acc : List Int) (ts : List Int) (hacc : acc.length ≤ 4) :
    (chunksOf5Aux acc ts).length = (acc.length + ts.length + 4) / 5 := by
  induction ts generalizing acc with
  | nil =>
      unfold chunksOf5Aux
      by_cases h : acc = []
      · simp [h]
      · simp only [h, ite_false, List.length_cons, List.length_nil]
        have hpos : 0 < acc.length := by
          cases acc with
          | nil => exact absurd rfl h
          | cons _ _ => simp
        omega
  | cons x xs ih =>
      unfold chunksOf5Aux
      dsimp only
      by_cases h : (acc ++ [x]).length = 5
      · simp only [h, ite_true, List.length_cons]
        rw [ih [] (by simp)]
        have hacc4 : acc.length = 4 := by
          have := list_append_singleton_length acc x
          omega
        simp [hacc4]
        omega
      · have hacc' : (acc ++ [x]).length ≤ 4 := by
          have hle : (acc ++ [x]).length ≤ 5 := by
            have := list_append_singleton_length acc x
            omega
          have hlt : (acc ++ [x]).length < 5 := Nat.lt_of_le_of_ne hle h
          omega
        simp only [h, ite_false, List.length_cons]
        rw [ih (acc ++ [x]) hacc']
        have hlen := list_append_singleton_length acc x
        rw [hlen]
        omega

theorem chunksOf5_length (trits : List Int) :
    (chunksOf5 trits).length = byteCount trits.length := by
  unfold chunksOf5 byteCount
  have h := chunksOf5Aux_length [] trits (by simp)
  simpa using h

/-- 块格式：除最后一块外每块恰好 5 个 trit，最后一块不超过 5 个。 -/
def ChunksFormatted : List (List Int) → Prop
  | [] => True
  | c :: rest =>
      match rest with
      | [] => c.length ≤ 5
      | _ :: _ => c.length = 5 ∧ ChunksFormatted rest

theorem chunksFormatted_single (c : List Int) (hc : c.length ≤ 5) :
    ChunksFormatted [c] := by
  change c.length ≤ 5
  exact hc

theorem chunksFormatted_cons (c : List Int) (rest : List (List Int))
    (hc : c.length = 5) (hrest : ChunksFormatted rest) :
    ChunksFormatted (c :: rest) := by
  cases rest with
  | nil =>
      change c.length ≤ 5
      omega
  | cons d more =>
      change c.length = 5 ∧ ChunksFormatted (d :: more)
      exact ⟨hc, hrest⟩

theorem chunksOf5Aux_formatted (ts : List Int) :
    ∀ acc, acc.length ≤ 4 → ChunksFormatted (chunksOf5Aux acc ts) := by
  induction ts with
  | nil =>
      intro acc hacc
      unfold chunksOf5Aux
      by_cases h : acc = []
      · simp [h, ChunksFormatted]
      · simp only [h, ite_false]
        apply chunksFormatted_single
        omega
  | cons x xs ih =>
      intro acc hacc
      unfold chunksOf5Aux
      dsimp only
      by_cases h : (acc ++ [x]).length = 5
      · simp only [h, ite_true]
        exact chunksFormatted_cons (acc ++ [x]) (chunksOf5Aux [] xs) h (ih [] (by simp))
      · have hacc' : (acc ++ [x]).length ≤ 4 := by
          have hle : (acc ++ [x]).length ≤ 5 := by
            have := list_append_singleton_length acc x
            omega
          have hlt : (acc ++ [x]).length < 5 := Nat.lt_of_le_of_ne hle h
          omega
        simp only [h, ite_false]
        exact ih (acc ++ [x]) hacc'

theorem chunksOf5_formatted (ts : List Int) :
    ChunksFormatted (chunksOf5 ts) := by
  unfold chunksOf5
  exact chunksOf5Aux_formatted ts [] (by simp)

theorem chunksFormatted_bound (cs : List (List Int)) :
    ChunksFormatted cs → ∀ c ∈ cs, c.length ≤ 5 := by
  induction cs with
  | nil => intro _ c hc; simp at hc
  | cons c rest ih =>
      intro hfmt d hd
      rw [List.mem_cons] at hd
      rcases hd with rfl | hmem
      · cases rest with
        | nil => simpa [ChunksFormatted] using hfmt
        | cons e more =>
            have h := hfmt
            simp only [ChunksFormatted] at h
            omega
      · cases rest with
        | nil => simp at hmem
        | cons e more =>
            simp only [ChunksFormatted] at hfmt
            exact ih hfmt.2 d hmem

theorem chunksOf5_chunks_bound (trits : List Int) :
    ∀ c ∈ chunksOf5 trits, c.length ≤ 5 :=
  chunksFormatted_bound (chunksOf5 trits) (chunksOf5_formatted trits)

theorem mem_flatten_of_mem {α : Type} {c : List α} {cs : List (List α)} {t : α}
    (ht : t ∈ c) (hc : c ∈ cs) : t ∈ cs.flatten := by
  induction cs with
  | nil => simp at hc
  | cons d rest ih =>
      rw [List.mem_cons] at hc
      rcases hc with rfl | hmem
      · simp [List.flatten_cons, ht]
      · simp only [List.flatten_cons, List.mem_append]
        exact Or.inr (ih hmem)

theorem chunksOf5_chunks_valid (trits : List Int) (hv : validTrits trits) :
    ∀ c ∈ chunksOf5 trits, validTrits c := by
  intro c hc t ht
  apply hv t
  rw [← chunksOf5_flatten trits]
  exact mem_flatten_of_mem ht hc

theorem decodeCodes_chunks (cs : List (List Int))
    (hfmt : ChunksFormatted cs) (hv : ∀ c ∈ cs, validTrits c) :
    decodeCodes (cs.map encodeChunk) cs.flatten.length = cs.flatten := by
  induction cs with
  | nil =>
      rfl
  | cons c rest ih =>
      cases rest with
      | nil =>
          have hc5 : c.length ≤ 5 := by
            change c.length ≤ 5 at hfmt
            exact hfmt
          have hvc : validTrits c := hv c (by simp)
          cases hlen : c.length with
          | zero =>
              have hc_nil : c = [] := List.eq_nil_of_length_eq_zero hlen
              subst c
              rfl
          | succ n =>
              have hmin : min tritsPerByte (n + 1) = n + 1 := by
                unfold tritsPerByte
                omega
              have hdec : decodeDigitList (encodeChunk c) (n + 1) = c := by
                rw [← hlen]
                exact decodeDigitList_encodeChunk c hvc hc5
              simp only [List.map_cons, List.map_nil, List.flatten_cons,
                List.flatten_nil, List.append_nil]
              rw [hlen]
              simp only [decodeCodes, hmin, List.append_nil, hdec]
      | cons d more =>
          change c.length = 5 ∧ ChunksFormatted (d :: more) at hfmt
          have hc5 : c.length = 5 := hfmt.1
          have hfmt_rest : ChunksFormatted (d :: more) := hfmt.2
          have hvc : validTrits c := hv c (by simp)
          have hv_rest : ∀ e ∈ d :: more, validTrits e := by
            intro e he
            exact hv e (by simp [he])
          simp only [List.map_cons, List.flatten_cons, List.length_append]
          rw [hc5]
          have hcomm : 5 + (d.length + more.flatten.length) =
              (d.length + more.flatten.length) + 5 := Nat.add_comm _ _
          rw [hcomm]
          unfold decodeCodes
          dsimp only
          have hmin : min tritsPerByte
              ((d.length + more.flatten.length) + 5) = tritsPerByte := by
            unfold tritsPerByte
            omega
          simp only [hmin]
          have hdec : decodeDigitList (encodeChunk c) tritsPerByte = c := by
            have h := decodeDigitList_encodeChunk c hvc (by omega : c.length ≤ 5)
            simpa [tritsPerByte, hc5] using h
          rw [hdec]
          have hsub : (d.length + more.flatten.length) + 5 - tritsPerByte =
              d.length + more.flatten.length := by
            unfold tritsPerByte
            omega
          rw [hsub]
          have hih := ih hfmt_rest hv_rest
          simp only [List.map_cons, List.flatten_cons, List.length_append] at hih
          rw [hih]

theorem fromTritsCodes_length (trits : List Int) :
    (fromTritsCodes trits).length = byteCount trits.length := by
  unfold fromTritsCodes
  rw [List.length_map]
  exact chunksOf5_length trits

theorem fromTritsCodes_lt (trits : List Int) :
    ∀ c ∈ fromTritsCodes trits, c < tryteStates := by
  intro c hc
  unfold fromTritsCodes at hc
  rcases List.mem_map.mp hc with ⟨chunk, hchunk, rfl⟩
  exact encodeChunk_lt_states chunk (chunksOf5_chunks_bound trits chunk hchunk)

theorem fromTritsCodes_roundtrip (trits : List Int) (hv : validTrits trits) :
    toTrits (fromTritsCodes trits) trits.length = trits := by
  unfold toTrits fromTritsCodes
  have hfmt := chunksOf5_formatted trits
  have hcv := chunksOf5_chunks_valid trits hv
  have h := decodeCodes_chunks (chunksOf5 trits) hfmt hcv
  have hlen : (chunksOf5 trits).flatten.length = trits.length := by
    rw [chunksOf5_flatten]
  rw [hlen, chunksOf5_flatten] at h
  exact h

theorem fromTrits_refines (trits : List Int) :
    TrytesFromTritsRefines trits (fromTritsCodes trits) := by
  constructor
  · rfl
  · exact fromTritsCodes_length trits
  · exact fromTritsCodes_lt trits
  · intro hv
    exact fromTritsCodes_roundtrip trits hv

/-- `Trytes::from_codes` 的模型校验：字节数正确且每个 code <243。 -/
def validCodesBool (data : List Nat) (len : Nat) : Bool :=
  (data.length == byteCount len) &&
    data.all (fun b => decide (b < tryteStates))

/-- `Trytes::from_codes` 的模型实现。 -/
def fromCodes (data : List Nat) (len : Nat) : Option (List Nat) :=
  if validCodesBool data len then some data else none

theorem validCodesBool_eq_true_iff (data : List Nat) (len : Nat) :
    validCodesBool data len = true ↔ TrytesValid data len := by
  unfold validCodesBool TrytesValid
  rw [Bool.and_eq_true, beq_iff_eq, List.all_eq_true]
  constructor
  · rintro ⟨h1, h2⟩
    refine ⟨h1, ?_⟩
    intro b hb
    simpa using h2 b hb
  · rintro ⟨h1, h2⟩
    refine ⟨h1, ?_⟩
    intro b hb
    simp [h2 b hb]

theorem fromCodes_refines (data : List Nat) (len : Nat) :
    TrytesFromCodesRefines data len (fromCodes data len) := by
  unfold fromCodes
  by_cases h : validCodesBool data len = true
  · simp only [h, ite_true]
    constructor
    · constructor
      · intro _
        exact (validCodesBool_eq_true_iff data len).mp h
      · intro hv
        exact ⟨data, rfl⟩
    · intro _
      rfl
  · have hf : validCodesBool data len = false := by
      cases hb : validCodesBool data len <;> simp_all
    simp only [hf, Bool.false_eq_true, ite_false]
    constructor
    · constructor
      · rintro ⟨out, hout⟩
        cases hout
      · intro hv
        exact absurd ((validCodesBool_eq_true_iff data len).mpr hv) h
    · intro hsome
      simp at hsome

/-- **主定理**：`from_trits` 满足 codec 契约，且 `from_codes` 对所有输入满足校验契约。 -/
theorem trytes_refines (trits : List Int) :
    TrytesFromTritsRefines trits (fromTritsCodes trits) ∧
      ∀ (data : List Nat) (len : Nat),
        TrytesFromCodesRefines data len (fromCodes data len) := by
  exact ⟨fromTrits_refines trits, fun data len => fromCodes_refines data len⟩

/-- 反例锚点：越界 code `243` 会被 `from_codes` 拒绝。 -/
theorem trytes_rejects_out_of_range_code :
    ¬ (∃ out, fromCodes [243] 5 = some out) := by
  rintro ⟨out, hout⟩
  have hv : TrytesValid [243] 5 :=
    (fromCodes_refines [243] 5).some_iff.mp ⟨out, hout⟩
  have hlt := hv.2 243 (by simp)
  unfold tryteStates at hlt
  omega

/-- 正例锚点：五个 `+1` 的编码是 242，五个 `-1` 的编码是 0。 -/
theorem trytes_code_is_base3 :
    encodeChunk [1, 1, 1, 1, 1] = tryteStates - 1 ∧
      encodeChunk [-1, -1, -1, -1, -1] = 0 := by
  decide

end TrytesRefines
end TritFormal

-- @proof-triple positive: trytes_code_is_base3
-- @proof-triple negative: trytes_rejects_out_of_range_code
-- @proof-triple hardened: trytes_refines
