import ExtractPackedRealConcrete
import ExtractPackedProof

namespace ExtractPackedRealProof

open Aeneas Aeneas.Std Result ControlFlow Error

def toLocal (x : extract_packed.trit_core.bulk.TriVec) : extract_local.TriVec :=
  { len := x.len, ones := x.ones, unknowns := x.unknowns }

theorem TriVec_ones_eq (x : extract_packed.trit_core.bulk.TriVec) :
    extract_packed.trit_core.bulk.TriVec.impl.ones x =
      extract_local.TriVec.impl.ones (toLocal x) := by
  unfold extract_packed.trit_core.bulk.TriVec.impl.ones
  unfold extract_local.TriVec.impl.ones
  rfl

theorem TriVec_unknowns_eq (x : extract_packed.trit_core.bulk.TriVec) :
    extract_packed.trit_core.bulk.TriVec.impl.unknowns x =
      extract_local.TriVec.impl.unknowns (toLocal x) := by
  unfold extract_packed.trit_core.bulk.TriVec.impl.unknowns
  unfold extract_local.TriVec.impl.unknowns
  unfold extract_packed.core.option.Option.as_deref
  unfold extract_local.core.option.Option.as_deref
  simp [toLocal]

theorem ODD_eq : extract_packed.ODD = extract_local.ODD := by
  unfold extract_packed.ODD extract_local.ODD
  rfl

theorem carry_word_eq (a b : Std.U64) :
    extract_packed.carry_word a b = extract_local.carry_word a b := by
  unfold extract_packed.carry_word extract_local.carry_word
  rw [ODD_eq]

theorem closure_eq (c : extract_packed.packed.closure) (s : Slice Std.U64) :
    extract_packed.packed.closure.Insts.CoreOpsFunctionFnOnceTupleShared1SliceU64U64.call_once c s =
    extract_local.packed.closure.Insts.CoreOpsFunctionFnOnceTupleShared1SliceU64U64.call_once c s := by
  unfold extract_packed.packed.closure.Insts.CoreOpsFunctionFnOnceTupleShared1SliceU64U64.call_once
  unfold extract_local.packed.closure.Insts.CoreOpsFunctionFnOnceTupleShared1SliceU64U64.call_once
  rfl

theorem loop_body_eq
    (b : Option (Slice Std.U64))
    (iter : core.iter.adapters.enumerate.Enumerate (core.slice.iter.Iter Std.U64))
    (acc : Std.Usize) :
    extract_packed.packed_loop.body b iter acc = extract_local.packed_loop.body b iter acc := by
  unfold extract_packed.packed_loop.body extract_local.packed_loop.body
  unfold extract_packed.core.option.Option.map_or extract_packed.core.num.U64.count_ones
  simp only [carry_word_eq, closure_eq]
  rfl

theorem loop_eq
    (iter : core.iter.adapters.enumerate.Enumerate (core.slice.iter.Iter Std.U64))
    (b : Option (Slice Std.U64)) (acc : Std.Usize) :
    extract_packed.packed_loop iter b acc = extract_local.packed_loop iter b acc := by
  unfold extract_packed.packed_loop extract_local.packed_loop
  simp only [loop_body_eq]

theorem packed_eq (x : extract_packed.trit_core.bulk.TriVec) :
    extract_packed.packed x = extract_local.packed (toLocal x) := by
  unfold extract_packed.packed extract_local.packed
  rw [TriVec_unknowns_eq x, TriVec_ones_eq x]
  simp only [toLocal, loop_eq]

theorem entry_eq (x : extract_packed.trit_core.bulk.TriVec) :
    extract_packed.entry x = extract_local.packed (toLocal x) := by
  unfold extract_packed.entry
  exact packed_eq x

theorem unknowns_slice_eq (x : extract_packed.trit_core.bulk.TriVec) :
    extract_packed.trit_core.bulk.TriVec.impl.unknowns x =
      ok (ExtractPackedProof.unknownsSlice (toLocal x)) := by
  rw [TriVec_unknowns_eq]
  exact ExtractPackedProof.TriVec_unknowns_eq (toLocal x)

theorem ones_slice_eq (x : extract_packed.trit_core.bulk.TriVec) :
    extract_packed.trit_core.bulk.TriVec.impl.ones x =
      ok (alloc.vec.Vec.deref (toLocal x).ones) := by
  rw [TriVec_ones_eq]
  exact ExtractPackedProof.TriVec_ones_eq (toLocal x)

theorem entry_correct (x : extract_packed.trit_core.bulk.TriVec)
    (hlen : match ExtractPackedProof.unknownsSlice (toLocal x) with
      | none => True
      | some bs => bs.val.length = (alloc.vec.Vec.deref (toLocal x).ones).val.length)
    (hdisj : ∀ i (hi : i < (alloc.vec.Vec.deref (toLocal x).ones).val.length),
      ((alloc.vec.Vec.deref (toLocal x).ones).val[i] &&&
        ExtractPackedProof.wordAt (ExtractPackedProof.unknownsSlice (toLocal x)) i) = 0#u64) :
    ∃ r : Usize,
      extract_packed.entry x = ok r ∧
      r.val = ExtractPackedProof.packedFold (alloc.vec.Vec.deref (toLocal x).ones)
        (ExtractPackedProof.unknownsSlice (toLocal x)) 0 0 := by
  obtain ⟨r, hrun, hval⟩ := ExtractPackedProof.packed_correct (toLocal x) hlen hdisj
  refine ⟨r, ?_, hval⟩
  rw [entry_eq]
  exact hrun

end ExtractPackedRealProof
