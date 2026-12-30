import MirCharonSimOrIter
import MirCharonSimOrP1001
import MirCharonSimOrP102
import MirCharonSimOrP0101
import MirCharonSimOrP012
import MirCharonSimOrP1101
import MirCharonSimOrP112
import MirCharonSimLoopStep

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option linter.deprecated false
set_option maxHeartbeats 8000000
set_option maxRecDepth 200000

namespace MirAlloc

attribute [local instance] Classical.propDecidable

-- ============================================================
-- P-10 path: loop state family (slot 17 = opt (some (vecValA uBase uCap w))).
-- ============================================================

def orLP10StepS (oBase uBase sBitLen algTag lastM : Nat) (ones1 ones2 ws1 : List W) (w : Nat) (s : MState) : MState :=
  { s with mem := setLocal (setLocal s.mem (oBase + 8 * w) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (nthW ws1 w) (unkAtW none w) (specMaskOf w sBitLen (BitVec.ofNat 64 lastM)) algTag).1))) (uBase + 8 * w) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (nthW ws1 w) (unkAtW none w) (specMaskOf w sBitLen (BitVec.ofNat 64 lastM)) algTag).2)) }

def orLP10State (oBase uBase sBitLen algTag lastM : Nat) (ones1 ones2 ws1 : List W) : Nat → MState → MState
  | 0, s => s
  | n + 1, s => orLP10StepS oBase uBase sBitLen algTag lastM ones1 ones2 ws1 n (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 n s)

theorem orLP10State_zero (oBase uBase sBitLen algTag lastM : Nat) (ones1 ones2 ws1 : List W) (s : MState) :
    orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 0 s = s := rfl

theorem orLP10State_succ (oBase uBase sBitLen algTag lastM : Nat) (ones1 ones2 ws1 : List W) (n : Nat) (s : MState) :
    orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 (n + 1) s =
      orLP10StepS oBase uBase sBitLen algTag lastM ones1 ones2 ws1 n (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 n s) := rfl

theorem orLP10State_live (oBase uBase sBitLen algTag lastM : Nat) (ones1 ones2 ws1 : List W) (w : Nat) (s : MState) :
    (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w s).live = s.live := by
  induction w with
  | zero => rfl
  | succ n ih =>
      rw [orLP10State_succ]
      simp only [orLP10StepS]
      exact ih

theorem lookupL_orLP10State_of_ne (oBase uBase sBitLen algTag lastM : Nat) (ones1 ones2 ws1 : List W)
    (w : Nat) (s : MState) (addr : Nat)
    (hneO : ∀ j, j < w → addr ≠ oBase + 8 * j)
    (hneU : ∀ j, j < w → addr ≠ uBase + 8 * j) :
    lookupL (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w s).mem addr = lookupL s.mem addr := by
  induction w with
  | zero => rfl
  | succ n ih =>
      have h1O : addr ≠ oBase + 8 * n := hneO n (Nat.lt_succ_self n)
      have h1U : addr ≠ uBase + 8 * n := hneU n (Nat.lt_succ_self n)
      have h2O : ∀ j, j < n → addr ≠ oBase + 8 * j := fun j hj => hneO j (Nat.lt_trans hj (Nat.lt_succ_self n))
      have h2U : ∀ j, j < n → addr ≠ uBase + 8 * j := fun j hj => hneU j (Nat.lt_trans hj (Nat.lt_succ_self n))
      rw [orLP10State_succ]
      simp only [orLP10StepS]
      rw [lookupL_set_ne _ _ _ _ (Ne.symm h1U), lookupL_set_ne _ _ _ _ (Ne.symm h1O)]
      exact ih h2O h2U

-- ============================================================
-- Static hypotheses and per-iteration invariant for the P-10 path.
-- ============================================================

structure OrLP10Static
    (sInit : MState) (algTag sBitLen lastM nWords : Nat) (ones1 ones2 ws1 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen : Nat) : Prop where
  halg3 : algTag < 3
  hbl : sBitLen < 18446744073709551616
  hnb : nWords < 18446744073709551616
  hoc : oCap < 18446744073709551616
  hol : oLen < 18446744073709551616
  hoc2 : o2Cap < 18446744073709551616
  hol2 : o2Len < 18446744073709551616
  huc : uCap < 18446744073709551616
  hleO : nWords ≤ oLen
  hleO2 : nWords ≤ o2Len
  hleU : nWords ≤ uCap
  hsc : sCap < 18446744073709551616
  hsl : sLen < 18446744073709551616
  hleS : nWords ≤ sLen
  hmemT0 : lookupL sInit.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt (some (vecValA sBase sCap sLen))])
  hmemO0 : lookupL sInit.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt none])
  hokT : heapAddrOk sInit.live T_SELF = true
  hokO : heapAddrOk sInit.live T_OTHER = true
  honesAll : ∀ i, i < nWords → lookupL sInit.mem (oBase + 8 * i) = some (MVal.u (nthW ones1 i))
  hotherAll : ∀ i, i < nWords → lookupL sInit.mem (o2Base + 8 * i) = some (MVal.u (nthW ones2 i))
  hukUAll : ∀ i, i < nWords → lookupL sInit.mem (uBase + 8 * i) = some MVal.undef
  hukSAll : ∀ i, i < nWords → lookupL sInit.mem (sBase + 8 * i) = some (MVal.u (nthW ws1 i))
  hokOnesAll : ∀ i, i < nWords → heapAddrOk sInit.live (oBase + 8 * i) = true
  hokOtherAll : ∀ i, i < nWords → heapAddrOk sInit.live (o2Base + 8 * i) = true
  hokUAll : ∀ i, i < nWords → heapAddrOk sInit.live (uBase + 8 * i) = true
  hokSAll : ∀ i, i < nWords → heapAddrOk sInit.live (sBase + 8 * i) = true
  hsepT : ∀ i, i < nWords → T_SELF ≠ oBase + 8 * i ∧ T_SELF ≠ uBase + 8 * i
  hsepO : ∀ i, i < nWords → T_OTHER ≠ oBase + 8 * i ∧ T_OTHER ≠ uBase + 8 * i
  hsepO2 : ∀ i j, i < nWords → j < nWords → o2Base + 8 * i ≠ oBase + 8 * j ∧ o2Base + 8 * i ≠ uBase + 8 * j
  hsepOU : ∀ i j, i < nWords → j < nWords → oBase + 8 * i ≠ uBase + 8 * j
  hsepSO : ∀ i j, i < nWords → j < nWords → sBase + 8 * i ≠ oBase + 8 * j ∧ sBase + 8 * i ≠ uBase + 8 * j

structure OrLP10Inv (algTag sBitLen lastM nWords uBase uCap : Nat) (w : Nat) (locs : List (Nat × MVal)) : Prop where
  slot1 : lookupL locs (encSlot 1 1) = some (MVal.ptr (PRef.mk T_SELF [] false))
  slot2 : lookupL locs (encSlot 1 2) = some (MVal.ptr (PRef.mk T_OTHER [] false))
  slot3 : lookupL locs (encSlot 1 3) = some (MVal.en algTag [])
  slot11 : lookupL locs (encSlot 1 11) = some (MVal.u (BitVec.ofNat 64 lastM))
  slot17 : lookupL locs (encSlot 1 17) = some (MVal.opt (some (vecValA uBase uCap w)))
  slot26 : lookupL locs (encSlot 1 26) = some (MVal.prod [MVal.u (BitVec.ofNat 64 w), MVal.u (BitVec.ofNat 64 nWords)])

-- ============================================================
-- Single iteration: w -> w + 1 (P-10 path).
-- ============================================================

