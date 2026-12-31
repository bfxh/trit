import MirAllocReplSegs

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

theorem HeapInv.with_mem (h : HeapInv s) (m : List (Nat × MVal)) : HeapInv { s with mem := m } :=
  ⟨h.next_lo, h.live_pos_bounds, h.live_disj, h.alog_pos_bounds, h.alog_disj⟩

theorem DropSum.of_stmts (s1 s2 : MState) (ex bb : List Nat)
    (hinv2 : HeapInv s2) (hnext : s2.nextPtr = s1.nextPtr) (halog : s2.allocLog = s1.allocLog)
    (hflog : s2.freeLog = s1.freeLog) (hlive : s2.live = s1.live)
    (hmem : ∀ a, a ∉ ex → lookupL s2.mem a = lookupL s1.mem a) :
    DropSum s1 s2 [] ex bb := by
  refine ⟨hinv2, hnext, halog, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · simp [hflog]
  · intro q hq; simp at hq
  · intro q hq; simp at hq
  · intro p
    rw [hlive]
    simp
  · intro a ha _
    exact hmem a ha
  · (rw [hlive] <;> exact List.Sublist.refl _)
  · simp

theorem DropSum.weaken_ex (hds : DropSum s sd fr ex1 bb) (ex2 : List Nat)
    (hsub : ∀ a, a ∈ ex1 → a ∈ ex2) : DropSum s sd fr ex2 bb := by
  refine ⟨hds.hinv, hds.next_eq, hds.alog_eq, hds.flog_eq, hds.freed_sub, hds.freed_mem_bad, hds.live_iff, ?_, hds.live_sub, hds.fl_keys_nodup⟩
  intro a ha hwords
  exact hds.frame a (fun h1 => ha (hsub a h1)) hwords

theorem DropSum.trans_bb (h1 : DropSum s1 s2 fr1 ex bb1) (h2 : DropSum s2 s3 fr2 ex bb2) :
    DropSum s1 s3 (fr1 ++ fr2) ex (bb1 ++ bb2) := by
  refine ⟨h2.hinv, h2.next_eq.trans h1.next_eq, h2.alog_eq.trans h1.alog_eq, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
  · rw [h2.flog_eq, h1.flog_eq, List.append_assoc]
  · intro q hq
    rcases List.mem_append.mp hq with hq1 | hq2
    · exact h1.freed_sub q hq1
    · exact ((h1.live_iff q).mp (h2.freed_sub q hq2)).1
  · intro q hq
    rcases List.mem_append.mp hq with hq1 | hq2
    · exact List.mem_append_left _ (h1.freed_mem_bad q hq1)
    · exact List.mem_append_right _ (h2.freed_mem_bad q hq2)
  · intro p
    rw [h2.live_iff p, h1.live_iff p]
    constructor
    · intro h
      obtain ⟨⟨hp1, hc1⟩, hc2⟩ := h
      refine ⟨hp1, ?_⟩
      intro q hq
      rcases List.mem_append.mp hq with hm1 | hm2
      · exact hc1 q hm1
      · exact hc2 q hm2
    · intro h
      obtain ⟨hp1, hcall⟩ := h
      refine ⟨⟨hp1, fun q hqm => hcall q (List.mem_append_left _ hqm)⟩, ?_⟩
      intro q hqm
      exact hcall q (List.mem_append_right _ hqm)
  · intro a ha hwords
    have ew2 : ∀ b sz, (b, sz) ∈ fr2 → ∀ i, i < sz / 8 → a ≠ b + 8 * i :=
      fun b sz hb i hi => hwords b sz (List.mem_append_right _ hb) i hi
    have ew1 : ∀ b sz, (b, sz) ∈ fr1 → ∀ i, i < sz / 8 → a ≠ b + 8 * i :=
      fun b sz hb i hi => hwords b sz (List.mem_append_left _ hb) i hi
    exact (h2.frame a ha ew2).trans (h1.frame a ha ew1)
  · exact h2.live_sub.trans h1.live_sub
  · rw [List.map_append, List.nodup_append]
    refine ⟨h1.fl_keys_nodup, h2.fl_keys_nodup, ?_⟩
    intro a ha b hb hab
    obtain ⟨q1, hq1, rfl⟩ := List.mem_map.mp ha
    obtain ⟨q2, hq2, rfl⟩ := List.mem_map.mp hb
    have hq2_s2 := h2.freed_sub q2 hq2
    have hne := ((h1.live_iff q2).mp hq2_s2).2 q1 hq1
    exact hne hab.symm

theorem localDrop_pres_TSELF (hds : DropSum s sd fr [] bb) (hinvS : HeapInv s)
    (uBase : Nat) (hb_eq : ∀ b, b ∈ bb → b = uBase) (hu_ne : uBase ≠ T_SELF) :
    lookupL sd.mem T_SELF = lookupL s.mem T_SELF := by
  apply hds.frame T_SELF (by simp)
  intro b sz hb j hj
  have hmem_s := hds.freed_sub (b, sz) hb
  have hbds : HEAP_MIN_ADDR ≤ b := (hinvS.live_pos_bounds (b, sz) hmem_s).2.1
  have hbad := hds.freed_mem_bad (b, sz) hb
  have hbeq := hb_eq b hbad
  have hcmin := cHEAP_MIN
  have hct := cT_SELF
  omega

def ReplPostZero (s sFin : MState) (expHdr : MVal) (bbAll : List Nat) : Prop :=
  HeapInv sFin ∧
  lookupL sFin.mem T_SELF = expHdr ∧
  sFin.nextPtr = s.nextPtr ∧
  sFin.allocLog = s.allocLog ∧
  (∀ p, p ∈ sFin.live → p ∈ s.live) ∧
  (∀ p, p ∈ s.live → p.1 ∉ bbAll → p ∈ sFin.live) ∧
  (∀ a, a ≠ T_SELF → (∀ q : Nat × Nat, q ∈ s.live → q.1 ∈ bbAll → ∀ i, i < q.2 / 8 → a ≠ q.1 + 8 * i) →
      lookupL sFin.mem a = lookupL s.mem a) ∧
  (∀ p, p ∈ sFin.freeLog → p ∈ s.freeLog ∨ (p ∈ s.live ∧ p.1 ∈ bbAll)) ∧
  (∃ fr : List (Nat × Nat), DropSum s sFin fr [T_SELF] bbAll)

def ReplPostNz (s sFin : MState) (expHdr : MVal) (bbAll : List Nat) (uBase nWords : Nat) : Prop :=
  HeapInv sFin ∧
  lookupL sFin.mem T_SELF = expHdr ∧
  sFin.nextPtr = s.nextPtr ∧
  sFin.allocLog = s.allocLog ∧
  (∀ p, p ∈ sFin.live → p ∈ s.live) ∧
  (∀ p, p ∈ s.live → p.1 ∉ bbAll → p ∈ sFin.live) ∧
  (∀ a, a ≠ T_SELF → (∀ q : Nat × Nat, q ∈ s.live → q.1 ∈ bbAll → ∀ i, i < q.2 / 8 → a ≠ q.1 + 8 * i) →
      lookupL sFin.mem a = lookupL s.mem a) ∧
  (∀ p, p ∈ sFin.freeLog → p ∈ s.freeLog ∨ (p ∈ s.live ∧ p.1 ∈ bbAll)) ∧
  (∀ i, i < nWords → lookupL sFin.mem (uBase + 8 * i) = lookupL s.mem (uBase + 8 * i)) ∧
  (∃ fr : List (Nat × Nat), DropSum s sFin fr [T_SELF] bbAll)

theorem rt_b13 (uBase : Nat) (cap : Nat) (xs : List W) (lenV : MVal) (onesV : MVal) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])))
    (h7 : lookupL locs 7 = some ((MVal.b (true))))
    (hlen_lt : xs.length < 18446744073709551616) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 4 []) RV.constOptNone)] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))) ∧
      lookupL l1 2 = some ((MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])) ∧
      lookupL l1 4 = some ((MVal.opt none)) ∧
      lookupL l1 7 = some ((MVal.b (true))) ∧
      l1 = (setLocal locs 4 (MVal.opt none)) ∧
      s1 = s) := by
  have he0 : evalR s locs RV.constOptNone = some (MVal.opt none) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, h1, h2, h7, hlen_lt]
  have hs0 : applyStore s locs (PPlace.mk 4 []) (MVal.opt none) = some ((setLocal locs 4 (MVal.opt none)), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, h1, h2, h7, hlen_lt]
  have hEval : evalStmts [(St.assignP (PPlace.mk 4 []) RV.constOptNone)] locs s uw = .sOk ((setLocal locs 4 (MVal.opt none))) (s) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 4 []) RV.constOptNone)] locs s uw = evalStmts [] (setLocal locs 4 (MVal.opt none)) s uw :=
      evalStmts_cons_assign (PPlace.mk 4 []) RV.constOptNone ([]) locs s uw (MVal.opt none) (setLocal locs 4 (MVal.opt none)) s he0 hs0
      _ = .sOk ((setLocal locs 4 (MVal.opt none))) (s) uw := by rfl
  refine ⟨((setLocal locs 4 (MVal.opt none))), (s), hEval, ?_⟩
  simp [lookupL, setLocal, h1, h2, h7, hlen_lt, bv64_toNat_ofNat_lt xs.length hlen_lt, bv64_toNat_ofNat_lt 1 (by decide)] <;> (try omega)


