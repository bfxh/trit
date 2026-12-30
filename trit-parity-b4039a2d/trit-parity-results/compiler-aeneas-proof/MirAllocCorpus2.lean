import MirAllocWholeBridge

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 100000
set_option maxHeartbeats 200000000

namespace MirAlloc

def CORP_CASE_34 : CaseInput := (CaseInput.mk true 193 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 1)] none 193 [(BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 0)]) 0 21200)
theorem corp_check_34 : checkCaseB CORP_CASE_34 = true := by decide
theorem corp_runGoodOn_34 : RunGoodOn CORP_CASE_34 (evalFn PROG CORP_CASE_34.fuel (if CORP_CASE_34.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_34) (makeArgs CORP_CASE_34.algTag)) :=
  checkCaseB_sound CORP_CASE_34 corp_check_34
theorem corp_parsed_runGood_34 : RunGoodOn CORP_CASE_34 (evalParsedFromWhole CORP_CASE_34.fuel (if CORP_CASE_34.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_34) (makeArgs CORP_CASE_34.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_34

def CORP_CASE_36 : CaseInput := (CaseInput.mk true 48 [(BitVec.ofNat 64 4484872867477)] (some [(BitVec.ofNat 64 144591285539138)]) 53 [(BitVec.ofNat 64 9007199254740991)] none 0 20300)
theorem corp_check_36 : checkCaseB CORP_CASE_36 = true := by decide
theorem corp_runGoodOn_36 : RunGoodOn CORP_CASE_36 (evalFn PROG CORP_CASE_36.fuel (if CORP_CASE_36.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_36) (makeArgs CORP_CASE_36.algTag)) :=
  checkCaseB_sound CORP_CASE_36 corp_check_36
theorem corp_parsed_runGood_36 : RunGoodOn CORP_CASE_36 (evalParsedFromWhole CORP_CASE_36.fuel (if CORP_CASE_36.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_36) (makeArgs CORP_CASE_36.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_36

def CORP_CASE_78 : CaseInput := (CaseInput.mk true 191 [(BitVec.ofNat 64 12538056711799963976), (BitVec.ofNat 64 6701687206681153840), (BitVec.ofNat 64 2172987400590983296)] (some [(BitVec.ofNat 64 101771146459132960), (BitVec.ofNat 64 9272984784671605891), (BitVec.ofNat 64 2312149845693405509)]) 191 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 9223372036854775807)] none 0 20900)
theorem corp_check_78 : checkCaseB CORP_CASE_78 = true := by decide
theorem corp_runGoodOn_78 : RunGoodOn CORP_CASE_78 (evalFn PROG CORP_CASE_78.fuel (if CORP_CASE_78.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_78) (makeArgs CORP_CASE_78.algTag)) :=
  checkCaseB_sound CORP_CASE_78 corp_check_78
theorem corp_parsed_runGood_78 : RunGoodOn CORP_CASE_78 (evalParsedFromWhole CORP_CASE_78.fuel (if CORP_CASE_78.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_78) (makeArgs CORP_CASE_78.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_78

end MirAlloc