theorem orLP10_step
    (sInit : MState) (algTag sBitLen lastM nWords : Nat) (ones1 ones2 ws1 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen nf0 w : Nat)
    (hstat : OrLP10Static sInit algTag sBitLen lastM nWords ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen)
    (hnf0 : 2 ≤ nf0) (hwlt : w < nWords) (locs : List (Nat × MVal))
    (hinv : OrLP10Inv algTag sBitLen lastM nWords uBase uCap w locs) :
    ∃ locs' : List (Nat × MVal),
      OrLP10Inv algTag sBitLen lastM nWords uBase uCap (w + 1) locs' ∧
      EvalSpec (.inStmts OR_BODY (CEnv.mk locs (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit) initUw 1 (nf0 + 2 * w)))
        (.cCont 0 (CEnv.mk locs' (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 (w + 1) sInit) initUw 1 (nf0 + 2 * w + 2))) := by
  have hw64 : w < 18446744073709551616 := by have := hstat.hnb; omega
  have hw1 : w + 1 < 18446744073709551616 := by have := hstat.hnb; omega
  have hwlo : w < oLen := by have := hstat.hleO; omega
  have hwlo2 : w < o2Len := by have := hstat.hleO2; omega
  have hwuc : w < uCap := by have := hstat.hleU; omega
  have hwls : w < sLen := by have := hstat.hleS; omega
  have hlive : (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit).live = sInit.live := orLP10State_live oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit
  have hmemT : lookupL (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit).mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt (some (vecValA sBase sCap sLen))]) := by
    rw [lookupL_orLP10State_of_ne oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit T_SELF (fun j hj => (hstat.hsepT j (lt_trans hj hwlt)).1) (fun j hj => (hstat.hsepT j (lt_trans hj hwlt)).2)]
    exact hstat.hmemT0
  have hmemO : lookupL (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit).mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt none]) := by
    rw [lookupL_orLP10State_of_ne oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit T_OTHER (fun j hj => (hstat.hsepO j (lt_trans hj hwlt)).1) (fun j hj => (hstat.hsepO j (lt_trans hj hwlt)).2)]
    exact hstat.hmemO0
  have honesW : lookupL (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit).mem (oBase + 8 * w) = some (MVal.u (nthW ones1 w)) := by
    rw [lookupL_orLP10State_of_ne oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit (oBase + 8 * w) (fun j hj => by omega) (fun j hj => hstat.hsepOU w j hwlt (lt_trans hj hwlt))]
    exact hstat.honesAll w hwlt
  have hOtherW : lookupL (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit).mem (o2Base + 8 * w) = some (MVal.u (nthW ones2 w)) := by
    rw [lookupL_orLP10State_of_ne oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit (o2Base + 8 * w) (fun j hj => (hstat.hsepO2 w j hwlt (lt_trans hj hwlt)).1) (fun j hj => (hstat.hsepO2 w j hwlt (lt_trans hj hwlt)).2)]
    exact hstat.hotherAll w hwlt
  have hokOnes : heapAddrOk (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit).live (oBase + 8 * w) = true := by rw [hlive]; exact hstat.hokOnesAll w hwlt
  have hokOther : heapAddrOk (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit).live (o2Base + 8 * w) = true := by rw [hlive]; exact hstat.hokOtherAll w hwlt
  have hokT : heapAddrOk (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit).live T_SELF = true := by rw [hlive]; exact hstat.hokT
  have hself : readAtRef (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit) locs (PRef.mk T_SELF [] false) = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt (some (vecValA sBase sCap sLen))]) :=
    andL_readAtRef_addr_nil hokT hmemT
  have hukU : lookupL (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit).mem (uBase + 8 * w) = some MVal.undef := by
    rw [lookupL_orLP10State_of_ne oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit (uBase + 8 * w) (fun j hj => (hstat.hsepOU j w (lt_trans hj hwlt) hwlt).symm) (fun j hj => by omega)]
    exact hstat.hukUAll w hwlt
  have hokU : heapAddrOk (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit).live (uBase + 8 * w) = true := by rw [hlive]; exact hstat.hokUAll w hwlt
  have hukS : lookupL (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit).mem (sBase + 8 * w) = some (MVal.u (nthW ws1 w)) := by
    rw [lookupL_orLP10State_of_ne oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit (sBase + 8 * w) (fun j hj => (hstat.hsepSO w j hwlt (lt_trans hj hwlt)).1) (fun j hj => (hstat.hsepSO w j hwlt (lt_trans hj hwlt)).2)]
    exact hstat.hukSAll w hwlt
  have hokS : heapAddrOk (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit).live (sBase + 8 * w) = true := by rw [hlive]; exact hstat.hokSAll w hwlt
  by_cases halg2 : algTag = 2
  · obtain ⟨locsF, hS1, hS2, hS3, hS11, hS17, hS26, hS49, hE⟩ :=
      orL_p10_prefix_1605_alg2 locs (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit) (nf0 + 2 * w) w nWords algTag sBitLen oBase oCap oLen o2Base o2Cap o2Len lastM
        (nthW ones1 w) (nthW ones2 w) uBase uCap sBase sCap sLen ws1 MVal.undef halg2
        (by omega) hw1 hstat.hbl hw64 hstat.hnb hwlt hwlo hstat.hoc hstat.hol hwlo2 hstat.hoc2 hstat.hol2
        hinv.slot1 hinv.slot2 hinv.slot3 hinv.slot11 hinv.slot17 hinv.slot26
        hself hmemT hokOnes honesW hmemO hokOther hOtherW
        hstat.huc hwuc hstat.hsc hstat.hsl hwls hokS hukS hokU hukU (hstat.hsepOU w w hwlt hwlt)
    refine ⟨locsF, ⟨hS1, hS2, hS3, hS11, hS17, hS26⟩, ?_⟩
    have hst : orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 (w + 1) sInit =
        { orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit with mem := setLocal (setLocal (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit).mem (oBase + 8 * w) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (nthW ws1 w) (unkAtW none w) (specMaskOf w sBitLen (BitVec.ofNat 64 lastM)) algTag).1))) (uBase + 8 * w) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (nthW ws1 w) (unkAtW none w) (specMaskOf w sBitLen (BitVec.ofNat 64 lastM)) algTag).2)) } := by
      rw [orLP10State_succ]
      rfl
    rw [hst]
    simpa [OR_BODY, specWordOr, halg2, unkAtW] using hE
  · have halg01 : algTag = 0 ∨ algTag = 1 := by have := hstat.halg3; omega
    obtain ⟨locsF, hS1, hS2, hS3, hS11, hS17, hS26, hS49, hE⟩ :=
      orL_p10_prefix_1605_alg01 locs (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit) (nf0 + 2 * w) w nWords algTag sBitLen oBase oCap oLen o2Base o2Cap o2Len lastM
        (nthW ones1 w) (nthW ones2 w) uBase uCap sBase sCap sLen ws1 MVal.undef halg01
        (by omega) hw1 hstat.hbl hw64 hstat.hnb hwlt hwlo hstat.hoc hstat.hol hwlo2 hstat.hoc2 hstat.hol2
        hinv.slot1 hinv.slot2 hinv.slot3 hinv.slot11 hinv.slot17 hinv.slot26
        hself hmemT hokOnes honesW hmemO hokOther hOtherW
        hstat.huc hwuc hstat.hsc hstat.hsl hwls hokS hukS hokU hukU (hstat.hsepOU w w hwlt hwlt)
    refine ⟨locsF, ⟨hS1, hS2, hS3, hS11, hS17, hS26⟩, ?_⟩
    have hst : orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 (w + 1) sInit =
        { orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit with mem := setLocal (setLocal (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit).mem (oBase + 8 * w) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (nthW ws1 w) (unkAtW none w) (specMaskOf w sBitLen (BitVec.ofNat 64 lastM)) algTag).1))) (uBase + 8 * w) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (nthW ws1 w) (unkAtW none w) (specMaskOf w sBitLen (BitVec.ofNat 64 lastM)) algTag).2)) } := by
      rw [orLP10State_succ]
      rfl
    rw [hst]
    simpa [OR_BODY, specWordOr, halg2, unkAtW] using hE

-- ============================================================
-- Choice sequence of iteration envs and w-step unrolling (P-10).
-- ============================================================

noncomputable def orLP10Next
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws1 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen : Nat) (w : Nat) (locs : List (Nat × MVal)) : List (Nat × MVal) :=
  if h : ∃ l', OrLP10Inv algTag sBitLen lastM nWords uBase uCap (w + 1) l' ∧
      EvalSpec (.inStmts OR_BODY (CEnv.mk locs (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit) initUw 1 (nf0 + 2 * w)))
        (.cCont 0 (CEnv.mk l' (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 (w + 1) sInit) initUw 1 (nf0 + 2 * w + 2))) then
    Classical.choose h
  else []

theorem orLP10Next_spec
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws1 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen : Nat) (w : Nat) (locs : List (Nat × MVal))
    (h : ∃ l', OrLP10Inv algTag sBitLen lastM nWords uBase uCap (w + 1) l' ∧
      EvalSpec (.inStmts OR_BODY (CEnv.mk locs (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit) initUw 1 (nf0 + 2 * w)))
        (.cCont 0 (CEnv.mk l' (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 (w + 1) sInit) initUw 1 (nf0 + 2 * w + 2)))) :
    OrLP10Inv algTag sBitLen lastM nWords uBase uCap (w + 1)
        (orLP10Next sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen w locs) ∧
      EvalSpec (.inStmts OR_BODY (CEnv.mk locs (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit) initUw 1 (nf0 + 2 * w)))
        (.cCont 0 (CEnv.mk (orLP10Next sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen w locs)
          (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 (w + 1) sInit) initUw 1 (nf0 + 2 * w + 2))) := by
  unfold orLP10Next
  rw [dif_pos h]
  exact Classical.choose_spec h

noncomputable def orLP10EnvSeq
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws1 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen : Nat) (locs0 : List (Nat × MVal)) : Nat → CEnv
  | 0 => CEnv.mk locs0 (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 0 sInit) initUw 1 nf0
  | w + 1 => CEnv.mk
      (orLP10Next sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen w
        (orLP10EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w).locs)
      (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 (w + 1) sInit) initUw 1 (nf0 + 2 * w + 2)

theorem orLP10EnvSeq_zero
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws1 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen : Nat) (locs0 : List (Nat × MVal)) :
    orLP10EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 0 = CEnv.mk locs0 (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 0 sInit) initUw 1 nf0 := rfl

theorem orLP10EnvSeq_succ
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws1 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen : Nat) (locs0 : List (Nat × MVal)) (w : Nat) :
    orLP10EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 (w + 1) =
      CEnv.mk
        (orLP10Next sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen w
          (orLP10EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w).locs)
        (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 (w + 1) sInit) initUw 1 (nf0 + 2 * w + 2) := rfl

theorem orLP10EnvSeq_eq
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws1 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen : Nat) (locs0 : List (Nat × MVal)) (w : Nat) :
    orLP10EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w =
      CEnv.mk (orLP10EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w).locs
        (orLP10State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 w sInit) initUw 1 (nf0 + 2 * w) := by
  cases w with
  | zero => rfl
  | succ n =>
      simp only [orLP10EnvSeq_succ, Nat.mul_succ, Nat.add_assoc]

