import MirAllocStdBookA

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

def stdSProgAlloc (ss : StdChain.SState) (sz al : Nat) : StdChain.SState :=
  match StdChain.sevalFn StdChain.stdOsConfig2 StdChain.S_PROG 64 0 ss [StdChain.SVal.prod [StdChain.SVal.u sz, StdChain.SVal.u al]] with
  | StdChain.SOutcome.ok _ s_fin => s_fin
  | _ => ss

def stdSProgDealloc (ss : StdChain.SState) (p sz al : Nat) : StdChain.SState :=
  match StdChain.sevalFn StdChain.stdOsConfig2 StdChain.S_PROG 64 1 ss [StdChain.SVal.ptr p, StdChain.SVal.prod [StdChain.SVal.u sz, StdChain.SVal.u al]] with
  | StdChain.SOutcome.ok _ s_fin => s_fin
  | _ => ss

theorem listAppendLeftCancel {α : Type} (xs bs cs : List α) (h : xs ++ bs = xs ++ cs) : bs = cs := by
  induction xs with
  | nil => simpa using h
  | cons a t ih =>
      apply ih
      simp only [List.cons_append, List.cons.injEq] at h
      exact h.2

theorem ffiBook_pair_cons_eq (fid : Nat) (vals : List StdChain.SVal) (rest : List (Nat × List StdChain.SVal)) (s s' : StdChain.SState) :
    FfiBook ((fid, vals) :: rest) s s' =
      ∃ s_mid s_next, SBookEq s s_mid ∧ FfiBookStep fid vals s_mid s_next ∧ FfiBook rest s_next s' := rfl

theorem stdSProgAlloc_book (ss : StdChain.SState) (sz al : Nat) :
    (stdSProgAlloc ss sz al).live = (alignUp ss.nextPtr al, sz) :: ss.live ∧
    (stdSProgAlloc ss sz al).nextPtr = alignUp ss.nextPtr al + sz ∧
    (stdSProgAlloc ss sz al).allocLog = ss.allocLog ++ [(alignUp ss.nextPtr al, sz)] ∧
    (stdSProgAlloc ss sz al).freeLog = ss.freeLog ∧
    (stdSProgAlloc ss sz al).calls = ss.calls ++ [(7, []), (10, [StdChain.SVal.u sz, StdChain.SVal.u al])] := by
  have hsh : ∀ (s_in : StdChain.SState), ∃ s_out, StdChain.stdOsConfig2.ffi 7 [] s_in = StdChain.SFFIRes.cRet (StdChain.SVal.u 1) s_out ∧ s_out.mem = s_in.mem ∧ s_out.nextH = s_in.nextH ∧ s_out.calls = s_in.calls :=
    fun s_in => ⟨s_in, rfl, rfl, rfl, rfl⟩
  have ha : ∀ (s_in : StdChain.SState), ∃ (b : Nat) (s_out : StdChain.SState), StdChain.stdOsConfig2.ffi 10 [StdChain.SVal.u sz, StdChain.SVal.u al] s_in = StdChain.SFFIRes.cRet (StdChain.SVal.ptr b) s_out :=
    fun s_in => ⟨_, _, rfl⟩
  obtain ⟨b0, s_fin0, hchain, hcalls0⟩ := StdChain.alloc_ex_std_chain StdChain.stdOsConfig2 ss sz al hsh ha
  have hrun := hchain 64 (by omega)
  have halloc_eq : stdSProgAlloc ss sz al = s_fin0 := by
    unfold stdSProgAlloc
    rw [hrun]
  obtain ⟨L, hcL, hbL⟩ := sevalFn_book_trace 64 0 StdChain.SFN_0 ss [StdChain.SVal.prod [StdChain.SVal.u sz, StdChain.SVal.u al]] (StdChain.SVal.ptr b0) s_fin0 (by rfl) hrun
  have hL_eq : L = [(7, []), (10, [StdChain.SVal.u sz, StdChain.SVal.u al])] := by
    apply listAppendLeftCancel ss.calls
    rw [← hcL, hcalls0]
  subst L
  simp only [FfiBookStep, ffiBook_pair_cons_eq, ffiBook_nil_eq] at hbL
  obtain ⟨s_m1, s_n1, hsm1, ⟨rv1, sa1, hffi1, hbs1⟩, s_m2, s_n2, hsm2, ⟨rv2, sa2, hffi2, hbs2⟩, hnil2⟩ := hbL
  have h7red : StdChain.stdOsFFI2 7 [] s_m1 = StdChain.SFFIRes.cRet (StdChain.SVal.u 1) s_m1 := rfl
  rw [h7red] at hffi1
  simp only [StdChain.SFFIRes.cRet.injEq] at hffi1
  obtain ⟨-, hsa1⟩ := hffi1
  subst sa1
  have h10red : StdChain.stdOsFFI2 10 [StdChain.SVal.u sz, StdChain.SVal.u al] s_m2 =
      StdChain.SFFIRes.cRet (StdChain.SVal.ptr (alignUp s_m2.nextPtr al))
        { s_m2 with live := (alignUp s_m2.nextPtr al, sz) :: s_m2.live, mem := StdChain.sWriteWords s_m2.mem (alignUp s_m2.nextPtr al) (sz / 8) StdChain.sModelZeroWord, nextPtr := alignUp s_m2.nextPtr al + sz, allocLog := s_m2.allocLog ++ [(alignUp s_m2.nextPtr al, sz)] } := rfl
  rw [h10red] at hffi2
  simp only [StdChain.SFFIRes.cRet.injEq, StdChain.SVal.ptr.injEq] at hffi2
  obtain ⟨-, hsa2⟩ := hffi2
  subst sa2
  have hb_ss_m2 : SBookEq ss s_m2 := sBookEq_trans (sBookEq_trans hsm1 hbs1) hsm2
  have hfin_b : SBookEq { s_m2 with live := (alignUp s_m2.nextPtr al, sz) :: s_m2.live, mem := StdChain.sWriteWords s_m2.mem (alignUp s_m2.nextPtr al) (sz / 8) StdChain.sModelZeroWord, nextPtr := alignUp s_m2.nextPtr al + sz, allocLog := s_m2.allocLog ++ [(alignUp s_m2.nextPtr al, sz)] } s_fin0 :=
    sBookEq_trans hbs2 hnil2
  rw [halloc_eq]
  refine ⟨?_, ?_, ?_, ?_, hcalls0⟩
  · rw [← hfin_b.1]
    show (alignUp s_m2.nextPtr al, sz) :: s_m2.live = _
    rw [← hb_ss_m2.1, ← hb_ss_m2.2.1]
  · rw [← hfin_b.2.1]
    show alignUp s_m2.nextPtr al + sz = _
    rw [← hb_ss_m2.2.1]
  · rw [← hfin_b.2.2.1]
    show s_m2.allocLog ++ [(alignUp s_m2.nextPtr al, sz)] = _
    rw [← hb_ss_m2.2.2.1, ← hb_ss_m2.2.1]
  · rw [← hfin_b.2.2.2]
    show s_m2.freeLog = _
    exact hb_ss_m2.2.2.2.symm

theorem stdSProgDealloc_book (ss : StdChain.SState) (p sz al : Nat) :
    (stdSProgDealloc ss p sz al).nextPtr = ss.nextPtr ∧
    (stdSProgDealloc ss p sz al).allocLog = ss.allocLog ∧
    (stdSProgDealloc ss p sz al).calls = ss.calls ++ [(20, [StdChain.SVal.ptr p, StdChain.SVal.u sz, StdChain.SVal.u al])] ∧
    (sz = 0 → (stdSProgDealloc ss p sz al).live = ss.live ∧ (stdSProgDealloc ss p sz al).freeLog = ss.freeLog) ∧
    (sz ≠ 0 → (stdSProgDealloc ss p sz al).live = ss.live.filter (fun q => !(q.1 == p)) ∧ (stdSProgDealloc ss p sz al).freeLog = ss.freeLog ++ [(p, sz)]) := by
  have hfd : ∀ (s_in : StdChain.SState), ∃ s_out, StdChain.stdOsConfig2.ffi 20 [StdChain.SVal.ptr p, StdChain.SVal.u sz, StdChain.SVal.u al] s_in = StdChain.SFFIRes.cRet (StdChain.SVal.prod []) s_out := by
    intro s_in
    by_cases hsz : sz = 0
    · exact ⟨s_in, by simp [StdChain.stdOsConfig2, StdChain.stdOsFFI2, hsz]⟩
    · exact ⟨{ s_in with live := s_in.live.filter (fun q => !(q.1 == p)), mem := StdChain.sWriteWords s_in.mem p (sz / 8) StdChain.sModelZeroWord, freeLog := s_in.freeLog ++ [(p, sz)] }, by simp [StdChain.stdOsConfig2, StdChain.stdOsFFI2, hsz]⟩
  obtain ⟨s_fin0, hchain, hcalls0⟩ := StdChain.dealloc_std_chain StdChain.stdOsConfig2 ss p sz al hfd
  have hrun := hchain 64 (by omega)
  have hde_eq : stdSProgDealloc ss p sz al = s_fin0 := by
    unfold stdSProgDealloc
    rw [hrun]
  obtain ⟨L, hcL, hbL⟩ := sevalFn_book_trace 64 1 StdChain.SFN_1 ss [StdChain.SVal.ptr p, StdChain.SVal.prod [StdChain.SVal.u sz, StdChain.SVal.u al]] (StdChain.SVal.prod []) s_fin0 (by rfl) hrun
  have hL_eq : L = [(20, [StdChain.SVal.ptr p, StdChain.SVal.u sz, StdChain.SVal.u al])] := by
    apply listAppendLeftCancel ss.calls
    rw [← hcL, hcalls0]
  subst L
  simp only [FfiBookStep, ffiBook_pair_cons_eq, ffiBook_nil_eq] at hbL
  obtain ⟨s_m1, s_n1, hsm1, ⟨rv1, sa1, hffi1, hbs1⟩, hnil1⟩ := hbL
  by_cases hsz : sz = 0
  · have h20red : StdChain.stdOsFFI2 20 [StdChain.SVal.ptr p, StdChain.SVal.u sz, StdChain.SVal.u al] s_m1 = StdChain.SFFIRes.cRet (StdChain.SVal.prod []) s_m1 := by
      simp [StdChain.stdOsFFI2, hsz]
    rw [h20red] at hffi1
    simp only [StdChain.SFFIRes.cRet.injEq] at hffi1
    obtain ⟨-, hsa1⟩ := hffi1
    subst sa1
    have hfin_b : SBookEq s_m1 s_fin0 := sBookEq_trans hbs1 hnil1
    have hb_ss_m1 : SBookEq ss s_m1 := hsm1
    rw [hde_eq]
    refine ⟨?_, ?_, hcalls0, ?_, ?_⟩
    · exact hfin_b.2.1.symm.trans hb_ss_m1.2.1.symm
    · exact hfin_b.2.2.1.symm.trans hb_ss_m1.2.2.1.symm
    · intro _
      exact ⟨hfin_b.1.symm.trans hb_ss_m1.1.symm, hfin_b.2.2.2.symm.trans hb_ss_m1.2.2.2.symm⟩
    · intro hne
      exact absurd hsz hne
  · have h20red : StdChain.stdOsFFI2 20 [StdChain.SVal.ptr p, StdChain.SVal.u sz, StdChain.SVal.u al] s_m1 =
        StdChain.SFFIRes.cRet (StdChain.SVal.prod [])
          { s_m1 with live := s_m1.live.filter (fun q => !(q.1 == p)), mem := StdChain.sWriteWords s_m1.mem p (sz / 8) StdChain.sModelZeroWord, freeLog := s_m1.freeLog ++ [(p, sz)] } := by
      simp [StdChain.stdOsFFI2, hsz]
    rw [h20red] at hffi1
    simp only [StdChain.SFFIRes.cRet.injEq] at hffi1
    obtain ⟨-, hsa1⟩ := hffi1
    subst sa1
    have hfin_b : SBookEq { s_m1 with live := s_m1.live.filter (fun q => !(q.1 == p)), mem := StdChain.sWriteWords s_m1.mem p (sz / 8) StdChain.sModelZeroWord, freeLog := s_m1.freeLog ++ [(p, sz)] } s_fin0 :=
      sBookEq_trans hbs1 hnil1
    have hb_ss_m1 : SBookEq ss s_m1 := hsm1
    rw [hde_eq]
    refine ⟨?_, ?_, hcalls0, ?_, ?_⟩
    · exact hfin_b.2.1.symm.trans hb_ss_m1.2.1.symm
    · exact hfin_b.2.2.1.symm.trans hb_ss_m1.2.2.1.symm
    · intro h0
      exact absurd h0 hsz
    · intro _
      refine ⟨?_, ?_⟩
      · rw [← hfin_b.1]
        show s_m1.live.filter (fun q => !(q.1 == p)) = _
        rw [← hb_ss_m1.1]
      · rw [← hfin_b.2.2.2]
        show s_m1.freeLog ++ [(p, sz)] = _
        rw [← hb_ss_m1.2.2.2]

end MirAlloc
