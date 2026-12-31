import MirCharonSimAndPreLib

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

theorem cModelBranch_en0 (fs : List MVal) (e : CEnv) :
    cModelBranch [MVal.en 0 fs] e = CRes.cCallOk (MVal.en 0 fs) e := by
  simp [cModelBranch]

theorem cModelBranch_en1 (fs : List MVal) (e : CEnv) :
    cModelBranch [MVal.en 1 fs] e = CRes.cCallOk (MVal.en 1 [MVal.en 1 fs]) e := by
  simp [cModelBranch]

theorem cModelFromResidual_en1 (fs : List MVal) (e : CEnv) :
    cModelFromResidual [MVal.en 1 fs] e = CRes.cCallOk (MVal.en 1 fs) e := by
  simp [cModelFromResidual]

theorem cModelIntoIter_ok (v : MVal) (e : CEnv) :
    cModelIntoIter [v] e = CRes.cCallOk v e := by
  simp [cModelIntoIter]

theorem andM_inModelCall_branch0 {sid : Nat} {e : CEnv} {fs : List MVal} :
    EvalSpec (.inModelCall sid 24 [MVal.en 0 fs] e) (.cCallOk (MVal.en 0 fs) e) := by
  apply evalSpec_inModelCall_pure
  intro self
  have hm : cCallModelMap 24 = some CFunModel.cmBranch := rfl
  simp only [cEvalStep, hm]
  exact cModelBranch_en0 fs e

theorem andM_inModelCall_branch1 {sid : Nat} {e : CEnv} {fs : List MVal} :
    EvalSpec (.inModelCall sid 24 [MVal.en 1 fs] e) (.cCallOk (MVal.en 1 [MVal.en 1 fs]) e) := by
  apply evalSpec_inModelCall_pure
  intro self
  have hm : cCallModelMap 24 = some CFunModel.cmBranch := rfl
  simp only [cEvalStep, hm]
  exact cModelBranch_en1 fs e

theorem andM_inModelCall_fromResidual {sid : Nat} {e : CEnv} {fs : List MVal} :
    EvalSpec (.inModelCall sid 27 [MVal.en 1 fs] e) (.cCallOk (MVal.en 1 fs) e) := by
  apply evalSpec_inModelCall_pure
  intro self
  have hm : cCallModelMap 27 = some CFunModel.cmFromResidual := rfl
  simp only [cEvalStep, hm]
  exact cModelFromResidual_en1 fs e

theorem andM_inModelCall_isNone_none {sid : Nat} {e : CEnv} {r : PRef}
    (h : readAtRef e.st e.locs r = some (MVal.opt none)) :
    EvalSpec (.inModelCall sid 26 [MVal.ptr r] e) (.cCallOk (MVal.b true) e) := by
  apply evalSpec_inModelCall_pure
  intro self
  have hm : cCallModelMap 26 = some CFunModel.cmIsNone := rfl
  simp only [cEvalStep, hm]
  exact cModelIsNone_none h

theorem andM_inModelCall_isNone_some {sid : Nat} {e : CEnv} {r : PRef} {x : MVal}
    (h : readAtRef e.st e.locs r = some (MVal.opt (some x))) :
    EvalSpec (.inModelCall sid 26 [MVal.ptr r] e) (.cCallOk (MVal.b false) e) := by
  apply evalSpec_inModelCall_pure
  intro self
  have hm : cCallModelMap 26 = some CFunModel.cmIsNone := rfl
  simp only [cEvalStep, hm]
  exact cModelIsNone_some h

theorem andM_inModelCall_vecLen {sid : Nat} {e : CEnv} {r : PRef} {vv : MVal} {base cap len : Nat}
    (hr : readAtRef e.st e.locs r = some vv) (hp : cVecParts vv = some (base, cap, len)) :
    EvalSpec (.inModelCall sid 28 [MVal.ptr r] e) (.cCallOk (MVal.u (BitVec.ofNat 64 len)) e) := by
  apply evalSpec_inModelCall_pure
  intro self
  have hm : cCallModelMap 28 = some CFunModel.cmVecLen := rfl
  simp only [cEvalStep, hm]
  exact cModelVecLen_ok hr hp

theorem andM_inModelCall_intoIter {sid : Nat} {e : CEnv} {v : MVal} :
    EvalSpec (.inModelCall sid 30 [v] e) (.cCallOk v e) := by
  apply evalSpec_inModelCall_pure
  intro self
  have hm : cCallModelMap 30 = some CFunModel.cmIntoIter := rfl
  simp only [cEvalStep, hm]
  exact cModelIntoIter_ok v e