theorem orLP10EnvSeq_inv
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws1 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen : Nat) (locs0 : List (Nat × MVal))
    (hstat : OrLP10Static sInit algTag sBitLen lastM nWords ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen)
    (hnf0 : 2 ≤ nf0) (hinv0 : OrLP10Inv algTag sBitLen lastM nWords uBase uCap 0 locs0) :
    ∀ w, w ≤ nWords →
      OrLP10Inv algTag sBitLen lastM nWords uBase uCap w
        (orLP10EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w).locs := by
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
        orLP10_step sInit algTag sBitLen lastM nWords ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen nf0 n
          hstat hnf0 hlt
          (orLP10EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 n).locs
          hprev
      have hspec := orLP10Next_spec sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen n
        (orLP10EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 n).locs
        ⟨l', hl', hE⟩
      rw [orLP10EnvSeq_succ]
      exact hspec.1

theorem orLP10EnvSeq_evalSpec
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws1 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen : Nat) (locs0 : List (Nat × MVal))
    (hstat : OrLP10Static sInit algTag sBitLen lastM nWords ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen)
    (hnf0 : 2 ≤ nf0) (hinv0 : OrLP10Inv algTag sBitLen lastM nWords uBase uCap 0 locs0) (w : Nat) (hw : w < nWords) :
    EvalSpec (.inStmts OR_BODY (orLP10EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w))
      (.cCont 0 (orLP10EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 (w + 1))) := by
  have hprev := orLP10EnvSeq_inv sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 hstat hnf0 hinv0 w (Nat.le_of_lt hw)
  obtain ⟨l', hl', hE⟩ :=
    orLP10_step sInit algTag sBitLen lastM nWords ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen nf0 w
      hstat hnf0 hw
      (orLP10EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w).locs
      hprev
  have hspec := orLP10Next_spec sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen w
    (orLP10EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w).locs
    ⟨l', hl', hE⟩
  rw [orLP10EnvSeq_eq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w,
      orLP10EnvSeq_succ sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w]
  exact hspec.2

noncomputable def orLP10Fst
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws1 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen : Nat) (locs0 : List (Nat × MVal)) (w : Nat) : Nat :=
  if h : ∃ f0 : Nat, ∀ f : Nat, f0 ≤ f →
      cEvalF f (.inStmts OR_BODY (orLP10EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w))
        = CRes.cCont 0 (orLP10EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 (w + 1)) then
    Classical.choose h
  else 0

theorem orLP10Fst_spec
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws1 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen : Nat) (locs0 : List (Nat × MVal)) (w : Nat)
    (h : ∃ f0 : Nat, ∀ f : Nat, f0 ≤ f →
      cEvalF f (.inStmts OR_BODY (orLP10EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w))
        = CRes.cCont 0 (orLP10EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 (w + 1))) :
    ∀ f : Nat, orLP10Fst sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w ≤ f →
      cEvalF f (.inStmts OR_BODY (orLP10EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w))
        = CRes.cCont 0 (orLP10EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 (w + 1)) := by
  unfold orLP10Fst
  rw [dif_pos h]
  exact Classical.choose_spec h

theorem orLP10_unroll
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws1 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen : Nat) (locs0 : List (Nat × MVal))
    (hstat : OrLP10Static sInit algTag sBitLen lastM nWords ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen)
    (hnf0 : 2 ≤ nf0) (hinv0 : OrLP10Inv algTag sBitLen lastM nWords uBase uCap 0 locs0)
    (n : Nat) (hn : n ≤ nWords) :
    ∃ B : Nat, ∀ F : Nat, B ≤ F →
      cEvalF F (.inLoop CAB_81 (orLP10EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 0))
        = cEvalF (F - n) (.inLoop CAB_81 (orLP10EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 n)) := by
  have hstep : ∀ w, w < n → ∀ F, orLP10Fst sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w + 1 ≤ F →
      cEvalF F (.inLoop CAB_81 (orLP10EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w))
        = cEvalF (F - 1) (.inLoop CAB_81 (orLP10EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 (w + 1))) := by
    intro w hw F hF
    have hltw : w < nWords := Nat.lt_of_lt_of_le hw hn
    have hE := orLP10EnvSeq_evalSpec sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 hstat hnf0 hinv0 w hltw
    obtain ⟨f0, hf0⟩ := hE
    have hprop := orLP10Fst_spec sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w ⟨f0, hf0⟩
    exact cEvalF_inLoop_cont (body := CAB_81)
      (e := orLP10EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w)
      (e' := orLP10EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 (w + 1))
      (f0 := orLP10Fst sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w)
      hprop F hF
  obtain ⟨B, hB⟩ := cEvalF_inLoop_unroll (body := CAB_81)
    (e := fun w => orLP10EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w)
    (fst := fun w => orLP10Fst sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen locs0 w)
    hstep 0 (Nat.zero_le n)
  refine ⟨B, fun F hF => ?_⟩
  simpa using hB F hF

-- ============================================================
-- P-01 path: loop state family (slot 17 = opt (some (vecValA uBase uCap w))).
-- ============================================================

def orLP01StepS (oBase uBase sBitLen algTag lastM : Nat) (ones1 ones2 ws2 : List W) (w : Nat) (s : MState) : MState :=
  { s with mem := setLocal (setLocal s.mem (oBase + 8 * w) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (unkAtW none w) (nthW ws2 w) (specMaskOf w sBitLen (BitVec.ofNat 64 lastM)) algTag).1))) (uBase + 8 * w) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (unkAtW none w) (nthW ws2 w) (specMaskOf w sBitLen (BitVec.ofNat 64 lastM)) algTag).2)) }

def orLP01State (oBase uBase sBitLen algTag lastM : Nat) (ones1 ones2 ws2 : List W) : Nat → MState → MState
  | 0, s => s
  | n + 1, s => orLP01StepS oBase uBase sBitLen algTag lastM ones1 ones2 ws2 n (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 n s)

theorem orLP01State_zero (oBase uBase sBitLen algTag lastM : Nat) (ones1 ones2 ws2 : List W) (s : MState) :
    orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 0 s = s := rfl

theorem orLP01State_succ (oBase uBase sBitLen algTag lastM : Nat) (ones1 ones2 ws2 : List W) (n : Nat) (s : MState) :
    orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 (n + 1) s =
      orLP01StepS oBase uBase sBitLen algTag lastM ones1 ones2 ws2 n (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 n s) := rfl

theorem orLP01State_live (oBase uBase sBitLen algTag lastM : Nat) (ones1 ones2 ws2 : List W) (w : Nat) (s : MState) :
    (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w s).live = s.live := by
  induction w with
  | zero => rfl
  | succ n ih =>
      rw [orLP01State_succ]
      simp only [orLP01StepS]
      exact ih

theorem lookupL_orLP01State_of_ne (oBase uBase sBitLen algTag lastM : Nat) (ones1 ones2 ws2 : List W)
    (w : Nat) (s : MState) (addr : Nat)
    (hneO : ∀ j, j < w → addr ≠ oBase + 8 * j)
    (hneU : ∀ j, j < w → addr ≠ uBase + 8 * j) :
    lookupL (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w s).mem addr = lookupL s.mem addr := by
  induction w with
  | zero => rfl
  | succ n ih =>
      have h1O : addr ≠ oBase + 8 * n := hneO n (Nat.lt_succ_self n)
      have h1U : addr ≠ uBase + 8 * n := hneU n (Nat.lt_succ_self n)
      have h2O : ∀ j, j < n → addr ≠ oBase + 8 * j := fun j hj => hneO j (Nat.lt_trans hj (Nat.lt_succ_self n))
      have h2U : ∀ j, j < n → addr ≠ uBase + 8 * j := fun j hj => hneU j (Nat.lt_trans hj (Nat.lt_succ_self n))
      rw [orLP01State_succ]
      simp only [orLP01StepS]
      rw [lookupL_set_ne _ _ _ _ (Ne.symm h1U), lookupL_set_ne _ _ _ _ (Ne.symm h1O)]
      exact ih h2O h2U

-- ============================================================
-- Static hypotheses and per-iteration invariant for the P-01 path.
-- ============================================================

