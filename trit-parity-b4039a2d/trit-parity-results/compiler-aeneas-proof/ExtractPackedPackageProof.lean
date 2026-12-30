import ExtractPackedPackageConcrete

namespace ExtractPackedPackageProof

open Aeneas Aeneas.Std Result ControlFlow Error

theorem ODD_eq : extract_packed.ODD = extract_local.ODD := by
  unfold extract_packed.ODD extract_local.ODD
  rfl

theorem carry_word_eq (a b : Std.U64) :
    extract_packed.carry_word a b = extract_local.carry_word a b := by
  unfold extract_packed.carry_word extract_local.carry_word
  rw [ODD_eq]

theorem carry_word_correct (a b : Std.U64) (hdisj : (a &&& b) = 0#u64) :
    ∃ (q : Std.U64) (carry : Bool),
      extract_packed.carry_word a b = ok (q, carry) ∧
      (extract_local.popcount64 q + (if carry then 1 else 0) + 2) % 3 =
        (extract_local.popcount64 a + 2 * extract_local.popcount64 b) % 3 := by
  rw [carry_word_eq]
  exact ExtractLocalProof.carry_word_correct a b hdisj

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

theorem packed_eq (x : extract_local.TriVec) :
    extract_packed.packed x = extract_local.packed x := by
  unfold extract_packed.packed extract_local.packed
  unfold extract_packed.trit_core.bulk.TriVec.unknowns extract_packed.trit_core.bulk.TriVec.ones
  simp only [loop_eq]

theorem entry_eq (x : extract_local.TriVec) :
    extract_packed.entry x = extract_local.packed x := by
  unfold extract_packed.entry
  exact packed_eq x

theorem entry_correct (x : extract_local.TriVec)
    (hlen : match ExtractPackedProof.unknownsSlice x with
      | none => True
      | some bs => bs.val.length = (alloc.vec.Vec.deref x.ones).val.length)
    (hdisj : ∀ i (hi : i < (alloc.vec.Vec.deref x.ones).val.length),
      ((alloc.vec.Vec.deref x.ones).val[i] &&&
        ExtractPackedProof.wordAt (ExtractPackedProof.unknownsSlice x) i) = 0#u64) :
    ∃ r : Usize,
      extract_packed.entry x = ok r ∧
      r.val = ExtractPackedProof.packedFold (alloc.vec.Vec.deref x.ones)
        (ExtractPackedProof.unknownsSlice x) 0 0 := by
  obtain ⟨r, hrun, hval⟩ := ExtractPackedProof.packed_correct x hlen hdisj
  refine ⟨r, ?_, hval⟩
  rw [entry_eq]
  exact hrun

end ExtractPackedPackageProof
