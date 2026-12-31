/- trit-ui/src/number.rs 与 gpu.rs 的低位优先模型。
   输入为加偏置后的字段，mask 为两个 32 位 limb。证明不假设图形驱动行为。 -/
import Init.Data.List.TakeDrop
import Init.Data.List.Impl
import Init.Data.List.Lemmas
import Init.Data.Nat.Div.Lemmas
import Init.Omega
import Init.RCases

namespace UiStream

def valid : List Nat → List Nat → Prop
  | [], [] => True
  | b :: bs, d :: ds => 2 ≤ b ∧ d < b ∧ valid bs ds
  | _, _ => False

def capacity : List Nat → Nat
  | [] => 1
  | b :: bs => b * capacity bs

def pack : List Nat → List Nat → Nat
  | b :: bs, d :: ds => d + b * pack bs ds
  | _, _ => 0

def unpack : List Nat → Nat → List Nat
  | [], _ => []
  | b :: bs, w => w % b :: unpack bs (w / b)

-- @proof-triple positive: word_roundtrip
theorem word_roundtrip (bs ds : List Nat) (h : valid bs ds) :
    unpack bs (pack bs ds) = ds := by
  induction bs generalizing ds with
  | nil => cases ds <;> simp [valid, unpack] at *
  | cons b bs ih =>
    cases ds with
    | nil => contradiction
    | cons d ds =>
      rcases h with ⟨hb, hd, ht⟩
      rw [pack, unpack, Nat.add_mul_mod_self_left, Nat.mod_eq_of_lt hd,
          Nat.add_mul_div_left _ _ (by omega), Nat.div_eq_of_lt hd, Nat.zero_add, ih ds ht]

theorem pack_lt (bs ds : List Nat) (h : valid bs ds) :
    pack bs ds < capacity bs := by
  induction bs generalizing ds with
  | nil => cases ds <;> simp [valid, pack, capacity] at *
  | cons b bs ih =>
    cases ds with
    | nil => contradiction
    | cons d ds =>
      rcases h with ⟨_, hd, ht⟩
      have bound := Nat.mul_le_mul_left b (Nat.succ_le_of_lt (ih ds ht))
      rw [Nat.mul_succ] at bound
      rw [pack, capacity]
      omega

def wordLimit := 4294967296

def layout : List (List Nat) :=
  [[40000, 40000, 2], [4096, 4096, 256], [256, 256, 256, 256],
   [wordLimit], [wordLimit], [65536, 65536], [65536, 65536]]

abbrev Quad := List (List Nat)

def wellFormed : List (List Nat) → Quad → Prop
  | [], [] => True
  | bs :: rest, ds :: fields => valid bs ds ∧ wellFormed rest fields
  | _, _ => False

def emit : List (List Nat) → Quad → List Nat
  | bs :: rest, ds :: fields => pack bs ds :: emit rest fields
  | _, _ => []

def read : List (List Nat) → List Nat → Option Quad
  | [], [] => some []
  | bs :: rest, w :: words =>
    if w < capacity bs then
      (read rest words).map (fun tail => unpack bs w :: tail)
    else none
  | _, _ => none

theorem row_roundtrip (rs q : List (List Nat)) (h : wellFormed rs q) :
    read rs (emit rs q) = some q ∧ (emit rs q).length = rs.length := by
  induction rs generalizing q with
  | nil => cases q <;> simp [wellFormed, read, emit] at *
  | cons bs rs ih =>
    cases q with
    | nil => contradiction
    | cons ds q =>
      rcases h with ⟨hd,ht⟩
      rcases ih q ht with ⟨hr,hl⟩
      simp [emit, read, pack_lt bs ds hd, word_roundtrip bs ds hd, hr, hl]

theorem layout_fits : ∀ bs ∈ layout, capacity bs ≤ wordLimit := by
  simp [layout, capacity, wordLimit]

