import MirCharonSimAndInitBridgePDzero
import MirCharonSimAndInitBridge01XDzero
import MirCharonSimAndInitBridge11XDzero
import MirCharonSimReplxTop
import MirCharonSimHbrObs
import MirAllocAndArbInitBrP01
import MirAllocAndArbInitBrP10
import MirAllocAndArbInitBrP11
import MirCharonSimAndInitBridgePDzeroNz
import MirCharonSimAndInitBridge01XDzeroNz
import MirCharonSimAndInitBridge11XDzeroNz

namespace MirAlloc

theorem and_p10_empty_dzero_cEvalBody_outcomeLookupEq_evalFn_nz
    (s : MState) (algTag bitLen : Nat) (ones1 ones2 ws1 : List W)
    (hspec : InitStateSpec s bitLen bitLen ones1 (some ws1) ones2 none)
    (hfit : InitFitOk ones1.length (unkCapOf (some ws1)) ones2.length (unkCapOf none))
    (halg3 : algTag < 3)
    (hbl : bitLen < 18446744073709551616)
    (hleO2 : ones1.length ≤ ones2.length)
    (hnu1 : ones1.length ≤ ws1.length)
    (hn0 : ones1.length = 0)
    (hs0 : ws1.length = 0)
    (hrm : bitLen % 64 ≠ 0) :
    ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
      OutcomeLookupEq (cEvalBody F charonAst_did12 s (makeArgs algTag))
        (evalFn PROG F FID_AND s (makeArgs algTag)) := by
  have hfit0 : InitFitOk ones1.length ws1.length ones2.length 0 := by
    simpa [unkCapOf] using hfit
  have hwzero : ∀ k, k < ones1.length →
      ((specWordAnd (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (unkAtW none k)
        (specMaskOf k bitLen (BitVec.ofNat 64 (specLastMask bitLen).toNat)) algTag).2).toNat = 0 := by
    intro k hk; omega
  obtain ⟨eR, hst, huw, hfid, hnf, hlocs, f0c, hfc⟩ :=
    and_init_lp10z_all0_dzero_nz s algTag bitLen ones1 ones2 ws1 hspec hfit0 halg3 hbl hleO2 hnu1 hn0 hs0 hrm hwzero
  refine ⟨max f0c (30 * ones1.length + 1273), ?_⟩
  intro F hF
  have hFc : f0c ≤ F := by omega
  have hF1273 : 30 * ones1.length + 1273 ≤ F := by omega
  have hce : cEvalBody F charonAst_did12 s (makeArgs algTag) =
      Outcome.ok (MVal.en 0 [MVal.prod []]) eR.st := hfc F hFc
  have hbO1 := hfit0.bO1
  have hbU1 := hfit0.bU1
  have hbO2 := hfit0.bO2
  have hbO1' : 1048576 + 8 * ones1.length ≤ 4194304 := by
    simpa [DO_SELF, DU_SELF] using hbO1
  have hbU1' : 4194304 + 8 * ws1.length ≤ 7340032 := by
    simpa [DU_SELF, DO_OTHER] using hbU1
  have hbO2' : 7340032 + 8 * ones2.length ≤ 10485760 := by
    simpa [DO_OTHER, DU_OTHER] using hbO2
  have hbU2' : 10485760 + 8 * 0 ≤ 4294967296 := by
    norm_num
  have hev := and_arb_ok_empty_evalFn_p10 bitLen algTag ones1 ones2 ws1 []
    hbO1' hbU1' hbO2' hbU2'
    hbl
    (by omega)
    (by omega)
    (by omega)
    (by decide)
    (by simpa [unkCapOf] using hfit0)
    (by omega)
    hn0 s hspec F hF1273
  unfold InitStateSpec at hspec
  obtain ⟨hI_hinv, hI_np, hI_hs, hI_ho, hI_mw_o1, hI_mw_o2, hI_mw_u1, hI_mw_u2,
    hI_lo1, hI_lo2, hI_lu1, hI_al0, hI_fl0, hI_lbounds, hI_hacct⟩ := hspec
  have hlen0 : ones1.length = 0 := hn0
  have hmemn : lookupL s.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen),
      vecValA DO_SELF 0 0, MVal.opt (some (vecValA DU_SELF 0 0))]) := by
    have h := hI_hs
    simp [triHdrSpec, uoTriSpec, triValA, vecValA, hlen0, hs0] at h
    exact h
  have hlb : ∀ q, q ∈ s.live → q.1 < HEAP_LO ∧ (∀ i : Nat, T_SELF ≠ q.1 + 8 * i) := hI_lbounds
  have hlooplen :
      (refLoopGo false ones1 (some ws1) ones2 none bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length = 0 := by
    rw [hn0]
    rfl
  let locs : List (Nat × MVal) :=
    [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, vecValA 8 ones1.length 0)]
  have h1 : lookupL locs 1 = some (MVal.ptr ⟨T_SELF, [], false⟩) := by simp [locs, lookupL]
  have h2 : lookupL locs 2 = some (vecValA 8 ones1.length 0) := by simp [locs, lookupL]
  have hrep := (repl_evalBlocks_allzero_state s locs MirAlloc.initUw
    (some (vecValA DU_SELF 0 0)) (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF 0 0)
    8 ones1.length ([] : List W) [DU_SELF] h1 h2 (by simpa using hmemn) hI_hinv
    (by decide) (by rw [hn0]; decide) (by decide) (by simp [DU_SELF])
    (by intro tv htv; simp only [Option.some.injEq] at htv; subst tv; exact ⟨DU_SELF, 0, by simp [vecPtrCap, vecValA]⟩)
    (by intro tv uB cap htv hpc hpos; simp only [Option.some.injEq] at htv; subst tv; simp [vecPtrCap, vecValA] at hpc; rcases hpc with ⟨_, rfl⟩; omega)
    (by intro uB cap hl i; exact (hlb (uB, cap * 8) hl).2 i)
    (by intro tv uB c htv hpc; simp only [Option.some.injEq] at htv; subst tv; simp [vecPtrCap, vecValA] at hpc; rcases hpc with ⟨rfl, rfl⟩; simp)
    (by intro i hi; simp at hi) (by intro i hi; simp at hi) (by intro hpos; omega)
    (by intro i hi; simp at hi)).1 256 (by simp)
  rw [hev]
  -- simplify the evalFn body and apply the REPL all-zero result
  simp only [outcomeState]
  rw [hlooplen]
  simp only [Nat.mul_zero, Nat.zero_add]
  have hloopstate : loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 [] 8 ones1.length s = s := by
    simp [loopStateAt_and_p10, hn0]
  rw [hloopstate]
  rw [show REPL_FN.entry = 0 from rfl]
  rw [hrep]
  have hstate : replZeroFin s (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF 0 0)
      (some (vecValA DU_SELF 0 0)) 8 ones1.length = eR.st := by
    rw [hn0, hst]
    simp [replZeroFin, hdrDropState, dropVecState, vecPtrCap, vecValA, andLP10State, setLocal]
  rw [hstate, hce]
  simp [OutcomeLookupEq, stateLookupEq_refl]

