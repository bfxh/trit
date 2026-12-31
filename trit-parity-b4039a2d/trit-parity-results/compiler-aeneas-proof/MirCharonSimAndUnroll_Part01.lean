import MirCharonSimAndIter
import MirCharonSimLoopStep

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option linter.deprecated false
set_option maxHeartbeats 4000000
set_option maxRecDepth 100000

namespace MirAlloc
attribute [local instance] Classical.propDecidable

-- ============================================================
-- BB-path loop state family (mirrors MirAllocLoopStateDefsC.loopStateAt_and_bb,
-- but with variable base address oBase and mask built from (lastM : Nat)).
-- ============================================================

def andLBbStepS (oBase sBitLen algTag lastM : Nat) (ones1 ones2 : List W) (w : Nat) (s : MState) : MState :=
  { s with mem := setLocal s.mem (oBase + 8 * w) (MVal.u ((specWordAnd (nthW ones1 w) (nthW ones2 w) 0#64 0#64 (specMaskOf w sBitLen (BitVec.ofNat 64 lastM)) algTag).1)) }

def andLBbState (oBase sBitLen algTag lastM : Nat) (ones1 ones2 : List W) : Nat → MState → MState
  | 0, s => s
  | n + 1, s => andLBbStepS oBase sBitLen algTag lastM ones1 ones2 n (andLBbState oBase sBitLen algTag lastM ones1 ones2 n s)

theorem andLBbState_zero (oBase sBitLen algTag lastM : Nat) (ones1 ones2 : List W) (s : MState) :
    andLBbState oBase sBitLen algTag lastM ones1 ones2 0 s = s := rfl

theorem andLBbState_succ (oBase sBitLen algTag lastM : Nat) (ones1 ones2 : List W) (n : Nat) (s : MState) :
    andLBbState oBase sBitLen algTag lastM ones1 ones2 (n + 1) s =
      andLBbStepS oBase sBitLen algTag lastM ones1 ones2 n (andLBbState oBase sBitLen algTag lastM ones1 ones2 n s) := rfl

theorem andLBbState_live (oBase sBitLen algTag lastM : Nat) (ones1 ones2 : List W) (w : Nat) (s : MState) :
    (andLBbState oBase sBitLen algTag lastM ones1 ones2 w s).live = s.live := by
  induction w with
  | zero => rfl
  | succ n ih =>
      rw [andLBbState_succ]
      simp only [andLBbStepS]
      exact ih

theorem lookupL_andLBbState_of_ne (oBase sBitLen algTag lastM : Nat) (ones1 ones2 : List W)
    (w : Nat) (s : MState) (addr : Nat)
    (hne : ∀ j, j < w → addr ≠ oBase + 8 * j) :
    lookupL (andLBbState oBase sBitLen algTag lastM ones1 ones2 w s).mem addr = lookupL s.mem addr := by
  induction w with
  | zero => rfl
  | succ n ih =>
      have h1 : addr ≠ oBase + 8 * n := hne n (Nat.lt_succ_self n)
      have h2 : ∀ j, j < n → addr ≠ oBase + 8 * j := fun j hj => hne j (Nat.lt_trans hj (Nat.lt_succ_self n))
      rw [andLBbState_succ]
      simp only [andLBbStepS]
      rw [lookupL_set_ne _ _ _ _ (Ne.symm h1)]
      exact ih h2

theorem lookupL_andLBbState_memT (oBase sBitLen algTag lastM : Nat) (ones1 ones2 : List W)
    (w : Nat) (s : MState) (hsep : ∀ j, j < w → T_SELF ≠ oBase + 8 * j) :
    lookupL (andLBbState oBase sBitLen algTag lastM ones1 ones2 w s).mem T_SELF = lookupL s.mem T_SELF :=
  lookupL_andLBbState_of_ne oBase sBitLen algTag lastM ones1 ones2 w s T_SELF (fun j hj => hsep j hj)

theorem lookupL_andLBbState_memO (oBase sBitLen algTag lastM : Nat) (ones1 ones2 : List W)
    (w : Nat) (s : MState) (hsep : ∀ j, j < w → T_OTHER ≠ oBase + 8 * j) :
    lookupL (andLBbState oBase sBitLen algTag lastM ones1 ones2 w s).mem T_OTHER = lookupL s.mem T_OTHER :=
  lookupL_andLBbState_of_ne oBase sBitLen algTag lastM ones1 ones2 w s T_OTHER (fun j hj => hsep j hj)

theorem lookupL_andLBbState_self (oBase sBitLen algTag lastM : Nat) (ones1 ones2 : List W)
    (w : Nat) (s : MState) :
    lookupL (andLBbState oBase sBitLen algTag lastM ones1 ones2 w s).mem (oBase + 8 * w)
      = lookupL s.mem (oBase + 8 * w) := by
  apply lookupL_andLBbState_of_ne
  intro j hj
  omega

theorem lookupL_andLBbState_other (oBase o2Base sBitLen algTag lastM : Nat) (ones1 ones2 : List W)
    (w : Nat) (s : MState) (hsep : ∀ i j, i ≤ w → j < w → o2Base + 8 * i ≠ oBase + 8 * j) :
    lookupL (andLBbState oBase sBitLen algTag lastM ones1 ones2 w s).mem (o2Base + 8 * w)
      = lookupL s.mem (o2Base + 8 * w) :=
  lookupL_andLBbState_of_ne oBase sBitLen algTag lastM ones1 ones2 w s (o2Base + 8 * w)
    (fun j hj => hsep w j (le_refl w) hj)

-- ============================================================
-- Static hypotheses and per-iteration invariant for the BB path.
-- ============================================================

structure AndLBbStaticBase1
    (sInit : MState) (algTag sBitLen lastM nWords : Nat) (ones1 ones2 : List W)
    (oBase oCap oLen o2Base o2Cap o2Len : Nat) : Prop where
  halg3 : algTag < 3
  hbl : sBitLen < 18446744073709551616
  hnb : nWords < 18446744073709551616
  hoc : oCap < 18446744073709551616
  hol : oLen < 18446744073709551616
  hoc2 : o2Cap < 18446744073709551616
  hol2 : o2Len < 18446744073709551616
  hleO : nWords ≤ oLen
  hleO2 : nWords ≤ o2Len
  hmemT0 : lookupL sInit.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt none])
  hmemO0 : lookupL sInit.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt none])
  hokT : heapAddrOk sInit.live T_SELF = true
  hokO : heapAddrOk sInit.live T_OTHER = true
  honesAll : ∀ i, i < nWords → lookupL sInit.mem (oBase + 8 * i) = some (MVal.u (nthW ones1 i))
  hotherAll : ∀ i, i < nWords → lookupL sInit.mem (o2Base + 8 * i) = some (MVal.u (nthW ones2 i))
  hokOnesAll : ∀ i, i < nWords → heapAddrOk sInit.live (oBase + 8 * i) = true

