import MirAllocAndForallTop
import MirAllocOrForallTop
import MirAllocShapeS0
import MirAllocWholeBridge
set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc
theorem and_assign_total_runGoodOn_evalFn (c : CaseInput)    (hOr : c.isOr = false)
    (hfit : InitFitOk c.ones1.length (unkCapOf c.unk1) c.ones2.length (unkCapOf c.unk2))
    (hhl : c.bitLen1 < 18446744073709551616) (hhl2 : c.bitLen2 < 18446744073709551616)
    (hnm1 : c.ones1.length ≤ 1152921504606846975) (hnm2 : c.ones2.length ≤ 1152921504606846975)
    (hn12 : c.ones1.length ≤ c.ones2.length) (halg : c.algTag < 3)
    (hu1l : ∀ ws, c.unk1 = some ws → c.ones1.length ≤ ws.length)
    (hu2l : ∀ ws, c.unk2 = some ws → c.ones1.length ≤ ws.length)
    (hws1lt : ∀ ws, c.unk1 = some ws → ws.length < 18446744073709551616)
    (hws2lt : ∀ ws, c.unk2 = some ws → ws.length < 18446744073709551616) :
    ∀ f, (120 * c.ones1.length + 552) ≤ f → RunGoodOn c (evalFn PROG f FID_AND (s0Of c) (makeArgs c.algTag)) := by
  cases c with
  | mk isOr b1 o1 u1 b2 o2 u2 a fuel =>
    dsimp only at hOr hfit hhl hhl2 hnm1 hnm2 hn12 halg hu1l hu2l hws1lt hws2lt ⊢
    subst isOr
    intro f hf
    by_cases hbl : b1 = b2
    · subst b2
      exact and_assign_forall_ok_evalFn _ (by rfl) (by rfl) hfit hhl hnm1 hnm2 hn12 halg hu1l hu2l hws1lt hws2lt f hf
    · have h3 : (3 : Nat) ≤ f := by omega
      exact and_shape_err_runGoodOn_s0Of b1 b2 o1 o2 u1 u2 a f hbl hhl hhl2 h3

theorem and_assign_total_runGood (c : CaseInput)    (hOr : c.isOr = false)
    (hfit : InitFitOk c.ones1.length (unkCapOf c.unk1) c.ones2.length (unkCapOf c.unk2))
    (hhl : c.bitLen1 < 18446744073709551616) (hhl2 : c.bitLen2 < 18446744073709551616)
    (hnm1 : c.ones1.length ≤ 1152921504606846975) (hnm2 : c.ones2.length ≤ 1152921504606846975)
    (hn12 : c.ones1.length ≤ c.ones2.length) (halg : c.algTag < 3)
    (hu1l : ∀ ws, c.unk1 = some ws → c.ones1.length ≤ ws.length)
    (hu2l : ∀ ws, c.unk2 = some ws → c.ones1.length ≤ ws.length)
    (hws1lt : ∀ ws, c.unk1 = some ws → ws.length < 18446744073709551616)
    (hws2lt : ∀ ws, c.unk2 = some ws → ws.length < 18446744073709551616)
    (hfuel : (120 * c.ones1.length + 552) ≤ c.fuel) : RunGood c := by
  have h := and_assign_total_runGoodOn_evalFn c (hOr := hOr) (hfit := hfit) (hhl := hhl) (hhl2 := hhl2) (hnm1 := hnm1) (hnm2 := hnm2) (hn12 := hn12) (halg := halg) (hu1l := hu1l) (hu2l := hu2l) (hws1lt := hws1lt) (hws2lt := hws2lt) c.fuel hfuel
  simpa [RunGood, runOfCase, hOr] using h

theorem and_assign_total_parsed_runGoodOn (c : CaseInput)    (hOr : c.isOr = false)
    (hfit : InitFitOk c.ones1.length (unkCapOf c.unk1) c.ones2.length (unkCapOf c.unk2))
    (hhl : c.bitLen1 < 18446744073709551616) (hhl2 : c.bitLen2 < 18446744073709551616)
    (hnm1 : c.ones1.length ≤ 1152921504606846975) (hnm2 : c.ones2.length ≤ 1152921504606846975)
    (hn12 : c.ones1.length ≤ c.ones2.length) (halg : c.algTag < 3)
    (hu1l : ∀ ws, c.unk1 = some ws → c.ones1.length ≤ ws.length)
    (hu2l : ∀ ws, c.unk2 = some ws → c.ones1.length ≤ ws.length)
    (hws1lt : ∀ ws, c.unk1 = some ws → ws.length < 18446744073709551616)
    (hws2lt : ∀ ws, c.unk2 = some ws → ws.length < 18446744073709551616)
    (hfuel : (120 * c.ones1.length + 552) ≤ c.fuel) :
    RunGoodOn c (evalParsedFromWhole c.fuel FID_AND (s0Of c) (makeArgs c.algTag)) := by
  have h := and_assign_total_runGoodOn_evalFn c (hOr := hOr) (hfit := hfit) (hhl := hhl) (hhl2 := hhl2) (hnm1 := hnm1) (hnm2 := hnm2) (hn12 := hn12) (halg := halg) (hu1l := hu1l) (hu2l := hu2l) (hws1lt := hws1lt) (hws2lt := hws2lt) c.fuel hfuel
  rw [evalParsedFromWhole_eq]
  exact h