theorem mallocBlock_snd (s : MState) (sz al : Nat) :
    (mallocBlock s sz al).2 =
      { s with
        live := (alignUp s.nextPtr al, sz) :: s.live
        mem := uninitWordsFrom (alignUp s.nextPtr al) (sz / 8) ++ s.mem
        nextPtr := alignUp s.nextPtr al + sz
        allocLog := s.allocLog ++ [(alignUp s.nextPtr al, sz)] } := rfl

theorem cModelWithCapacity_ok {cap : Nat} {cw : W} {e : CEnv}
    (hcw : cw.toNat = cap) (hcap0 : cap ≠ 0)
    (hszle : cap * 8 ≤ MAX_LAYOUT_SZ)
    (hbound : alignUp e.st.nextPtr 8 + cap * 8 < 18446744073709551616) :
    cModelWithCapacity [MVal.u cw] e =
      CRes.cCallOk (vecValA (alignUp e.st.nextPtr 8) cap 0)
        { e with st := (mallocBlock e.st (cap * 8) 8).2 } := by
  have hszlt : cap * 8 < 18446744073709551616 := by
    have h := hszle
    simp only [MAX_LAYOUT_SZ] at h
    omega
  have h1 : (BitVec.ofNat 64 (cap * 8) : W).toNat = cap * 8 := by
    simp [BitVec.toNat_ofNat, Nat.mod_eq_of_lt hszlt]
  have h2 : (BitVec.ofNat 64 8 : W).toNat = 8 := by decide
  have hne1 : cap * 8 ≠ 0 := by omega
  have hmod : (cap * 8) % 8 = 0 := by omega
  have hand : ((8 : Nat) &&& (8 - 1)) = 0 := by decide
  have hgt : ¬ (cap * 8 > MAX_LAYOUT_SZ) := by omega
  have hnoov : ¬ (alignUp e.st.nextPtr 8 + cap * 8 ≥ 18446744073709551616) := by omega
  simp only [cModelWithCapacity, hcw, hcap0, ite_false, evalNonFnCall, h1, h2, hne1, hmod, hand,
    hgt, hnoov]
  simp [mallocBlock]

theorem andM_inModelCall_withCapacity {sid : Nat} {e : CEnv} {cw : W} {cap : Nat}
    (hcw : cw.toNat = cap) (hcap0 : cap ≠ 0)
    (hszle : cap * 8 ≤ MAX_LAYOUT_SZ)
    (hbound : alignUp e.st.nextPtr 8 + cap * 8 < 18446744073709551616) :
    EvalSpec (.inModelCall sid 22 [MVal.u cw] e)
      (.cCallOk (vecValA (alignUp e.st.nextPtr 8) cap 0)
        { e with st := (mallocBlock e.st (cap * 8) 8).2 }) := by
  apply evalSpec_inModelCall_pure
  intro self
  have hm : cCallModelMap 22 = some CFunModel.cmWithCapacity := rfl
  simp only [cEvalStep, hm]
  exact cModelWithCapacity_ok hcw hcap0 hszle hbound

def andPreAlloc (s : MState) (cap : Nat) : MState := (mallocBlock s (cap * 8) 8).2

theorem andPreAlloc_eq (s : MState) (cap : Nat) :
    andPreAlloc s cap =
      { s with
        live := (alignUp s.nextPtr 8, cap * 8) :: s.live
        mem := uninitWordsFrom (alignUp s.nextPtr 8) ((cap * 8) / 8) ++ s.mem
        nextPtr := alignUp s.nextPtr 8 + cap * 8
        allocLog := s.allocLog ++ [(alignUp s.nextPtr 8, cap * 8)] } := rfl

theorem andPreAlloc_mem_lt (s : MState) (cap k : Nat) (hk : k < alignUp s.nextPtr 8) :
    lookupL (andPreAlloc s cap).mem k = lookupL s.mem k := by
  rw [andPreAlloc_eq]
  exact lookupL_uninitWordsFrom_append_below _ _ k _ hk

theorem andPreAlloc_mem_ge (s : MState) (cap k : Nat)
    (hk : alignUp s.nextPtr 8 + 8 * ((cap * 8) / 8) ≤ k) :
    lookupL (andPreAlloc s cap).mem k = lookupL s.mem k := by
  rw [andPreAlloc_eq]
  exact lookupL_uninitWordsFrom_append_above _ _ k _ hk

theorem andPreAlloc_nextPtr (s : MState) (cap : Nat) :
    (andPreAlloc s cap).nextPtr = alignUp s.nextPtr 8 + cap * 8 := rfl

theorem heapAddrOk_of_lt {live : List (Nat × Nat)} {a : Nat} (h : a < HEAP_LO) :
    heapAddrOk live a = true := by
  simp [heapAddrOk, h]

theorem T_SELF_lt_HEAP_LO : T_SELF < HEAP_LO := by decide