structure OrLP01Static
    (sInit : MState) (algTag sBitLen lastM nWords : Nat) (ones1 ones2 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 : Nat) : Prop where
  halg3 : algTag < 3
  hbl : sBitLen < 18446744073709551616
  hnb : nWords < 18446744073709551616
  hoc : oCap < 18446744073709551616
  hol : oLen < 18446744073709551616
  hoc2 : o2Cap < 18446744073709551616
  hol2 : o2Len < 18446744073709551616
  huc : uCap < 18446744073709551616
  hleO : nWords ≤ oLen
  hleO2 : nWords ≤ o2Len
  hleU : nWords ≤ uCap
  hsc2 : sCap2 < 18446744073709551616
  hsl2 : sLen2 < 18446744073709551616
  hleS2 : nWords ≤ sLen2
  hmemT0 : lookupL sInit.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt none])
  hmemO0 : lookupL sInit.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt (some (vecValA sBase2 sCap2 sLen2))])
  hokT : heapAddrOk sInit.live T_SELF = true
  hokO : heapAddrOk sInit.live T_OTHER = true
  honesAll : ∀ i, i < nWords → lookupL sInit.mem (oBase + 8 * i) = some (MVal.u (nthW ones1 i))
  hotherAll : ∀ i, i < nWords → lookupL sInit.mem (o2Base + 8 * i) = some (MVal.u (nthW ones2 i))
  hukUAll : ∀ i, i < nWords → lookupL sInit.mem (uBase + 8 * i) = some MVal.undef
  hukS2All : ∀ i, i < nWords → lookupL sInit.mem (sBase2 + 8 * i) = some (MVal.u (nthW ws2 i))
  hokOnesAll : ∀ i, i < nWords → heapAddrOk sInit.live (oBase + 8 * i) = true
  hokOtherAll : ∀ i, i < nWords → heapAddrOk sInit.live (o2Base + 8 * i) = true
  hokUAll : ∀ i, i < nWords → heapAddrOk sInit.live (uBase + 8 * i) = true
  hokS2All : ∀ i, i < nWords → heapAddrOk sInit.live (sBase2 + 8 * i) = true
  hsepT : ∀ i, i < nWords → T_SELF ≠ oBase + 8 * i ∧ T_SELF ≠ uBase + 8 * i
  hsepO : ∀ i, i < nWords → T_OTHER ≠ oBase + 8 * i ∧ T_OTHER ≠ uBase + 8 * i
  hsepO2 : ∀ i j, i < nWords → j < nWords → o2Base + 8 * i ≠ oBase + 8 * j ∧ o2Base + 8 * i ≠ uBase + 8 * j
  hsepOU : ∀ i j, i < nWords → j < nWords → oBase + 8 * i ≠ uBase + 8 * j
  hsepSO2 : ∀ i j, i < nWords → j < nWords → sBase2 + 8 * i ≠ oBase + 8 * j ∧ sBase2 + 8 * i ≠ uBase + 8 * j

structure OrLP01Inv (algTag sBitLen lastM nWords uBase uCap : Nat) (w : Nat) (locs : List (Nat × MVal)) : Prop where
  slot1 : lookupL locs (encSlot 1 1) = some (MVal.ptr (PRef.mk T_SELF [] false))
  slot2 : lookupL locs (encSlot 1 2) = some (MVal.ptr (PRef.mk T_OTHER [] false))
  slot3 : lookupL locs (encSlot 1 3) = some (MVal.en algTag [])
  slot11 : lookupL locs (encSlot 1 11) = some (MVal.u (BitVec.ofNat 64 lastM))
  slot17 : lookupL locs (encSlot 1 17) = some (MVal.opt (some (vecValA uBase uCap w)))
  slot26 : lookupL locs (encSlot 1 26) = some (MVal.prod [MVal.u (BitVec.ofNat 64 w), MVal.u (BitVec.ofNat 64 nWords)])

-- ============================================================
-- Single iteration: w -> w + 1 (P-01 path).
-- ============================================================

theorem orLP01_step
    (sInit : MState) (algTag sBitLen lastM nWords : Nat) (ones1 ones2 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 nf0 w : Nat)
    (hstat : OrLP01Static sInit algTag sBitLen lastM nWords ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2)
    (hnf0 : 2 ≤ nf0) (hwlt : w < nWords) (locs : List (Nat × MVal))
    (hinv : OrLP01Inv algTag sBitLen lastM nWords uBase uCap w locs) :
    ∃ locs' : List (Nat × MVal),
      OrLP01Inv algTag sBitLen lastM nWords uBase uCap (w + 1) locs' ∧
      EvalSpec (.inStmts OR_BODY (CEnv.mk locs (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit) initUw 1 (nf0 + 2 * w)))
        (.cCont 0 (CEnv.mk locs' (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 (w + 1) sInit) initUw 1 (nf0 + 2 * w + 2))) := by
  have hw64 : w < 18446744073709551616 := by have := hstat.hnb; omega
  have hw1 : w + 1 < 18446744073709551616 := by have := hstat.hnb; omega
  have hwlo : w < oLen := by have := hstat.hleO; omega
  have hwlo2 : w < o2Len := by have := hstat.hleO2; omega
  have hwuc : w < uCap := by have := hstat.hleU; omega
  have hwls2 : w < sLen2 := by have := hstat.hleS2; omega
  have hlive : (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit).live = sInit.live := orLP01State_live oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit
  have hmemT : lookupL (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit).mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt none]) := by
    rw [lookupL_orLP01State_of_ne oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit T_SELF (fun j hj => (hstat.hsepT j (lt_trans hj hwlt)).1) (fun j hj => (hstat.hsepT j (lt_trans hj hwlt)).2)]
    exact hstat.hmemT0
  have hmemO : lookupL (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit).mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt (some (vecValA sBase2 sCap2 sLen2))]) := by
    rw [lookupL_orLP01State_of_ne oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit T_OTHER (fun j hj => (hstat.hsepO j (lt_trans hj hwlt)).1) (fun j hj => (hstat.hsepO j (lt_trans hj hwlt)).2)]
    exact hstat.hmemO0
  have honesW : lookupL (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit).mem (oBase + 8 * w) = some (MVal.u (nthW ones1 w)) := by
    rw [lookupL_orLP01State_of_ne oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit (oBase + 8 * w) (fun j hj => by omega) (fun j hj => hstat.hsepOU w j hwlt (lt_trans hj hwlt))]
    exact hstat.honesAll w hwlt
  have hOtherW : lookupL (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit).mem (o2Base + 8 * w) = some (MVal.u (nthW ones2 w)) := by
    rw [lookupL_orLP01State_of_ne oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit (o2Base + 8 * w) (fun j hj => (hstat.hsepO2 w j hwlt (lt_trans hj hwlt)).1) (fun j hj => (hstat.hsepO2 w j hwlt (lt_trans hj hwlt)).2)]
    exact hstat.hotherAll w hwlt
  have hokOnes : heapAddrOk (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit).live (oBase + 8 * w) = true := by rw [hlive]; exact hstat.hokOnesAll w hwlt
  have hokOther : heapAddrOk (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit).live (o2Base + 8 * w) = true := by rw [hlive]; exact hstat.hokOtherAll w hwlt
  have hokT : heapAddrOk (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit).live T_SELF = true := by rw [hlive]; exact hstat.hokT
  have hself : readAtRef (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit) locs (PRef.mk T_SELF [] false) = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt none]) :=
    andL_readAtRef_addr_nil hokT hmemT
  have hukU : lookupL (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit).mem (uBase + 8 * w) = some MVal.undef := by
    rw [lookupL_orLP01State_of_ne oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit (uBase + 8 * w) (fun j hj => (hstat.hsepOU j w (lt_trans hj hwlt) hwlt).symm) (fun j hj => by omega)]
    exact hstat.hukUAll w hwlt
  have hokU : heapAddrOk (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit).live (uBase + 8 * w) = true := by rw [hlive]; exact hstat.hokUAll w hwlt
  have hukS2 : lookupL (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit).mem (sBase2 + 8 * w) = some (MVal.u (nthW ws2 w)) := by
    rw [lookupL_orLP01State_of_ne oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit (sBase2 + 8 * w) (fun j hj => (hstat.hsepSO2 w j hwlt (lt_trans hj hwlt)).1) (fun j hj => (hstat.hsepSO2 w j hwlt (lt_trans hj hwlt)).2)]
    exact hstat.hukS2All w hwlt
  have hokS2 : heapAddrOk (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit).live (sBase2 + 8 * w) = true := by rw [hlive]; exact hstat.hokS2All w hwlt
  by_cases halg2 : algTag = 2
  · obtain ⟨locsF, hS1, hS2, hS3, hS11, hS17, hS26, hS49, hE⟩ :=
      orL_p01_prefix_1605_alg2 locs (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit) (nf0 + 2 * w) w nWords algTag sBitLen oBase oCap oLen o2Base o2Cap o2Len lastM
        (nthW ones1 w) (nthW ones2 w) uBase uCap sBase2 sCap2 sLen2 ws2 MVal.undef halg2
        (by omega) hw1 hstat.hbl hw64 hstat.hnb hwlt hwlo hstat.hoc hstat.hol hwlo2 hstat.hoc2 hstat.hol2
        hinv.slot1 hinv.slot2 hinv.slot3 hinv.slot11 hinv.slot17 hinv.slot26
        hself hmemT hokOnes honesW hmemO hokOther hOtherW
        hstat.huc hwuc hstat.hsc2 hstat.hsl2 hwls2 hokS2 hukS2 hokU hukU (hstat.hsepOU w w hwlt hwlt)
    refine ⟨locsF, ⟨hS1, hS2, hS3, hS11, hS17, hS26⟩, ?_⟩
    have hst : orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 (w + 1) sInit =
        { orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit with mem := setLocal (setLocal (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit).mem (oBase + 8 * w) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (unkAtW none w) (nthW ws2 w) (specMaskOf w sBitLen (BitVec.ofNat 64 lastM)) algTag).1))) (uBase + 8 * w) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (unkAtW none w) (nthW ws2 w) (specMaskOf w sBitLen (BitVec.ofNat 64 lastM)) algTag).2)) } := by
      rw [orLP01State_succ]
      rfl
    rw [hst]
    simpa [OR_BODY, specWordOr, halg2, unkAtW] using hE
  · have halg01 : algTag = 0 ∨ algTag = 1 := by have := hstat.halg3; omega
    obtain ⟨locsF, hS1, hS2, hS3, hS11, hS17, hS26, hS49, hE⟩ :=
      orL_p01_prefix_1605_alg01 locs (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit) (nf0 + 2 * w) w nWords algTag sBitLen oBase oCap oLen o2Base o2Cap o2Len lastM
        (nthW ones1 w) (nthW ones2 w) uBase uCap sBase2 sCap2 sLen2 ws2 MVal.undef halg01
        (by omega) hw1 hstat.hbl hw64 hstat.hnb hwlt hwlo hstat.hoc hstat.hol hwlo2 hstat.hoc2 hstat.hol2
        hinv.slot1 hinv.slot2 hinv.slot3 hinv.slot11 hinv.slot17 hinv.slot26
        hself hmemT hokOnes honesW hmemO hokOther hOtherW
        hstat.huc hwuc hstat.hsc2 hstat.hsl2 hwls2 hokS2 hukS2 hokU hukU (hstat.hsepOU w w hwlt hwlt)
    refine ⟨locsF, ⟨hS1, hS2, hS3, hS11, hS17, hS26⟩, ?_⟩
    have hst : orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 (w + 1) sInit =
        { orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit with mem := setLocal (setLocal (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit).mem (oBase + 8 * w) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (unkAtW none w) (nthW ws2 w) (specMaskOf w sBitLen (BitVec.ofNat 64 lastM)) algTag).1))) (uBase + 8 * w) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (unkAtW none w) (nthW ws2 w) (specMaskOf w sBitLen (BitVec.ofNat 64 lastM)) algTag).2)) } := by
      rw [orLP01State_succ]
      rfl
    rw [hst]
    simpa [OR_BODY, specWordOr, halg2, unkAtW] using hE