theorem rt_b1 (uBase : Nat) (cap : Nat) (xs : List W) (lenV : MVal) (onesV : MVal) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])))
    (h4 : lookupL locs 4 = some ((MVal.opt none)))
    (h7 : lookupL locs 7 = some ((MVal.b (true))))
    (hmem0 : lookupL s.mem (T_SELF) = some ((MVal.prod [lenV, onesV, MVal.undef])))
    (hho0 : heapAddrOk s.live (T_SELF) = true)
    (hlen_lt : xs.length < 18446744073709551616) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 1 [PStep.deref, (PStep.field 2)]) (RV.readP (PPlace.mk 4 []))), (St.assignP (PPlace.mk 0 []) RV.constUnit)] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 0 = some ((MVal.prod [])) ∧
      lookupL l1 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))) ∧
      lookupL l1 2 = some ((MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])) ∧
      lookupL l1 7 = some ((MVal.b (true))) ∧
      lookupL s1.mem (T_SELF) = some ((MVal.prod [lenV, onesV, (MVal.opt none)])) ∧
      l1 = (setLocal locs 0 (MVal.prod [])) ∧
      s1 = { s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt none)])) }) := by
  have he0 : evalR s locs (RV.readP (PPlace.mk 4 [])) = some (MVal.opt none) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, h1, h2, h4, h7, hmem0, hho0, hlen_lt]
  have hs0 : applyStore s locs (PPlace.mk 1 [PStep.deref, (PStep.field 2)]) (MVal.opt none) = some (locs, { s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt none)])) }) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, h1, h2, h4, h7, hmem0, hho0, hlen_lt]
  have he1 : evalR { s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt none)])) } locs RV.constUnit = some (MVal.prod []) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, h1, h2, h4, h7, hmem0, hho0, hlen_lt]
  have hs1 : applyStore { s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt none)])) } locs (PPlace.mk 0 []) (MVal.prod []) = some ((setLocal locs 0 (MVal.prod [])), { s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt none)])) }) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, h1, h2, h4, h7, hmem0, hho0, hlen_lt]
  have hEval : evalStmts [(St.assignP (PPlace.mk 1 [PStep.deref, (PStep.field 2)]) (RV.readP (PPlace.mk 4 []))), (St.assignP (PPlace.mk 0 []) RV.constUnit)] locs s uw = .sOk ((setLocal locs 0 (MVal.prod []))) ({ s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt none)])) }) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 1 [PStep.deref, (PStep.field 2)]) (RV.readP (PPlace.mk 4 []))), (St.assignP (PPlace.mk 0 []) RV.constUnit)] locs s uw = evalStmts [(St.assignP (PPlace.mk 0 []) RV.constUnit)] locs { s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt none)])) } uw :=
      evalStmts_cons_assign (PPlace.mk 1 [PStep.deref, (PStep.field 2)]) (RV.readP (PPlace.mk 4 [])) ([(St.assignP (PPlace.mk 0 []) RV.constUnit)]) locs s uw (MVal.opt none) locs { s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt none)])) } he0 hs0
      _ = evalStmts [] (setLocal locs 0 (MVal.prod [])) { s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt none)])) } uw :=
        evalStmts_cons_assign (PPlace.mk 0 []) RV.constUnit ([]) locs { s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt none)])) } uw (MVal.prod []) (setLocal locs 0 (MVal.prod [])) { s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt none)])) } he1 hs1
      _ = .sOk ((setLocal locs 0 (MVal.prod []))) ({ s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt none)])) }) uw := by rfl
  refine ⟨((setLocal locs 0 (MVal.prod []))), ({ s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt none)])) }), hEval, ?_⟩
  simp [lookupL, setLocal, h1, h2, h4, h7, hmem0, hho0, hlen_lt, bv64_toNat_ofNat_lt xs.length hlen_lt, bv64_toNat_ofNat_lt 1 (by decide)] <;> (try omega)


theorem rt_b7 (uBase : Nat) (cap : Nat) (xs : List W) (lenV : MVal) (onesV : MVal) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h0 : lookupL locs 0 = some ((MVal.prod [])))
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])))
    (hlen_lt : xs.length < 18446744073709551616) :
    ∃ l1 s1, evalStmts [] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 0 = some ((MVal.prod [])) ∧
      lookupL l1 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))) ∧
      lookupL l1 2 = some ((MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])) ∧
      l1 = locs ∧
      s1 = s) := by
  have hEval : evalStmts [] locs s uw = .sOk (locs) (s) uw := by
    rfl
  refine ⟨(locs), (s), hEval, ?_⟩
  simp [lookupL, setLocal, h0, h1, h2, hlen_lt, bv64_toNat_ofNat_lt xs.length hlen_lt, bv64_toNat_ofNat_lt 1 (by decide)] <;> (try omega)


theorem rt_b5 (uBase : Nat) (cap : Nat) (xs : List W) (lenV : MVal) (onesV : MVal) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h0 : lookupL locs 0 = some ((MVal.prod [])))
    (hlen_lt : xs.length < 18446744073709551616) :
    ∃ l1 s1, evalStmts [] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 0 = some ((MVal.prod [])) ∧
      l1 = locs ∧
      s1 = s) := by
  have hEval : evalStmts [] locs s uw = .sOk (locs) (s) uw := by
    rfl
  refine ⟨(locs), (s), hEval, ?_⟩
  simp [lookupL, setLocal, h0, hlen_lt, bv64_toNat_ofNat_lt xs.length hlen_lt, bv64_toNat_ofNat_lt 1 (by decide)] <;> (try omega)


theorem rt_b12 (uBase : Nat) (cap : Nat) (xs : List W) (lenV : MVal) (onesV : MVal) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h2 : lookupL locs 2 = some ((MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])))
    (hlen_lt : xs.length < 18446744073709551616) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 7 []) (RV.constB false)), (St.assignP (PPlace.mk 6 []) (RV.readP (PPlace.mk 2 []))), (St.assignP (PPlace.mk 5 []) (RV.optSome (RV.readP (PPlace.mk 6 []))))] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))) ∧
      lookupL l1 2 = some ((MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])) ∧
      lookupL l1 5 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])))) ∧
      lookupL l1 7 = some ((MVal.b (false))) ∧
      l1 = (setLocal (setLocal (setLocal locs 7 (MVal.b (false))) 6 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])) 5 (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])))) ∧
      s1 = s) := by
  have he0 : evalR s locs (RV.constB false) = some (MVal.b (false)) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, h1, h2, hlen_lt]
  have hs0 : applyStore s locs (PPlace.mk 7 []) (MVal.b (false)) = some ((setLocal locs 7 (MVal.b (false))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, h1, h2, hlen_lt]
  have he1 : evalR s (setLocal locs 7 (MVal.b (false))) (RV.readP (PPlace.mk 2 [])) = some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))]) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, h1, h2, hlen_lt]
  have hs1 : applyStore s (setLocal locs 7 (MVal.b (false))) (PPlace.mk 6 []) (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))]) = some ((setLocal (setLocal locs 7 (MVal.b (false))) 6 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, h1, h2, hlen_lt]
  have he2 : evalR s (setLocal (setLocal locs 7 (MVal.b (false))) 6 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])) (RV.optSome (RV.readP (PPlace.mk 6 []))) = some (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))]))) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, h1, h2, hlen_lt]
  have hs2 : applyStore s (setLocal (setLocal locs 7 (MVal.b (false))) 6 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])) (PPlace.mk 5 []) (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))]))) = some ((setLocal (setLocal (setLocal locs 7 (MVal.b (false))) 6 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])) 5 (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])))), s) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, h1, h2, hlen_lt]
  have hEval : evalStmts [(St.assignP (PPlace.mk 7 []) (RV.constB false)), (St.assignP (PPlace.mk 6 []) (RV.readP (PPlace.mk 2 []))), (St.assignP (PPlace.mk 5 []) (RV.optSome (RV.readP (PPlace.mk 6 []))))] locs s uw = .sOk ((setLocal (setLocal (setLocal locs 7 (MVal.b (false))) 6 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])) 5 (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))]))))) (s) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 7 []) (RV.constB false)), (St.assignP (PPlace.mk 6 []) (RV.readP (PPlace.mk 2 []))), (St.assignP (PPlace.mk 5 []) (RV.optSome (RV.readP (PPlace.mk 6 []))))] locs s uw = evalStmts [(St.assignP (PPlace.mk 6 []) (RV.readP (PPlace.mk 2 []))), (St.assignP (PPlace.mk 5 []) (RV.optSome (RV.readP (PPlace.mk 6 []))))] (setLocal locs 7 (MVal.b (false))) s uw :=
      evalStmts_cons_assign (PPlace.mk 7 []) (RV.constB false) ([(St.assignP (PPlace.mk 6 []) (RV.readP (PPlace.mk 2 []))), (St.assignP (PPlace.mk 5 []) (RV.optSome (RV.readP (PPlace.mk 6 []))))]) locs s uw (MVal.b (false)) (setLocal locs 7 (MVal.b (false))) s he0 hs0
      _ = evalStmts [(St.assignP (PPlace.mk 5 []) (RV.optSome (RV.readP (PPlace.mk 6 []))))] (setLocal (setLocal locs 7 (MVal.b (false))) 6 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])) s uw :=
        evalStmts_cons_assign (PPlace.mk 6 []) (RV.readP (PPlace.mk 2 [])) ([(St.assignP (PPlace.mk 5 []) (RV.optSome (RV.readP (PPlace.mk 6 []))))]) (setLocal locs 7 (MVal.b (false))) s uw (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))]) (setLocal (setLocal locs 7 (MVal.b (false))) 6 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])) s he1 hs1
      _ = evalStmts [] (setLocal (setLocal (setLocal locs 7 (MVal.b (false))) 6 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])) 5 (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])))) s uw :=
        evalStmts_cons_assign (PPlace.mk 5 []) (RV.optSome (RV.readP (PPlace.mk 6 []))) ([]) (setLocal (setLocal locs 7 (MVal.b (false))) 6 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])) s uw (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))]))) (setLocal (setLocal (setLocal locs 7 (MVal.b (false))) 6 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])) 5 (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])))) s he2 hs2
      _ = .sOk ((setLocal (setLocal (setLocal locs 7 (MVal.b (false))) 6 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])) 5 (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))]))))) (s) uw := by rfl
  refine ⟨((setLocal (setLocal (setLocal locs 7 (MVal.b (false))) 6 (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])) 5 (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))]))))), (s), hEval, ?_⟩
  simp [lookupL, setLocal, h1, h2, hlen_lt, bv64_toNat_ofNat_lt xs.length hlen_lt, bv64_toNat_ofNat_lt 1 (by decide)] <;> (try omega)


