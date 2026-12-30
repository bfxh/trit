import MirAllocWholeBridge

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 100000
set_option maxHeartbeats 200000000

namespace MirAlloc

def CORP_CASE_14 : CaseInput := (CaseInput.mk true 195 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 7)] none 259 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 7)] none 0 21200)
theorem corp_check_14 : checkCaseB CORP_CASE_14 = true := by decide
theorem corp_runGoodOn_14 : RunGoodOn CORP_CASE_14 (evalFn PROG CORP_CASE_14.fuel (if CORP_CASE_14.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_14) (makeArgs CORP_CASE_14.algTag)) :=
  checkCaseB_sound CORP_CASE_14 corp_check_14
theorem corp_parsed_runGood_14 : RunGoodOn CORP_CASE_14 (evalParsedFromWhole CORP_CASE_14.fuel (if CORP_CASE_14.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_14) (makeArgs CORP_CASE_14.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_14

def CORP_CASE_33 : CaseInput := (CaseInput.mk true 12 [(BitVec.ofNat 64 11)] none 12 [(BitVec.ofNat 64 4095)] none 0 20300)
theorem corp_check_33 : checkCaseB CORP_CASE_33 = true := by decide
theorem corp_runGoodOn_33 : RunGoodOn CORP_CASE_33 (evalFn PROG CORP_CASE_33.fuel (if CORP_CASE_33.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_33) (makeArgs CORP_CASE_33.algTag)) :=
  checkCaseB_sound CORP_CASE_33 corp_check_33
theorem corp_parsed_runGood_33 : RunGoodOn CORP_CASE_33 (evalParsedFromWhole CORP_CASE_33.fuel (if CORP_CASE_33.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_33) (makeArgs CORP_CASE_33.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_33

def CORP_CASE_72 : CaseInput := (CaseInput.mk false 129 [(BitVec.ofNat 64 1189953814565373219), (BitVec.ofNat 64 8953538705771692097), (BitVec.ofNat 64 0)] none 129 [(BitVec.ofNat 64 2), (BitVec.ofNat 64 2), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 1190112520884487201), (BitVec.ofNat 64 2380225041768974400), (BitVec.ofNat 64 0)]) 1 20900)
theorem corp_check_72 : checkCaseB CORP_CASE_72 = true := by decide
theorem corp_runGoodOn_72 : RunGoodOn CORP_CASE_72 (evalFn PROG CORP_CASE_72.fuel (if CORP_CASE_72.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_72) (makeArgs CORP_CASE_72.algTag)) :=
  checkCaseB_sound CORP_CASE_72 corp_check_72
theorem corp_parsed_runGood_72 : RunGoodOn CORP_CASE_72 (evalParsedFromWhole CORP_CASE_72.fuel (if CORP_CASE_72.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_72) (makeArgs CORP_CASE_72.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_72

end MirAlloc