-- ============================================================
-- Choice sequence of iteration envs and w-step unrolling (P-01).
-- ============================================================

noncomputable def orLP01Next
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 : Nat) (w : Nat) (locs : List (Nat × MVal)) : List (Nat × MVal) :=
  if h : ∃ l', OrLP01Inv algTag sBitLen lastM nWords uBase uCap (w + 1) l' ∧
      EvalSpec (.inStmts OR_BODY (CEnv.mk locs (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit) initUw 1 (nf0 + 2 * w)))
        (.cCont 0 (CEnv.mk l' (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 (w + 1) sInit) initUw 1 (nf0 + 2 * w + 2))) then
    Classical.choose h
  else []

theorem orLP01Next_spec
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 : Nat) (w : Nat) (locs : List (Nat × MVal))
    (h : ∃ l', OrLP01Inv algTag sBitLen lastM nWords uBase uCap (w + 1) l' ∧
      EvalSpec (.inStmts OR_BODY (CEnv.mk locs (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit) initUw 1 (nf0 + 2 * w)))
        (.cCont 0 (CEnv.mk l' (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 (w + 1) sInit) initUw 1 (nf0 + 2 * w + 2)))) :
    OrLP01Inv algTag sBitLen lastM nWords uBase uCap (w + 1)
        (orLP01Next sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 w locs) ∧
      EvalSpec (.inStmts OR_BODY (CEnv.mk locs (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit) initUw 1 (nf0 + 2 * w)))
        (.cCont 0 (CEnv.mk (orLP01Next sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 w locs)
          (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 (w + 1) sInit) initUw 1 (nf0 + 2 * w + 2))) := by
  unfold orLP01Next
  rw [dif_pos h]
  exact Classical.choose_spec h

noncomputable def orLP01EnvSeq
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 : Nat) (locs0 : List (Nat × MVal)) : Nat → CEnv
  | 0 => CEnv.mk locs0 (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 0 sInit) initUw 1 nf0
  | w + 1 => CEnv.mk
      (orLP01Next sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 w
        (orLP01EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w).locs)
      (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 (w + 1) sInit) initUw 1 (nf0 + 2 * w + 2)

theorem orLP01EnvSeq_zero
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 : Nat) (locs0 : List (Nat × MVal)) :
    orLP01EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 0 = CEnv.mk locs0 (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 0 sInit) initUw 1 nf0 := rfl

theorem orLP01EnvSeq_succ
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 : Nat) (locs0 : List (Nat × MVal)) (w : Nat) :
    orLP01EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 (w + 1) =
      CEnv.mk
        (orLP01Next sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 w
          (orLP01EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w).locs)
        (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 (w + 1) sInit) initUw 1 (nf0 + 2 * w + 2) := rfl

theorem orLP01EnvSeq_eq
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 : Nat) (locs0 : List (Nat × MVal)) (w : Nat) :
    orLP01EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w =
      CEnv.mk (orLP01EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w).locs
        (orLP01State oBase uBase sBitLen algTag lastM ones1 ones2 ws2 w sInit) initUw 1 (nf0 + 2 * w) := by
  cases w with
  | zero => rfl
  | succ n =>
      simp only [orLP01EnvSeq_succ, Nat.mul_succ, Nat.add_assoc]

theorem orLP01EnvSeq_inv
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 : Nat) (locs0 : List (Nat × MVal))
    (hstat : OrLP01Static sInit algTag sBitLen lastM nWords ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2)
    (hnf0 : 2 ≤ nf0) (hinv0 : OrLP01Inv algTag sBitLen lastM nWords uBase uCap 0 locs0) :
    ∀ w, w ≤ nWords →
      OrLP01Inv algTag sBitLen lastM nWords uBase uCap w
        (orLP01EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w).locs := by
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
        orLP01_step sInit algTag sBitLen lastM nWords ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 nf0 n
          hstat hnf0 hlt
          (orLP01EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 n).locs
          hprev
      have hspec := orLP01Next_spec sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 n
        (orLP01EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 n).locs
        ⟨l', hl', hE⟩
      rw [orLP01EnvSeq_succ]
      exact hspec.1

theorem orLP01EnvSeq_evalSpec
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 : Nat) (locs0 : List (Nat × MVal))
    (hstat : OrLP01Static sInit algTag sBitLen lastM nWords ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2)
    (hnf0 : 2 ≤ nf0) (hinv0 : OrLP01Inv algTag sBitLen lastM nWords uBase uCap 0 locs0) (w : Nat) (hw : w < nWords) :
    EvalSpec (.inStmts OR_BODY (orLP01EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w))
      (.cCont 0 (orLP01EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 (w + 1))) := by
  have hprev := orLP01EnvSeq_inv sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 hstat hnf0 hinv0 w (Nat.le_of_lt hw)
  obtain ⟨l', hl', hE⟩ :=
    orLP01_step sInit algTag sBitLen lastM nWords ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 nf0 w
      hstat hnf0 hw
      (orLP01EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w).locs
      hprev
  have hspec := orLP01Next_spec sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 w
    (orLP01EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w).locs
    ⟨l', hl', hE⟩
  rw [orLP01EnvSeq_eq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w,
      orLP01EnvSeq_succ sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w]
  exact hspec.2

noncomputable def orLP01Fst
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 : Nat) (locs0 : List (Nat × MVal)) (w : Nat) : Nat :=
  if h : ∃ f0 : Nat, ∀ f : Nat, f0 ≤ f →
      cEvalF f (.inStmts OR_BODY (orLP01EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w))
        = CRes.cCont 0 (orLP01EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 (w + 1)) then
    Classical.choose h
  else 0

theorem orLP01Fst_spec
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 : Nat) (locs0 : List (Nat × MVal)) (w : Nat)
    (h : ∃ f0 : Nat, ∀ f : Nat, f0 ≤ f →
      cEvalF f (.inStmts OR_BODY (orLP01EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w))
        = CRes.cCont 0 (orLP01EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 (w + 1))) :
    ∀ f : Nat, orLP01Fst sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w ≤ f →
      cEvalF f (.inStmts OR_BODY (orLP01EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w))
        = CRes.cCont 0 (orLP01EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 (w + 1)) := by
  unfold orLP01Fst
  rw [dif_pos h]
  exact Classical.choose_spec h