theorem rt_b3 (uBase : Nat) (cap : Nat) (xs : List W) (lenV : MVal) (onesV : MVal) (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (h1 : lookupL locs 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))))
    (h5 : lookupL locs 5 = some ((MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])))))
    (hmem0 : lookupL s.mem (T_SELF) = some ((MVal.prod [lenV, onesV, MVal.undef])))
    (hho0 : heapAddrOk s.live (T_SELF) = true)
    (hlen_lt : xs.length < 18446744073709551616) :
    ∃ l1 s1, evalStmts [(St.assignP (PPlace.mk 1 [PStep.deref, (PStep.field 2)]) (RV.readP (PPlace.mk 5 []))), (St.assignP (PPlace.mk 0 []) RV.constUnit)] locs s uw = .sOk l1 s1 uw ∧
      (lookupL l1 0 = some ((MVal.prod [])) ∧
      lookupL l1 1 = some ((MVal.ptr (PRef.mk (T_SELF) [] false))) ∧
      lookupL s1.mem (T_SELF) = some ((MVal.prod [lenV, onesV, (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])))])) ∧
      l1 = (setLocal locs 0 (MVal.prod [])) ∧
      s1 = { s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])))])) }) := by
  have he0 : evalR s locs (RV.readP (PPlace.mk 5 [])) = some (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))]))) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, h1, h5, hmem0, hho0, hlen_lt]
  have hs0 : applyStore s locs (PPlace.mk 1 [PStep.deref, (PStep.field 2)]) (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))]))) = some (locs, { s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])))])) }) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, h1, h5, hmem0, hho0, hlen_lt]
  have he1 : evalR { s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])))])) } locs RV.constUnit = some (MVal.prod []) := by
    simp [BitVec.toNat_ofNat, evalR, evalBin, readPlace, addrOfPlace, goPlace, readAtRef, readPurePath, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, Option.isSome, h1, h5, hmem0, hho0, hlen_lt]
  have hs1 : applyStore { s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])))])) } locs (PPlace.mk 0 []) (MVal.prod []) = some ((setLocal locs 0 (MVal.prod [])), { s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])))])) }) := by
    simp [readPurePath, BitVec.toNat_ofNat, applyStore, storeAtRef, goWTarget, wtAddStep, updateMValPath, setNth, readPlace, addrOfPlace, goPlace, readAtRef, getField, nthOpt, projVariant, addPath, lookupL, setLocal, List.append, h1, h5, hmem0, hho0, hlen_lt]
  have hEval : evalStmts [(St.assignP (PPlace.mk 1 [PStep.deref, (PStep.field 2)]) (RV.readP (PPlace.mk 5 []))), (St.assignP (PPlace.mk 0 []) RV.constUnit)] locs s uw = .sOk ((setLocal locs 0 (MVal.prod []))) ({ s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])))])) }) uw := by
    calc evalStmts [(St.assignP (PPlace.mk 1 [PStep.deref, (PStep.field 2)]) (RV.readP (PPlace.mk 5 []))), (St.assignP (PPlace.mk 0 []) RV.constUnit)] locs s uw = evalStmts [(St.assignP (PPlace.mk 0 []) RV.constUnit)] locs { s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])))])) } uw :=
      evalStmts_cons_assign (PPlace.mk 1 [PStep.deref, (PStep.field 2)]) (RV.readP (PPlace.mk 5 [])) ([(St.assignP (PPlace.mk 0 []) RV.constUnit)]) locs s uw (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))]))) locs { s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])))])) } he0 hs0
      _ = evalStmts [] (setLocal locs 0 (MVal.prod [])) { s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])))])) } uw :=
        evalStmts_cons_assign (PPlace.mk 0 []) RV.constUnit ([]) locs { s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])))])) } uw (MVal.prod []) (setLocal locs 0 (MVal.prod [])) { s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])))])) } he1 hs1
      _ = .sOk ((setLocal locs 0 (MVal.prod []))) ({ s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])))])) }) uw := by rfl
  refine ⟨((setLocal locs 0 (MVal.prod []))), ({ s with mem := (setLocal s.mem (T_SELF) (MVal.prod [lenV, onesV, (MVal.opt (some (MVal.prod [(MVal.prod [(MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.u ((BitVec.ofNat 64 cap))), (MVal.prod [])]), (MVal.prod [])]), (MVal.u ((BitVec.ofNat 64 xs.length)))])))])) }), hEval, ?_⟩
  simp [lookupL, setLocal, h1, h5, hmem0, hho0, hlen_lt, bv64_toNat_ofNat_lt xs.length hlen_lt, bv64_toNat_ofNat_lt 1 (by decide)] <;> (try omega)


