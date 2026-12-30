import ExtractBulkReadersConcrete
import ExtractBulkShared

namespace ExtractBulkFromReaders

open Aeneas Aeneas.Std Result ControlFlow Error
open TriPlane
open ExtractInvariants
open ExtractPackedProof
open ExtractBulkShared

def convReaderTriVec (x : extract_bulk_readers.TriVec) : HeapVec :=
  { len := x.len.val,
    ones := localWords x.ones.val,
    unknowns :=
      match x.unknowns with
      | none => none
      | some u => some (localWords u.val) }

def convReaderWordSlice (b : extract_bulk_readers.TriBit) : WordSlice :=
  { ones := fun j => b.ones.bv.getLsbD j.val,
    unknowns := fun j => b.unknowns.bv.getLsbD j.val }

def convReaderError : extract_bulk_readers.TriVecError → TriVecError
  | .WordOutOfRange word words => .wordOutOfRange word.val words.val

def convReaderWordResult :
    core.result.Result extract_bulk_readers.TriBit extract_bulk_readers.TriVecError →
      Except TriVecError WordSlice
  | .Ok b => .ok (convReaderWordSlice b)
  | .Err e => .error (convReaderError e)

def ReaderLocalInv (self : extract_bulk_readers.TriVec) : Prop :=
  self.ones.val.length = wordCount self.len.val ∧
    (match self.unknowns with
      | none => True
      | some planes => planes.val.length = self.ones.val.length) ∧
    (convReaderTriVec self).toPacked.WellFormed

theorem reader_option_as_ref_eq {T : Type _} (o : Option T) :
    extract_bulk_readers.core.option.Option.as_ref o = ok o := by
  unfold extract_bulk_readers.core.option.Option.as_ref extract_bulk_readers.optionAsRef
  rfl

theorem reader_option_map_or_none {T U F : Type _}
    (inst : core.ops.function.FnOnce F T U) (d : U) (f : F) :
    extract_bulk_readers.core.option.Option.map_or inst (none : Option T) d f = ok d := by
  unfold extract_bulk_readers.core.option.Option.map_or extract_bulk_readers.optionMapOr
  rfl

theorem reader_option_map_or_some {T U F : Type _}
    (inst : core.ops.function.FnOnce F T U) (x : T) (d : U) (f : F) :
    extract_bulk_readers.core.option.Option.map_or inst (some x) d f = inst.call_once f x := by
  unfold extract_bulk_readers.core.option.Option.map_or extract_bulk_readers.optionMapOr
  rfl

theorem reader_unwrap_or_else_ok {T E F : Type _}
    (inst : core.ops.function.FnOnce F E T) (v : T) (f : F) :
    extract_bulk_readers.core.result.Result.unwrap_or_else inst
        (core.result.Result.Ok v) f = ok v := by
  unfold extract_bulk_readers.core.result.Result.unwrap_or_else extract_bulk_readers.resultUnwrapOrElse
  rfl

theorem reader_unwrap_or_else_err {T E F : Type _}
    (inst : core.ops.function.FnOnce F E T) (e : E) (f : F) :
    extract_bulk_readers.core.result.Result.unwrap_or_else inst
        (core.result.Result.Err e) f = inst.call_once f e := by
  unfold extract_bulk_readers.core.result.Result.unwrap_or_else extract_bulk_readers.resultUnwrapOrElse
  rfl

theorem reader_word_closure_call_once_panic (e : extract_bulk_readers.TriVecError) :
    extract_bulk_readers.TriVec.word.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTriBit.call_once
        () e = fail .panic := by
  unfold extract_bulk_readers.TriVec.word.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTriBit.call_once
  simp [core.fmt.rt.Argument.new_display, core.fmt.Arguments.new]
  change Std.bind (ok ()) (fun _ : Unit => Std.bind (ok ()) (fun _ : Unit => fail .panic)) = fail .panic
  rw [Std.bind_ok, Std.bind_ok]