theorem and_p01_empty_dzero_cEvalBody_outcomeLookupEq_evalFn_nz
    (s : MState) (algTag bitLen : Nat) (ones1 ones2 ws2 : List W)
    (hspec : InitStateSpec s bitLen bitLen ones1 none ones2 (some ws2))
    (hfit : InitFitOk ones1.length (unkCapOf none) ones2.length (unkCapOf (some ws2)))
    (halg3 : algTag < 3)
    (hbl : bitLen < 18446744073709551616)
    (hleO2 : ones1.length ≤ ones2.length)
    (hnu2 : ones1.length ≤ ws2.length)
    (hn0 : ones1.length = 0)
    (hrm : bitLen % 64 ≠ 0) :
    ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
      OutcomeLookupEq (cEvalBody F charonAst_did12 s (makeArgs algTag))
        (evalFn PROG F FID_AND s (makeArgs algTag)) := by
  have hfit0 : InitFitOk ones1.length 0 ones2.length ws2.length := by
    simpa [unkCapOf] using hfit
  have hwzero : ∀ k, k < ones1.length →
      ((specWordAnd (nthW ones1 k) (nthW ones2 k) (unkAtW none k) (nthW ws2 k)
        (specMaskOf k bitLen (BitVec.ofNat 64 (specLastMask bitLen).toNat)) algTag).2).toNat = 0 := by
    intro k hk; omega
  obtain ⟨eR, hst, huw, hfid, hnf, hlocs, f0c, hfc⟩ :=
    and_init_lp01z_all0_dzero_nz s algTag bitLen ones1 ones2 ws2 hspec hfit0 halg3 hbl hleO2 hnu2 hn0 hrm hwzero
  refine ⟨max f0c (30 * ones1.length + 1273), ?_⟩
  intro F hF
  have hFc : f0c ≤ F := by omega
  have hF1273 : 30 * ones1.length + 1273 ≤ F := by omega
  have hce : cEvalBody F charonAst_did12 s (makeArgs algTag) =
      Outcome.ok (MVal.en 0 [MVal.prod []]) eR.st := hfc F hFc
  have hbO1 := hfit0.bO1
  have hbU1 := hfit0.bU1
  have hbO2 := hfit0.bO2
  have hbU2 := hfit0.bU2
  have hbO1' : 1048576 + 8 * ones1.length ≤ 4194304 := by
    simpa [DO_SELF, DU_SELF] using hbO1
  have hbO2' : 7340032 + 8 * ones2.length ≤ 10485760 := by
    simpa [DO_OTHER, DU_OTHER] using hbO2
  have hbU2' : 10485760 + 8 * ws2.length ≤ 4294967296 := by
    simpa [DU_OTHER, HEAP_LO] using hbU2
  have hev := and_arb_ok_empty_evalFn_p01 bitLen algTag ones1 ones2 [] ws2
    hbO1'
    (by decide)
    hbO2'
    hbU2'
    hbl
    (by omega)
    (by omega)
    (by decide)
    (by omega)
    (by simpa [unkCapOf] using hfit0)
    (by omega)
    hn0 s hspec F hF1273
  unfold InitStateSpec at hspec
  obtain ⟨hI_hinv, hI_np, hI_hs, hI_ho, hI_mw_o1, hI_mw_o2, hI_mw_u1, hI_mw_u2,
    hI_lo1, hI_lo2, hI_lu1, hI_al0, hI_fl0, hI_lbounds, hI_hacct⟩ := hspec
  have hlen0 : ones1.length = 0 := hn0
  have hmemn : lookupL s.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen),
      vecValA DO_SELF 0 0, MVal.opt none]) := by
    have h := hI_hs
    simp [triHdrSpec, uoTriSpec, triValA, vecValA, hlen0] at h
    exact h
  have hlb : ∀ q, q ∈ s.live → q.1 < HEAP_LO ∧ (∀ i : Nat, T_SELF ≠ q.1 + 8 * i) := hI_lbounds
  have hlooplen :
      (refLoopGo false ones1 none ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length = 0 := by
    rw [hn0]
    rfl
  let locs : List (Nat × MVal) :=
    [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, vecValA 8 ones1.length 0)]
  have h1 : lookupL locs 1 = some (MVal.ptr ⟨T_SELF, [], false⟩) := by simp [locs, lookupL]
  have h2 : lookupL locs 2 = some (vecValA 8 ones1.length 0) := by simp [locs, lookupL]
  have hrep := (repl_evalBlocks_allzero_state s locs MirAlloc.initUw
    none (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF 0 0)
    8 ones1.length ([] : List W) [] h1 h2 (by simpa using hmemn) hI_hinv
    (by decide) (by rw [hn0]; decide) (by decide) (by simp)
    (by intro tv htv; simp at htv)
    (by intro tv uB cap htv hpc hpos; simp at htv)
    (by intro uB cap hl i; exact (hlb (uB, cap * 8) hl).2 i)
    (by intro tv uB c htv hpc; simp at htv)
    (by intro i hi; simp at hi) (by intro i hi; simp at hi) (by intro hpos; omega)
    (by intro i hi; simp at hi)).1 256 (by simp)
  rw [hev]
  simp only [outcomeState]
  rw [hlooplen]
  simp only [Nat.mul_zero, Nat.zero_add]
  have hloopstate : loopStateAt_and_p01 bitLen algTag ones1 ones2 [] ws2 8 ones1.length s = s := by
    simp [loopStateAt_and_p01, hn0]
  rw [hloopstate]
  rw [show REPL_FN.entry = 0 from rfl]
  rw [hrep]
  have hstate : StateLookupEq (replZeroFin s (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF 0 0)
      none 8 ones1.length) eR.st := by
    rw [hn0, hst]
    refine ⟨?_, ?_, ?_, ?_, ?_⟩
    · simp [replZeroFin, hdrDropState, dropVecState, andLP01State]
    · simp [replZeroFin, hdrDropState, dropVecState, andLP01State]
    · simp [replZeroFin, hdrDropState, dropVecState, andLP01State]
    · simp [replZeroFin, hdrDropState, dropVecState, andLP01State]
    · intro k
      by_cases h : T_SELF = k <;>
        simp [replZeroFin, hdrDropState, dropVecState, andLP01State, setLocal, lookupL, h]
  rw [hce]
  exact ⟨rfl, stateLookupEq_symm hstate⟩