theorem repl_tail_zero (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (uOld : Option MVal) (lenV onesV : MVal)
    (uBase cap : Nat) (xs : List W) (bbOld : List Nat)
    (h1 : lookupL locs 1 = some (MVal.ptr ⟨T_SELF, [], false⟩))
    (h2 : lookupL locs 2 = some (vecValA uBase cap xs.length))
    (hmem_hdr : lookupL s.mem T_SELF = some (MVal.prod [lenV, onesV, MVal.opt uOld]))
    (hinv : HeapInv s)
    (hlen_lt : xs.length < 18446744073709551616)
    (hcap_lt : cap < 18446744073709551616)
    (hu_ne_tself : uBase ≠ T_SELF)
    (hu_not_bbOld : uBase ∉ bbOld)
    (hvec_u : ∀ tv, uOld = some tv → ∃ uB cap, vecPtrCap tv = some (uB, cap))
    (hlive_u : ∀ tv uB cap, uOld = some tv → vecPtrCap tv = some (uB, cap) → 0 < cap → (uB, cap * 8) ∈ s.live)
    (ht_not_u : ∀ uB cap, (uB, cap * 8) ∈ s.live → ∀ i : Nat, T_SELF ≠ uB + 8 * i)
    (hbad_u : ∀ tv uB c, uOld = some tv → vecPtrCap tv = some (uB, c) → uB ∈ bbOld)
    (h7 : lookupL locs 7 = some (MVal.b true))
    (hplanes_live : 0 < cap → (uBase, cap * 8) ∈ s.live) :
    ∃ s_fin, (∀ f, ((((1 + 1) + 1) + 1)) ≤ f → evalBlocks PROG f REPL_FN locs s 13 uw = (Outcome.ok (MVal.prod []) s_fin)) ∧
      (ReplPostZero s s_fin (MVal.prod [lenV, onesV, MVal.opt none]) ((((([] ++ bbOld) ++ []) ++ []) ++ [uBase]) ++ [])) := by
  obtain ⟨L_st0, S_st0, hs0, hP0⟩ := rt_b13 (s := s) (locs := locs) (uw := uw) (uBase := uBase) (cap := cap) (xs := xs) (lenV := lenV) (onesV := onesV) (h1 := h1) (h2 := h2) (h7 := h7) (hlen_lt := (by exact hlen_lt))
  obtain ⟨hp0_0, hp0_1, hp0_2, hp0_3, hp0_4, hp0_5⟩ := hP0
  have hIv_0_0 : HeapInv S_st0 := by rw [hp0_5]; first | exact hinv | exact ⟨(hinv).next_lo, (hinv).live_pos_bounds, (hinv).live_disj, (hinv).alog_pos_bounds, (hinv).alog_disj⟩
  have hinv_d0 : HeapInv S_st0 := hIv_0_0
  have hslot_d0 : lookupL L_st0 1 = some (MVal.ptr ⟨T_SELF, [], false⟩) := by simpa using hp0_0
  have hmem_d0 : lookupL S_st0.mem T_SELF = some (MVal.prod [lenV, onesV, MVal.opt uOld]) := by simpa only [hp0_5] using hmem_hdr
  have hlive_u_s0 : ∀ tv uB cap, uOld = some tv → vecPtrCap tv = some (uB, cap) → 0 < cap → (uB, cap * 8) ∈ S_st0.live := by rw [hp0_5]; exact hlive_u
  have ht_not_u_s0 : ∀ uB cap, (uB, cap * 8) ∈ S_st0.live → ∀ j : Nat, T_SELF ≠ uB + 8 * j := by rw [hp0_5]; exact ht_not_u
  obtain ⟨sd_d0, fr_d0, hdd_d0, hds_d0, hlok_d0⟩ := doDrop_hdr_unk_sum S_st0 L_st0 1 T_SELF lenV onesV uOld bbOld hinv_d0 (by simp [cT_SELF, cHEAP_LO]) hslot_d0 hmem_d0 hvec_u hlive_u_s0 ht_not_u_s0 hbad_u
  have hnx_d0 := (hds_d0).next_eq
  have hal_d0 := (hds_d0).alog_eq
  obtain ⟨L_st1, S_st1, hs1, hP1⟩ := rt_b1 (s := sd_d0) (locs := L_st0) (uw := {uw with drops := uw.drops ++ [1]}) (uBase := uBase) (cap := cap) (xs := xs) (lenV := lenV) (onesV := onesV) (h1 := hp0_0) (h2 := hp0_1) (h4 := hp0_2) (h7 := hp0_3) (hmem0 := (by simp (discharger := omega) [lookupL_set_self, lookupL_set_ne, h1, h2, h7, hp0_0, hp0_1, hp0_2, hp0_3, hlok_d0, hmem_hdr, hinv, hlen_lt, hcap_lt, hu_ne_tself, hu_not_bbOld, hvec_u, hlive_u, ht_not_u, hbad_u, hplanes_live, hnx_d0, hal_d0, hp0_4, hp0_5] <;> (try omega))) (hho0 := (by apply heapAddrOk_of_lt; simp [cT_SELF, cHEAP_LO])) (hlen_lt := (by exact hlen_lt))
  obtain ⟨hp1_0, hp1_1, hp1_2, hp1_3, hp1_4, hp1_5, hp1_6⟩ := hP1
  obtain ⟨L_st2, S_st2, hs2, hP2⟩ := rt_b7 (s := S_st1) (locs := L_st1) (uw := {uw with drops := uw.drops ++ [1]}) (uBase := uBase) (cap := cap) (xs := xs) (lenV := lenV) (onesV := onesV) (h0 := hp1_0) (h1 := hp1_1) (h2 := hp1_2) (hlen_lt := (by exact hlen_lt))
  obtain ⟨hp2_0, hp2_1, hp2_2, hp2_3, hp2_4⟩ := hP2
  have hIv_2_0 : HeapInv S_st0 := by rw [hp0_5]; first | exact hinv | exact ⟨(hinv).next_lo, (hinv).live_pos_bounds, (hinv).live_disj, (hinv).alog_pos_bounds, (hinv).alog_disj⟩
  have hIv_2_1 : HeapInv S_st1 := by rw [hp1_6]; first | exact (hds_d0).hinv | exact ⟨((hds_d0).hinv).next_lo, ((hds_d0).hinv).live_pos_bounds, ((hds_d0).hinv).live_disj, ((hds_d0).hinv).alog_pos_bounds, ((hds_d0).hinv).alog_disj⟩
  have hIv_2_2 : HeapInv S_st2 := by rw [hp2_4]; first | exact hIv_2_1 | exact ⟨(hIv_2_1).next_lo, (hIv_2_1).live_pos_bounds, (hIv_2_1).live_disj, (hIv_2_1).alog_pos_bounds, (hIv_2_1).alog_disj⟩
  have hinv_d2 : HeapInv S_st2 := hIv_2_2
  have hslot_d2 : lookupL L_st2 2 = some (vecValA uBase cap xs.length) := by simpa [vecValA] using hp2_2
  have hlive_u_d2 : 0 < cap → (uBase, cap * 8) ∈ S_st2.live := by intro hc; have hpl1 := (hds_d0).live_mem_of_not_bad (uBase, cap * 8) (by rw [hp0_5]; exact hplanes_live hc) hu_not_bbOld; simpa only [hp0_5, hp1_6, hp2_4] using hpl1
  obtain ⟨sd_d2, fr_d2, hdd_d2, hds_d2⟩ := doDrop_local_vec_sum S_st2 L_st2 2 (vecValA uBase cap xs.length) uBase cap [] [uBase] hinv_d2 hslot_d2 (vecPtrCap_vecValA uBase cap xs.length hcap_lt) hlive_u_d2 (by intro _; simp)
  have hnx_d2 := (hds_d2).next_eq
  have hal_d2 := (hds_d2).alog_eq
  obtain ⟨L_st3, S_st3, hs3, hP3⟩ := rt_b5 (s := sd_d2) (locs := (setLocal L_st2 2 .undef)) (uw := {{uw with drops := uw.drops ++ [1]} with drops := {uw with drops := uw.drops ++ [1]}.drops ++ [2]}) (uBase := uBase) (cap := cap) (xs := xs) (lenV := lenV) (onesV := onesV) (h0 := (by simp (discharger := omega) [lookupL_set_self, lookupL_set_ne, h1, h2, h7, hp0_0, hp0_1, hp0_2, hp0_3, hlok_d0, hp1_0, hp1_1, hp1_2, hp1_3, hp1_4, hp2_0, hp2_1, hp2_2, hmem_hdr, hinv, hlen_lt, hcap_lt, hu_ne_tself, hu_not_bbOld, hvec_u, hlive_u, ht_not_u, hbad_u, hplanes_live, hnx_d0, hal_d0, hnx_d2, hal_d2, hp0_4, hp0_5, hp1_5, hp1_6, hp2_3, hp2_4] <;> (try omega))) (hlen_lt := (by exact hlen_lt))
  obtain ⟨hp3_0, hp3_1, hp3_2⟩ := hP3
  have hch_3 : ∀ f, 1 ≤ f → evalBlocks PROG f REPL_FN (setLocal L_st2 2 .undef) sd_d2 5 {{uw with drops := uw.drops ++ [1]} with drops := {uw with drops := uw.drops ++ [1]}.drops ++ [2]} = (Outcome.ok (MVal.prod []) S_st3) :=
    blk_ret_a PROG REPL_FN (setLocal L_st2 2 .undef) sd_d2 5 {{uw with drops := uw.drops ++ [1]} with drops := {uw with drops := uw.drops ++ [1]}.drops ++ [2]} ((Blk.mk 5 false [] Tm.ret)) L_st3 S_st3 {{uw with drops := uw.drops ++ [1]} with drops := {uw with drops := uw.drops ++ [1]}.drops ++ [2]} ((MVal.prod [])) (by decide) hs3 rfl hp3_0
  have hch_2 : ∀ f, (1 + 1) ≤ f → evalBlocks PROG f REPL_FN L_st1 S_st1 7 {uw with drops := uw.drops ++ [1]} = ((Outcome.ok (MVal.prod []) S_st3)) :=
    chain_dropT_ok_u PROG REPL_FN L_st1 S_st1 7 {uw with drops := uw.drops ++ [1]} L_st2 S_st2 {uw with drops := uw.drops ++ [1]} ((Blk.mk 7 false [] (Tm.dropT DropKind.dkVec (PPlace.mk 2 []) 5 UTarget.uContinue))) (DropKind.dkVec) ((PPlace.mk 2 [])) 5 (UTarget.uContinue) ((setLocal L_st2 2 .undef)) (sd_d2) ((Outcome.ok (MVal.prod []) S_st3)) 1 (by decide) hs2 rfl hdd_d2 (fun f' hf' => hch_3 f' (by omega))
  have hch_1 : ∀ f, ((1 + 1) + 1) ≤ f → evalBlocks PROG f REPL_FN L_st0 sd_d0 1 {uw with drops := uw.drops ++ [1]} = ((Outcome.ok (MVal.prod []) S_st3)) :=
    chain_switch_u PROG REPL_FN L_st0 sd_d0 1 {uw with drops := uw.drops ++ [1]} L_st1 S_st1 {uw with drops := uw.drops ++ [1]} ((Blk.mk 1 false [(St.assignP (PPlace.mk 1 [PStep.deref, (PStep.field 2)]) (RV.readP (PPlace.mk 4 []))), (St.assignP (PPlace.mk 0 []) RV.constUnit)] (Tm.switchInt (RV.readP (PPlace.mk 7 [])) [(0, 5)] 7))) ((RV.readP (PPlace.mk 7 []))) ([(0, 5)]) 7 (MVal.b true) 1 7 ((Outcome.ok (MVal.prod []) S_st3)) (1 + 1) (by decide) hs1 rfl (evalR_readP_of_lookup_a S_st1 L_st1 7 (MVal.b true) hp1_3) (by decide) (by decide) (fun f' hf' => hch_2 f' (by omega))
  have hch_0 : ∀ f, (((1 + 1) + 1) + 1) ≤ f → evalBlocks PROG f REPL_FN locs s 13 uw = ((Outcome.ok (MVal.prod []) S_st3)) :=
    chain_dropT_ok_u PROG REPL_FN locs s 13 uw L_st0 S_st0 uw ((Blk.mk 13 false [(St.assignP (PPlace.mk 4 []) RV.constOptNone)] (Tm.dropT DropKind.dkOptVec (PPlace.mk 1 [PStep.deref, (PStep.field 2)]) 1 (UTarget.uBlock 2)))) (DropKind.dkOptVec) ((PPlace.mk 1 [PStep.deref, (PStep.field 2)])) 1 ((UTarget.uBlock 2)) (L_st0) (sd_d0) ((Outcome.ok (MVal.prod []) S_st3)) ((1 + 1) + 1) (by decide) hs0 rfl hdd_d0 (fun f' hf' => hch_1 f' (by omega))
  have hds_st0 : DropSum s S_st0 [] [T_SELF] [] := DropSum.of_stmts s S_st0 [T_SELF] [] (by rw [hp0_5]; first | exact hinv | exact ⟨(hinv).next_lo, (hinv).live_pos_bounds, (hinv).live_disj, (hinv).alog_pos_bounds, (hinv).alog_disj⟩) (by rw [hp0_5]) (by rw [hp0_5]) (by rw [hp0_5]) (by rw [hp0_5]) (by intro a ha; simp only [List.mem_singleton] at ha; simp (discharger := omega) [hp0_5, lookupL_set_self, lookupL_set_ne])
  have hacc_0_d : DropSum s sd_d0 ([] ++ fr_d0) [T_SELF] ([] ++ bbOld) := DropSum.trans_bb hds_st0 (hds_d0)
  have hds_st1 : DropSum sd_d0 S_st1 [] [T_SELF] [] := DropSum.of_stmts sd_d0 S_st1 [T_SELF] [] (by rw [hp1_6]; first | exact (hacc_0_d).hinv | exact ⟨((hacc_0_d).hinv).next_lo, ((hacc_0_d).hinv).live_pos_bounds, ((hacc_0_d).hinv).live_disj, ((hacc_0_d).hinv).alog_pos_bounds, ((hacc_0_d).hinv).alog_disj⟩) (by rw [hp1_6]) (by rw [hp1_6]) (by rw [hp1_6]) (by rw [hp1_6]) (by intro a ha; simp only [List.mem_singleton] at ha; simp (discharger := omega) [hp1_6, lookupL_set_self, lookupL_set_ne])
  have hacc_1_s : DropSum s S_st1 (([] ++ fr_d0) ++ []) [T_SELF] (([] ++ bbOld) ++ []) := DropSum.trans_bb hacc_0_d hds_st1
  have hds_st2 : DropSum S_st1 S_st2 [] [T_SELF] [] := DropSum.of_stmts S_st1 S_st2 [T_SELF] [] (by rw [hp2_4]; first | exact (hacc_1_s).hinv | exact ⟨((hacc_1_s).hinv).next_lo, ((hacc_1_s).hinv).live_pos_bounds, ((hacc_1_s).hinv).live_disj, ((hacc_1_s).hinv).alog_pos_bounds, ((hacc_1_s).hinv).alog_disj⟩) (by rw [hp2_4]) (by rw [hp2_4]) (by rw [hp2_4]) (by rw [hp2_4]) (by intro a ha; simp only [List.mem_singleton] at ha; simp (discharger := omega) [hp2_4, lookupL_set_self, lookupL_set_ne])
  have hacc_2_s : DropSum s S_st2 ((([] ++ fr_d0) ++ []) ++ []) [T_SELF] ((([] ++ bbOld) ++ []) ++ []) := DropSum.trans_bb hacc_1_s hds_st2
  have hds_w2 : DropSum S_st2 sd_d2 fr_d2 [T_SELF] [uBase] := DropSum.weaken_ex (hds_d2) [T_SELF] (by intro a h; simp at h)
  have hacc_2_d : DropSum s sd_d2 (((([] ++ fr_d0) ++ []) ++ []) ++ fr_d2) [T_SELF] (((([] ++ bbOld) ++ []) ++ []) ++ [uBase]) := DropSum.trans_bb hacc_2_s (hds_w2)
  have hds_st3 : DropSum sd_d2 S_st3 [] [T_SELF] [] := DropSum.of_stmts sd_d2 S_st3 [T_SELF] [] (by rw [hp3_2]; first | exact (hacc_2_d).hinv | exact ⟨((hacc_2_d).hinv).next_lo, ((hacc_2_d).hinv).live_pos_bounds, ((hacc_2_d).hinv).live_disj, ((hacc_2_d).hinv).alog_pos_bounds, ((hacc_2_d).hinv).alog_disj⟩) (by rw [hp3_2]) (by rw [hp3_2]) (by rw [hp3_2]) (by rw [hp3_2]) (by intro a ha; simp only [List.mem_singleton] at ha; simp (discharger := omega) [hp3_2, lookupL_set_self, lookupL_set_ne])
  have hacc_3_s : DropSum s S_st3 ((((([] ++ fr_d0) ++ []) ++ []) ++ fr_d2) ++ []) [T_SELF] ((((([] ++ bbOld) ++ []) ++ []) ++ [uBase]) ++ []) := DropSum.trans_bb hacc_2_d hds_st3
  have hx_st2 : lookupL S_st1.mem T_SELF = lookupL S_st2.mem T_SELF := by rw [hp2_4]
  have hx_dr2 : lookupL S_st2.mem T_SELF = lookupL sd_d2.mem T_SELF := (localDrop_pres_TSELF (hds_d2) (hds_st2).hinv uBase (by intro b hb; simpa using hb) hu_ne_tself).symm
  have hx_st3 : lookupL sd_d2.mem T_SELF = lookupL S_st3.mem T_SELF := by rw [hp3_2]
  have hhdr_fwd : lookupL S_st1.mem T_SELF = lookupL S_st3.mem T_SELF := ((((hx_st2).trans hx_dr2)).trans hx_st3)
  have hp1_hdr : lookupL S_st3.mem T_SELF = MVal.prod [lenV, onesV, MVal.opt none] := (hhdr_fwd.symm).trans (by simpa [vecValA] using hp1_4)
  have hp0_hinv : HeapInv S_st3 := (hacc_3_s).hinv
  have hp2_next : (S_st3).nextPtr = s.nextPtr := (hacc_3_s).next_eq
  have hp3_alog : (S_st3).allocLog = s.allocLog := (hacc_3_s).alog_eq
  have hp4_lsub : ∀ p, p ∈ (S_st3).live → p ∈ s.live := by intro p hp; exact ((hacc_3_s.live_iff p).mp hp).1
  have hp5_lback : ∀ p, p ∈ s.live → p.1 ∉ ((((([] ++ bbOld) ++ []) ++ []) ++ [uBase]) ++ []) → p ∈ (S_st3).live := by
    intro p hp hnb
    apply (hacc_3_s.live_iff p).mpr
    refine ⟨hp, ?_⟩
    intro q hq hpeq
    apply hnb
    rw [hpeq]
    exact (hacc_3_s).freed_mem_bad q hq
  have hp6_frame : ∀ a, a ≠ T_SELF → (∀ q : Nat × Nat, q ∈ s.live → q.1 ∈ ((((([] ++ bbOld) ++ []) ++ []) ++ [uBase]) ++ []) → ∀ i, i < q.2 / 8 → a ≠ q.1 + 8 * i) → lookupL (S_st3).mem a = lookupL s.mem a := by
    intro a ha hcond
    apply (hacc_3_s).frame a (by simp [ha])
    intro b sz hb i hi
    exact hcond (b, sz) ((hacc_3_s).freed_sub (b, sz) hb) ((hacc_3_s).freed_mem_bad (b, sz) hb) i hi
  have hp7_flog : ∀ p, p ∈ (S_st3).freeLog → p ∈ s.freeLog ∨ (p ∈ s.live ∧ p.1 ∈ ((((([] ++ bbOld) ++ []) ++ []) ++ [uBase]) ++ [])) := by
    intro p hp
    rw [(hacc_3_s).flog_eq] at hp
    exact Or.elim (List.mem_append.mp hp) (fun h1 => Or.inl h1) (fun h2 => Or.inr ⟨(hacc_3_s).freed_sub p h2, (hacc_3_s).freed_mem_bad p h2⟩)
  have hpost_pack : ReplPostZero s S_st3 (MVal.prod [lenV, onesV, MVal.opt none]) ((((([] ++ bbOld) ++ []) ++ []) ++ [uBase]) ++ []) := by
    exact ⟨hp0_hinv, hp1_hdr, hp2_next, hp3_alog, hp4_lsub, hp5_lback, hp6_frame, hp7_flog, ⟨_, hacc_3_s⟩⟩
  refine ⟨(S_st3), ?_, ?_⟩
  · intro f hf
    exact hch_0 f (by omega)
  · exact hpost_pack


theorem repl_tail_nz (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (uOld : Option MVal) (lenV onesV : MVal)
    (uBase cap : Nat) (xs : List W) (bbOld : List Nat)
    (h1 : lookupL locs 1 = some (MVal.ptr ⟨T_SELF, [], false⟩))
    (h2 : lookupL locs 2 = some (vecValA uBase cap xs.length))
    (hmem_hdr : lookupL s.mem T_SELF = some (MVal.prod [lenV, onesV, MVal.opt uOld]))
    (hinv : HeapInv s)
    (hlen_lt : xs.length < 18446744073709551616)
    (hcap_lt : cap < 18446744073709551616)
    (hu_ne_tself : uBase ≠ T_SELF)
    (hu_not_bbOld : uBase ∉ bbOld)
    (hvec_u : ∀ tv, uOld = some tv → ∃ uB cap, vecPtrCap tv = some (uB, cap))
    (hlive_u : ∀ tv uB cap, uOld = some tv → vecPtrCap tv = some (uB, cap) → 0 < cap → (uB, cap * 8) ∈ s.live)
    (ht_not_u : ∀ uB cap, (uB, cap * 8) ∈ s.live → ∀ i : Nat, T_SELF ≠ uB + 8 * i)
    (hbad_u : ∀ tv uB c, uOld = some tv → vecPtrCap tv = some (uB, c) → uB ∈ bbOld)
    (hu_gt_tself : T_SELF < uBase)
    (hplanes_live : 0 < cap → (uBase, cap * 8) ∈ s.live)
    (hlen_le_cap : xs.length ≤ cap) :
    ∃ s_fin, (∀ f, (((1 + 1) + 1)) ≤ f → evalBlocks PROG f REPL_FN locs s 12 uw = (Outcome.ok (MVal.prod []) s_fin)) ∧
      (ReplPostNz s s_fin (MVal.prod [lenV, onesV, MVal.opt (some (vecValA uBase cap xs.length))]) ((([] ++ bbOld) ++ []) ++ []) uBase xs.length) := by
  obtain ⟨L_st0, S_st0, hs0, hP0⟩ := rt_b12 (s := s) (locs := locs) (uw := uw) (uBase := uBase) (cap := cap) (xs := xs) (lenV := lenV) (onesV := onesV) (h1 := h1) (h2 := h2) (hlen_lt := (by exact hlen_lt))
  obtain ⟨hp0_0, hp0_1, hp0_2, hp0_3, hp0_4, hp0_5⟩ := hP0
  have hIv_0_0 : HeapInv S_st0 := by rw [hp0_5]; first | exact hinv | exact ⟨(hinv).next_lo, (hinv).live_pos_bounds, (hinv).live_disj, (hinv).alog_pos_bounds, (hinv).alog_disj⟩
  have hinv_d0 : HeapInv S_st0 := hIv_0_0
  have hslot_d0 : lookupL L_st0 1 = some (MVal.ptr ⟨T_SELF, [], false⟩) := by simpa using hp0_0
  have hmem_d0 : lookupL S_st0.mem T_SELF = some (MVal.prod [lenV, onesV, MVal.opt uOld]) := by simpa only [hp0_5] using hmem_hdr
  have hlive_u_s0 : ∀ tv uB cap, uOld = some tv → vecPtrCap tv = some (uB, cap) → 0 < cap → (uB, cap * 8) ∈ S_st0.live := by rw [hp0_5]; exact hlive_u
  have ht_not_u_s0 : ∀ uB cap, (uB, cap * 8) ∈ S_st0.live → ∀ j : Nat, T_SELF ≠ uB + 8 * j := by rw [hp0_5]; exact ht_not_u
  obtain ⟨sd_d0, fr_d0, hdd_d0, hds_d0, hlok_d0⟩ := doDrop_hdr_unk_sum S_st0 L_st0 1 T_SELF lenV onesV uOld bbOld hinv_d0 (by simp [cT_SELF, cHEAP_LO]) hslot_d0 hmem_d0 hvec_u hlive_u_s0 ht_not_u_s0 hbad_u
  have hnx_d0 := (hds_d0).next_eq
  have hal_d0 := (hds_d0).alog_eq
  obtain ⟨L_st1, S_st1, hs1, hP1⟩ := rt_b3 (s := sd_d0) (locs := L_st0) (uw := {uw with drops := uw.drops ++ [1]}) (uBase := uBase) (cap := cap) (xs := xs) (lenV := lenV) (onesV := onesV) (h1 := hp0_0) (h5 := hp0_2) (hmem0 := (by simp (discharger := omega) [lookupL_set_self, lookupL_set_ne, h1, h2, hp0_0, hp0_1, hp0_2, hp0_3, hlok_d0, hmem_hdr, hinv, hlen_lt, hcap_lt, hu_ne_tself, hu_not_bbOld, hvec_u, hlive_u, ht_not_u, hbad_u, hu_gt_tself, hplanes_live, hlen_le_cap, hnx_d0, hal_d0, hp0_4, hp0_5] <;> (try omega))) (hho0 := (by apply heapAddrOk_of_lt; simp [cT_SELF, cHEAP_LO])) (hlen_lt := (by exact hlen_lt))
  obtain ⟨hp1_0, hp1_1, hp1_2, hp1_3, hp1_4⟩ := hP1
  obtain ⟨L_st2, S_st2, hs2, hP2⟩ := rt_b5 (s := S_st1) (locs := L_st1) (uw := {uw with drops := uw.drops ++ [1]}) (uBase := uBase) (cap := cap) (xs := xs) (lenV := lenV) (onesV := onesV) (h0 := hp1_0) (hlen_lt := (by exact hlen_lt))
  obtain ⟨hp2_0, hp2_1, hp2_2⟩ := hP2
  have hch_2 : ∀ f, 1 ≤ f → evalBlocks PROG f REPL_FN L_st1 S_st1 5 {uw with drops := uw.drops ++ [1]} = (Outcome.ok (MVal.prod []) S_st2) :=
    blk_ret_a PROG REPL_FN L_st1 S_st1 5 {uw with drops := uw.drops ++ [1]} ((Blk.mk 5 false [] Tm.ret)) L_st2 S_st2 {uw with drops := uw.drops ++ [1]} ((MVal.prod [])) (by decide) hs2 rfl hp2_0
  have hch_1 : ∀ f, (1 + 1) ≤ f → evalBlocks PROG f REPL_FN L_st0 sd_d0 3 {uw with drops := uw.drops ++ [1]} = ((Outcome.ok (MVal.prod []) S_st2)) :=
    chain_goto_u PROG REPL_FN L_st0 sd_d0 3 {uw with drops := uw.drops ++ [1]} L_st1 S_st1 {uw with drops := uw.drops ++ [1]} ((Blk.mk 3 false [(St.assignP (PPlace.mk 1 [PStep.deref, (PStep.field 2)]) (RV.readP (PPlace.mk 5 []))), (St.assignP (PPlace.mk 0 []) RV.constUnit)] (Tm.goto 5))) 5 ((Outcome.ok (MVal.prod []) S_st2)) 1 (by decide) hs1 rfl (fun f' hf' => hch_2 f' (by omega))
  have hch_0 : ∀ f, ((1 + 1) + 1) ≤ f → evalBlocks PROG f REPL_FN locs s 12 uw = ((Outcome.ok (MVal.prod []) S_st2)) :=
    chain_dropT_ok_u PROG REPL_FN locs s 12 uw L_st0 S_st0 uw ((Blk.mk 12 false [(St.assignP (PPlace.mk 7 []) (RV.constB false)), (St.assignP (PPlace.mk 6 []) (RV.readP (PPlace.mk 2 []))), (St.assignP (PPlace.mk 5 []) (RV.optSome (RV.readP (PPlace.mk 6 []))))] (Tm.dropT DropKind.dkOptVec (PPlace.mk 1 [PStep.deref, (PStep.field 2)]) 3 (UTarget.uBlock 4)))) (DropKind.dkOptVec) ((PPlace.mk 1 [PStep.deref, (PStep.field 2)])) 3 ((UTarget.uBlock 4)) (L_st0) (sd_d0) ((Outcome.ok (MVal.prod []) S_st2)) (1 + 1) (by decide) hs0 rfl hdd_d0 (fun f' hf' => hch_1 f' (by omega))
  have hds_st0 : DropSum s S_st0 [] [T_SELF] [] := DropSum.of_stmts s S_st0 [T_SELF] [] (by rw [hp0_5]; first | exact hinv | exact ⟨(hinv).next_lo, (hinv).live_pos_bounds, (hinv).live_disj, (hinv).alog_pos_bounds, (hinv).alog_disj⟩) (by rw [hp0_5]) (by rw [hp0_5]) (by rw [hp0_5]) (by rw [hp0_5]) (by intro a ha; simp only [List.mem_singleton] at ha; simp (discharger := omega) [hp0_5, lookupL_set_self, lookupL_set_ne])
  have hacc_0_d : DropSum s sd_d0 ([] ++ fr_d0) [T_SELF] ([] ++ bbOld) := DropSum.trans_bb hds_st0 (hds_d0)
  have hds_st1 : DropSum sd_d0 S_st1 [] [T_SELF] [] := DropSum.of_stmts sd_d0 S_st1 [T_SELF] [] (by rw [hp1_4]; first | exact (hacc_0_d).hinv | exact ⟨((hacc_0_d).hinv).next_lo, ((hacc_0_d).hinv).live_pos_bounds, ((hacc_0_d).hinv).live_disj, ((hacc_0_d).hinv).alog_pos_bounds, ((hacc_0_d).hinv).alog_disj⟩) (by rw [hp1_4]) (by rw [hp1_4]) (by rw [hp1_4]) (by rw [hp1_4]) (by intro a ha; simp only [List.mem_singleton] at ha; simp (discharger := omega) [hp1_4, lookupL_set_self, lookupL_set_ne])
  have hacc_1_s : DropSum s S_st1 (([] ++ fr_d0) ++ []) [T_SELF] (([] ++ bbOld) ++ []) := DropSum.trans_bb hacc_0_d hds_st1
  have hds_st2 : DropSum S_st1 S_st2 [] [T_SELF] [] := DropSum.of_stmts S_st1 S_st2 [T_SELF] [] (by rw [hp2_2]; first | exact (hacc_1_s).hinv | exact ⟨((hacc_1_s).hinv).next_lo, ((hacc_1_s).hinv).live_pos_bounds, ((hacc_1_s).hinv).live_disj, ((hacc_1_s).hinv).alog_pos_bounds, ((hacc_1_s).hinv).alog_disj⟩) (by rw [hp2_2]) (by rw [hp2_2]) (by rw [hp2_2]) (by rw [hp2_2]) (by intro a ha; simp only [List.mem_singleton] at ha; simp (discharger := omega) [hp2_2, lookupL_set_self, lookupL_set_ne])
  have hacc_2_s : DropSum s S_st2 ((([] ++ fr_d0) ++ []) ++ []) [T_SELF] ((([] ++ bbOld) ++ []) ++ []) := DropSum.trans_bb hacc_1_s hds_st2
  have hx_st2 : lookupL S_st1.mem T_SELF = lookupL S_st2.mem T_SELF := by rw [hp2_2]
  have hhdr_fwd : lookupL S_st1.mem T_SELF = lookupL S_st2.mem T_SELF := hx_st2
  have hp1_hdr : lookupL S_st2.mem T_SELF = MVal.prod [lenV, onesV, MVal.opt (some (vecValA uBase cap xs.length))] := (hhdr_fwd.symm).trans (by simpa [vecValA] using hp1_2)
  have hp0_hinv : HeapInv S_st2 := (hacc_2_s).hinv
  have hp2_next : (S_st2).nextPtr = s.nextPtr := (hacc_2_s).next_eq
  have hp3_alog : (S_st2).allocLog = s.allocLog := (hacc_2_s).alog_eq
  have hp4_lsub : ∀ p, p ∈ (S_st2).live → p ∈ s.live := by intro p hp; exact ((hacc_2_s.live_iff p).mp hp).1
  have hp5_lback : ∀ p, p ∈ s.live → p.1 ∉ ((([] ++ bbOld) ++ []) ++ []) → p ∈ (S_st2).live := by
    intro p hp hnb
    apply (hacc_2_s.live_iff p).mpr
    refine ⟨hp, ?_⟩
    intro q hq hpeq
    apply hnb
    rw [hpeq]
    exact (hacc_2_s).freed_mem_bad q hq
  have hp6_frame : ∀ a, a ≠ T_SELF → (∀ q : Nat × Nat, q ∈ s.live → q.1 ∈ ((([] ++ bbOld) ++ []) ++ []) → ∀ i, i < q.2 / 8 → a ≠ q.1 + 8 * i) → lookupL (S_st2).mem a = lookupL s.mem a := by
    intro a ha hcond
    apply (hacc_2_s).frame a (by simp [ha])
    intro b sz hb i hi
    exact hcond (b, sz) ((hacc_2_s).freed_sub (b, sz) hb) ((hacc_2_s).freed_mem_bad (b, sz) hb) i hi
  have hp7_flog : ∀ p, p ∈ (S_st2).freeLog → p ∈ s.freeLog ∨ (p ∈ s.live ∧ p.1 ∈ ((([] ++ bbOld) ++ []) ++ [])) := by
    intro p hp
    rw [(hacc_2_s).flog_eq] at hp
    exact Or.elim (List.mem_append.mp hp) (fun h1 => Or.inl h1) (fun h2 => Or.inr ⟨(hacc_2_s).freed_sub p h2, (hacc_2_s).freed_mem_bad p h2⟩)
  have hp8_pwords : ∀ i, i < xs.length → lookupL (S_st2).mem (uBase + 8 * i) = lookupL s.mem (uBase + 8 * i) := by
    intro i hi
    exact (hacc_2_s).word_lookup_eq hinv uBase (cap * 8) xs.length (hplanes_live (by omega)) (by omega) (by simpa using hu_not_bbOld) (by intro k hk; simp only [List.mem_singleton]; omega) i hi
  have hpost_pack : ReplPostNz s S_st2 (MVal.prod [lenV, onesV, MVal.opt (some (vecValA uBase cap xs.length))]) ((([] ++ bbOld) ++ []) ++ []) uBase xs.length := by
    exact ⟨hp0_hinv, hp1_hdr, hp2_next, hp3_alog, hp4_lsub, hp5_lback, hp6_frame, hp7_flog, hp8_pwords, ⟨_, hacc_2_s⟩⟩
  refine ⟨(S_st2), ?_, ?_⟩
  · intro f hf
    exact hch_0 f (by omega)
  · exact hpost_pack


theorem repl_evalBlocks_allzero (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (uOld : Option MVal) (lenV onesV : MVal)
    (uBase cap : Nat) (xs : List W) (bbOld : List Nat)
    (h1 : lookupL locs 1 = some (MVal.ptr ⟨T_SELF, [], false⟩))
    (h2 : lookupL locs 2 = some (vecValA uBase cap xs.length))
    (hmem_hdr : lookupL s.mem T_SELF = some (MVal.prod [lenV, onesV, MVal.opt uOld]))
    (hinv : HeapInv s)
    (hlen_lt : xs.length < 18446744073709551616)
    (hcap_lt : cap < 18446744073709551616)
    (hu_ne_tself : uBase ≠ T_SELF)
    (hu_not_bbOld : uBase ∉ bbOld)
    (hvec_u : ∀ tv, uOld = some tv → ∃ uB cap, vecPtrCap tv = some (uB, cap))
    (hlive_u : ∀ tv uB cap, uOld = some tv → vecPtrCap tv = some (uB, cap) → 0 < cap → (uB, cap * 8) ∈ s.live)
    (ht_not_u : ∀ uB cap, (uB, cap * 8) ∈ s.live → ∀ i : Nat, T_SELF ≠ uB + 8 * i)
    (hbad_u : ∀ tv uB c, uOld = some tv → vecPtrCap tv = some (uB, c) → uB ∈ bbOld)
    (hwords : ∀ i, i < xs.length → lookupL s.mem (uBase + 8 * i) = some (MVal.u (nthW xs i)))
    (hho_word : ∀ i, i < xs.length → heapAddrOk s.live (uBase + 8 * i) = true)
    (hplanes_live : 0 < cap → (uBase, cap * 8) ∈ s.live)
    (hall : ∀ i, i < xs.length → nthW xs i = BitVec.ofNat 64 0) :
    ∃ s_fin, (∀ f, (10 * xs.length + 256) ≤ f → evalBlocks PROG f REPL_FN locs s 0 uw = Outcome.ok (MVal.prod []) s_fin) ∧
      ReplPostZero s s_fin (MVal.prod [lenV, onesV, MVal.opt none]) ((((([] ++ bbOld) ++ []) ++ []) ++ [uBase]) ++ []) := by
  have htail0 : ∀ (l' : List (Nat × MVal)) (s' : MState),
      lookupL l' 1 = some (MVal.ptr ⟨T_SELF, [], false⟩) →
      lookupL l' 2 = some (vecValA uBase cap xs.length) →
      lookupL l' 7 = some (MVal.b true) → s' = s →
      ∃ s_fin, (∀ f, (4 : Nat) ≤ f → evalBlocks PROG f REPL_FN l' s' 13 uw = Outcome.ok (MVal.prod []) s_fin) ∧
        ReplPostZero s s_fin (MVal.prod [lenV, onesV, MVal.opt none]) ((((([] ++ bbOld) ++ []) ++ []) ++ [uBase]) ++ []) := by
    intro l' s' hl1 hl2 hl7 hs'
    subst s'
    obtain ⟨s_fin, hrun, hpost⟩ := (repl_tail_zero (s := s) (locs := l') (uw := uw) (uOld := uOld) (lenV := lenV) (onesV := onesV) (uBase := uBase) (cap := cap) (xs := xs) (bbOld := bbOld) (h1 := hl1) (h2 := hl2) (hmem_hdr := hmem_hdr) (hinv := hinv) (hlen_lt := hlen_lt) (hcap_lt := hcap_lt) (hu_ne_tself := hu_ne_tself) (hu_not_bbOld := hu_not_bbOld) (hvec_u := hvec_u) (hlive_u := hlive_u) (ht_not_u := ht_not_u) (hbad_u := hbad_u) (h7 := hl7) (hplanes_live := hplanes_live))
    exact ⟨s_fin, (by intro f hf; exact hrun f (by omega)), hpost⟩
  have hinv_b0 : ReplLocsInv uBase cap xs 0 (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (locs) 7 (MVal.b (true))) 11 (MVal.ptr (PRef.mk (uBase) [] false))) 9 (MVal.ptr (PRef.mk (uBase) [] false))) 10 (MVal.u ((BitVec.ofNat 64 xs.length)))) 8 (MVal.fat (uBase) ((BitVec.ofNat 64 xs.length)))) 17 (MVal.fat (uBase) ((BitVec.ofNat 64 xs.length)))) 13 (MVal.fat (uBase) ((BitVec.ofNat 64 xs.length)))) 19 (MVal.fat (uBase) ((BitVec.ofNat 64 xs.length)))) 18 (MVal.ptr (PRef.mk (uBase) [] false))) 12 (MVal.ptr (PRef.mk (uBase) [] false))) 16 (MVal.ptr (PRef.mk (uBase) [] false))) 15 (MVal.ptr (PRef.mk ((uBase + 8 * ((BitVec.ofNat 64 xs.length)).toNat)) [] false))) 14 (MVal.ptr (PRef.mk ((uBase + 8 * ((BitVec.ofNat 64 xs.length)).toNat)) [] false))) 3 (MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.ptr (PRef.mk ((uBase + 8 * ((BitVec.ofNat 64 xs.length)).toNat)) [] false)), (MVal.prod [])])) := by
    refine ⟨?_, ?_, ?_, ?_⟩
    all_goals simp (discharger := omega) [lookupL_set_self, lookupL_set_ne, bv64_toNat_ofNat_lt, replIterVal, vecValA, h1, h2] <;> (try omega)
  have hloop := repl_scan_allzero_loop uBase cap xs s uw hlen_lt hwords hho_word hall 4 (fun sf => ReplPostZero s sf (MVal.prod [lenV, onesV, MVal.opt none]) ((((([] ++ bbOld) ++ []) ++ []) ++ [uBase]) ++ [])) htail0 xs.length 0 ((setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (locs) 7 (MVal.b (true))) 11 (MVal.ptr (PRef.mk (uBase) [] false))) 9 (MVal.ptr (PRef.mk (uBase) [] false))) 10 (MVal.u ((BitVec.ofNat 64 xs.length)))) 8 (MVal.fat (uBase) ((BitVec.ofNat 64 xs.length)))) 17 (MVal.fat (uBase) ((BitVec.ofNat 64 xs.length)))) 13 (MVal.fat (uBase) ((BitVec.ofNat 64 xs.length)))) 19 (MVal.fat (uBase) ((BitVec.ofNat 64 xs.length)))) 18 (MVal.ptr (PRef.mk (uBase) [] false))) 12 (MVal.ptr (PRef.mk (uBase) [] false))) 16 (MVal.ptr (PRef.mk (uBase) [] false))) 15 (MVal.ptr (PRef.mk ((uBase + 8 * ((BitVec.ofNat 64 xs.length)).toNat)) [] false))) 14 (MVal.ptr (PRef.mk ((uBase + 8 * ((BitVec.ofNat 64 xs.length)).toNat)) [] false))) 3 (MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.ptr (PRef.mk ((uBase + 8 * ((BitVec.ofNat 64 xs.length)).toNat)) [] false)), (MVal.prod [])]))) (by omega) hinv_b0
  obtain ⟨s_fin, hrun_loop, hpost_loop⟩ := hloop
  refine ⟨s_fin, ?_, hpost_loop⟩
  intro f hf
  have hseg := (repl_seg_b0_inv (s := s) (locs := locs) (uw := uw) (r := (Outcome.ok (MVal.prod []) s_fin)) (K_tail := (10 * xs.length + (4 + 32))) (uBase := uBase) (cap := cap) (xs := xs) (h1 := h1) (h2 := h2) (hlen_lt := hlen_lt) (hcont := (by intro f' hf'; exact hrun_loop f' hf')))
  exact hseg f (by omega)