theorem or_assign_total_runGoodOn_evalFn (c : CaseInput)    (hOr : c.isOr = true)
    (hfit : InitFitOk c.ones1.length (unkCapOf c.unk1) c.ones2.length (unkCapOf c.unk2))
    (hhl : c.bitLen1 < 18446744073709551616) (hhl2 : c.bitLen2 < 18446744073709551616)
    (hnm1 : c.ones1.length ≤ 1152921504606846975) (hnm2 : c.ones2.length ≤ 1152921504606846975)
    (hn12 : c.ones1.length ≤ c.ones2.length) (halg : c.algTag < 3)
    (hu1l : ∀ ws, c.unk1 = some ws → c.ones1.length ≤ ws.length)
    (hu2l : ∀ ws, c.unk2 = some ws → c.ones1.length ≤ ws.length)
    (hws1lt : ∀ ws, c.unk1 = some ws → ws.length < 18446744073709551616)
    (hws2lt : ∀ ws, c.unk2 = some ws → ws.length < 18446744073709551616) :
    ∀ f, (120 * c.ones1.length + 552) ≤ f → RunGoodOn c (evalFn PROG f FID_OR (s0Of c) (makeArgs c.algTag)) := by
  cases c with
  | mk isOr b1 o1 u1 b2 o2 u2 a fuel =>
    dsimp only at hOr hfit hhl hhl2 hnm1 hnm2 hn12 halg hu1l hu2l hws1lt hws2lt ⊢
    subst isOr
    intro f hf
    by_cases hbl : b1 = b2
    · subst b2
      exact or_assign_forall_ok_evalFn _ (by rfl) (by rfl) hfit hhl hnm1 hnm2 hn12 halg hu1l hu2l hws1lt hws2lt f hf
    · have h3 : (3 : Nat) ≤ f := by omega
      exact or_shape_err_runGoodOn_s0Of b1 b2 o1 o2 u1 u2 a f hbl hhl hhl2 h3

theorem or_assign_total_runGood (c : CaseInput)    (hOr : c.isOr = true)
    (hfit : InitFitOk c.ones1.length (unkCapOf c.unk1) c.ones2.length (unkCapOf c.unk2))
    (hhl : c.bitLen1 < 18446744073709551616) (hhl2 : c.bitLen2 < 18446744073709551616)
    (hnm1 : c.ones1.length ≤ 1152921504606846975) (hnm2 : c.ones2.length ≤ 1152921504606846975)
    (hn12 : c.ones1.length ≤ c.ones2.length) (halg : c.algTag < 3)
    (hu1l : ∀ ws, c.unk1 = some ws → c.ones1.length ≤ ws.length)
    (hu2l : ∀ ws, c.unk2 = some ws → c.ones1.length ≤ ws.length)
    (hws1lt : ∀ ws, c.unk1 = some ws → ws.length < 18446744073709551616)
    (hws2lt : ∀ ws, c.unk2 = some ws → ws.length < 18446744073709551616)
    (hfuel : (120 * c.ones1.length + 552) ≤ c.fuel) : RunGood c := by
  have h := or_assign_total_runGoodOn_evalFn c (hOr := hOr) (hfit := hfit) (hhl := hhl) (hhl2 := hhl2) (hnm1 := hnm1) (hnm2 := hnm2) (hn12 := hn12) (halg := halg) (hu1l := hu1l) (hu2l := hu2l) (hws1lt := hws1lt) (hws2lt := hws2lt) c.fuel hfuel
  simpa [RunGood, runOfCase, hOr] using h

theorem or_assign_total_parsed_runGoodOn (c : CaseInput)    (hOr : c.isOr = true)
    (hfit : InitFitOk c.ones1.length (unkCapOf c.unk1) c.ones2.length (unkCapOf c.unk2))
    (hhl : c.bitLen1 < 18446744073709551616) (hhl2 : c.bitLen2 < 18446744073709551616)
    (hnm1 : c.ones1.length ≤ 1152921504606846975) (hnm2 : c.ones2.length ≤ 1152921504606846975)
    (hn12 : c.ones1.length ≤ c.ones2.length) (halg : c.algTag < 3)
    (hu1l : ∀ ws, c.unk1 = some ws → c.ones1.length ≤ ws.length)
    (hu2l : ∀ ws, c.unk2 = some ws → c.ones1.length ≤ ws.length)
    (hws1lt : ∀ ws, c.unk1 = some ws → ws.length < 18446744073709551616)
    (hws2lt : ∀ ws, c.unk2 = some ws → ws.length < 18446744073709551616)
    (hfuel : (120 * c.ones1.length + 552) ≤ c.fuel) :
    RunGoodOn c (evalParsedFromWhole c.fuel FID_OR (s0Of c) (makeArgs c.algTag)) := by
  have h := or_assign_total_runGoodOn_evalFn c (hOr := hOr) (hfit := hfit) (hhl := hhl) (hhl2 := hhl2) (hnm1 := hnm1) (hnm2 := hnm2) (hn12 := hn12) (halg := halg) (hu1l := hu1l) (hu2l := hu2l) (hws1lt := hws1lt) (hws2lt := hws2lt) c.fuel hfuel
  rw [evalParsedFromWhole_eq]
  exact h

end MirAlloc