structure AndLBbStatic
    (sInit : MState) (algTag sBitLen lastM nWords : Nat) (ones1 ones2 : List W)
    (oBase oCap oLen o2Base o2Cap o2Len : Nat) : Prop extends AndLBbStaticBase1 sInit algTag sBitLen lastM nWords ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len where
  hokOtherAll : ∀ i, i < nWords → heapAddrOk sInit.live (o2Base + 8 * i) = true
  hsepT : ∀ i, i < nWords → T_SELF ≠ oBase + 8 * i
  hsepO : ∀ i, i < nWords → T_OTHER ≠ oBase + 8 * i
  hsepO2 : ∀ i j, i < nWords → j < nWords → o2Base + 8 * i ≠ oBase + 8 * j

structure AndLBbInv (algTag sBitLen lastM nWords oBase : Nat) (w : Nat) (locs : List (Nat × MVal)) : Prop where
  slot1 : lookupL locs (encSlot 1 1) = some (MVal.ptr (PRef.mk T_SELF [] false))
  slot2 : lookupL locs (encSlot 1 2) = some (MVal.ptr (PRef.mk T_OTHER [] false))
  slot3 : lookupL locs (encSlot 1 3) = some (MVal.en algTag [])
  slot11 : lookupL locs (encSlot 1 11) = some (MVal.u (BitVec.ofNat 64 lastM))
  slot17 : lookupL locs (encSlot 1 17) = some (MVal.opt none)
  slot26 : lookupL locs (encSlot 1 26) = some (MVal.prod [MVal.u (BitVec.ofNat 64 w), MVal.u (BitVec.ofNat 64 nWords)])