theorem repl_evalBlocks_nz (s : MState) (locs : List (Nat × MVal)) (uw : UwState)
    (uOld : Option MVal) (lenV onesV : MVal)
    (uBase cap : Nat) (xs : List W) (bbOld : List Nat)
    (h1 : lookupL locs 1 = some (MVal.ptr ⟨T_SELF, [], false⟩))
    (h2 : lookupL locs 2 = some (vecValA uBase cap xs.length))
    (hmem_hdr : lookupL s.mem T_SELF = some (MVal.prod [lenV, onesV, MVal.opt uOld]))
    (hinv : HeapInv s)
    (hlen_lt : xs.length < 18446744073709551616)
    (hcap_lt : cap < 18446744073709551616)
    (hu_ne_tself : uBase ≠ T_SELF)
    (hu_not_bbOld : uBase ∉ bbOld)
    (hvec_u : ∀ tv, uOld = some tv → ∃ uB cap, vecPtrCap tv = some (uB, cap))
    (hlive_u : ∀ tv uB cap, uOld = some tv → vecPtrCap tv = some (uB, cap) → 0 < cap → (uB, cap * 8) ∈ s.live)
    (ht_not_u : ∀ uB cap, (uB, cap * 8) ∈ s.live → ∀ i : Nat, T_SELF ≠ uB + 8 * i)
    (hbad_u : ∀ tv uB c, uOld = some tv → vecPtrCap tv = some (uB, c) → uB ∈ bbOld)
    (hwords : ∀ i, i < xs.length → lookupL s.mem (uBase + 8 * i) = some (MVal.u (nthW xs i)))
    (hho_word : ∀ i, i < xs.length → heapAddrOk s.live (uBase + 8 * i) = true)
    (hplanes_live : 0 < cap → (uBase, cap * 8) ∈ s.live)
    (hu_gt_tself : T_SELF < uBase)
    (j0 : Nat) (hj0_lt : j0 < xs.length) (hval : nthW xs j0 ≠ BitVec.ofNat 64 0)
    (hpre0 : ∀ i, i < j0 → nthW xs i = BitVec.ofNat 64 0)
    (hlen_le_cap : xs.length ≤ cap) :
    ∃ s_fin, (∀ f, (10 * j0 + 256) ≤ f → evalBlocks PROG f REPL_FN locs s 0 uw = Outcome.ok (MVal.prod []) s_fin) ∧
      ReplPostNz s s_fin (MVal.prod [lenV, onesV, MVal.opt (some (vecValA uBase cap xs.length))]) ((([] ++ bbOld) ++ []) ++ []) uBase xs.length := by
  have htail0 : ∀ (l' : List (Nat × MVal)) (s' : MState),
      lookupL l' 1 = some (MVal.ptr ⟨T_SELF, [], false⟩) →
      lookupL l' 2 = some (vecValA uBase cap xs.length) → s' = s →
      ∃ s_fin, (∀ f, (3 : Nat) ≤ f → evalBlocks PROG f REPL_FN l' s' 12 uw = Outcome.ok (MVal.prod []) s_fin) ∧
        ReplPostNz s s_fin (MVal.prod [lenV, onesV, MVal.opt (some (vecValA uBase cap xs.length))]) ((([] ++ bbOld) ++ []) ++ []) uBase xs.length := by
    intro l' s' hl1 hl2 hs'
    subst s'
    obtain ⟨s_fin, hrun, hpost⟩ := (repl_tail_nz (s := s) (locs := l') (uw := uw) (uOld := uOld) (lenV := lenV) (onesV := onesV) (uBase := uBase) (cap := cap) (xs := xs) (bbOld := bbOld) (h1 := hl1) (h2 := hl2) (hmem_hdr := hmem_hdr) (hinv := hinv) (hlen_lt := hlen_lt) (hcap_lt := hcap_lt) (hu_ne_tself := hu_ne_tself) (hu_not_bbOld := hu_not_bbOld) (hu_gt_tself := hu_gt_tself) (hvec_u := hvec_u) (hlive_u := hlive_u) (ht_not_u := ht_not_u) (hbad_u := hbad_u) (hplanes_live := hplanes_live) (hlen_le_cap := hlen_le_cap))
    exact ⟨s_fin, (by intro f hf; exact hrun f (by omega)), hpost⟩
  have hinv_b0 : ReplLocsInv uBase cap xs 0 (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (locs) 7 (MVal.b (true))) 11 (MVal.ptr (PRef.mk (uBase) [] false))) 9 (MVal.ptr (PRef.mk (uBase) [] false))) 10 (MVal.u ((BitVec.ofNat 64 xs.length)))) 8 (MVal.fat (uBase) ((BitVec.ofNat 64 xs.length)))) 17 (MVal.fat (uBase) ((BitVec.ofNat 64 xs.length)))) 13 (MVal.fat (uBase) ((BitVec.ofNat 64 xs.length)))) 19 (MVal.fat (uBase) ((BitVec.ofNat 64 xs.length)))) 18 (MVal.ptr (PRef.mk (uBase) [] false))) 12 (MVal.ptr (PRef.mk (uBase) [] false))) 16 (MVal.ptr (PRef.mk (uBase) [] false))) 15 (MVal.ptr (PRef.mk ((uBase + 8 * ((BitVec.ofNat 64 xs.length)).toNat)) [] false))) 14 (MVal.ptr (PRef.mk ((uBase + 8 * ((BitVec.ofNat 64 xs.length)).toNat)) [] false))) 3 (MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.ptr (PRef.mk ((uBase + 8 * ((BitVec.ofNat 64 xs.length)).toNat)) [] false)), (MVal.prod [])])) := by
    refine ⟨?_, ?_, ?_, ?_⟩
    all_goals simp (discharger := omega) [lookupL_set_self, lookupL_set_ne, bv64_toNat_ofNat_lt, replIterVal, vecValA, h1, h2] <;> (try omega)
  have hloop := repl_scan_first_ne_loop uBase cap xs s uw hlen_lt hwords hho_word j0 hj0_lt hval hpre0 3 (fun sf => ReplPostNz s sf (MVal.prod [lenV, onesV, MVal.opt (some (vecValA uBase cap xs.length))]) ((([] ++ bbOld) ++ []) ++ []) uBase xs.length) htail0 j0 0 ((setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal (locs) 7 (MVal.b (true))) 11 (MVal.ptr (PRef.mk (uBase) [] false))) 9 (MVal.ptr (PRef.mk (uBase) [] false))) 10 (MVal.u ((BitVec.ofNat 64 xs.length)))) 8 (MVal.fat (uBase) ((BitVec.ofNat 64 xs.length)))) 17 (MVal.fat (uBase) ((BitVec.ofNat 64 xs.length)))) 13 (MVal.fat (uBase) ((BitVec.ofNat 64 xs.length)))) 19 (MVal.fat (uBase) ((BitVec.ofNat 64 xs.length)))) 18 (MVal.ptr (PRef.mk (uBase) [] false))) 12 (MVal.ptr (PRef.mk (uBase) [] false))) 16 (MVal.ptr (PRef.mk (uBase) [] false))) 15 (MVal.ptr (PRef.mk ((uBase + 8 * ((BitVec.ofNat 64 xs.length)).toNat)) [] false))) 14 (MVal.ptr (PRef.mk ((uBase + 8 * ((BitVec.ofNat 64 xs.length)).toNat)) [] false))) 3 (MVal.prod [(MVal.ptr (PRef.mk (uBase) [] false)), (MVal.ptr (PRef.mk ((uBase + 8 * ((BitVec.ofNat 64 xs.length)).toNat)) [] false)), (MVal.prod [])]))) (by omega) (by omega) hinv_b0
  obtain ⟨s_fin, hrun_loop, hpost_loop⟩ := hloop
  refine ⟨s_fin, ?_, hpost_loop⟩
  intro f hf
  have hseg := (repl_seg_b0_inv (s := s) (locs := locs) (uw := uw) (r := (Outcome.ok (MVal.prod []) s_fin)) (K_tail := (10 * j0 + (3 + 32))) (uBase := uBase) (cap := cap) (xs := xs) (h1 := h1) (h2 := h2) (hlen_lt := hlen_lt) (hcont := (by intro f' hf'; exact hrun_loop f' hf')))
  exact hseg f (by omega)


