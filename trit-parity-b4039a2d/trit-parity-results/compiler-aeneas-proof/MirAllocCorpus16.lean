import MirAllocWholeBridge

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 100000
set_option maxHeartbeats 200000000

namespace MirAlloc

def CORP_CASE_10 : CaseInput := (CaseInput.mk false 628 [(BitVec.ofNat 64 1307184131449311397), (BitVec.ofNat 64 3473490997269512454), (BitVec.ofNat 64 6021884561657483426), (BitVec.ofNat 64 10172419621957666310), (BitVec.ofNat 64 16252952523047969358), (BitVec.ofNat 64 16151830988673142296), (BitVec.ofNat 64 74644784025458726), (BitVec.ofNat 64 12772306949660254284), (BitVec.ofNat 64 1009181045539475845), (BitVec.ofNat 64 3777247427610124)] none 692 [(BitVec.ofNat 64 2123591708545864502), (BitVec.ofNat 64 72661277655745624), (BitVec.ofNat 64 96871372613145713), (BitVec.ofNat 64 12830761394718704428), (BitVec.ofNat 64 2558188224240038406), (BitVec.ofNat 64 9565680831922459514), (BitVec.ofNat 64 2595345818993263104), (BitVec.ofNat 64 9223401179688600074), (BitVec.ofNat 64 11550374143539714182), (BitVec.ofNat 64 99431629845704933), (BitVec.ofNat 64 614492319318850)] none 2 23000)
theorem corp_check_10 : checkCaseB CORP_CASE_10 = true := by decide
theorem corp_runGoodOn_10 : RunGoodOn CORP_CASE_10 (evalFn PROG CORP_CASE_10.fuel (if CORP_CASE_10.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_10) (makeArgs CORP_CASE_10.algTag)) :=
  checkCaseB_sound CORP_CASE_10 corp_check_10
theorem corp_parsed_runGood_10 : RunGoodOn CORP_CASE_10 (evalParsedFromWhole CORP_CASE_10.fuel (if CORP_CASE_10.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_10) (makeArgs CORP_CASE_10.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_10

def CORP_CASE_28 : CaseInput := (CaseInput.mk false 1 [(BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 1)]) 1 [(BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 1)]) 1 20300)
theorem corp_check_28 : checkCaseB CORP_CASE_28 = true := by decide
theorem corp_runGoodOn_28 : RunGoodOn CORP_CASE_28 (evalFn PROG CORP_CASE_28.fuel (if CORP_CASE_28.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_28) (makeArgs CORP_CASE_28.algTag)) :=
  checkCaseB_sound CORP_CASE_28 corp_check_28