theorem and_p11_empty_dzero_cEvalBody_outcomeLookupEq_evalFn_nz
    (s : MState) (algTag bitLen : Nat) (ones1 ones2 ws1 ws2 : List W)
    (hspec : InitStateSpec s bitLen bitLen ones1 (some ws1) ones2 (some ws2))
    (hfit : InitFitOk ones1.length (unkCapOf (some ws1)) ones2.length (unkCapOf (some ws2)))
    (halg3 : algTag < 3)
    (hbl : bitLen < 18446744073709551616)
    (hleO2 : ones1.length ≤ ones2.length)
    (hnu1 : ones1.length ≤ ws1.length)
    (hnu2 : ones1.length ≤ ws2.length)
    (hn0 : ones1.length = 0)
    (hs0 : ws1.length = 0)
    (hrm : bitLen % 64 ≠ 0) :
    ∃ f0 : Nat, ∀ F : Nat, f0 ≤ F →
      OutcomeLookupEq (cEvalBody F charonAst_did12 s (makeArgs algTag))
        (evalFn PROG F FID_AND s (makeArgs algTag)) := by
  have hfit0 : InitFitOk ones1.length ws1.length ones2.length ws2.length := by
    simpa [unkCapOf] using hfit
  have hwzero : ∀ k, k < ones1.length →
      ((specWordAnd (nthW ones1 k) (nthW ones2 k) (nthW ws1 k) (nthW ws2 k)
        (specMaskOf k bitLen (BitVec.ofNat 64 (specLastMask bitLen).toNat)) algTag).2).toNat = 0 := by
    intro k hk; omega
  obtain ⟨eR, hst, huw, hfid, hnf, hlocs, f0c, hfc⟩ :=
    and_init_lp11z_all0_dzero_nz s algTag bitLen ones1 ones2 ws1 ws2 hspec hfit0 halg3 hbl hleO2 hnu1 hnu2 hn0 hs0 hrm hwzero
  refine ⟨max f0c (30 * ones1.length + 1273), ?_⟩
  intro F hF
  have hFc : f0c ≤ F := by omega
  have hF1273 : 30 * ones1.length + 1273 ≤ F := by omega
  have hce : cEvalBody F charonAst_did12 s (makeArgs algTag) =
      Outcome.ok (MVal.en 0 [MVal.prod []]) eR.st := hfc F hFc
  have hbO1 := hfit0.bO1
  have hbU1 := hfit0.bU1
  have hbO2 := hfit0.bO2
  have hbU2 := hfit0.bU2
  have hbO1' : 1048576 + 8 * ones1.length ≤ 4194304 := by
    simpa [DO_SELF, DU_SELF] using hbO1
  have hbU1' : 4194304 + 8 * ws1.length ≤ 7340032 := by
    simpa [DU_SELF, DO_OTHER] using hbU1
  have hbO2' : 7340032 + 8 * ones2.length ≤ 10485760 := by
    simpa [DO_OTHER, DU_OTHER] using hbO2
  have hbU2' : 10485760 + 8 * ws2.length ≤ 4294967296 := by
    simpa [DU_OTHER, HEAP_LO] using hbU2
  have hev := and_arb_ok_empty_evalFn_p11 bitLen algTag ones1 ones2 ws1 ws2
    hbO1' hbU1' hbO2' hbU2'
    hbl
    (by omega)
    (by omega)
    (by omega)
    (by omega)
    (by simpa [unkCapOf] using hfit0)
    (by omega)
    hn0 s hspec F hF1273
  unfold InitStateSpec at hspec
  obtain ⟨hI_hinv, hI_np, hI_hs, hI_ho, hI_mw_o1, hI_mw_o2, hI_mw_u1, hI_mw_u2,
    hI_lo1, hI_lo2, hI_lu1, hI_al0, hI_fl0, hI_lbounds, hI_hacct⟩ := hspec
  have hlen0 : ones1.length = 0 := hn0
  have hmemn : lookupL s.mem T_SELF = some (MVal.prod [MVal.u (BitVec.ofNat 64 bitLen),
      vecValA DO_SELF 0 0, MVal.opt (some (vecValA DU_SELF 0 0))]) := by
    have h := hI_hs
    simp [triHdrSpec, uoTriSpec, triValA, vecValA, hlen0, hs0] at h
    exact h
  have hlb : ∀ q, q ∈ s.live → q.1 < HEAP_LO ∧ (∀ i : Nat, T_SELF ≠ q.1 + 8 * i) := hI_lbounds
  have hlooplen :
      (refLoopGo false ones1 (some ws1) ones2 (some ws2) bitLen (specLastMask bitLen) algTag false 0 ones1.length).2.length = 0 := by
    rw [hn0]
    rfl
  let locs : List (Nat × MVal) :=
    [(1, MVal.ptr ⟨T_SELF, [], false⟩), (2, vecValA 8 ones1.length 0)]
  have h1 : lookupL locs 1 = some (MVal.ptr ⟨T_SELF, [], false⟩) := by simp [locs, lookupL]
  have h2 : lookupL locs 2 = some (vecValA 8 ones1.length 0) := by simp [locs, lookupL]
  have hrep := (repl_evalBlocks_allzero_state s locs MirAlloc.initUw
    (some (vecValA DU_SELF 0 0)) (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF 0 0)
    8 ones1.length ([] : List W) [DU_SELF] h1 h2 (by simpa using hmemn) hI_hinv
    (by decide) (by rw [hn0]; decide) (by decide) (by simp [DU_SELF])
    (by intro tv htv; simp only [Option.some.injEq] at htv; subst tv; exact ⟨DU_SELF, 0, by simp [vecPtrCap, vecValA]⟩)
    (by intro tv uB cap htv hpc hpos; simp only [Option.some.injEq] at htv; subst tv; simp [vecPtrCap, vecValA] at hpc; rcases hpc with ⟨_, rfl⟩; omega)
    (by intro uB cap hl i; exact (hlb (uB, cap * 8) hl).2 i)
    (by intro tv uB c htv hpc; simp only [Option.some.injEq] at htv; subst tv; simp [vecPtrCap, vecValA] at hpc; rcases hpc with ⟨rfl, rfl⟩; simp)
    (by intro i hi; simp at hi) (by intro i hi; simp at hi) (by intro hpos; omega)
    (by intro i hi; simp at hi)).1 256 (by simp)
  rw [hev]
  simp only [outcomeState]
  rw [hlooplen]
  simp only [Nat.mul_zero, Nat.zero_add]
  have hloopstate : loopStateAt_and_p11 bitLen algTag ones1 ones2 ws1 ws2 8 ones1.length s = s := by
    simp [loopStateAt_and_p11, hn0]
  rw [hloopstate]
  rw [show REPL_FN.entry = 0 from rfl]
  rw [hrep]
  have hstate : replZeroFin s (MVal.u (BitVec.ofNat 64 bitLen)) (vecValA DO_SELF 0 0)
      (some (vecValA DU_SELF 0 0)) 8 ones1.length = eR.st := by
    rw [hn0, hst]
    simp [replZeroFin, hdrDropState, dropVecState, vecPtrCap, vecValA, andLP11State, setLocal]
  rw [hstate, hce]
  simp [OutcomeLookupEq, stateLookupEq_refl]

end MirAlloc
