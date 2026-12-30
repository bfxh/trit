import ExtractBulkAssignAnd
import ExtractBulkAssignOr

namespace ExtractBulkFromAssign

open Aeneas Aeneas.Std Result ControlFlow Error
open TriPlane
open ExtractInvariants
open ExtractBulkProof
open ExtractBulkFromBools
open ExtractPackedProof
open ExtractBulkShared

theorem assign_both_binary_cont {α : Type _}
    (self other : extract_bulk_assign.TriVec)
    (k : extract_bulk_assign.TriVec → Bool → Result α) :
    (do
      let b := core.option.Option.is_none self.unknowns
      let (other1, both_binary) ←
        if b
        then
          let both_binary1 := core.option.Option.is_none other.unknowns
          ok (other, both_binary1)
        else ok (other, false)
      k other1 both_binary) =
    k other (decide (self.unknowns = none ∧ other.unknowns = none)) := by
  cases self.unknowns <;> cases other.unknowns <;> simp [core.option.Option.is_none]

theorem and_assign_refines_eq (self other : extract_bulk_assign.TriVec)
    (alg : extract_bulk_assign.Algebra)
    (hs : AssignLocalInv self) (ho : AssignLocalInv other)
    (hlen : self.len.val = other.len.val) :
    ∃ self1 : extract_bulk_assign.TriVec,
      extract_bulk_assign.TriVec.and_assign self other alg =
        ok (core.result.Result.Ok (), self1) ∧
      convAssignTriVec self1 =
        HeapVec.andAssign (convAssignTriVec self) (convAssignTriVec other)
          (convAssignAlgebra alg) (by simpa [convAssignTriVec] using hlen) ∧
      mutAndAssign (convAssignTriVec other) (convAssignAlgebra alg)
          (convAssignTriVec self) =
        MutOutcome.ok (convAssignTriVec self1) := by
  obtain ⟨z, hlast, hzbv⟩ := assign_last_mask_refines self.len
  have hmax : self.ones.val.length ≤ Usize.max := self.ones.property
  have hpre0 := andOnesPrefix_zero self other alg
    (convAssignTriVec self) (convAssignTriVec other)
  unfold extract_bulk_assign.TriVec.and_assign
  rw [check_shape_ok self other hlen]
  simp only [Std.bind_ok]
  rw [branch_ok ()]
  simp only [Std.bind_ok]
  rw [hlast]
  simp only [Std.bind_ok]
  rw [assign_both_binary_cont self other]
  by_cases hboth : self.unknowns = none ∧ other.unknowns = none
  · rcases hboth with ⟨hna, hnb⟩
    have hbdec : decide (self.unknowns = none ∧ other.unknowns = none) = true :=
      decide_eq_true ⟨hna, hnb⟩
    rw [hbdec]
    rw [if_pos rfl]
    simp only [Std.bind_ok]
    obtain ⟨v', hloop, hv'len, hv'words⟩ :=
      and_loop_correct_none self other alg z hs ho hlen hzbv
        self.ones.val.length 0
        { start := 0#usize, «end» := alloc.vec.Vec.len self.ones } self.ones
        (by omega) (by simp)
        (by rfl)
        (by simp)
        hpre0
    rw [hloop]
    simp only [Std.bind_ok]
    let self1 : extract_bulk_assign.TriVec :=
      { self with ones := v', unknowns := none }
    have hselflen : (convAssignTriVec self).ones.length =
        self.ones.val.length := by
      simp [convAssignTriVec, localWords]
    have hv'len' : v'.val.length = (convAssignTriVec self).ones.length := by
      rw [hselflen]; exact hv'len
    have hv'words' : ∀ j, wordBv? v'.val j =
        if j < (convAssignTriVec self).ones.length then
          some (andOnesOut alg (convAssignTriVec self) (convAssignTriVec other) j)
        else none := by
      intro j
      rw [hselflen]
      exact hv'words j
    have hlocalV : localWords v'.val =
        List.ofFn (fun w : Fin (convAssignTriVec self).ones.length =>
          andOnesOut alg (convAssignTriVec self) (convAssignTriVec other) w.1) :=
      localWords_eq_ofFn_of_wordBv? v'.val (convAssignTriVec self).ones.length
        (andOnesOut alg (convAssignTriVec self) (convAssignTriVec other))
        hv'len' hv'words'
    have hna_conv : (convAssignTriVec self).unknowns = none := by
      simp [convAssignTriVec, hna]
    have hnb_conv : (convAssignTriVec other).unknowns = none := by
      simp [convAssignTriVec, hnb]
    have hconvlen : (convAssignTriVec self).len = (convAssignTriVec other).len := by
      simpa [convAssignTriVec] using hlen
    have hbinwords : localWords v'.val =
        List.ofFn (fun w : Fin (convAssignTriVec self).ones.length =>
          HeapVec.binaryAndWord (convAssignTriVec self) (convAssignTriVec other) w.1) := by
      rw [hlocalV]
      apply List.ext_getElem
      · simp
      · intro i h1 h2
        simp only [List.getElem_ofFn]
        rw [andOnesOut_binary alg _ _ hna_conv hnb_conv]
    have hconv_main : convAssignTriVec self1 =
        HeapVec.andAssign (convAssignTriVec self) (convAssignTriVec other)
          (convAssignAlgebra alg) hconvlen := by
      rw [HeapVec.andAssign_binary _ _ _ hconvlen hna_conv hnb_conv]
      simp only [convAssignTriVec, self1, HeapVec.andAssignBinary, hbinwords]
    refine ⟨self1, rfl, ?_, ?_⟩
    · simpa using hconv_main
    · rw [mutAndAssign_ok _ _ _ hconvlen]
      rw [hconv_main]
  · have hbdecf : decide (self.unknowns = none ∧ other.unknowns = none) = false :=
      decide_eq_false hboth
    rw [hbdecf]
    rw [if_neg (by decide : ¬ ((false : Bool) = true))]
    simp only [Std.bind_ok]
    let capVec : alloc.vec.Vec Std.U64 :=
      alloc.vec.Vec.with_capacity Std.U64 (alloc.vec.Vec.len self.ones)
    have hcapval : capVec.val = [] := with_capacity_val Std.U64 _
    obtain ⟨v', planes', hloop, hv'len, hv'words, hp'len, hp'words⟩ :=
      and_loop_correct_some self other alg z hs ho hlen hzbv
        self.ones.val.length 0
        { start := 0#usize, «end» := alloc.vec.Vec.len self.ones } self.ones capVec
        (by omega) (by simp)
        (by rfl)
        (by simp)
        hpre0
        (andUnknownPrefix_zero alg (convAssignTriVec self) (convAssignTriVec other)
          capVec hcapval)
    rw [hloop]
    simp only [Std.bind_ok]
    let base : extract_bulk_assign.TriVec := { self with ones := v' }
    obtain ⟨self1, hrep, hconvrep⟩ := replace_unknowns_model base planes'
    have hselflen : (convAssignTriVec self).ones.length =
        self.ones.val.length := by
      simp [convAssignTriVec, localWords]
    have hv'len' : v'.val.length = (convAssignTriVec self).ones.length := by
      rw [hselflen]; exact hv'len
    have hv'words' : ∀ j, wordBv? v'.val j =
        if j < (convAssignTriVec self).ones.length then
          some (andOnesOut alg (convAssignTriVec self) (convAssignTriVec other) j)
        else none := by
      intro j
      rw [hselflen]
      exact hv'words j
    have hlocalV : localWords v'.val =
        List.ofFn (fun w : Fin (convAssignTriVec self).ones.length =>
          andOnesOut alg (convAssignTriVec self) (convAssignTriVec other) w.1) :=
      localWords_eq_ofFn_of_wordBv? v'.val (convAssignTriVec self).ones.length
        (andOnesOut alg (convAssignTriVec self) (convAssignTriVec other))
        hv'len' hv'words'
    have hplaneslen : planes'.val.length = (convAssignTriVec self).ones.length := by
      rw [hp'len, hselflen]
    have hplaneswords : ∀ j, wordBv? planes'.val j =
        if j < (convAssignTriVec self).ones.length then
          some (andUnknownOut alg (convAssignTriVec self) (convAssignTriVec other) j)
        else none := by
      intro j
      rw [hselflen]
      exact hp'words j
    have hlocalP : localWords planes'.val =
        List.ofFn (fun w : Fin (convAssignTriVec self).ones.length =>
          andUnknownOut alg (convAssignTriVec self) (convAssignTriVec other) w.1) :=
      localWords_eq_ofFn_of_wordBv? planes'.val (convAssignTriVec self).ones.length
        (andUnknownOut alg (convAssignTriVec self) (convAssignTriVec other))
        hplaneslen hplaneswords
    have hconvlen : (convAssignTriVec self).len = (convAssignTriVec other).len := by
      simpa [convAssignTriVec] using hlen
    have hnot_both_conv : ¬ ((convAssignTriVec self).unknowns = none ∧
        (convAssignTriVec other).unknowns = none) := by
      intro hc
      apply hboth
      cases hs_u : self.unknowns <;> cases ho_u : other.unknowns <;>
        simp [convAssignTriVec, hs_u, ho_u] at hc ⊢
    have hconv_eq : convAssignTriVec self1 =
        HeapVec.andAssign (convAssignTriVec self) (convAssignTriVec other)
          (convAssignAlgebra alg) hconvlen := by
      rw [hconvrep]
      have hleft :
          ({ convAssignTriVec base with
              unknowns := HeapVec.replaceUnknowns (some (localWords planes'.val)) } : HeapVec) =
          { len := (convAssignTriVec self).len,
            ones := localWords v'.val,
            unknowns := HeapVec.replaceUnknowns (some (localWords planes'.val)) } := by
        simp [convAssignTriVec, base]
      rw [hleft]
      cases alg with
      | Kleene =>
          simp only [convAssignAlgebra]
          rw [HeapVec.andAssign_Kleene_of_not_both _ _ _ hnot_both_conv]
          simp only [convAssignAlgebra, HeapVec.andAssignK, HeapVec.withNormUnknowns,
            hlocalV, hlocalP, andOnesOut, andUnknownOut]
      | Lukasiewicz =>
          simp only [convAssignAlgebra]
          rw [HeapVec.andAssign_Lukasiewicz_of_not_both _ _ _ hnot_both_conv]
          simp only [convAssignAlgebra, HeapVec.andAssignK, HeapVec.withNormUnknowns,
            hlocalV, hlocalP, andOnesOut, andUnknownOut]
      | Bochvar =>
          simp only [convAssignAlgebra]
          rw [HeapVec.andAssign_Bochvar_of_not_both _ _ _ hnot_both_conv]
          simp only [convAssignAlgebra, HeapVec.andAssignB, HeapVec.withNormUnknowns,
            hlocalV, hlocalP, andOnesOut, andUnknownOut]
    refine ⟨self1, ?_, ?_, ?_⟩
    · change (do
        let s1 ← ({ len := self.len, ones := v', unknowns := self.unknowns } :
          extract_bulk_assign.TriVec).replace_unknowns planes'
        ok (core.result.Result.Ok (), s1)) =
        ok (core.result.Result.Ok (), self1)
      have hrep' : ({ len := self.len, ones := v', unknowns := self.unknowns } :
          extract_bulk_assign.TriVec).replace_unknowns planes' = ok self1 := by
        simpa [base] using hrep
      rw [hrep']
      simp only [Std.bind_ok]
    · simpa using hconv_eq
    · rw [mutAndAssign_ok _ _ _ hconvlen]
      rw [hconv_eq]


theorem and_assign_shape_error (self other : extract_bulk_assign.TriVec)
    (alg : extract_bulk_assign.Algebra)
    (hne : self.len.val ≠ other.len.val) :
    ∃ e : extract_bulk_assign.ShapeError,
      extract_bulk_assign.TriVec.and_assign self other alg =
        ok (core.result.Result.Err e, self) ∧
      convAssignShapeError e =
        ({ left := self.len.val, right := other.len.val } : TriPlane.ShapeError) ∧
      mutAndAssign (convAssignTriVec other) (convAssignAlgebra alg)
          (convAssignTriVec self) =
        MutOutcome.fail (convAssignTriVec self) := by
  unfold extract_bulk_assign.TriVec.and_assign
  rw [check_shape_err self other hne]
  simp only [Std.bind_ok]
  rw [branch_err]
  simp only [Std.bind_ok]
  rw [from_residual_err]
  simp only [Std.bind_ok]
  let e : extract_bulk_assign.ShapeError :=
    { left := self.len, right := other.len }
  refine ⟨e, rfl, ?_, ?_⟩
  · rfl
  · have hneconv : (convAssignTriVec self).len ≠ (convAssignTriVec other).len := by
      simpa [convAssignTriVec] using hne
    exact mutAndAssign_fail _ _ _ hneconv

theorem or_assign_refines_eq (self other : extract_bulk_assign.TriVec)
    (alg : extract_bulk_assign.Algebra)
    (hs : AssignLocalInv self) (ho : AssignLocalInv other)
    (hlen : self.len.val = other.len.val) :
    ∃ self1 : extract_bulk_assign.TriVec,
      extract_bulk_assign.TriVec.or_assign self other alg =
        ok (core.result.Result.Ok (), self1) ∧
      convAssignTriVec self1 =
        HeapVec.orAssign (convAssignTriVec self) (convAssignTriVec other)
          (convAssignAlgebra alg) (by simpa [convAssignTriVec] using hlen) ∧
      mutOrAssign (convAssignTriVec other) (convAssignAlgebra alg)
          (convAssignTriVec self) =
        MutOutcome.ok (convAssignTriVec self1) := by
  obtain ⟨z, hlast, hzbv⟩ := assign_last_mask_refines self.len
  have hmax : self.ones.val.length ≤ Usize.max := self.ones.property
  have hpre0 := orOnesPrefix_zero self other alg
    (convAssignTriVec self) (convAssignTriVec other)
  unfold extract_bulk_assign.TriVec.or_assign
  rw [check_shape_ok self other hlen]
  simp only [Std.bind_ok]
  rw [branch_ok ()]
  simp only [Std.bind_ok]
  rw [hlast]
  simp only [Std.bind_ok]
  rw [assign_both_binary_cont self other]
  by_cases hboth : self.unknowns = none ∧ other.unknowns = none
  · rcases hboth with ⟨hna, hnb⟩
    have hbdec : decide (self.unknowns = none ∧ other.unknowns = none) = true :=
      decide_eq_true ⟨hna, hnb⟩
    rw [hbdec]
    rw [if_pos rfl]
    simp only [Std.bind_ok]
    obtain ⟨v', hloop, hv'len, hv'words⟩ :=
      or_loop_correct_none self other alg z hs ho hlen hzbv
        self.ones.val.length 0
        { start := 0#usize, «end» := alloc.vec.Vec.len self.ones } self.ones
        (by omega) (by simp)
        (by rfl)
        (by simp)
        hpre0
    rw [hloop]
    simp only [Std.bind_ok]
    let self1 : extract_bulk_assign.TriVec :=
      { self with ones := v', unknowns := none }
    have hselflen : (convAssignTriVec self).ones.length =
        self.ones.val.length := by
      simp [convAssignTriVec, localWords]
    have hv'len' : v'.val.length = (convAssignTriVec self).ones.length := by
      rw [hselflen]; exact hv'len
    have hv'words' : ∀ j, wordBv? v'.val j =
        if j < (convAssignTriVec self).ones.length then
          some (orOnesOut alg (convAssignTriVec self) (convAssignTriVec other) j)
        else none := by
      intro j
      rw [hselflen]
      exact hv'words j
    have hlocalV : localWords v'.val =
        List.ofFn (fun w : Fin (convAssignTriVec self).ones.length =>
          orOnesOut alg (convAssignTriVec self) (convAssignTriVec other) w.1) :=
      localWords_eq_ofFn_of_wordBv? v'.val (convAssignTriVec self).ones.length
        (orOnesOut alg (convAssignTriVec self) (convAssignTriVec other))
        hv'len' hv'words'
    have hna_conv : (convAssignTriVec self).unknowns = none := by
      simp [convAssignTriVec, hna]
    have hnb_conv : (convAssignTriVec other).unknowns = none := by
      simp [convAssignTriVec, hnb]
    have hconvlen : (convAssignTriVec self).len = (convAssignTriVec other).len := by
      simpa [convAssignTriVec] using hlen
    have hbinwords : localWords v'.val =
        List.ofFn (fun w : Fin (convAssignTriVec self).ones.length =>
          HeapVec.binaryOrWord (convAssignTriVec self) (convAssignTriVec other) w.1) := by
      rw [hlocalV]
      apply List.ext_getElem
      · simp
      · intro i h1 h2
        simp only [List.getElem_ofFn]
        rw [orOnesOut_binary alg _ _ hna_conv hnb_conv]
    have hconv_main : convAssignTriVec self1 =
        HeapVec.orAssign (convAssignTriVec self) (convAssignTriVec other)
          (convAssignAlgebra alg) hconvlen := by
      rw [HeapVec.orAssign_binary _ _ _ hconvlen hna_conv hnb_conv]
      simp only [convAssignTriVec, self1, HeapVec.orAssignBinary, hbinwords]
    refine ⟨self1, rfl, ?_, ?_⟩
    · simpa using hconv_main
    · rw [mutOrAssign_ok _ _ _ hconvlen]
      rw [hconv_main]
  · have hbdecf : decide (self.unknowns = none ∧ other.unknowns = none) = false :=
      decide_eq_false hboth
    rw [hbdecf]
    rw [if_neg (by decide : ¬ ((false : Bool) = true))]
    simp only [Std.bind_ok]
    let capVec : alloc.vec.Vec Std.U64 :=
      alloc.vec.Vec.with_capacity Std.U64 (alloc.vec.Vec.len self.ones)
    have hcapval : capVec.val = [] := with_capacity_val Std.U64 _
    obtain ⟨v', planes', hloop, hv'len, hv'words, hp'len, hp'words⟩ :=
      or_loop_correct_some self other alg z hs ho hlen hzbv
        self.ones.val.length 0
        { start := 0#usize, «end» := alloc.vec.Vec.len self.ones } self.ones capVec
        (by omega) (by simp)
        (by rfl)
        (by simp)
        hpre0
        (orUnknownPrefix_zero alg (convAssignTriVec self) (convAssignTriVec other)
          capVec hcapval)
    rw [hloop]
    simp only [Std.bind_ok]
    let base : extract_bulk_assign.TriVec := { self with ones := v' }
    obtain ⟨self1, hrep, hconvrep⟩ := replace_unknowns_model base planes'
    have hselflen : (convAssignTriVec self).ones.length =
        self.ones.val.length := by
      simp [convAssignTriVec, localWords]
    have hv'len' : v'.val.length = (convAssignTriVec self).ones.length := by
      rw [hselflen]; exact hv'len
    have hv'words' : ∀ j, wordBv? v'.val j =
        if j < (convAssignTriVec self).ones.length then
          some (orOnesOut alg (convAssignTriVec self) (convAssignTriVec other) j)
        else none := by
      intro j
      rw [hselflen]
      exact hv'words j
    have hlocalV : localWords v'.val =
        List.ofFn (fun w : Fin (convAssignTriVec self).ones.length =>
          orOnesOut alg (convAssignTriVec self) (convAssignTriVec other) w.1) :=
      localWords_eq_ofFn_of_wordBv? v'.val (convAssignTriVec self).ones.length
        (orOnesOut alg (convAssignTriVec self) (convAssignTriVec other))
        hv'len' hv'words'
    have hplaneslen : planes'.val.length = (convAssignTriVec self).ones.length := by
      rw [hp'len, hselflen]
    have hplaneswords : ∀ j, wordBv? planes'.val j =
        if j < (convAssignTriVec self).ones.length then
          some (orUnknownOut alg (convAssignTriVec self) (convAssignTriVec other) j)
        else none := by
      intro j
      rw [hselflen]
      exact hp'words j
    have hlocalP : localWords planes'.val =
        List.ofFn (fun w : Fin (convAssignTriVec self).ones.length =>
          orUnknownOut alg (convAssignTriVec self) (convAssignTriVec other) w.1) :=
      localWords_eq_ofFn_of_wordBv? planes'.val (convAssignTriVec self).ones.length
        (orUnknownOut alg (convAssignTriVec self) (convAssignTriVec other))
        hplaneslen hplaneswords
    have hconvlen : (convAssignTriVec self).len = (convAssignTriVec other).len := by
      simpa [convAssignTriVec] using hlen
    have hnot_both_conv : ¬ ((convAssignTriVec self).unknowns = none ∧
        (convAssignTriVec other).unknowns = none) := by
      intro hc
      apply hboth
      cases hs_u : self.unknowns <;> cases ho_u : other.unknowns <;>
        simp [convAssignTriVec, hs_u, ho_u] at hc ⊢
    have hconv_eq : convAssignTriVec self1 =
        HeapVec.orAssign (convAssignTriVec self) (convAssignTriVec other)
          (convAssignAlgebra alg) hconvlen := by
      rw [hconvrep]
      have hleft :
          ({ convAssignTriVec base with
              unknowns := HeapVec.replaceUnknowns (some (localWords planes'.val)) } : HeapVec) =
          { len := (convAssignTriVec self).len,
            ones := localWords v'.val,
            unknowns := HeapVec.replaceUnknowns (some (localWords planes'.val)) } := by
        simp [convAssignTriVec, base]
      rw [hleft]
      cases alg with
      | Kleene =>
          simp only [convAssignAlgebra]
          rw [HeapVec.orAssign_Kleene_of_not_both _ _ _ hnot_both_conv]
          simp only [convAssignAlgebra, HeapVec.orAssignK, HeapVec.withNormUnknowns,
            hlocalV, hlocalP, orOnesOut, orUnknownOut]
      | Lukasiewicz =>
          simp only [convAssignAlgebra]
          rw [HeapVec.orAssign_Lukasiewicz_of_not_both _ _ _ hnot_both_conv]
          simp only [convAssignAlgebra, HeapVec.orAssignK, HeapVec.withNormUnknowns,
            hlocalV, hlocalP, orOnesOut, orUnknownOut]
      | Bochvar =>
          simp only [convAssignAlgebra]
          rw [HeapVec.orAssign_Bochvar_of_not_both _ _ _ hnot_both_conv]
          simp only [convAssignAlgebra, HeapVec.orAssignB, HeapVec.withNormUnknowns,
            hlocalV, hlocalP, orOnesOut, orUnknownOut]
    refine ⟨self1, ?_, ?_, ?_⟩
    · change (do
        let s1 ← ({ len := self.len, ones := v', unknowns := self.unknowns } :
          extract_bulk_assign.TriVec).replace_unknowns planes'
        ok (core.result.Result.Ok (), s1)) =
        ok (core.result.Result.Ok (), self1)
      have hrep' : ({ len := self.len, ones := v', unknowns := self.unknowns } :
          extract_bulk_assign.TriVec).replace_unknowns planes' = ok self1 := by
        simpa [base] using hrep
      rw [hrep']
      simp only [Std.bind_ok]
    · simpa using hconv_eq
    · rw [mutOrAssign_ok _ _ _ hconvlen]
      rw [hconv_eq]


theorem or_assign_shape_error (self other : extract_bulk_assign.TriVec)
    (alg : extract_bulk_assign.Algebra)
    (hne : self.len.val ≠ other.len.val) :
    ∃ e : extract_bulk_assign.ShapeError,
      extract_bulk_assign.TriVec.or_assign self other alg =
        ok (core.result.Result.Err e, self) ∧
      convAssignShapeError e =
        ({ left := self.len.val, right := other.len.val } : TriPlane.ShapeError) ∧
      mutOrAssign (convAssignTriVec other) (convAssignAlgebra alg)
          (convAssignTriVec self) =
        MutOutcome.fail (convAssignTriVec self) := by
  unfold extract_bulk_assign.TriVec.or_assign
  rw [check_shape_err self other hne]
  simp only [Std.bind_ok]
  rw [branch_err]
  simp only [Std.bind_ok]
  rw [from_residual_err]
  simp only [Std.bind_ok]
  let e : extract_bulk_assign.ShapeError :=
    { left := self.len, right := other.len }
  refine ⟨e, rfl, ?_, ?_⟩
  · rfl
  · have hneconv : (convAssignTriVec self).len ≠ (convAssignTriVec other).len := by
      simpa [convAssignTriVec] using hne
    exact mutOrAssign_fail _ _ _ hneconv

end ExtractBulkFromAssign