-- ============================================================
-- Single iteration: w -> w + 1 (BB path).
-- ============================================================

theorem andLBb_step
    (sInit : MState) (algTag sBitLen lastM nWords : Nat) (ones1 ones2 : List W)
    (oBase oCap oLen o2Base o2Cap o2Len nf0 w : Nat)
    (hstat : AndLBbStatic sInit algTag sBitLen lastM nWords ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len)
    (hnf0 : 2 ≤ nf0) (hwlt : w < nWords) (locs : List (Nat × MVal))
    (hinv : AndLBbInv algTag sBitLen lastM nWords oBase w locs) :
    ∃ locs' : List (Nat × MVal),
      AndLBbInv algTag sBitLen lastM nWords oBase (w + 1) locs' ∧
      EvalSpec (.inStmts AND_BODY (CEnv.mk locs (andLBbState oBase sBitLen algTag lastM ones1 ones2 w sInit) initUw 1 (nf0 + w)))
        (.cCont 0 (CEnv.mk locs' (andLBbState oBase sBitLen algTag lastM ones1 ones2 (w + 1) sInit) initUw 1 (nf0 + w + 1))) := by
  have hw64 : w < 18446744073709551616 := by have := hstat.hnb; omega
  have hw1 : w + 1 < 18446744073709551616 := by have := hstat.hnb; omega
  have hwlo : w < oLen := by have := hstat.hleO; omega
  have hwlo2 : w < o2Len := by have := hstat.hleO2; omega
  have hlive := andLBbState_live oBase sBitLen algTag lastM ones1 ones2 w sInit
  have hmemT : lookupL (andLBbState oBase sBitLen algTag lastM ones1 ones2 w sInit).mem T_SELF =
      some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt none]) := by
    rw [lookupL_andLBbState_memT oBase sBitLen algTag lastM ones1 ones2 w sInit
      (fun j hj => hstat.hsepT j (lt_trans hj hwlt))]
    exact hstat.hmemT0
  have hmemO : lookupL (andLBbState oBase sBitLen algTag lastM ones1 ones2 w sInit).mem T_OTHER =
      some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt none]) := by
    rw [lookupL_andLBbState_memO oBase sBitLen algTag lastM ones1 ones2 w sInit
      (fun j hj => hstat.hsepO j (lt_trans hj hwlt))]
    exact hstat.hmemO0
  have honesW : lookupL (andLBbState oBase sBitLen algTag lastM ones1 ones2 w sInit).mem (oBase + 8 * w)
      = some (MVal.u (nthW ones1 w)) := by
    rw [lookupL_andLBbState_self oBase sBitLen algTag lastM ones1 ones2 w sInit]
    exact hstat.honesAll w hwlt
  have hOtherW : lookupL (andLBbState oBase sBitLen algTag lastM ones1 ones2 w sInit).mem (o2Base + 8 * w)
      = some (MVal.u (nthW ones2 w)) := by
    rw [lookupL_andLBbState_other oBase o2Base sBitLen algTag lastM ones1 ones2 w sInit
      (fun i j hi hj => hstat.hsepO2 i j (lt_of_le_of_lt hi hwlt) (lt_trans hj hwlt))]
    exact hstat.hotherAll w hwlt
  have hokOnes : heapAddrOk (andLBbState oBase sBitLen algTag lastM ones1 ones2 w sInit).live (oBase + 8 * w) = true := by
    rw [hlive]; exact hstat.hokOnesAll w hwlt
  have hokOther : heapAddrOk (andLBbState oBase sBitLen algTag lastM ones1 ones2 w sInit).live (o2Base + 8 * w) = true := by
    rw [hlive]; exact hstat.hokOtherAll w hwlt
  have hokT : heapAddrOk (andLBbState oBase sBitLen algTag lastM ones1 ones2 w sInit).live T_SELF = true := by
    rw [hlive]; exact hstat.hokT
  have hself : readAtRef (andLBbState oBase sBitLen algTag lastM ones1 ones2 w sInit) locs (PRef.mk T_SELF [] false)
      = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt none]) :=
    andL_readAtRef_addr_nil hokT hmemT
  obtain ⟨locsF, hS1, hS2, hS3, hS11, hS17, hS26, hS49, hE⟩ :=
    andL_step_bb locs (andLBbState oBase sBitLen algTag lastM ones1 ones2 w sInit) (nf0 + w) w nWords algTag sBitLen
      oBase oCap oLen o2Base o2Cap o2Len lastM (nthW ones1 w) (nthW ones2 w)
      hstat.halg3 (by omega) hw1 hstat.hbl hw64 hstat.hnb hwlt hwlo hstat.hoc hstat.hol hwlo2 hstat.hoc2 hstat.hol2
      hinv.slot1 hinv.slot2 hinv.slot3 hinv.slot11 hinv.slot17 hinv.slot26
      hself hmemT hokOnes honesW hmemO hokOther hOtherW
  refine ⟨locsF, ⟨hS1, hS2, hS3, hS11, hS17, hS26⟩, ?_⟩
  have hst : andLBbState oBase sBitLen algTag lastM ones1 ones2 (w + 1) sInit =
      { andLBbState oBase sBitLen algTag lastM ones1 ones2 w sInit with
        mem := setLocal (andLBbState oBase sBitLen algTag lastM ones1 ones2 w sInit).mem (oBase + 8 * w)
          (MVal.u ((specWordAnd (nthW ones1 w) (nthW ones2 w) 0#64 0#64 (specMaskOf w sBitLen (BitVec.ofNat 64 lastM)) algTag).1)) } := by
    rw [andLBbState_succ]
    rfl
  rw [hst]
  exact hE

-- ============================================================
-- Choice sequence of iteration envs and w-step unrolling.
-- ============================================================

noncomputable def andLBbNext
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 : List W)
    (oBase oCap oLen o2Base o2Cap o2Len : Nat) (w : Nat) (locs : List (Nat × MVal)) : List (Nat × MVal) :=
  if h : ∃ l', AndLBbInv algTag sBitLen lastM nWords oBase (w + 1) l' ∧
      EvalSpec (.inStmts AND_BODY (CEnv.mk locs (andLBbState oBase sBitLen algTag lastM ones1 ones2 w sInit) initUw 1 (nf0 + w)))
        (.cCont 0 (CEnv.mk l' (andLBbState oBase sBitLen algTag lastM ones1 ones2 (w + 1) sInit) initUw 1 (nf0 + w + 1))) then
    Classical.choose h
  else []

theorem andLBbNext_spec
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 : List W)
    (oBase oCap oLen o2Base o2Cap o2Len : Nat) (w : Nat) (locs : List (Nat × MVal))
    (h : ∃ l', AndLBbInv algTag sBitLen lastM nWords oBase (w + 1) l' ∧
      EvalSpec (.inStmts AND_BODY (CEnv.mk locs (andLBbState oBase sBitLen algTag lastM ones1 ones2 w sInit) initUw 1 (nf0 + w)))
        (.cCont 0 (CEnv.mk l' (andLBbState oBase sBitLen algTag lastM ones1 ones2 (w + 1) sInit) initUw 1 (nf0 + w + 1)))) :
    AndLBbInv algTag sBitLen lastM nWords oBase (w + 1)
        (andLBbNext sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len w locs) ∧
      EvalSpec (.inStmts AND_BODY (CEnv.mk locs (andLBbState oBase sBitLen algTag lastM ones1 ones2 w sInit) initUw 1 (nf0 + w)))
        (.cCont 0 (CEnv.mk (andLBbNext sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len w locs)
          (andLBbState oBase sBitLen algTag lastM ones1 ones2 (w + 1) sInit) initUw 1 (nf0 + w + 1))) := by
  unfold andLBbNext
  rw [dif_pos h]
  exact Classical.choose_spec h

noncomputable def andLBbEnvSeq
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 : List W)
    (oBase oCap oLen o2Base o2Cap o2Len : Nat) (locs0 : List (Nat × MVal)) : Nat → CEnv
  | 0 => CEnv.mk locs0 (andLBbState oBase sBitLen algTag lastM ones1 ones2 0 sInit) initUw 1 nf0
  | w + 1 => CEnv.mk
      (andLBbNext sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len w
        (andLBbEnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 w).locs)
      (andLBbState oBase sBitLen algTag lastM ones1 ones2 (w + 1) sInit) initUw 1 (nf0 + w + 1)

theorem andLBbEnvSeq_zero
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 : List W)
    (oBase oCap oLen o2Base o2Cap o2Len : Nat) (locs0 : List (Nat × MVal)) :
    andLBbEnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 0 =
      CEnv.mk locs0 (andLBbState oBase sBitLen algTag lastM ones1 ones2 0 sInit) initUw 1 nf0 := rfl

theorem andLBbEnvSeq_succ
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 : List W)
    (oBase oCap oLen o2Base o2Cap o2Len : Nat) (locs0 : List (Nat × MVal)) (w : Nat) :
    andLBbEnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 (w + 1) =
      CEnv.mk
        (andLBbNext sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len w
          (andLBbEnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 w).locs)
        (andLBbState oBase sBitLen algTag lastM ones1 ones2 (w + 1) sInit) initUw 1 (nf0 + w + 1) := rfl

theorem andLBbEnvSeq_eq
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 : List W)
    (oBase oCap oLen o2Base o2Cap o2Len : Nat) (locs0 : List (Nat × MVal)) (w : Nat) :
    andLBbEnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 w =
      CEnv.mk (andLBbEnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 w).locs
        (andLBbState oBase sBitLen algTag lastM ones1 ones2 w sInit) initUw 1 (nf0 + w) := by
  cases w with
  | zero => rfl
  | succ n =>
      simp only [andLBbEnvSeq_succ, Nat.add_assoc]

theorem andLBbEnvSeq_inv
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 : List W)
    (oBase oCap oLen o2Base o2Cap o2Len : Nat) (locs0 : List (Nat × MVal))
    (hstat : AndLBbStatic sInit algTag sBitLen lastM nWords ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len)
    (hnf0 : 2 ≤ nf0) (hinv0 : AndLBbInv algTag sBitLen lastM nWords oBase 0 locs0) :
    ∀ w, w ≤ nWords →
      AndLBbInv algTag sBitLen lastM nWords oBase w
        (andLBbEnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 w).locs := by
  intro w
  induction w with
  | zero =>
      intro _
      exact hinv0
  | succ n ih =>
      intro hn
      have hlt : n < nWords := by omega
      have hprev := ih (by omega)
      obtain ⟨l', hl', hE⟩ :=
        andLBb_step sInit algTag sBitLen lastM nWords ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len nf0 n
          hstat hnf0 hlt
          (andLBbEnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 n).locs
          hprev
      have hspec := andLBbNext_spec sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len n
        (andLBbEnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 n).locs
        ⟨l', hl', hE⟩
      rw [andLBbEnvSeq_succ]
      exact hspec.1

theorem andLBbEnvSeq_evalSpec
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 : List W)
    (oBase oCap oLen o2Base o2Cap o2Len : Nat) (locs0 : List (Nat × MVal))
    (hstat : AndLBbStatic sInit algTag sBitLen lastM nWords ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len)
    (hnf0 : 2 ≤ nf0) (hinv0 : AndLBbInv algTag sBitLen lastM nWords oBase 0 locs0) (w : Nat) (hw : w < nWords) :
    EvalSpec (.inStmts AND_BODY (andLBbEnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 w))
      (.cCont 0 (andLBbEnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 (w + 1))) := by
  have hprev := andLBbEnvSeq_inv sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 hstat hnf0 hinv0 w (Nat.le_of_lt hw)
  obtain ⟨l', hl', hE⟩ :=
    andLBb_step sInit algTag sBitLen lastM nWords ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len nf0 w
      hstat hnf0 hw
      (andLBbEnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 w).locs
      hprev
  have hspec := andLBbNext_spec sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len w
    (andLBbEnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 w).locs
    ⟨l', hl', hE⟩
  rw [andLBbEnvSeq_eq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 w,
      andLBbEnvSeq_succ sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 w]
  exact hspec.2

noncomputable def andLBbFst
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 : List W)
    (oBase oCap oLen o2Base o2Cap o2Len : Nat) (locs0 : List (Nat × MVal)) (w : Nat) : Nat :=
  if h : ∃ f0 : Nat, ∀ f : Nat, f0 ≤ f →
      cEvalF f (.inStmts AND_BODY (andLBbEnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 w))
        = CRes.cCont 0 (andLBbEnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 (w + 1)) then
    Classical.choose h
  else 0

