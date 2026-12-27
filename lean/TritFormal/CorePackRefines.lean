/-
trit-formal / CorePackRefines.lean

`crates/trit-core/src/pack.rs` 与 `pack_alloc.rs` 的 5-trit/byte 线格式 refinement：
- `pack_into` / `pack`：长度、非法字节上限与合法输入往返；
- `unpack_into` / `unpack`：容量检查、首个非法字节拒绝与宽松往返；
- `unpack_canonical`：精确字节数、非法码与尾部 padding 校验；
- `Packed5` / `Packed5Vec`：合法字节边界、5 个 trit 的编码/展开与索引取值。
-/
import TritFormal.Spec.CorePackSpec
import TritFormal.TrytesRefines

namespace TritFormal
namespace CorePackRefines

open TrytesSpec
open CorePackSpec

theorem findInvalid?_none_iff (bytes : List Nat) :
    findInvalid? bytes = none ↔ allBytesValid bytes := by
  unfold findInvalid? allBytesValid
  rw [List.find?_eq_none]
  constructor
  · intro h b hb
    have hnb := h b hb
    have hlt : ¬ CorePackSpec.tryteStates ≤ b := by
      intro hge
      apply hnb
      simp [hge]
    omega
  · intro h b hb
    have hge : ¬ CorePackSpec.tryteStates ≤ b := by
      have := h b hb
      omega
    simp [hge]

theorem findInvalid?_some_not_valid (bytes : List Nat) (b : Nat)
    (h : findInvalid? bytes = some b) : ¬ allBytesValid bytes := by
  intro hv
  have hn := (findInvalid?_none_iff bytes).mpr hv
  rw [h] at hn
  simp at hn

theorem packInto_refines (values : List Int) (outCap : Nat) :
    PackIntoRefines values outCap (packIntoResult values outCap) := by
  unfold packIntoResult
  by_cases h : outCap < CorePackSpec.byteCount values.length
  · have hnot : ¬ CorePackSpec.byteCount values.length ≤ outCap := by omega
    refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
    · constructor
      · intro hex
        rcases hex with ⟨bytes, hbytes⟩
        simp [h] at hbytes
      · intro hcon
        exact absurd hcon hnot
    · intro _; simp [h]
    · intro bytes hbytes; simp [h] at hbytes
    · intro bytes hbytes; simp [h] at hbytes
    · intro bytes hbytes; simp [h] at hbytes
    · intro bytes hbytes; simp [h] at hbytes
  · have hle : CorePackSpec.byteCount values.length ≤ outCap := by omega
    refine ⟨?_, ?_, ?_, ?_, ?_, ?_⟩
    · constructor
      · intro _; exact hle
      · intro _
        exact ⟨packBytesModel values, by simp [h]⟩
    · intro hlt
      omega
    · intro bytes hbytes
      simp [h] at hbytes
      exact hbytes.symm
    · intro bytes hbytes
      simp [h] at hbytes
      rw [← hbytes]
      unfold packBytesModel CorePackSpec.byteCount CorePackSpec.tritsPerByte
      have hl := TrytesRefines.fromTritsCodes_length values
      simpa [TrytesSpec.byteCount, TrytesSpec.tritsPerByte] using hl
    · intro bytes hbytes
      simp [h] at hbytes
      rw [← hbytes]
      intro c hc
      have hlt := TrytesRefines.fromTritsCodes_lt values c hc
      simpa [packBytesModel, allBytesValid, CorePackSpec.tryteStates,
        TrytesSpec.tryteStates] using hlt
    · intro bytes hbytes hv
      simp [h] at hbytes
      rw [← hbytes]
      exact TrytesRefines.fromTritsCodes_roundtrip values hv