theorem evalFn_repl_bridge (f : Nat) (s : MState) (a b : MVal) :
    evalFn PROG f FID_REPL s [a, b] = evalBlocks PROG f REPL_FN [(1, a), (2, b)] s REPL_FN.entry initUw := by
  rfl

theorem repl_hloc_bridge (a b : MVal) :
    initLocals REPL_FN [a, b] = some [(1, a), (2, b)] := by
  rfl


theorem repl_evalFn_allzero (s : MState) (uBase cap : Nat) (xs : List W) (uOld : Option MVal) (lenV onesV : MVal) (bbOld : List Nat)
    (hmem_hdr : lookupL s.mem T_SELF = some (MVal.prod [lenV, onesV, MVal.opt uOld]))
    (hinv : HeapInv s)
    (hlen_lt : xs.length < 18446744073709551616)
    (hcap_lt : cap < 18446744073709551616)
    (hu_ne_tself : uBase ≠ T_SELF)
    (hu_not_bbOld : uBase ∉ bbOld)
    (hvec_u : ∀ tv, uOld = some tv → ∃ uB cap, vecPtrCap tv = some (uB, cap))
    (hlive_u : ∀ tv uB cap, uOld = some tv → vecPtrCap tv = some (uB, cap) → 0 < cap → (uB, cap * 8) ∈ s.live)
    (ht_not_u : ∀ uB cap, (uB, cap * 8) ∈ s.live → ∀ i : Nat, T_SELF ≠ uB + 8 * i)
    (hbad_u : ∀ tv uB c, uOld = some tv → vecPtrCap tv = some (uB, c) → uB ∈ bbOld)
    (hwords : ∀ i, i < xs.length → lookupL s.mem (uBase + 8 * i) = some (MVal.u (nthW xs i)))
    (hho_word : ∀ i, i < xs.length → heapAddrOk s.live (uBase + 8 * i) = true)
    (hplanes_live : 0 < cap → (uBase, cap * 8) ∈ s.live)
    (hall : ∀ i, i < xs.length → nthW xs i = BitVec.ofNat 64 0) :
    ∃ s_fin, (∀ f, (10 * xs.length + 256) ≤ f → evalFn PROG f FID_REPL s [(MVal.ptr ⟨T_SELF, [], false⟩), (vecValA uBase cap xs.length)] = Outcome.ok (MVal.prod []) s_fin) ∧
      ReplPostZero s s_fin (MVal.prod [lenV, onesV, MVal.opt none]) ((((([] ++ bbOld) ++ []) ++ []) ++ [uBase]) ++ []) := by
  obtain ⟨s_fin, hrun, hpost⟩ := repl_evalBlocks_allzero s [(1, (MVal.ptr ⟨T_SELF, [], false⟩)), (2, (vecValA uBase cap xs.length))] initUw
    (uOld := uOld) (lenV := lenV) (onesV := onesV) (uBase := uBase) (cap := cap) (xs := xs) (bbOld := bbOld)
    (h1 := (by simp [lookupL])) (h2 := (by simp [lookupL]))
    (hmem_hdr := hmem_hdr) (hinv := hinv) (hlen_lt := hlen_lt) (hcap_lt := hcap_lt)
    (hu_ne_tself := hu_ne_tself) (hu_not_bbOld := hu_not_bbOld)
    (hvec_u := hvec_u) (hlive_u := hlive_u) (ht_not_u := ht_not_u) (hbad_u := hbad_u)
    (hwords := hwords) (hho_word := hho_word) (hplanes_live := hplanes_live) (hall := hall)
  refine ⟨s_fin, ?_, hpost⟩
  intro f hf
  rw [evalFn_repl_bridge]
  exact hrun f hf