theorem andLBbFst_spec
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 : List W)
    (oBase oCap oLen o2Base o2Cap o2Len : Nat) (locs0 : List (Nat × MVal)) (w : Nat)
    (h : ∃ f0 : Nat, ∀ f : Nat, f0 ≤ f →
      cEvalF f (.inStmts AND_BODY (andLBbEnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 w))
        = CRes.cCont 0 (andLBbEnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 (w + 1))) :
    ∀ f : Nat, andLBbFst sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 w ≤ f →
      cEvalF f (.inStmts AND_BODY (andLBbEnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 w))
        = CRes.cCont 0 (andLBbEnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 (w + 1)) := by
  unfold andLBbFst
  rw [dif_pos h]
  exact Classical.choose_spec h

theorem andLBb_unroll
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 : List W)
    (oBase oCap oLen o2Base o2Cap o2Len : Nat) (locs0 : List (Nat × MVal))
    (hstat : AndLBbStatic sInit algTag sBitLen lastM nWords ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len)
    (hnf0 : 2 ≤ nf0) (hinv0 : AndLBbInv algTag sBitLen lastM nWords oBase 0 locs0)
    (n : Nat) (hn : n ≤ nWords) :
    ∃ B : Nat, ∀ F : Nat, B ≤ F →
      cEvalF F (.inLoop CAB_20 (andLBbEnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 0))
        = cEvalF (F - n) (.inLoop CAB_20 (andLBbEnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 n)) := by
  have hstep : ∀ w, w < n → ∀ F, andLBbFst sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 w + 1 ≤ F →
      cEvalF F (.inLoop CAB_20 (andLBbEnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 w))
        = cEvalF (F - 1) (.inLoop CAB_20 (andLBbEnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 (w + 1))) := by
    intro w hw F hF
    have hltw : w < nWords := Nat.lt_of_lt_of_le hw hn
    have hE := andLBbEnvSeq_evalSpec sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 hstat hnf0 hinv0 w hltw
    obtain ⟨f0, hf0⟩ := hE
    have hprop := andLBbFst_spec sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 w ⟨f0, hf0⟩
    exact cEvalF_inLoop_cont (body := CAB_20)
      (e := andLBbEnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 w)
      (e' := andLBbEnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 (w + 1))
      (f0 := andLBbFst sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0 w)
      hprop F hF
  obtain ⟨B, hB⟩ := cEvalF_inLoop_unroll (body := CAB_20)
    (e := andLBbEnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0)
    (fst := andLBbFst sInit algTag sBitLen lastM nWords nf0 ones1 ones2 oBase oCap oLen o2Base o2Cap o2Len locs0)
    hstep 0 (Nat.zero_le n)
  refine ⟨B, fun F hF => ?_⟩
  simpa using hB F hF

end MirAlloc
