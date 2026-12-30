import MirAllocWholeBridge

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 100000
set_option maxHeartbeats 200000000

namespace MirAlloc

def CORP_CASE_1 : CaseInput := (CaseInput.mk false 511 [(BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0)] none 511 [(BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 1317624576693539401)] (some [(BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802)]) 0 22400)
theorem corp_check_1 : checkCaseB CORP_CASE_1 = true := by decide
theorem corp_runGoodOn_1 : RunGoodOn CORP_CASE_1 (evalFn PROG CORP_CASE_1.fuel (if CORP_CASE_1.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_1) (makeArgs CORP_CASE_1.algTag)) :=
  checkCaseB_sound CORP_CASE_1 corp_check_1
theorem corp_parsed_runGood_1 : RunGoodOn CORP_CASE_1 (evalParsedFromWhole CORP_CASE_1.fuel (if CORP_CASE_1.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_1) (makeArgs CORP_CASE_1.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_1

def CORP_CASE_9 : CaseInput := (CaseInput.mk false 66 [(BitVec.ofNat 64 0), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 3)]) 66 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 3)] none 2 20600)
theorem corp_check_9 : checkCaseB CORP_CASE_9 = true := by decide
theorem corp_runGoodOn_9 : RunGoodOn CORP_CASE_9 (evalFn PROG CORP_CASE_9.fuel (if CORP_CASE_9.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_9) (makeArgs CORP_CASE_9.algTag)) :=
  checkCaseB_sound CORP_CASE_9 corp_check_9
theorem corp_parsed_runGood_9 : RunGoodOn CORP_CASE_9 (evalParsedFromWhole CORP_CASE_9.fuel (if CORP_CASE_9.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_9) (makeArgs CORP_CASE_9.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_9

def CORP_CASE_74 : CaseInput := (CaseInput.mk false 408 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 16777215)] none 408 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 16777215)] none 2 22100)
theorem corp_check_74 : checkCaseB CORP_CASE_74 = true := by decide
theorem corp_runGoodOn_74 : RunGoodOn CORP_CASE_74 (evalFn PROG CORP_CASE_74.fuel (if CORP_CASE_74.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_74) (makeArgs CORP_CASE_74.algTag)) :=
  checkCaseB_sound CORP_CASE_74 corp_check_74
theorem corp_parsed_runGood_74 : RunGoodOn CORP_CASE_74 (evalParsedFromWhole CORP_CASE_74.fuel (if CORP_CASE_74.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_74) (makeArgs CORP_CASE_74.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_74

def CORP_CASE_82 : CaseInput := (CaseInput.mk true 128 [(BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209)] (some [(BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802)]) 128 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615)] none 1 20600)
theorem corp_check_82 : checkCaseB CORP_CASE_82 = true := by decide
theorem corp_runGoodOn_82 : RunGoodOn CORP_CASE_82 (evalFn PROG CORP_CASE_82.fuel (if CORP_CASE_82.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_82) (makeArgs CORP_CASE_82.algTag)) :=
  checkCaseB_sound CORP_CASE_82 corp_check_82
theorem corp_parsed_runGood_82 : RunGoodOn CORP_CASE_82 (evalParsedFromWhole CORP_CASE_82.fuel (if CORP_CASE_82.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_82) (makeArgs CORP_CASE_82.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_82

def CORP_CASE_88 : CaseInput := (CaseInput.mk false 193 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 1)] none 193 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 1)] none 0 21200)
theorem corp_check_88 : checkCaseB CORP_CASE_88 = true := by decide
theorem corp_runGoodOn_88 : RunGoodOn CORP_CASE_88 (evalFn PROG CORP_CASE_88.fuel (if CORP_CASE_88.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_88) (makeArgs CORP_CASE_88.algTag)) :=
  checkCaseB_sound CORP_CASE_88 corp_check_88
theorem corp_parsed_runGood_88 : RunGoodOn CORP_CASE_88 (evalParsedFromWhole CORP_CASE_88.fuel (if CORP_CASE_88.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_88) (makeArgs CORP_CASE_88.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_88

def CORP_CASE_103 : CaseInput := (CaseInput.mk false 3 [(BitVec.ofNat 64 0)] none 3 [(BitVec.ofNat 64 0)] none 0 20300)
theorem corp_check_103 : checkCaseB CORP_CASE_103 = true := by decide
theorem corp_runGoodOn_103 : RunGoodOn CORP_CASE_103 (evalFn PROG CORP_CASE_103.fuel (if CORP_CASE_103.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_103) (makeArgs CORP_CASE_103.algTag)) :=
  checkCaseB_sound CORP_CASE_103 corp_check_103
theorem corp_parsed_runGood_103 : RunGoodOn CORP_CASE_103 (evalParsedFromWhole CORP_CASE_103.fuel (if CORP_CASE_103.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_103) (makeArgs CORP_CASE_103.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_103

def CORP_CASE_111 : CaseInput := (CaseInput.mk false 1025 [(BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 1)] (some [(BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 0)]) 1024 [(BitVec.ofNat 64 6148914691236517205), (BitVec.ofNat 64 6148914691236517205), (BitVec.ofNat 64 6148914691236517205), (BitVec.ofNat 64 6148914691236517205), (BitVec.ofNat 64 6148914691236517205), (BitVec.ofNat 64 6148914691236517205), (BitVec.ofNat 64 6148914691236517205), (BitVec.ofNat 64 6148914691236517205), (BitVec.ofNat 64 6148914691236517205), (BitVec.ofNat 64 6148914691236517205), (BitVec.ofNat 64 6148914691236517205), (BitVec.ofNat 64 6148914691236517205), (BitVec.ofNat 64 6148914691236517205), (BitVec.ofNat 64 6148914691236517205), (BitVec.ofNat 64 6148914691236517205), (BitVec.ofNat 64 6148914691236517205)] none 2 25100)
theorem corp_check_111 : checkCaseB CORP_CASE_111 = true := by decide
theorem corp_runGoodOn_111 : RunGoodOn CORP_CASE_111 (evalFn PROG CORP_CASE_111.fuel (if CORP_CASE_111.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_111) (makeArgs CORP_CASE_111.algTag)) :=
  checkCaseB_sound CORP_CASE_111 corp_check_111
theorem corp_parsed_runGood_111 : RunGoodOn CORP_CASE_111 (evalParsedFromWhole CORP_CASE_111.fuel (if CORP_CASE_111.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_111) (makeArgs CORP_CASE_111.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_111

def CORP_CASE_126 : CaseInput := (CaseInput.mk false 0 [] none 1 [(BitVec.ofNat 64 1)] none 1 20000)
theorem corp_check_126 : checkCaseB CORP_CASE_126 = true := by decide
theorem corp_runGoodOn_126 : RunGoodOn CORP_CASE_126 (evalFn PROG CORP_CASE_126.fuel (if CORP_CASE_126.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_126) (makeArgs CORP_CASE_126.algTag)) :=
  checkCaseB_sound CORP_CASE_126 corp_check_126
theorem corp_parsed_runGood_126 : RunGoodOn CORP_CASE_126 (evalParsedFromWhole CORP_CASE_126.fuel (if CORP_CASE_126.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_126) (makeArgs CORP_CASE_126.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_126

end MirAlloc