theorem repl_evalFn_nz (s : MState) (uBase cap : Nat) (xs : List W) (uOld : Option MVal) (lenV onesV : MVal) (bbOld : List Nat)
    (hmem_hdr : lookupL s.mem T_SELF = some (MVal.prod [lenV, onesV, MVal.opt uOld]))
    (hinv : HeapInv s)
    (hlen_lt : xs.length < 18446744073709551616)
    (hcap_lt : cap < 18446744073709551616)
    (hu_ne_tself : uBase ≠ T_SELF)
    (hu_gt_tself : T_SELF < uBase)
    (hu_not_bbOld : uBase ∉ bbOld)
    (hvec_u : ∀ tv, uOld = some tv → ∃ uB cap, vecPtrCap tv = some (uB, cap))
    (hlive_u : ∀ tv uB cap, uOld = some tv → vecPtrCap tv = some (uB, cap) → 0 < cap → (uB, cap * 8) ∈ s.live)
    (ht_not_u : ∀ uB cap, (uB, cap * 8) ∈ s.live → ∀ i : Nat, T_SELF ≠ uB + 8 * i)
    (hbad_u : ∀ tv uB c, uOld = some tv → vecPtrCap tv = some (uB, c) → uB ∈ bbOld)
    (hwords : ∀ i, i < xs.length → lookupL s.mem (uBase + 8 * i) = some (MVal.u (nthW xs i)))
    (hho_word : ∀ i, i < xs.length → heapAddrOk s.live (uBase + 8 * i) = true)
    (hu_gt_tself : T_SELF < uBase)
    (hplanes_live : 0 < cap → (uBase, cap * 8) ∈ s.live)
    (j0 : Nat) (hj0_lt : j0 < xs.length) (hval : nthW xs j0 ≠ BitVec.ofNat 64 0)
    (hpre0 : ∀ i, i < j0 → nthW xs i = BitVec.ofNat 64 0)
    (hlen_le_cap : xs.length ≤ cap) :
    ∃ s_fin, (∀ f, (10 * j0 + 256) ≤ f → evalFn PROG f FID_REPL s [(MVal.ptr ⟨T_SELF, [], false⟩), (vecValA uBase cap xs.length)] = Outcome.ok (MVal.prod []) s_fin) ∧
      ReplPostNz s s_fin (MVal.prod [lenV, onesV, MVal.opt (some (vecValA uBase cap xs.length))]) ((([] ++ bbOld) ++ []) ++ []) uBase xs.length := by
  obtain ⟨s_fin, hrun, hpost⟩ := repl_evalBlocks_nz s [(1, (MVal.ptr ⟨T_SELF, [], false⟩)), (2, (vecValA uBase cap xs.length))] initUw
    (uOld := uOld) (lenV := lenV) (onesV := onesV) (uBase := uBase) (cap := cap) (xs := xs) (bbOld := bbOld)
    (h1 := (by simp [lookupL])) (h2 := (by simp [lookupL]))
    (hmem_hdr := hmem_hdr) (hinv := hinv) (hlen_lt := hlen_lt) (hcap_lt := hcap_lt)
    (hu_ne_tself := hu_ne_tself) (hu_not_bbOld := hu_not_bbOld) (hu_gt_tself := hu_gt_tself)
    (hvec_u := hvec_u) (hlive_u := hlive_u) (ht_not_u := ht_not_u) (hbad_u := hbad_u)
    (hwords := hwords) (hho_word := hho_word) (hplanes_live := hplanes_live)
    (j0 := j0) (hj0_lt := hj0_lt) (hval := hval) (hpre0 := hpre0) (hlen_le_cap := hlen_le_cap)
  refine ⟨s_fin, ?_, hpost⟩
  intro f hf
  rw [evalFn_repl_bridge]
  exact hrun f hf


end MirAlloc
