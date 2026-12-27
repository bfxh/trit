/-
trit-formal / BulkQueryRefines.lean

**`TriVec` 查询/相等接口的端到端 refinement 定理链**（对应
`crates/trit-core/src/bulk.rs` 的 `to_bools` / `count_unknowns` / `PartialEq`）：

```
HeapVec（Vec<u64> ones / Option<Vec<u64>> unknowns）
  ── toPacked ──▶ Packed（位平面语义）
  ── TriPlaneBool / TriPlaneWordCount / 字级相等模型 ──▶ 隔离规格
```

`BulkQueryRefines.query_refines` 在规范化前提 `Canonical` 下同时给出：

- `to_bools`：`(h.toPacked).toBools` 满足 `ToBoolsRefines`（`some ↔ 二值`、
  长度与逐位取值）；
- `count_unknowns`：`h.countUnknowns` 满足 `CountUnknownsRefines`（逐字
  `countOnes` 求和等于有效位未知数）；
- `PartialEq`：字级比较模型 `heapEq` 满足 `EqRefines`（按三值语义相等，
  与 `unknowns = none` / 全零 `some` 的表示差异无关）。

边界：用不可变 `WordVec` 代替 `Vec<u64>`，不建模 `&mut self`、容量 / 扩容、
`last_mask` 原地写回与 `u64` 的 `count_ones` intrinsic；Rust 侧 `PartialEq`
对等长向量不会越界，模型对越界字按 0 读取只用于证明辅助。`TailZero` 作为
显式前提承接规范化向量的尾部清零。
-/
import TritFormal.Spec.BulkQuerySpec
import TritFormal.TriPlaneBool
import TritFormal.TriPlaneHeapCount

namespace TritFormal
namespace BulkQueryRefines

open TriPlane
open TriPlane.HeapVec
open BulkQuerySpec

/-- 未知平面的第 `w` 个字；`none` 按全零处理（对应 Rust 的 `map_or(0, ...)`）。 -/
def unknownWordAt (h : HeapVec) (w : Nat) : Word64 :=
  match h.unknowns with
  | none => 0
  | some p => heapWordAt p w

/-- `PartialEq` 的字级比较模型：先比长度，再逐字比较两条平面（`none` 视为 0）。 -/
def heapEq (a b : HeapVec) : Bool :=
  if a.len = b.len then
    (List.range a.ones.length).all (fun w =>
      (heapWordAt a.ones w == heapWordAt b.ones w) &&
      (unknownWordAt a w == unknownWordAt b w))
  else false

theorem heapBitAt_eq_word (p : WordVec) (w j : Nat) (hj : j < 64) :
    heapBitAt p (64 * w + j) = (heapWordAt p w).getLsbD j := by
  unfold heapBitAt heapWordAt
  rw [Nat.mul_add_div (by decide : 0 < 64) w j, Nat.div_eq_of_lt hj,
    Nat.mul_add_mod 64 w j, Nat.mod_eq_of_lt hj, Nat.add_zero]
  cases p[w]? <;> simp

theorem unknownBit_mul_add (h : HeapVec) (w j : Nat) (hj : j < 64) :
    h.unknownBit (64 * w + j) = (unknownWordAt h w).getLsbD j := by
  unfold HeapVec.unknownBit HeapVec.optionBit unknownWordAt
  cases hp : h.unknowns with
  | none => simp
  | some p => simp [heapBitAt_eq_word p w j hj]

theorem onesBit_mul_add (h : HeapVec) (w j : Nat) (hj : j < 64) :
    h.onesBit (64 * w + j) = (heapWordAt h.ones w).getLsbD j :=
  heapBitAt_eq_word h.ones w j hj

theorem get_eq_unknown_iff (h : HeapVec) (i : Nat) :
    h.get i = .Unknown ↔ h.unknownBit i = true := by
  cases hu : h.unknownBit i <;> cases ho : h.onesBit i <;>
    simp [HeapVec.get, hu, ho]