theorem no_overflow {rs q : List (List Nat)} (h : wellFormed rs q)
    (fits : ∀ bs ∈ rs, capacity bs ≤ wordLimit) :
    ∀ w ∈ emit rs q, w < wordLimit := by
  induction rs generalizing q with
  | nil => simp [emit]
  | cons bs rs ih =>
    cases q with
    | nil => contradiction
    | cons ds q =>
      rcases h with ⟨hd,ht⟩
      intro w hw
      rw [emit, List.mem_cons] at hw
      rcases hw with eq | tail
      · subst w
        exact Nat.lt_of_lt_of_le (pack_lt bs ds hd) (fits bs (by simp))
      · exact ih ht (fun b hb => fits b (List.mem_cons_of_mem _ hb)) w tail

-- @proof-triple negative: unchecked_position_alias
theorem unchecked_position_alias :
    [40000, 0, 0] ≠ [0, 1, 0] ∧
    pack [40000,40000,2] [40000,0,0] = pack [40000,40000,2] [0,1,0] := by
  decide

theorem reserved_position_rejected (w : Nat) (tail : List Nat) (h : 3200000000 ≤ w) :
    read layout (w :: tail) = none := by
  rw [layout, read, ite_eq_right]
  exact Nat.not_lt_of_ge h

def encode : List Quad → List Nat
  | [] => []
  | q :: qs => emit layout q ++ encode qs

def decodeN : Nat → List Nat → Option (List Quad)
  | 0, words => if words.isEmpty then some [] else none
  | n + 1, words =>
    match read layout (words.take 7) with
    | none => none
    | some q => (decodeN n (words.drop 7)).map (fun qs => q :: qs)

def decode (words : List Nat) := decodeN (words.length / 7) words

theorem stream_invariant (qs : List Quad) (ok : ∀ q ∈ qs, wellFormed layout q) :
    (encode qs).length = 7 * qs.length ∧
    (∀ w ∈ encode qs, w < wordLimit) ∧
    decodeN qs.length (encode qs) = some qs := by
  induction qs with
  | nil => simp [encode, decodeN]
  | cons q qs ih =>
    have h := ok q (by simp)
    have row := row_roundtrip layout q h
    have len : (emit layout q).length = 7 := row.2
    rcases ih (fun a ha => ok a (List.mem_cons_of_mem _ ha)) with ⟨size,safe,back⟩
    rw [encode, List.length_append, len, size, List.length_cons]
    refine ⟨by omega, ?_, ?_⟩
    · intro w hw
      rcases List.mem_append.mp hw with head | tail
      · exact no_overflow h layout_fits w head
      · exact safe w tail
    · rw [decodeN, List.take_left' len, row.1]
      simp [List.drop_left' len, back]

-- @proof-triple hardened: stream_roundtrip
theorem stream_roundtrip (qs : List Quad) (ok : ∀ q ∈ qs, wellFormed layout q) :
    decode (encode qs) = some qs := by
  have h := stream_invariant qs ok
  rw [decode, h.1, Nat.mul_div_cancel_left _ (by decide)]
  exact h.2.2

theorem viewport_roundtrip (w h : Nat) (hw : w < 65536) (hh : h < 65536) :
    unpack [65536,65536] (pack [65536,65536] [w,h]) = [w,h] :=
  word_roundtrip _ _ ⟨by decide, hw, by decide, hh, trivial⟩

theorem bias_roundtrip (x : Int) (r : Nat) (lo : -(r : Int) ≤ x) (hi : x < (r : Int)) :
    (x + r).toNat < 2*r ∧ ((x + r).toNat : Int) - r = x := by
  omega

-- 同一向量在 tests/render.rs 的 seven_word_lean_fixture 中逐字断言。
theorem rust_fixture :
    emit layout [[19998,20003,1],[9,15,2],[17,34,51,68],
        [0x76543210],[0xfedcba98],[32767,32769],[11,17]] =
      [2400139998,33615881,0x44332211,0x76543210,0xfedcba98,2147581951,1114123] := by
  decide

end UiStream