theorem corp_parsed_runGood_28 : RunGoodOn CORP_CASE_28 (evalParsedFromWhole CORP_CASE_28.fuel (if CORP_CASE_28.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_28) (makeArgs CORP_CASE_28.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_28

def CORP_CASE_48 : CaseInput := (CaseInput.mk false 579 [(BitVec.ofNat 64 11529369495262665235), (BitVec.ofNat 64 3293635528368992384), (BitVec.ofNat 64 9572353619679299), (BitVec.ofNat 64 288529617345642756), (BitVec.ofNat 64 4848589975481410592), (BitVec.ofNat 64 5378796040224776014), (BitVec.ofNat 64 5208399888667988624), (BitVec.ofNat 64 293064964634588231), (BitVec.ofNat 64 10272825272214126740), (BitVec.ofNat 64 7)] none 579 [(BitVec.ofNat 64 6949096182071691357), (BitVec.ofNat 64 7097989843992543424), (BitVec.ofNat 64 10443975694212995649), (BitVec.ofNat 64 10729870093062517013), (BitVec.ofNat 64 15443816612704187432), (BitVec.ofNat 64 1734642484199398830), (BitVec.ofNat 64 13999861982634918550), (BitVec.ofNat 64 15640299480719366251), (BitVec.ofNat 64 53691392630194711), (BitVec.ofNat 64 0)] none 1 23000)
theorem corp_check_48 : checkCaseB CORP_CASE_48 = true := by decide
theorem corp_runGoodOn_48 : RunGoodOn CORP_CASE_48 (evalFn PROG CORP_CASE_48.fuel (if CORP_CASE_48.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_48) (makeArgs CORP_CASE_48.algTag)) :=
  checkCaseB_sound CORP_CASE_48 corp_check_48
theorem corp_parsed_runGood_48 : RunGoodOn CORP_CASE_48 (evalParsedFromWhole CORP_CASE_48.fuel (if CORP_CASE_48.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_48) (makeArgs CORP_CASE_48.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_48

def CORP_CASE_64 : CaseInput := (CaseInput.mk true 172 [(BitVec.ofNat 64 146371468819726952), (BitVec.ofNat 64 3395775694411273308), (BitVec.ofNat 64 9907362435795)] none 172 [(BitVec.ofNat 64 1153174431742412744), (BitVec.ofNat 64 5955603966012326408), (BitVec.ofNat 64 130200700173)] (some [(BitVec.ofNat 64 738335596900792369), (BitVec.ofNat 64 90195727001070789), (BitVec.ofNat 64 1377275361378)]) 2 20900)
theorem corp_check_64 : checkCaseB CORP_CASE_64 = true := by decide
theorem corp_runGoodOn_64 : RunGoodOn CORP_CASE_64 (evalFn PROG CORP_CASE_64.fuel (if CORP_CASE_64.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_64) (makeArgs CORP_CASE_64.algTag)) :=
  checkCaseB_sound CORP_CASE_64 corp_check_64
theorem corp_parsed_runGood_64 : RunGoodOn CORP_CASE_64 (evalParsedFromWhole CORP_CASE_64.fuel (if CORP_CASE_64.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_64) (makeArgs CORP_CASE_64.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_64

def CORP_CASE_66 : CaseInput := (CaseInput.mk false 1 [(BitVec.ofNat 64 1)] none 1 [(BitVec.ofNat 64 1)] none 0 20300)
theorem corp_check_66 : checkCaseB CORP_CASE_66 = true := by decide
theorem corp_runGoodOn_66 : RunGoodOn CORP_CASE_66 (evalFn PROG CORP_CASE_66.fuel (if CORP_CASE_66.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_66) (makeArgs CORP_CASE_66.algTag)) :=
  checkCaseB_sound CORP_CASE_66 corp_check_66
theorem corp_parsed_runGood_66 : RunGoodOn CORP_CASE_66 (evalParsedFromWhole CORP_CASE_66.fuel (if CORP_CASE_66.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_66) (makeArgs CORP_CASE_66.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_66

def CORP_CASE_67 : CaseInput := (CaseInput.mk false 128 [(BitVec.ofNat 64 0), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615)]) 128 [(BitVec.ofNat 64 0), (BitVec.ofNat 64 0)] none 0 20600)
theorem corp_check_67 : checkCaseB CORP_CASE_67 = true := by decide
theorem corp_runGoodOn_67 : RunGoodOn CORP_CASE_67 (evalFn PROG CORP_CASE_67.fuel (if CORP_CASE_67.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_67) (makeArgs CORP_CASE_67.algTag)) :=
  checkCaseB_sound CORP_CASE_67 corp_check_67
theorem corp_parsed_runGood_67 : RunGoodOn CORP_CASE_67 (evalParsedFromWhole CORP_CASE_67.fuel (if CORP_CASE_67.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_67) (makeArgs CORP_CASE_67.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_67

def CORP_CASE_97 : CaseInput := (CaseInput.mk true 257 [(BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0)] none 257 [(BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 1)] (some [(BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 0)]) 0 21500)
theorem corp_check_97 : checkCaseB CORP_CASE_97 = true := by decide
theorem corp_runGoodOn_97 : RunGoodOn CORP_CASE_97 (evalFn PROG CORP_CASE_97.fuel (if CORP_CASE_97.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_97) (makeArgs CORP_CASE_97.algTag)) :=
  checkCaseB_sound CORP_CASE_97 corp_check_97
theorem corp_parsed_runGood_97 : RunGoodOn CORP_CASE_97 (evalParsedFromWhole CORP_CASE_97.fuel (if CORP_CASE_97.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_97) (makeArgs CORP_CASE_97.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_97

def CORP_CASE_98 : CaseInput := (CaseInput.mk true 511 [(BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 1317624576693539401)] none 511 [(BitVec.ofNat 64 11928243692160174736), (BitVec.ofNat 64 4665827696691724288), (BitVec.ofNat 64 16487830623465046690), (BitVec.ofNat 64 4044696223077314182), (BitVec.ofNat 64 1857436651262084), (BitVec.ofNat 64 9237881192472405779), (BitVec.ofNat 64 16358560519095062848), (BitVec.ofNat 64 4046158880085414632)] none 1 22400)
theorem corp_check_98 : checkCaseB CORP_CASE_98 = true := by decide
theorem corp_runGoodOn_98 : RunGoodOn CORP_CASE_98 (evalFn PROG CORP_CASE_98.fuel (if CORP_CASE_98.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_98) (makeArgs CORP_CASE_98.algTag)) :=
  checkCaseB_sound CORP_CASE_98 corp_check_98
theorem corp_parsed_runGood_98 : RunGoodOn CORP_CASE_98 (evalParsedFromWhole CORP_CASE_98.fuel (if CORP_CASE_98.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_98) (makeArgs CORP_CASE_98.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_98

def CORP_CASE_120 : CaseInput := (CaseInput.mk false 64 [(BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 18446744073709551615)]) 64 [(BitVec.ofNat 64 18446744073709551615)] none 0 20300)
theorem corp_check_120 : checkCaseB CORP_CASE_120 = true := by decide
theorem corp_runGoodOn_120 : RunGoodOn CORP_CASE_120 (evalFn PROG CORP_CASE_120.fuel (if CORP_CASE_120.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_120) (makeArgs CORP_CASE_120.algTag)) :=
  checkCaseB_sound CORP_CASE_120 corp_check_120
theorem corp_parsed_runGood_120 : RunGoodOn CORP_CASE_120 (evalParsedFromWhole CORP_CASE_120.fuel (if CORP_CASE_120.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_120) (makeArgs CORP_CASE_120.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_120

end MirAlloc