theorem unpackInto_refines (bytes : List Nat) (len outCap : Nat) :
    UnpackIntoRefines bytes len outCap
      (unpackIntoResult bytes len outCap) := by
  unfold unpackIntoResult
  by_cases hcap : len > bytes.length * CorePackSpec.tritsPerByte
  · have hcaple : ¬ len ≤ bytes.length * CorePackSpec.tritsPerByte := by omega
    refine ⟨?_, ?_, ?_, ?_⟩
    · constructor
      · intro hex
        rcases hex with ⟨xs, hxs⟩
        simp [hcap] at hxs
      · intro hcon
        exact absurd hcon.1 hcaple
    · intro _; simp [hcap]
    · intro hle _; exact absurd hle hcaple
    · intro xs hxs; simp [hcap] at hxs
  · by_cases hout : outCap < len
    · have houtle : ¬ len ≤ outCap := by omega
      refine ⟨?_, ?_, ?_, ?_⟩
      · constructor
        · intro hex
          rcases hex with ⟨xs, hxs⟩
          simp [hcap, hout] at hxs
        · intro hcon
          exact absurd hcon.2.1 houtle
      · intro hgt; exact absurd hgt hcap
      · intro _ _; simp [hcap, hout]
      · intro xs hxs; simp [hcap, hout] at hxs
    · have hleout : len ≤ outCap := by omega
      have hlenle : len ≤ bytes.length * CorePackSpec.tritsPerByte := by omega
      cases hfind : findInvalid? bytes with
      | none =>
          have hvalid : allBytesValid bytes := (findInvalid?_none_iff bytes).mp hfind
          refine ⟨?_, ?_, ?_, ?_⟩
          · constructor
            · intro hex
              rcases hex with ⟨xs, hxs⟩
              simp [hcap, hout] at hxs
              exact ⟨hlenle, hleout, hvalid⟩
            · intro hcon
              exact ⟨toTrits bytes len, by simp [hcap, hout]⟩
          · intro hgt; exact absurd hgt hcap
          · intro _ hlt; exact absurd hlt hout
          · intro xs hxs
            simp [hcap, hout] at hxs
            exact hxs.symm
      | some b =>
          have hnotvalid : ¬ allBytesValid bytes := findInvalid?_some_not_valid bytes b hfind
          refine ⟨?_, ?_, ?_, ?_⟩
          · constructor
            · intro hex
              rcases hex with ⟨xs, hxs⟩
              simp [hcap, hout] at hxs
            · intro hcon
              exact absurd hcon.2.2 hnotvalid
          · intro hgt; exact absurd hgt hcap
          · intro _ hlt; exact absurd hlt hout
          · intro xs hxs
            simp [hcap, hout] at hxs

theorem unpackCanonical_refines (bytes : List Nat) (len : Nat) :
    UnpackCanonicalRefines bytes len (unpackCanonicalResult bytes len) := by
  unfold unpackCanonicalResult
  by_cases hlen : bytes.length = CorePackSpec.byteCount len
  · have hlenne : ¬ bytes.length ≠ CorePackSpec.byteCount len := by omega
    cases hfind : findInvalid? bytes with
    | some b =>
        have hnotvalid : ¬ allBytesValid bytes := findInvalid?_some_not_valid bytes b hfind
        have hcancfalse : ¬ canonicalBytes bytes len := by
          intro hcan
          exact hnotvalid hcan.2.1
        refine ⟨?_, ?_, ?_, ?_, ?_⟩
        · constructor
          · intro hex
            rcases hex with ⟨xs, hxs⟩
            simp [hlen] at hxs
          · intro hcan
            exact absurd hcan hcancfalse
        · intro xs hxs
          simp [hlen] at hxs
        · intro hne
          exact absurd hlen hne
        · intro _ b' hb'
          rw [hfind] at hb'
          simp at hb'
          subst hb'
          simp [hlen]
        · intro _ hnone
          rw [hfind] at hnone
          simp at hnone
    | none =>
        have hvalid : allBytesValid bytes := (findInvalid?_none_iff bytes).mp hfind
        by_cases hpad : paddingOKBool bytes len = true
        · have hcan : canonicalBytes bytes len := by
            refine ⟨hlen, hvalid, ?_⟩
            unfold paddingOK
            exact hpad
          refine ⟨?_, ?_, ?_, ?_, ?_⟩
          · constructor
            · intro hex
              rcases hex with ⟨xs, hxs⟩
              simp [hlen, hpad] at hxs
              exact hcan
            · intro _
              exact ⟨toTrits bytes len, by simp [hlen, hpad]⟩
          · intro xs hxs
            simp [hlen, hpad] at hxs
            exact hxs.symm
          · intro hne
            exact absurd hlen hne
          · intro _ b hb
            rw [hfind] at hb
            simp at hb
          · intro _ hnone hfalse
            rw [hfind] at hnone
            have hcontra : (true : Bool) = false := by rw [← hpad, hfalse]
            simp at hcontra
        · have hpadfalse : paddingOKBool bytes len = false := by
            cases hval : paddingOKBool bytes len <;> simp_all
          have hcancfalse : ¬ canonicalBytes bytes len := by
            intro hcan
            have hp : paddingOK bytes len := hcan.2.2
            unfold paddingOK at hp
            rw [hpadfalse] at hp
            simp at hp
          refine ⟨?_, ?_, ?_, ?_, ?_⟩
          · constructor
            · intro hex
              rcases hex with ⟨xs, hxs⟩
              simp [hlen, hpad] at hxs
            · intro hcan
              exact absurd hcan hcancfalse
          · intro xs hxs
            simp [hlen, hpad] at hxs
          · intro hne
            exact absurd hlen hne
          · intro _ b hb
            rw [hfind] at hb
            simp at hb
          · intro _ _ _
            simp [hlen, hpad]
  · have hlenne : ¬ bytes.length = CorePackSpec.byteCount len := hlen
    refine ⟨?_, ?_, ?_, ?_, ?_⟩
    · constructor
      · intro hex
        rcases hex with ⟨xs, hxs⟩
        simp [hlen] at hxs
      · intro hcan
        exact absurd hcan.1 hlenne
    · intro xs hxs
      simp [hlen] at hxs
    · intro _
      simp [hlen]
    · intro hl b hb
      exact absurd hl hlenne
    · intro hl
      exact absurd hl hlenne

