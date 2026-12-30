import MirAllocDualTopA
import MirAllocTotalAssignTop
import MirAllocShapeExact

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

theorem evalFnDual_spec (prog : List Func) (fuel fid : Nat) (s : MState) (args : List MVal) (acc0 : SAcc) (c0 : List (Nat × List StdChain.SVal))
    (hinv : accInv acc0 s c0) :
    (evalFnDual prog fuel fid s args acc0).1 = evalFn prog fuel fid s args ∧
    SRel (evalFnDual prog fuel fid s args acc0).2.ss (outcomeState (evalFnDual prog fuel fid s args acc0).1) ∧
    (evalFnDual prog fuel fid s args acc0).2.ss.calls = c0 ++ (evalFnDual prog fuel fid s args acc0).2.tr := by
  have hsr := evalFnDual_sr prog fuel fid s args acc0
  have hi := evalFnDual_inv prog fuel fid s args acc0 c0 hinv
  exact ⟨hsr, hi.1, hi.2⟩

def ss0Of (c : CaseInput) : SAcc :=
  { ss := { mem := [], live := (s0Of c).live, nextPtr := (s0Of c).nextPtr, allocLog := [], freeLog := [], nextH := 1, calls := [] },
    tr := [] }

theorem ss0Of_accInv (c : CaseInput) : accInv (ss0Of c) (s0Of c) [] :=
  ⟨⟨rfl, rfl, rfl, rfl⟩, rfl⟩

theorem stdDual_config_uses_stdOsFFI2 : StdChain.stdOsConfig2.ffi = StdChain.stdOsFFI2 := rfl

theorem stdDual_stdOsFFI2_satisfies_contracts : StdChain.StdAllocFFIContracts StdChain.stdOsConfig2 :=
  StdChain.stdOsFFI2_satisfies_contracts

theorem and_assign_stdDual_total (c : CaseInput) (hOr : c.isOr = false)
    (hfit : InitFitOk c.ones1.length (unkCapOf c.unk1) c.ones2.length (unkCapOf c.unk2))
    (hhl : c.bitLen1 < 18446744073709551616) (hhl2 : c.bitLen2 < 18446744073709551616)
    (hnm1 : c.ones1.length ≤ 1152921504606846975) (hnm2 : c.ones2.length ≤ 1152921504606846975)
    (hn12 : c.ones1.length ≤ c.ones2.length) (halg : c.algTag < 3)
    (hu1l : ∀ ws, c.unk1 = some ws → c.ones1.length ≤ ws.length)
    (hu2l : ∀ ws, c.unk2 = some ws → c.ones1.length ≤ ws.length)
    (hws1lt : ∀ ws, c.unk1 = some ws → ws.length < 18446744073709551616)
    (hws2lt : ∀ ws, c.unk2 = some ws → ws.length < 18446744073709551616)
    (f : Nat) (hf : 120 * c.ones1.length + 552 ≤ f) :
    let dr := evalFnDual PROG f FID_AND (s0Of c) (makeArgs c.algTag) (ss0Of c)
    dr.1 = evalParsedFromWhole f FID_AND (s0Of c) (makeArgs c.algTag) ∧
    RunGoodOn c dr.1 ∧
    checkOutcomeB c dr.1 = true ∧
    SRel dr.2.ss (outcomeState dr.1) ∧
    dr.2.ss.calls = dr.2.tr := by
  have hspec := evalFnDual_spec PROG f FID_AND (s0Of c) (makeArgs c.algTag) (ss0Of c) [] (ss0Of_accInv c)
  have hrg : RunGoodOn c (evalFn PROG f FID_AND (s0Of c) (makeArgs c.algTag)) :=
    and_assign_total_runGoodOn_evalFn c hOr hfit hhl hhl2 hnm1 hnm2 hn12 halg hu1l hu2l hws1lt hws2lt f hf
  dsimp only
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · rw [hspec.1, evalParsedFromWhole_eq]
  · rw [hspec.1]
    exact hrg
  · rw [hspec.1]
    exact (checkOutcomeB_iff c _).mpr hrg
  · exact hspec.2.1
  · simpa using hspec.2.2