theorem orLP01_unroll
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 : Nat) (locs0 : List (Nat × MVal))
    (hstat : OrLP01Static sInit algTag sBitLen lastM nWords ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2)
    (hnf0 : 2 ≤ nf0) (hinv0 : OrLP01Inv algTag sBitLen lastM nWords uBase uCap 0 locs0)
    (n : Nat) (hn : n ≤ nWords) :
    ∃ B : Nat, ∀ F : Nat, B ≤ F →
      cEvalF F (.inLoop CAB_81 (orLP01EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 0))
        = cEvalF (F - n) (.inLoop CAB_81 (orLP01EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 n)) := by
  have hstep : ∀ w, w < n → ∀ F, orLP01Fst sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w + 1 ≤ F →
      cEvalF F (.inLoop CAB_81 (orLP01EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w))
        = cEvalF (F - 1) (.inLoop CAB_81 (orLP01EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 (w + 1))) := by
    intro w hw F hF
    have hltw : w < nWords := Nat.lt_of_lt_of_le hw hn
    have hE := orLP01EnvSeq_evalSpec sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 hstat hnf0 hinv0 w hltw
    obtain ⟨f0, hf0⟩ := hE
    have hprop := orLP01Fst_spec sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w ⟨f0, hf0⟩
    exact cEvalF_inLoop_cont (body := CAB_81)
      (e := orLP01EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w)
      (e' := orLP01EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 (w + 1))
      (f0 := orLP01Fst sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w)
      hprop F hF
  obtain ⟨B, hB⟩ := cEvalF_inLoop_unroll (body := CAB_81)
    (e := fun w => orLP01EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w)
    (fst := fun w => orLP01Fst sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase2 sCap2 sLen2 locs0 w)
    hstep 0 (Nat.zero_le n)
  refine ⟨B, fun F hF => ?_⟩
  simpa using hB F hF

-- ============================================================
-- P-11 path: loop state family (slot 17 = opt (some (vecValA uBase uCap w))).
-- ============================================================

def orLP11StepS (oBase uBase sBitLen algTag lastM : Nat) (ones1 ones2 ws1 ws2 : List W) (w : Nat) (s : MState) : MState :=
  { s with mem := setLocal (setLocal s.mem (oBase + 8 * w) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (nthW ws1 w) (nthW ws2 w) (specMaskOf w sBitLen (BitVec.ofNat 64 lastM)) algTag).1))) (uBase + 8 * w) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (nthW ws1 w) (nthW ws2 w) (specMaskOf w sBitLen (BitVec.ofNat 64 lastM)) algTag).2)) }

def orLP11State (oBase uBase sBitLen algTag lastM : Nat) (ones1 ones2 ws1 ws2 : List W) : Nat → MState → MState
  | 0, s => s
  | n + 1, s => orLP11StepS oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 n (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 n s)

theorem orLP11State_zero (oBase uBase sBitLen algTag lastM : Nat) (ones1 ones2 ws1 ws2 : List W) (s : MState) :
    orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 0 s = s := rfl

theorem orLP11State_succ (oBase uBase sBitLen algTag lastM : Nat) (ones1 ones2 ws1 ws2 : List W) (n : Nat) (s : MState) :
    orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 (n + 1) s =
      orLP11StepS oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 n (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 n s) := rfl

theorem orLP11State_live (oBase uBase sBitLen algTag lastM : Nat) (ones1 ones2 ws1 ws2 : List W) (w : Nat) (s : MState) :
    (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w s).live = s.live := by
  induction w with
  | zero => rfl
  | succ n ih =>
      rw [orLP11State_succ]
      simp only [orLP11StepS]
      exact ih

theorem lookupL_orLP11State_of_ne (oBase uBase sBitLen algTag lastM : Nat) (ones1 ones2 ws1 ws2 : List W)
    (w : Nat) (s : MState) (addr : Nat)
    (hneO : ∀ j, j < w → addr ≠ oBase + 8 * j)
    (hneU : ∀ j, j < w → addr ≠ uBase + 8 * j) :
    lookupL (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w s).mem addr = lookupL s.mem addr := by
  induction w with
  | zero => rfl
  | succ n ih =>
      have h1O : addr ≠ oBase + 8 * n := hneO n (Nat.lt_succ_self n)
      have h1U : addr ≠ uBase + 8 * n := hneU n (Nat.lt_succ_self n)
      have h2O : ∀ j, j < n → addr ≠ oBase + 8 * j := fun j hj => hneO j (Nat.lt_trans hj (Nat.lt_succ_self n))
      have h2U : ∀ j, j < n → addr ≠ uBase + 8 * j := fun j hj => hneU j (Nat.lt_trans hj (Nat.lt_succ_self n))
      rw [orLP11State_succ]
      simp only [orLP11StepS]
      rw [lookupL_set_ne _ _ _ _ (Ne.symm h1U), lookupL_set_ne _ _ _ _ (Ne.symm h1O)]
      exact ih h2O h2U

-- ============================================================
-- Static hypotheses and per-iteration invariant for the P-11 path.
-- ============================================================

structure OrLP11Static
    (sInit : MState) (algTag sBitLen lastM nWords : Nat) (ones1 ones2 ws1 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 : Nat) : Prop where
  halg3 : algTag < 3
  hbl : sBitLen < 18446744073709551616
  hnb : nWords < 18446744073709551616
  hoc : oCap < 18446744073709551616
  hol : oLen < 18446744073709551616
  hoc2 : o2Cap < 18446744073709551616
  hol2 : o2Len < 18446744073709551616
  huc : uCap < 18446744073709551616
  hleO : nWords ≤ oLen
  hleO2 : nWords ≤ o2Len
  hleU : nWords ≤ uCap
  hsc : sCap < 18446744073709551616
  hsl : sLen < 18446744073709551616
  hleS : nWords ≤ sLen
  hsc2 : sCap2 < 18446744073709551616
  hsl2 : sLen2 < 18446744073709551616
  hleS2 : nWords ≤ sLen2
  hmemT0 : lookupL sInit.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt (some (vecValA sBase sCap sLen))])
  hmemO0 : lookupL sInit.mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt (some (vecValA sBase2 sCap2 sLen2))])
  hokT : heapAddrOk sInit.live T_SELF = true
  hokO : heapAddrOk sInit.live T_OTHER = true
  honesAll : ∀ i, i < nWords → lookupL sInit.mem (oBase + 8 * i) = some (MVal.u (nthW ones1 i))
  hotherAll : ∀ i, i < nWords → lookupL sInit.mem (o2Base + 8 * i) = some (MVal.u (nthW ones2 i))
  hukUAll : ∀ i, i < nWords → lookupL sInit.mem (uBase + 8 * i) = some MVal.undef
  hukSAll : ∀ i, i < nWords → lookupL sInit.mem (sBase + 8 * i) = some (MVal.u (nthW ws1 i))
  hukS2All : ∀ i, i < nWords → lookupL sInit.mem (sBase2 + 8 * i) = some (MVal.u (nthW ws2 i))
  hokOnesAll : ∀ i, i < nWords → heapAddrOk sInit.live (oBase + 8 * i) = true
  hokOtherAll : ∀ i, i < nWords → heapAddrOk sInit.live (o2Base + 8 * i) = true
  hokUAll : ∀ i, i < nWords → heapAddrOk sInit.live (uBase + 8 * i) = true
  hokSAll : ∀ i, i < nWords → heapAddrOk sInit.live (sBase + 8 * i) = true
  hokS2All : ∀ i, i < nWords → heapAddrOk sInit.live (sBase2 + 8 * i) = true
  hsepT : ∀ i, i < nWords → T_SELF ≠ oBase + 8 * i ∧ T_SELF ≠ uBase + 8 * i
  hsepO : ∀ i, i < nWords → T_OTHER ≠ oBase + 8 * i ∧ T_OTHER ≠ uBase + 8 * i
  hsepO2 : ∀ i j, i < nWords → j < nWords → o2Base + 8 * i ≠ oBase + 8 * j ∧ o2Base + 8 * i ≠ uBase + 8 * j
  hsepOU : ∀ i j, i < nWords → j < nWords → oBase + 8 * i ≠ uBase + 8 * j
  hsepSO : ∀ i j, i < nWords → j < nWords → sBase + 8 * i ≠ oBase + 8 * j ∧ sBase + 8 * i ≠ uBase + 8 * j
  hsepSO2 : ∀ i j, i < nWords → j < nWords → sBase2 + 8 * i ≠ oBase + 8 * j ∧ sBase2 + 8 * i ≠ uBase + 8 * j

structure OrLP11Inv (algTag sBitLen lastM nWords uBase uCap : Nat) (w : Nat) (locs : List (Nat × MVal)) : Prop where
  slot1 : lookupL locs (encSlot 1 1) = some (MVal.ptr (PRef.mk T_SELF [] false))
  slot2 : lookupL locs (encSlot 1 2) = some (MVal.ptr (PRef.mk T_OTHER [] false))
  slot3 : lookupL locs (encSlot 1 3) = some (MVal.en algTag [])
  slot11 : lookupL locs (encSlot 1 11) = some (MVal.u (BitVec.ofNat 64 lastM))
  slot17 : lookupL locs (encSlot 1 17) = some (MVal.opt (some (vecValA uBase uCap w)))
  slot26 : lookupL locs (encSlot 1 26) = some (MVal.prod [MVal.u (BitVec.ofNat 64 w), MVal.u (BitVec.ofNat 64 nWords)])