theorem packed5TryNew_refines (code : Nat) :
    Packed5TryNewRefines code (packed5TryNew code) := by
  unfold packed5TryNew
  by_cases h : code < CorePackSpec.tryteStates
  · have hnot : ¬ CorePackSpec.tryteStates ≤ code := by omega
    refine ⟨?_, ?_, ?_⟩
    · constructor
      · intro hex
        rcases hex with ⟨c, hc⟩
        simp [h] at hc
        exact h
      · intro _
        exact ⟨code, by simp [h]⟩
    · intro c hc
      simp [h] at hc
      exact hc.symm
    · intro hge
      omega
  · have hge : CorePackSpec.tryteStates ≤ code := by omega
    refine ⟨?_, ?_, ?_⟩
    · constructor
      · intro hex
        rcases hex with ⟨c, hc⟩
        simp [h] at hc
      · intro hv
        exact absurd hv h
    · intro c hc
      simp [h] at hc
    · intro _
      simp [h]

theorem packed5_fromDigits_unpack (digits : List Int) (hv : validTrits digits)
    (hlen : digits.length ≤ CorePackSpec.tritsPerByte) :
    packed5Unpack (packed5FromDigits digits) =
      digits ++ List.replicate (CorePackSpec.tritsPerByte - digits.length) (-1) := by
  unfold packed5FromDigits packed5Unpack encodeChunk
  have hd : ∀ d ∈ digits.map digitOf, d < 3 := by
    intro d hdmem
    rcases List.mem_map.mp hdmem with ⟨t, _, rfl⟩
    exact TrytesRefines.digitOf_lt_three t
  have hmaplen : (digits.map digitOf).length = digits.length := by simp
  have hle : (digits.map digitOf).length ≤ CorePackSpec.tritsPerByte := by
    rw [hmaplen]
    exact hlen
  have h := TrytesRefines.decodeDigitList_encodeDigits
    (digits.map digitOf) hd CorePackSpec.tritsPerByte hle
  have hmap : (digits.map digitOf).map tritOfDigit = digits := by
    rw [List.map_map]
    simpa [Function.comp_def] using TrytesRefines.map_tritOfDigit_digitOf digits hv
  rw [h, hmaplen, hmap]

set_option maxRecDepth 4000 in
theorem packed5_encode_unpack :
    ∀ code, code < CorePackSpec.tryteStates →
      packed5FromDigits (packed5Unpack code) = code := by
  decide

theorem corePack_positive :
    packBytesModel [1, -1, 0] = [11] ∧
    unpackCanonicalResult [2] 1 = Except.ok [1] ∧
    packed5TryNew 242 = Except.ok 242 ∧
    packed5Unpack 242 = [1, 1, 1, 1, 1] := by
  refine ⟨rfl, rfl, rfl, rfl⟩

theorem corePack_negative :
    unpackCanonicalResult [3] 1 ≠ Except.ok [-1] ∧
    unpackCanonicalResult [243] 5 = Except.error (PackErr.invalidByte 243) ∧
    packed5TryNew 243 = Except.error (PackErr.invalidByte 243) ∧
    packed5VecGet (packBytesModel [1, -1, 0]) 3 3 = none := by
  refine ⟨?_, rfl, rfl, rfl⟩
  intro h
  exact nomatch h

theorem packed5Vec_concrete :
    packed5VecGet (packBytesModel [1, -1, 0]) 3 1 = some (-1) ∧
    packed5VecUnpack (packBytesModel [1, -1, 0]) 3 = [1, -1, 0] := by
  refine ⟨rfl, rfl⟩

theorem corePack_refines :
    (∀ values outCap,
      PackIntoRefines values outCap (packIntoResult values outCap)) ∧
    (∀ bytes len outCap,
      UnpackIntoRefines bytes len outCap
        (unpackIntoResult bytes len outCap)) ∧
    (∀ bytes len,
      UnpackCanonicalRefines bytes len
        (unpackCanonicalResult bytes len)) ∧
    (∀ code, Packed5TryNewRefines code (packed5TryNew code)) := by
  refine ⟨packInto_refines, unpackInto_refines,
    unpackCanonical_refines, packed5TryNew_refines⟩

-- @proof-triple positive: corePack_positive
-- @proof-triple negative: corePack_negative
-- @proof-triple hardened: corePack_refines

end CorePackRefines
end TritFormal