theorem reader_try_word_closure_call_index (word : Usize)
    (planes : alloc.vec.Vec Std.U64)
    (hbound : word.val < planes.val.length) :
    extract_bulk_readers.TriVec.try_word.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64.call_once
        word planes = ok (planes.val[word.val]'hbound) := by
  unfold extract_bulk_readers.TriVec.try_word.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64.call_once
  rw [vec_index_ok planes word hbound]

theorem reader_ones_lane_eq (self : extract_bulk_readers.TriVec)
    (htail : (convReaderTriVec self).TailZero)
    (word : Usize) (hword : word.val < self.ones.val.length)
    (j : Fin 64) :
    (self.ones.val[word.val]'hword).bv.getLsbD j.val =
      (convReaderTriVec self).toPacked.ones (word.val * 64 + j.val) := by
  let i := word.val * 64 + j.val
  have hcomm : i = 64 * word.val + j.val := by
    dsimp only [i]
    omega
  have hraw : (self.ones.val[word.val]'hword).bv.getLsbD j.val =
      (convReaderTriVec self).onesBit i := by
    unfold HeapVec.onesBit
    change _ = heapBitAt (localWords self.ones.val) i
    rw [hcomm]
    rw [heapBitAt_mul_add (localWords self.ones.val) word.val j.val
      (by simpa [localWords] using hword) j.isLt]
    simp [localWords]
  by_cases hi : i < self.len.val
  · have htp : (convReaderTriVec self).toPacked.ones i =
        (convReaderTriVec self).onesBit i := by
      simp [HeapVec.toPacked, convReaderTriVec, hi]
    rw [hraw, htp]
  · have hge : self.len.val ≤ i := Nat.le_of_not_lt hi
    have htpf : (convReaderTriVec self).toPacked.ones i = false := by
      simp [HeapVec.toPacked, convReaderTriVec, hi]
    have htailb : (convReaderTriVec self).onesBit i = false := htail.1 i hge
    rw [hraw, htpf, htailb]

theorem reader_unknown_none_lane_eq (self : extract_bulk_readers.TriVec)
    (hu : self.unknowns = none)
    (word : Usize) (j : Fin 64) :
    (0#u64).bv.getLsbD j.val =
      (convReaderTriVec self).toPacked.unknowns (word.val * 64 + j.val) := by
  let i := word.val * 64 + j.val
  have hzero : (0#u64).bv.getLsbD j.val = false := by
    change (0#64).getLsbD j.val = false
    simp
  by_cases hi : i < self.len.val
  · have htpu : (convReaderTriVec self).toPacked.unknowns i =
        (convReaderTriVec self).unknownBit i := by
      simp [HeapVec.toPacked, convReaderTriVec, hi]
    have huf : (convReaderTriVec self).unknownBit i = false := by
      unfold HeapVec.unknownBit HeapVec.optionBit
      dsimp only [convReaderTriVec]
      simp [hu]
    rw [hzero, htpu, huf]
  · have htpu : (convReaderTriVec self).toPacked.unknowns i = false := by
      simp [HeapVec.toPacked, convReaderTriVec, hi]
    rw [hzero, htpu]

theorem reader_unknown_some_lane_eq (self : extract_bulk_readers.TriVec)
    (planes : alloc.vec.Vec Std.U64) (hu : self.unknowns = some planes)
    (htail : (convReaderTriVec self).TailZero)
    (word : Usize) (hword : word.val < planes.val.length)
    (j : Fin 64) :
    (planes.val[word.val]'hword).bv.getLsbD j.val =
      (convReaderTriVec self).toPacked.unknowns (word.val * 64 + j.val) := by
  let i := word.val * 64 + j.val
  have hcomm : i = 64 * word.val + j.val := by
    dsimp only [i]
    omega
  have hraw : (planes.val[word.val]'hword).bv.getLsbD j.val =
      (convReaderTriVec self).unknownBit i := by
    unfold HeapVec.unknownBit HeapVec.optionBit
    dsimp only [convReaderTriVec]
    simp only [hu]
    change _ = heapBitAt (localWords planes.val) i
    rw [hcomm]
    rw [heapBitAt_mul_add (localWords planes.val) word.val j.val
      (by simpa [localWords] using hword) j.isLt]
    simp [localWords]
  by_cases hi : i < self.len.val
  · have htpu : (convReaderTriVec self).toPacked.unknowns i =
        (convReaderTriVec self).unknownBit i := by
      simp [HeapVec.toPacked, convReaderTriVec, hi]
    rw [hraw, htpu]
  · have hge : self.len.val ≤ i := Nat.le_of_not_lt hi
    have htpf : (convReaderTriVec self).toPacked.unknowns i = false := by
      simp [HeapVec.toPacked, convReaderTriVec, hi]
    have htailb : (convReaderTriVec self).unknownBit i = false := htail.2 i hge
    rw [hraw, htpf, htailb]

theorem reader_try_word_lt (self : extract_bulk_readers.TriVec) (word : Usize)
    (hinv : ReaderLocalInv self) (htail : (convReaderTriVec self).TailZero)
    (hword : word.val < wordCount self.len.val) :
    ∃ b : extract_bulk_readers.TriBit,
      extract_bulk_readers.TriVec.try_word self word =
        ok (core.result.Result.Ok b) ∧
      convReaderWordSlice b =
        TriPlane.wordAt (convReaderTriVec self).toPacked word.val
          (by simpa [convReaderTriVec, HeapVec.toPacked] using hword) := by
  have hword_ones : word.val < self.ones.val.length := by
    rw [hinv.1]
    exact hword
  have hcond : ¬ (word >= alloc.vec.Vec.len self.ones) := by
    simp [UScalar.le_equiv, alloc.vec.Vec.len_val, hword_ones]
  let onesW : Std.U64 := self.ones.val[word.val]'hword_ones
  cases hu : self.unknowns with
  | none =>
      let b : extract_bulk_readers.TriBit := { ones := onesW, unknowns := 0#u64 }
      have hrun : extract_bulk_readers.TriVec.try_word self word =
          ok (core.result.Result.Ok b) := by
        unfold extract_bulk_readers.TriVec.try_word
        dsimp only
        rw [if_neg hcond]
        rw [vec_index_ok self.ones word hword_ones]
        simp only [Std.bind_ok]
        rw [reader_option_as_ref_eq self.unknowns]
        simp only [Std.bind_ok]
        unfold extract_bulk_readers.core.option.Option.map_or extract_bulk_readers.optionMapOr
        simp only [hu, Std.bind_ok]
        rfl
      refine ⟨b, hrun, ?_⟩
      dsimp only [convReaderWordSlice, TriPlane.wordAt, b]
      rw [WordSlice.mk.injEq]
      constructor
      · funext j
        exact reader_ones_lane_eq self htail word hword_ones j
      · funext j
        exact reader_unknown_none_lane_eq self hu word j
  | some planes =>
      have hlp : planes.val.length = self.ones.val.length := by
        have h := hinv.2.1
        rw [hu] at h
        exact h
      have hword_planes : word.val < planes.val.length := by
        rw [hlp]
        exact hword_ones
      let planeW : Std.U64 := planes.val[word.val]'hword_planes
      let b : extract_bulk_readers.TriBit := { ones := onesW, unknowns := planeW }
      have hcall := reader_try_word_closure_call_index word planes hword_planes
      have hrun : extract_bulk_readers.TriVec.try_word self word =
          ok (core.result.Result.Ok b) := by
        unfold extract_bulk_readers.TriVec.try_word
        dsimp only
        rw [if_neg hcond]
        rw [vec_index_ok self.ones word hword_ones]
        simp only [Std.bind_ok]
        rw [reader_option_as_ref_eq self.unknowns]
        simp only [Std.bind_ok]
        unfold extract_bulk_readers.core.option.Option.map_or extract_bulk_readers.optionMapOr
        simp only [hu]
        change (do
          let i2 ←
            extract_bulk_readers.TriVec.try_word.closure.Insts.CoreOpsFunctionFnOnceTupleShared1VecU64U64.call_once
              word planes
          ok (core.result.Result.Ok
            { ones := onesW, unknowns := i2 })) =
          ok (core.result.Result.Ok b)
        rw [hcall]
        simp only [Std.bind_ok]
        rfl
      refine ⟨b, hrun, ?_⟩
      dsimp only [convReaderWordSlice, TriPlane.wordAt, b]
      rw [WordSlice.mk.injEq]
      constructor
      · funext j
        exact reader_ones_lane_eq self htail word hword_ones j
      · funext j
        exact reader_unknown_some_lane_eq self planes hu htail word hword_planes j

theorem reader_try_word_ge_err (self : extract_bulk_readers.TriVec) (word : Usize)
    (hinv : ReaderLocalInv self)
    (hge : wordCount self.len.val ≤ word.val) :
    extract_bulk_readers.TriVec.try_word self word =
      ok (core.result.Result.Err
        (extract_bulk_readers.TriVecError.WordOutOfRange word
          (alloc.vec.Vec.len self.ones))) := by
  have hgeones : self.ones.val.length ≤ word.val := by
    rw [hinv.1]
    exact hge
  have hcond : word >= alloc.vec.Vec.len self.ones := by
    simp [UScalar.le_equiv, alloc.vec.Vec.len_val, hgeones]
  unfold extract_bulk_readers.TriVec.try_word
  dsimp only
  rw [if_pos hcond]

theorem reader_try_word_refines (self : extract_bulk_readers.TriVec) (word : Usize)
    (hinv : ReaderLocalInv self) (htail : (convReaderTriVec self).TailZero) :
    ∃ out : core.result.Result extract_bulk_readers.TriBit extract_bulk_readers.TriVecError,
      extract_bulk_readers.TriVec.try_word self word = ok out ∧
      convReaderWordResult out = tryWord (convReaderTriVec self).toPacked word.val := by
  by_cases hlt : word.val < wordCount self.len.val
  · obtain ⟨b, hrun, hconv⟩ := reader_try_word_lt self word hinv htail hlt
    refine ⟨core.result.Result.Ok b, hrun, ?_⟩
    dsimp only [convReaderWordResult]
    have hltp : word.val < wordCount (convReaderTriVec self).toPacked.len := by
      simpa [convReaderTriVec, HeapVec.toPacked_len] using hlt
    rw [tryWord_ok _ _ hltp]
    exact congrArg (fun s : WordSlice => Except.ok s) hconv
  · have hge : wordCount self.len.val ≤ word.val := by omega
    refine ⟨core.result.Result.Err
      (extract_bulk_readers.TriVecError.WordOutOfRange word
        (alloc.vec.Vec.len self.ones)),
      reader_try_word_ge_err self word hinv hge, ?_⟩
    dsimp only [convReaderWordResult]
    have hgep : wordCount (convReaderTriVec self).toPacked.len ≤ word.val := by
      simpa [convReaderTriVec, HeapVec.toPacked_len] using hge
    rw [tryWord_out_of_range _ _ hgep]
    dsimp only [convReaderError]
    change Except.error (TriVecError.wordOutOfRange word.val self.ones.val.length) =
      Except.error (TriVecError.wordOutOfRange word.val
        (wordCount (convReaderTriVec self).toPacked.len))
    rw [hinv.1]
    rfl

theorem reader_word_lt (self : extract_bulk_readers.TriVec) (word : Usize)
    (hinv : ReaderLocalInv self) (htail : (convReaderTriVec self).TailZero)
    (hword : word.val < wordCount self.len.val) :
    ∃ b : extract_bulk_readers.TriBit,
      extract_bulk_readers.TriVec.word self word = ok b ∧
      convReaderWordSlice b =
        TriPlane.wordAt (convReaderTriVec self).toPacked word.val
          (by simpa [convReaderTriVec, HeapVec.toPacked] using hword) := by
  obtain ⟨b, htry, hconv⟩ := reader_try_word_lt self word hinv htail hword
  refine ⟨b, ?_, hconv⟩
  unfold extract_bulk_readers.TriVec.word
  rw [htry]
  simp only [Std.bind_ok]
  rw [reader_unwrap_or_else_ok]

theorem reader_word_ge_panic (self : extract_bulk_readers.TriVec) (word : Usize)
    (hinv : ReaderLocalInv self) (hge : wordCount self.len.val ≤ word.val) :
    extract_bulk_readers.TriVec.word self word = fail .panic := by
  have htry := reader_try_word_ge_err self word hinv hge
  unfold extract_bulk_readers.TriVec.word
  rw [htry]
  simp only [Std.bind_ok]
  rw [reader_unwrap_or_else_err]
  change extract_bulk_readers.TriVec.word.closure.Insts.CoreOpsFunctionFnOnceTupleTriVecErrorTriBit.call_once
      () (extract_bulk_readers.TriVecError.WordOutOfRange word
        (alloc.vec.Vec.len self.ones)) = fail .panic
  rw [reader_word_closure_call_once_panic]

theorem reader_ones_refines (self : extract_bulk_readers.TriVec) :
    ∃ s : Slice Std.U64,
      extract_bulk_readers.TriVec.impl.ones self = ok s ∧
      (convReaderTriVec self).ones = localWords s.val := by
  refine ⟨alloc.vec.Vec.deref self.ones, ?_, ?_⟩
  · unfold extract_bulk_readers.TriVec.impl.ones
    rfl
  · simp [convReaderTriVec, localWords, alloc.vec.Vec.deref]

theorem reader_unknowns_refines (self : extract_bulk_readers.TriVec) :
    ∃ o : Option (Slice Std.U64),
      extract_bulk_readers.TriVec.impl.unknowns self = ok o ∧
      (convReaderTriVec self).unknowns =
        (match o with
          | none => none
          | some s => some (localWords s.val)) := by
  cases hu : self.unknowns with
  | none =>
      refine ⟨none, ?_, ?_⟩
      · unfold extract_bulk_readers.TriVec.impl.unknowns
        simp [hu]
      · simp [convReaderTriVec, hu]
  | some planes =>
      refine ⟨some (alloc.vec.Vec.deref planes), ?_, ?_⟩
      · unfold extract_bulk_readers.TriVec.impl.unknowns
        simp only [hu]
        unfold extract_bulk_readers.alloc.vec.Vec.as_slice
        simp only [Std.bind_ok]
      · simp [convReaderTriVec, hu, localWords, alloc.vec.Vec.deref]

end ExtractBulkFromReaders