theorem or_assign_stdDual_total (c : CaseInput) (hOr : c.isOr = true)
    (hfit : InitFitOk c.ones1.length (unkCapOf c.unk1) c.ones2.length (unkCapOf c.unk2))
    (hhl : c.bitLen1 < 18446744073709551616) (hhl2 : c.bitLen2 < 18446744073709551616)
    (hnm1 : c.ones1.length ≤ 1152921504606846975) (hnm2 : c.ones2.length ≤ 1152921504606846975)
    (hn12 : c.ones1.length ≤ c.ones2.length) (halg : c.algTag < 3)
    (hu1l : ∀ ws, c.unk1 = some ws → c.ones1.length ≤ ws.length)
    (hu2l : ∀ ws, c.unk2 = some ws → c.ones1.length ≤ ws.length)
    (hws1lt : ∀ ws, c.unk1 = some ws → ws.length < 18446744073709551616)
    (hws2lt : ∀ ws, c.unk2 = some ws → ws.length < 18446744073709551616)
    (f : Nat) (hf : 120 * c.ones1.length + 552 ≤ f) :
    let dr := evalFnDual PROG f FID_OR (s0Of c) (makeArgs c.algTag) (ss0Of c)
    dr.1 = evalParsedFromWhole f FID_OR (s0Of c) (makeArgs c.algTag) ∧
    RunGoodOn c dr.1 ∧
    checkOutcomeB c dr.1 = true ∧
    SRel dr.2.ss (outcomeState dr.1) ∧
    dr.2.ss.calls = dr.2.tr := by
  have hspec := evalFnDual_spec PROG f FID_OR (s0Of c) (makeArgs c.algTag) (ss0Of c) [] (ss0Of_accInv c)
  have hrg : RunGoodOn c (evalFn PROG f FID_OR (s0Of c) (makeArgs c.algTag)) :=
    or_assign_total_runGoodOn_evalFn c hOr hfit hhl hhl2 hnm1 hnm2 hn12 halg hu1l hu2l hws1lt hws2lt f hf
  dsimp only
  refine ⟨?_, ?_, ?_, ?_, ?_⟩
  · rw [hspec.1, evalParsedFromWhole_eq]
  · rw [hspec.1]
    exact hrg
  · rw [hspec.1]
    exact (checkOutcomeB_iff c _).mpr hrg
  · exact hspec.2.1
  · simpa using hspec.2.2

theorem and_assign_stdDual_normalOk (c : CaseInput) (hOr : c.isOr = false) (hbl : c.bitLen1 = c.bitLen2)
    (hfit : InitFitOk c.ones1.length (unkCapOf c.unk1) c.ones2.length (unkCapOf c.unk2))
    (hhl : c.bitLen1 < 18446744073709551616)
    (hnm1 : c.ones1.length ≤ 1152921504606846975) (hnm2 : c.ones2.length ≤ 1152921504606846975)
    (hn12 : c.ones1.length ≤ c.ones2.length) (halg : c.algTag < 3)
    (hu1l : ∀ ws, c.unk1 = some ws → c.ones1.length ≤ ws.length)
    (hu2l : ∀ ws, c.unk2 = some ws → c.ones1.length ≤ ws.length)
    (hws1lt : ∀ ws, c.unk1 = some ws → ws.length < 18446744073709551616)
    (hws2lt : ∀ ws, c.unk2 = some ws → ws.length < 18446744073709551616)
    (f : Nat) (hf : 120 * c.ones1.length + 552 ≤ f) :
    let dr := evalFnDual PROG f FID_AND (s0Of c) (makeArgs c.algTag) (ss0Of c)
    dr.1 = evalParsedFromWhole f FID_AND (s0Of c) (makeArgs c.algTag) ∧
    RunGoodOn c dr.1 ∧
    checkOutcomeB c dr.1 = true ∧
    SRel dr.2.ss (outcomeState dr.1) ∧
    dr.2.ss.calls = dr.2.tr := by
  exact and_assign_stdDual_total c hOr hfit hhl (by rw [← hbl]; exact hhl) hnm1 hnm2 hn12 halg hu1l hu2l hws1lt hws2lt f hf

theorem or_assign_stdDual_normalOk (c : CaseInput) (hOr : c.isOr = true) (hbl : c.bitLen1 = c.bitLen2)
    (hfit : InitFitOk c.ones1.length (unkCapOf c.unk1) c.ones2.length (unkCapOf c.unk2))
    (hhl : c.bitLen1 < 18446744073709551616)
    (hnm1 : c.ones1.length ≤ 1152921504606846975) (hnm2 : c.ones2.length ≤ 1152921504606846975)
    (hn12 : c.ones1.length ≤ c.ones2.length) (halg : c.algTag < 3)
    (hu1l : ∀ ws, c.unk1 = some ws → c.ones1.length ≤ ws.length)
    (hu2l : ∀ ws, c.unk2 = some ws → c.ones1.length ≤ ws.length)
    (hws1lt : ∀ ws, c.unk1 = some ws → ws.length < 18446744073709551616)
    (hws2lt : ∀ ws, c.unk2 = some ws → ws.length < 18446744073709551616)
    (f : Nat) (hf : 120 * c.ones1.length + 552 ≤ f) :
    let dr := evalFnDual PROG f FID_OR (s0Of c) (makeArgs c.algTag) (ss0Of c)
    dr.1 = evalParsedFromWhole f FID_OR (s0Of c) (makeArgs c.algTag) ∧
    RunGoodOn c dr.1 ∧
    checkOutcomeB c dr.1 = true ∧
    SRel dr.2.ss (outcomeState dr.1) ∧
    dr.2.ss.calls = dr.2.tr := by
  exact or_assign_stdDual_total c hOr hfit hhl (by rw [← hbl]; exact hhl) hnm1 hnm2 hn12 halg hu1l hu2l hws1lt hws2lt f hf

end MirAlloc