-- ============================================================
-- Single iteration: w -> w + 1 (P-11 path).
-- ============================================================

theorem orLP11_step
    (sInit : MState) (algTag sBitLen lastM nWords : Nat) (ones1 ones2 ws1 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 nf0 w : Nat)
    (hstat : OrLP11Static sInit algTag sBitLen lastM nWords ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2)
    (hnf0 : 2 ≤ nf0) (hwlt : w < nWords) (locs : List (Nat × MVal))
    (hinv : OrLP11Inv algTag sBitLen lastM nWords uBase uCap w locs) :
    ∃ locs' : List (Nat × MVal),
      OrLP11Inv algTag sBitLen lastM nWords uBase uCap (w + 1) locs' ∧
      EvalSpec (.inStmts OR_BODY (CEnv.mk locs (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit) initUw 1 (nf0 + 3 * w)))
        (.cCont 0 (CEnv.mk locs' (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 (w + 1) sInit) initUw 1 (nf0 + 3 * w + 3))) := by
  have hw64 : w < 18446744073709551616 := by have := hstat.hnb; omega
  have hw1 : w + 1 < 18446744073709551616 := by have := hstat.hnb; omega
  have hwlo : w < oLen := by have := hstat.hleO; omega
  have hwlo2 : w < o2Len := by have := hstat.hleO2; omega
  have hwuc : w < uCap := by have := hstat.hleU; omega
  have hwls : w < sLen := by have := hstat.hleS; omega
  have hwls2 : w < sLen2 := by have := hstat.hleS2; omega
  have hlive : (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit).live = sInit.live := orLP11State_live oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit
  have hmemT : lookupL (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit).mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt (some (vecValA sBase sCap sLen))]) := by
    rw [lookupL_orLP11State_of_ne oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit T_SELF (fun j hj => (hstat.hsepT j (lt_trans hj hwlt)).1) (fun j hj => (hstat.hsepT j (lt_trans hj hwlt)).2)]
    exact hstat.hmemT0
  have hmemO : lookupL (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit).mem T_OTHER = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA o2Base o2Cap o2Len, MVal.opt (some (vecValA sBase2 sCap2 sLen2))]) := by
    rw [lookupL_orLP11State_of_ne oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit T_OTHER (fun j hj => (hstat.hsepO j (lt_trans hj hwlt)).1) (fun j hj => (hstat.hsepO j (lt_trans hj hwlt)).2)]
    exact hstat.hmemO0
  have honesW : lookupL (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit).mem (oBase + 8 * w) = some (MVal.u (nthW ones1 w)) := by
    rw [lookupL_orLP11State_of_ne oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit (oBase + 8 * w) (fun j hj => by omega) (fun j hj => hstat.hsepOU w j hwlt (lt_trans hj hwlt))]
    exact hstat.honesAll w hwlt
  have hOtherW : lookupL (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit).mem (o2Base + 8 * w) = some (MVal.u (nthW ones2 w)) := by
    rw [lookupL_orLP11State_of_ne oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit (o2Base + 8 * w) (fun j hj => (hstat.hsepO2 w j hwlt (lt_trans hj hwlt)).1) (fun j hj => (hstat.hsepO2 w j hwlt (lt_trans hj hwlt)).2)]
    exact hstat.hotherAll w hwlt
  have hokOnes : heapAddrOk (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit).live (oBase + 8 * w) = true := by rw [hlive]; exact hstat.hokOnesAll w hwlt
  have hokOther : heapAddrOk (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit).live (o2Base + 8 * w) = true := by rw [hlive]; exact hstat.hokOtherAll w hwlt
  have hokT : heapAddrOk (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit).live T_SELF = true := by rw [hlive]; exact hstat.hokT
  have hself : readAtRef (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit) locs (PRef.mk T_SELF [] false) = some (MVal.prod [MVal.u (BitVec.ofNat 64 sBitLen), vecValA oBase oCap oLen, MVal.opt (some (vecValA sBase sCap sLen))]) :=
    andL_readAtRef_addr_nil hokT hmemT
  have hukU : lookupL (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit).mem (uBase + 8 * w) = some MVal.undef := by
    rw [lookupL_orLP11State_of_ne oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit (uBase + 8 * w) (fun j hj => (hstat.hsepOU j w (lt_trans hj hwlt) hwlt).symm) (fun j hj => by omega)]
    exact hstat.hukUAll w hwlt
  have hokU : heapAddrOk (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit).live (uBase + 8 * w) = true := by rw [hlive]; exact hstat.hokUAll w hwlt
  have hukS : lookupL (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit).mem (sBase + 8 * w) = some (MVal.u (nthW ws1 w)) := by
    rw [lookupL_orLP11State_of_ne oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit (sBase + 8 * w) (fun j hj => (hstat.hsepSO w j hwlt (lt_trans hj hwlt)).1) (fun j hj => (hstat.hsepSO w j hwlt (lt_trans hj hwlt)).2)]
    exact hstat.hukSAll w hwlt
  have hokS : heapAddrOk (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit).live (sBase + 8 * w) = true := by rw [hlive]; exact hstat.hokSAll w hwlt
  have hukS2 : lookupL (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit).mem (sBase2 + 8 * w) = some (MVal.u (nthW ws2 w)) := by
    rw [lookupL_orLP11State_of_ne oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit (sBase2 + 8 * w) (fun j hj => (hstat.hsepSO2 w j hwlt (lt_trans hj hwlt)).1) (fun j hj => (hstat.hsepSO2 w j hwlt (lt_trans hj hwlt)).2)]
    exact hstat.hukS2All w hwlt
  have hokS2 : heapAddrOk (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit).live (sBase2 + 8 * w) = true := by rw [hlive]; exact hstat.hokS2All w hwlt
  by_cases halg2 : algTag = 2
  · obtain ⟨locsF, hS1, hS2, hS3, hS11, hS17, hS26, hS49, hE⟩ :=
      orL_p11_prefix_1605_alg2 locs (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit) (nf0 + 3 * w) w nWords algTag sBitLen oBase oCap oLen o2Base o2Cap o2Len lastM
        (nthW ones1 w) (nthW ones2 w) uBase uCap sBase sCap sLen ws1 sBase2 sCap2 sLen2 ws2 MVal.undef halg2
        (by omega) hw1 hstat.hbl hw64 hstat.hnb hwlt hwlo hstat.hoc hstat.hol hwlo2 hstat.hoc2 hstat.hol2
        hinv.slot1 hinv.slot2 hinv.slot3 hinv.slot11 hinv.slot17 hinv.slot26
        hself hmemT hokOnes honesW hmemO hokOther hOtherW
        hstat.huc hwuc hstat.hsc hstat.hsl hwls hokS hukS hstat.hsc2 hstat.hsl2 hwls2 hokS2 hukS2 hokU hukU (hstat.hsepOU w w hwlt hwlt)
    refine ⟨locsF, ⟨hS1, hS2, hS3, hS11, hS17, hS26⟩, ?_⟩
    have hst : orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 (w + 1) sInit =
        { orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit with mem := setLocal (setLocal (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit).mem (oBase + 8 * w) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (nthW ws1 w) (nthW ws2 w) (specMaskOf w sBitLen (BitVec.ofNat 64 lastM)) algTag).1))) (uBase + 8 * w) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (nthW ws1 w) (nthW ws2 w) (specMaskOf w sBitLen (BitVec.ofNat 64 lastM)) algTag).2)) } := by
      rw [orLP11State_succ]
      rfl
    rw [hst]
    simpa [OR_BODY, specWordOr, halg2, unkAtW] using hE
  · have halg01 : algTag = 0 ∨ algTag = 1 := by have := hstat.halg3; omega
    obtain ⟨locsF, hS1, hS2, hS3, hS11, hS17, hS26, hS49, hE⟩ :=
      orL_p11_prefix_1605_alg01 locs (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit) (nf0 + 3 * w) w nWords algTag sBitLen oBase oCap oLen o2Base o2Cap o2Len lastM
        (nthW ones1 w) (nthW ones2 w) uBase uCap sBase sCap sLen ws1 sBase2 sCap2 sLen2 ws2 MVal.undef halg01
        (by omega) hw1 hstat.hbl hw64 hstat.hnb hwlt hwlo hstat.hoc hstat.hol hwlo2 hstat.hoc2 hstat.hol2
        hinv.slot1 hinv.slot2 hinv.slot3 hinv.slot11 hinv.slot17 hinv.slot26
        hself hmemT hokOnes honesW hmemO hokOther hOtherW
        hstat.huc hwuc hstat.hsc hstat.hsl hwls hokS hukS hstat.hsc2 hstat.hsl2 hwls2 hokS2 hukS2 hokU hukU (hstat.hsepOU w w hwlt hwlt)
    refine ⟨locsF, ⟨hS1, hS2, hS3, hS11, hS17, hS26⟩, ?_⟩
    have hst : orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 (w + 1) sInit =
        { orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit with mem := setLocal (setLocal (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit).mem (oBase + 8 * w) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (nthW ws1 w) (nthW ws2 w) (specMaskOf w sBitLen (BitVec.ofNat 64 lastM)) algTag).1))) (uBase + 8 * w) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (nthW ws1 w) (nthW ws2 w) (specMaskOf w sBitLen (BitVec.ofNat 64 lastM)) algTag).2)) } := by
      rw [orLP11State_succ]
      rfl
    rw [hst]
    simpa [OR_BODY, specWordOr, halg2, unkAtW] using hE