theorem toPacked_isBinary_iff (h : HeapVec) :
    (h.toPacked).isBinary ↔ IsBinary h := by
  constructor
  · intro hbin i hi hunk
    have hz : h.unknownBit i = false := by
      have h := hbin i
      simpa [HeapVec.toPacked, hi] using h
    cases ho : h.onesBit i <;> simp [HeapVec.get, hz, ho] at hunk
  · intro hbin i
    by_cases hi : i < h.len
    · cases hu : h.unknownBit i with
      | false => simp [HeapVec.toPacked, hi, hu]
      | true => exact absurd ((get_eq_unknown_iff h i).mpr hu) (hbin i hi)
    · simp [HeapVec.toPacked, hi]

theorem toBools_refines (input : HeapVec) (_hc : Canonical input) :
    ToBoolsRefines input input.toPacked.toBools := by
  refine ⟨?_, ?_, ?_⟩
  · rw [Packed.toBools_isSome_iff]
    exact toPacked_isBinary_iff input
  · intro bs hbs
    have hsome : (input.toPacked.toBools).isSome = true := by simp [hbs]
    have hbinProp : Packed.isBinary input.toPacked :=
      (Packed.toBools_isSome_iff input.toPacked).mp (by simpa [Option.isSome] using hsome)
    have hbinB : Packed.isBinaryB input.toPacked = true :=
      (Packed.isBinaryB_iff input.toPacked).mpr hbinProp
    have hsomeEq : input.toPacked.toBools = some (Packed.boolList input.toPacked) :=
      Packed.toBools_some input.toPacked hbinB
    have hlist : bs = Packed.boolList input.toPacked := by
      injection hbs.symm.trans hsomeEq
    rw [hlist]
    simp [Packed.boolList, HeapVec.toPacked_len]
  · intro bs hbs i hi
    have hsome : (input.toPacked.toBools).isSome = true := by simp [hbs]
    have hbinProp : Packed.isBinary input.toPacked :=
      (Packed.toBools_isSome_iff input.toPacked).mp (by simpa [Option.isSome] using hsome)
    have hbinB : Packed.isBinaryB input.toPacked = true :=
      (Packed.isBinaryB_iff input.toPacked).mpr hbinProp
    have hsomeEq : input.toPacked.toBools = some (Packed.boolList input.toPacked) :=
      Packed.toBools_some input.toPacked hbinB
    have hlist : bs = Packed.boolList input.toPacked := by
      injection hbs.symm.trans hsomeEq
    rw [hlist]
    have hi' : i < (input.toPacked).len := by simpa [HeapVec.toPacked_len] using hi
    rw [Packed.boolList_getD input.toPacked i hi']
    rw [HeapVec.toPacked_get input i hi]

theorem countUnknowns_refines (input : HeapVec) (hc : Canonical input) :
    CountUnknownsRefines input input.countUnknowns := by
  unfold CountUnknownsRefines
  rw [← HeapVec.countUnknowns_toPacked input hc.1 hc.2.2]
  unfold Packed.countUnknowns
  apply List.countP_congr
  intro i hi
  have hlt : i < input.len := List.mem_range.mp hi
  simp [HeapVec.toPacked, hlt]

/-- 规范化前提下，单个有效位的 `get` 相等推出两条平面的位均相等。 -/
theorem bits_eq_of_get_eq (a b : HeapVec) (ha : Canonical a) (hb : Canonical b)
    (i : Nat) (hia : i < a.len) (hib : i < b.len) (hget : a.get i = b.get i) :
    a.onesBit i = b.onesBit i ∧ a.unknownBit i = b.unknownBit i := by
  have da : (a.onesBit i && a.unknownBit i) = false := by
    have h := ha.2.1 i
    simpa [HeapVec.toPacked, hia, HeapVec.onesBit, HeapVec.unknownBit] using h
  have db : (b.onesBit i && b.unknownBit i) = false := by
    have h := hb.2.1 i
    simpa [HeapVec.toPacked, hib, HeapVec.onesBit, HeapVec.unknownBit] using h
  cases hao : a.onesBit i <;> cases hau : a.unknownBit i <;>
    cases hbo : b.onesBit i <;> cases hbu : b.unknownBit i <;>
    simp [HeapVec.get, hao, hau, hbo, hbu] at hget da db ⊢

theorem heapEq_true_iff (a b : HeapVec) (ha : Canonical a) (hb : Canonical b) :
    heapEq a b = true ↔ SameValue a b := by
  unfold heapEq
  by_cases hlen : a.len = b.len
  · simp only [hlen, ite_true]
    have hwords : a.ones.length = b.ones.length := by
      rw [ha.1.1, hb.1.1, hlen]
    constructor
    · intro hall
      refine ⟨hlen, ?_⟩
      intro i hi
      have hwlt : i / 64 < a.ones.length := by
        rw [ha.1.1]
        have hilt : i < wordCount a.len * 64 :=
          Nat.lt_of_lt_of_le hi (HeapVec.len_le_wordCount_mul_64 a.len)
        exact (Nat.div_lt_iff_lt_mul (by decide : 0 < 64)).mpr hilt
      have hwltb : i / 64 < b.ones.length := by omega
      have hmem : i / 64 ∈ List.range a.ones.length := by
        simpa [List.mem_range] using hwlt
      have hpair := (List.all_eq_true.mp hall) (i / 64) hmem
      simp only [Bool.and_eq_true, beq_iff_eq] at hpair
      have hones_word : heapWordAt a.ones (i / 64) = heapWordAt b.ones (i / 64) := hpair.1
      have hunk_word : unknownWordAt a (i / 64) = unknownWordAt b (i / 64) := hpair.2
      have hwA : heapWordAt a.ones (i / 64) = a.ones[i / 64] :=
        heapWordAt_of_lt a.ones (i / 64) hwlt
      have hwB : heapWordAt b.ones (i / 64) = b.ones[i / 64] :=
        heapWordAt_of_lt b.ones (i / 64) hwltb
      rw [hwA, hwB] at hones_word
      have hjlt : i % 64 < 64 := Nat.mod_lt _ (by decide)
      have hdiv : 64 * (i / 64) + i % 64 = i := by omega
      have h_ones_eq : a.onesBit i = b.onesBit i := by
        calc
          a.onesBit i = heapBitAt a.ones (64 * (i / 64) + i % 64) := by
            simp [HeapVec.onesBit, hdiv]
          _ = (heapWordAt a.ones (i / 64)).getLsbD (i % 64) :=
            heapBitAt_eq_word a.ones (i / 64) (i % 64) hjlt
          _ = a.ones[i / 64].getLsbD (i % 64) := by rw [hwA]
          _ = b.ones[i / 64].getLsbD (i % 64) := by rw [hones_word]
          _ = (heapWordAt b.ones (i / 64)).getLsbD (i % 64) := by rw [hwB]
          _ = heapBitAt b.ones (64 * (i / 64) + i % 64) :=
            (heapBitAt_eq_word b.ones (i / 64) (i % 64) hjlt).symm
          _ = b.onesBit i := by simp [HeapVec.onesBit, hdiv]
      have h_unk_eq : a.unknownBit i = b.unknownBit i := by
        have hunkA : a.unknownBit i = (unknownWordAt a (i / 64)).getLsbD (i % 64) := by
          have h := unknownBit_mul_add a (i / 64) (i % 64) hjlt
          rwa [hdiv] at h
        have hunkB : b.unknownBit i = (unknownWordAt b (i / 64)).getLsbD (i % 64) := by
          have h := unknownBit_mul_add b (i / 64) (i % 64) hjlt
          rwa [hdiv] at h
        rw [hunkA, hunkB, hunk_word]
      unfold HeapVec.get
      rw [h_unk_eq, h_ones_eq]
    · intro hsame
      apply List.all_eq_true.mpr
      intro w hwmem
      rw [Bool.and_eq_true]
      constructor
      · apply beq_iff_eq.mpr
        apply BitVec.eq_of_getLsbD_eq
        intro j hj
        have hjlt : j < 64 := hj
        by_cases hilt : 64 * w + j < a.len
        · have hiltb : 64 * w + j < b.len := by simpa [hlen] using hilt
          have hbits := bits_eq_of_get_eq a b ha hb (64 * w + j) hilt hiltb
            (hsame.2 (64 * w + j) hilt)
          calc
            (heapWordAt a.ones w).getLsbD j = heapBitAt a.ones (64 * w + j) :=
              (heapBitAt_eq_word a.ones w j hjlt).symm
            _ = heapBitAt b.ones (64 * w + j) := by
              simpa [HeapVec.onesBit] using hbits.1
            _ = (heapWordAt b.ones w).getLsbD j := heapBitAt_eq_word b.ones w j hjlt
        · have hge : a.len ≤ 64 * w + j := Nat.le_of_not_lt hilt
          have hgeB : b.len ≤ 64 * w + j := by simpa [← hlen] using hge
          have hza : heapBitAt a.ones (64 * w + j) = false := by
            simpa [HeapVec.onesBit] using ha.2.2.1 (64 * w + j) hge
          have hzb : heapBitAt b.ones (64 * w + j) = false := by
            simpa [HeapVec.onesBit] using hb.2.2.1 (64 * w + j) hgeB
          rw [← heapBitAt_eq_word a.ones w j hjlt,
            ← heapBitAt_eq_word b.ones w j hjlt]
          rw [hza, hzb]
      · apply beq_iff_eq.mpr
        apply BitVec.eq_of_getLsbD_eq
        intro j hj
        have hjlt : j < 64 := hj
        by_cases hilt : 64 * w + j < a.len
        · have hiltb : 64 * w + j < b.len := by simpa [hlen] using hilt
          have hbits := bits_eq_of_get_eq a b ha hb (64 * w + j) hilt hiltb
            (hsame.2 (64 * w + j) hilt)
          have h_unk := hbits.2
          rw [unknownBit_mul_add a w j hjlt, unknownBit_mul_add b w j hjlt] at h_unk
          exact h_unk
        · have hge : a.len ≤ 64 * w + j := Nat.le_of_not_lt hilt
          have hgeB : b.len ≤ 64 * w + j := by simpa [← hlen] using hge
          have hza : a.unknownBit (64 * w + j) = false := ha.2.2.2 (64 * w + j) hge
          have hzb : b.unknownBit (64 * w + j) = false := hb.2.2.2 (64 * w + j) hgeB
          rw [← unknownBit_mul_add a w j hjlt, ← unknownBit_mul_add b w j hjlt]
          rw [hza, hzb]
  · simp only [hlen, ite_false]
    constructor
    · intro h
      simp at h
    · intro hsame
      exact absurd hsame.1 hlen

theorem query_refines (input other : HeapVec) (hi : Canonical input) (ho : Canonical other) :
    ToBoolsRefines input input.toPacked.toBools ∧
      CountUnknownsRefines input input.countUnknowns ∧
      EqRefines input other (heapEq input other) :=
  ⟨toBools_refines input hi, countUnknowns_refines input hi,
    heapEq_true_iff input other hi ho⟩

/-- 正例锚点：单字全 `True` 的二值向量可解包。 -/
theorem query_positive_example :
    (HeapVec.mk 1 [1#64] none).toPacked.toBools = some [true] := by
  decide

/-- 反例锚点：未知位与二值假在语义上不同。 -/
theorem query_negative_unknown_ne_false :
    (HeapVec.mk 1 [0#64] (some [1#64])).get 0 ≠
      (HeapVec.mk 1 [0#64] none).get 0 := by
  decide

end BulkQueryRefines
end TritFormal

-- @proof-triple positive: query_positive_example
-- @proof-triple negative: query_negative_unknown_ne_false
-- @proof-triple hardened: query_refines