theorem T_OTHER_lt_HEAP_LO : T_OTHER < HEAP_LO := by decide

theorem lookupL_append_of_some' (l1 l2 : List (Nat × MVal)) (a : Nat) (v : MVal)
    (h : lookupL l1 a = some v) : lookupL (l1 ++ l2) a = some v := by
  induction l1 with
  | nil => simp [lookupL] at h
  | cons hd rest ih =>
      obtain ⟨j, w⟩ := hd
      by_cases hj : j = a
      · subst a
        simp [lookupL] at h ⊢
        exact h
      · simp only [List.cons_append, lookupL, hj] at h ⊢
        exact ih h

theorem lookupL_uninitWordsFrom_self' (n : Nat) (cur i : Nat) (hi : i < n) :
    lookupL (uninitWordsFrom cur n) (cur + 8 * i) = some MVal.undef := by
  induction n generalizing cur i with
  | zero => omega
  | succ k ih =>
      cases i with
      | zero => simp [uninitWordsFrom, lookupL]
      | succ j =>
          have hj : j < k := by omega
          have hne : cur ≠ cur + 8 * (j + 1) := by omega
          have h := ih (cur + 8) j hj
          have heq : cur + 8 + 8 * j = cur + 8 * (j + 1) := by omega
          simpa [uninitWordsFrom, lookupL, hne, heq] using h

theorem andPreAlloc_live (s : MState) (cap : Nat) :
    (andPreAlloc s cap).live = (alignUp s.nextPtr 8, cap * 8) :: s.live := rfl

theorem mul8_div8 (cap : Nat) : (cap * 8) / 8 = cap := by
  rw [Nat.mul_div_cancel _ (by decide : 0 < 8)]

theorem andPreAlloc_word (s : MState) (cap i : Nat) (hi : i < cap) :
    lookupL (andPreAlloc s cap).mem (alignUp s.nextPtr 8 + 8 * i) = some MVal.undef := by
  rw [andPreAlloc_eq]
  dsimp only
  have hn : i < (cap * 8) / 8 := by rw [mul8_div8]; exact hi
  exact lookupL_append_of_some' _ _ _ _ (lookupL_uninitWordsFrom_self' ((cap * 8) / 8) (alignUp s.nextPtr 8) i hn)

theorem heapAddrOk_andPreAlloc_word (s : MState) (cap i : Nat) (hi : i < cap)
    (hlo : HEAP_LO ≤ alignUp s.nextPtr 8) :
    heapAddrOk (andPreAlloc s cap).live (alignUp s.nextPtr 8 + 8 * i) = true := by
  have hnot : ¬ (alignUp s.nextPtr 8 + 8 * i < HEAP_LO) := by omega
  have h1 : alignUp s.nextPtr 8 ≤ alignUp s.nextPtr 8 + 8 * i := by omega
  have h2 : alignUp s.nextPtr 8 + 8 * i + 8 ≤ alignUp s.nextPtr 8 + cap * 8 := by omega
  simp [heapAddrOk, heapWordInLive, andPreAlloc_live, hnot, h1, h2]

theorem readPlace_variant0_field0_en (s : MState) (locs : List (Nat × MVal)) (slot : Nat) (x : MVal)
    (h : lookupL locs slot = some (MVal.en 0 [x])) :
    readPlace s locs (PPlace.mk slot [PStep.variant 0, PStep.field 0]) = some x := by
  simp [readPlace, goPlace, projVariant, getField, nthOpt, h]

theorem cEvalRVal_crAggregate_prod2 (s : MState) (locs : List (Nat × MVal)) (f adt : Nat)
    (a b : COperand) (v1 v2 : MVal) (h1 : cEvalOperand s locs f a = some v1)
    (h2 : cEvalOperand s locs f b = some v2) :
    cEvalRVal s locs f (CRValue.crAggregate adt false (none : Option Nat) [a, b]) =
      some (MVal.prod [v1, v2]) := by
  simp [cEvalRVal, mapRV, cEvalOperands, cWrapAggregate, h1, h2]

theorem cInvalidateRvMoves_agg_const_move (s : MState) (locs : List (Nat × MVal)) (f adt : Nat)
    (ist : Bool) (vo : Option Nat) (c : CConstVal) (slot : Nat) :
    cInvalidateRvMoves s locs f
      (CRValue.crAggregate adt ist vo [COperand.coConst c, COperand.coMove (CPlace.mk slot [])]) =
      (setLocal locs (encSlot f slot) MVal.undef, s) := by
  simp [cInvalidateRvMoves, cInvalidateOpsMoves, cInvalidateOpMoves, cInvalidatePlace, applyStore_mapPPlace_nil]

end MirAlloc