-- ============================================================
-- Choice sequence of iteration envs and w-step unrolling (P-11).
-- ============================================================

noncomputable def orLP11Next
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws1 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 : Nat) (w : Nat) (locs : List (Nat × MVal)) : List (Nat × MVal) :=
  if h : ∃ l', OrLP11Inv algTag sBitLen lastM nWords uBase uCap (w + 1) l' ∧
      EvalSpec (.inStmts OR_BODY (CEnv.mk locs (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit) initUw 1 (nf0 + 3 * w)))
        (.cCont 0 (CEnv.mk l' (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 (w + 1) sInit) initUw 1 (nf0 + 3 * w + 3))) then
    Classical.choose h
  else []

theorem orLP11Next_spec
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws1 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 : Nat) (w : Nat) (locs : List (Nat × MVal))
    (h : ∃ l', OrLP11Inv algTag sBitLen lastM nWords uBase uCap (w + 1) l' ∧
      EvalSpec (.inStmts OR_BODY (CEnv.mk locs (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit) initUw 1 (nf0 + 3 * w)))
        (.cCont 0 (CEnv.mk l' (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 (w + 1) sInit) initUw 1 (nf0 + 3 * w + 3)))) :
    OrLP11Inv algTag sBitLen lastM nWords uBase uCap (w + 1)
        (orLP11Next sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 w locs) ∧
      EvalSpec (.inStmts OR_BODY (CEnv.mk locs (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit) initUw 1 (nf0 + 3 * w)))
        (.cCont 0 (CEnv.mk (orLP11Next sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 w locs)
          (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 (w + 1) sInit) initUw 1 (nf0 + 3 * w + 3))) := by
  unfold orLP11Next
  rw [dif_pos h]
  exact Classical.choose_spec h

noncomputable def orLP11EnvSeq
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws1 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 : Nat) (locs0 : List (Nat × MVal)) : Nat → CEnv
  | 0 => CEnv.mk locs0 (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 0 sInit) initUw 1 nf0
  | w + 1 => CEnv.mk
      (orLP11Next sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 w
        (orLP11EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w).locs)
      (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 (w + 1) sInit) initUw 1 (nf0 + 3 * w + 3)

theorem orLP11EnvSeq_zero
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws1 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 : Nat) (locs0 : List (Nat × MVal)) :
    orLP11EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 0 = CEnv.mk locs0 (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 0 sInit) initUw 1 nf0 := rfl

theorem orLP11EnvSeq_succ
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws1 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 : Nat) (locs0 : List (Nat × MVal)) (w : Nat) :
    orLP11EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 (w + 1) =
      CEnv.mk
        (orLP11Next sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 w
          (orLP11EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w).locs)
        (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 (w + 1) sInit) initUw 1 (nf0 + 3 * w + 3) := rfl

theorem orLP11EnvSeq_eq
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws1 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 : Nat) (locs0 : List (Nat × MVal)) (w : Nat) :
    orLP11EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w =
      CEnv.mk (orLP11EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w).locs
        (orLP11State oBase uBase sBitLen algTag lastM ones1 ones2 ws1 ws2 w sInit) initUw 1 (nf0 + 3 * w) := by
  cases w with
  | zero => rfl
  | succ n =>
      simp only [orLP11EnvSeq_succ, Nat.mul_succ, Nat.add_assoc]

theorem orLP11EnvSeq_inv
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws1 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 : Nat) (locs0 : List (Nat × MVal))
    (hstat : OrLP11Static sInit algTag sBitLen lastM nWords ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2)
    (hnf0 : 2 ≤ nf0) (hinv0 : OrLP11Inv algTag sBitLen lastM nWords uBase uCap 0 locs0) :
    ∀ w, w ≤ nWords →
      OrLP11Inv algTag sBitLen lastM nWords uBase uCap w
        (orLP11EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w).locs := by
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
        orLP11_step sInit algTag sBitLen lastM nWords ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 nf0 n
          hstat hnf0 hlt
          (orLP11EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 n).locs
          hprev
      have hspec := orLP11Next_spec sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 n
        (orLP11EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 n).locs
        ⟨l', hl', hE⟩
      rw [orLP11EnvSeq_succ]
      exact hspec.1

theorem orLP11EnvSeq_evalSpec
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws1 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 : Nat) (locs0 : List (Nat × MVal))
    (hstat : OrLP11Static sInit algTag sBitLen lastM nWords ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2)
    (hnf0 : 2 ≤ nf0) (hinv0 : OrLP11Inv algTag sBitLen lastM nWords uBase uCap 0 locs0) (w : Nat) (hw : w < nWords) :
    EvalSpec (.inStmts OR_BODY (orLP11EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w))
      (.cCont 0 (orLP11EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 (w + 1))) := by
  have hprev := orLP11EnvSeq_inv sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 hstat hnf0 hinv0 w (Nat.le_of_lt hw)
  obtain ⟨l', hl', hE⟩ :=
    orLP11_step sInit algTag sBitLen lastM nWords ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 nf0 w
      hstat hnf0 hw
      (orLP11EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w).locs
      hprev
  have hspec := orLP11Next_spec sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 w
    (orLP11EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w).locs
    ⟨l', hl', hE⟩
  rw [orLP11EnvSeq_eq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w,
      orLP11EnvSeq_succ sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w]
  exact hspec.2

noncomputable def orLP11Fst
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws1 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 : Nat) (locs0 : List (Nat × MVal)) (w : Nat) : Nat :=
  if h : ∃ f0 : Nat, ∀ f : Nat, f0 ≤ f →
      cEvalF f (.inStmts OR_BODY (orLP11EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w))
        = CRes.cCont 0 (orLP11EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 (w + 1)) then
    Classical.choose h
  else 0

theorem orLP11Fst_spec
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws1 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 : Nat) (locs0 : List (Nat × MVal)) (w : Nat)
    (h : ∃ f0 : Nat, ∀ f : Nat, f0 ≤ f →
      cEvalF f (.inStmts OR_BODY (orLP11EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w))
        = CRes.cCont 0 (orLP11EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 (w + 1))) :
    ∀ f : Nat, orLP11Fst sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w ≤ f →
      cEvalF f (.inStmts OR_BODY (orLP11EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w))
        = CRes.cCont 0 (orLP11EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 (w + 1)) := by
  unfold orLP11Fst
  rw [dif_pos h]
  exact Classical.choose_spec h

theorem orLP11_unroll
    (sInit : MState) (algTag sBitLen lastM nWords nf0 : Nat) (ones1 ones2 ws1 ws2 wsU : List W)
    (oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 : Nat) (locs0 : List (Nat × MVal))
    (hstat : OrLP11Static sInit algTag sBitLen lastM nWords ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2)
    (hnf0 : 2 ≤ nf0) (hinv0 : OrLP11Inv algTag sBitLen lastM nWords uBase uCap 0 locs0)
    (n : Nat) (hn : n ≤ nWords) :
    ∃ B : Nat, ∀ F : Nat, B ≤ F →
      cEvalF F (.inLoop CAB_81 (orLP11EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 0))
        = cEvalF (F - n) (.inLoop CAB_81 (orLP11EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 n)) := by
  have hstep : ∀ w, w < n → ∀ F, orLP11Fst sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w + 1 ≤ F →
      cEvalF F (.inLoop CAB_81 (orLP11EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w))
        = cEvalF (F - 1) (.inLoop CAB_81 (orLP11EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 (w + 1))) := by
    intro w hw F hF
    have hltw : w < nWords := Nat.lt_of_lt_of_le hw hn
    have hE := orLP11EnvSeq_evalSpec sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 hstat hnf0 hinv0 w hltw
    obtain ⟨f0, hf0⟩ := hE
    have hprop := orLP11Fst_spec sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w ⟨f0, hf0⟩
    exact cEvalF_inLoop_cont (body := CAB_81)
      (e := orLP11EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w)
      (e' := orLP11EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 (w + 1))
      (f0 := orLP11Fst sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w)
      hprop F hF
  obtain ⟨B, hB⟩ := cEvalF_inLoop_unroll (body := CAB_81)
    (e := fun w => orLP11EnvSeq sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w)
    (fst := fun w => orLP11Fst sInit algTag sBitLen lastM nWords nf0 ones1 ones2 ws1 ws2 wsU oBase oCap oLen o2Base o2Cap o2Len uBase uCap sBase sCap sLen sBase2 sCap2 sLen2 locs0 w)
    hstep 0 (Nat.zero_le n)
  refine ⟨B, fun F hF => ?_⟩
  simpa using hB F hF

end MirAlloc
