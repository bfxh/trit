import MirAllocWholeBridge

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 100000
set_option maxHeartbeats 200000000

namespace MirAlloc

def CORP_CASE_13 : CaseInput := (CaseInput.mk true 128 [(BitVec.ofNat 64 0), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615)]) 128 [(BitVec.ofNat 64 0), (BitVec.ofNat 64 0)] none 0 20600)
theorem corp_check_13 : checkCaseB CORP_CASE_13 = true := by decide
theorem corp_runGoodOn_13 : RunGoodOn CORP_CASE_13 (evalFn PROG CORP_CASE_13.fuel (if CORP_CASE_13.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_13) (makeArgs CORP_CASE_13.algTag)) :=
  checkCaseB_sound CORP_CASE_13 corp_check_13
theorem corp_parsed_runGood_13 : RunGoodOn CORP_CASE_13 (evalParsedFromWhole CORP_CASE_13.fuel (if CORP_CASE_13.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_13) (makeArgs CORP_CASE_13.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_13

def CORP_CASE_51 : CaseInput := (CaseInput.mk false 528 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 65535)] none 533 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 2097151)] none 1 22700)
theorem corp_check_51 : checkCaseB CORP_CASE_51 = true := by decide
theorem corp_runGoodOn_51 : RunGoodOn CORP_CASE_51 (evalFn PROG CORP_CASE_51.fuel (if CORP_CASE_51.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_51) (makeArgs CORP_CASE_51.algTag)) :=
  checkCaseB_sound CORP_CASE_51 corp_check_51
theorem corp_parsed_runGood_51 : RunGoodOn CORP_CASE_51 (evalParsedFromWhole CORP_CASE_51.fuel (if CORP_CASE_51.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_51) (makeArgs CORP_CASE_51.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_51

def CORP_CASE_80 : CaseInput := (CaseInput.mk true 394 [(BitVec.ofNat 64 2882600329179890210), (BitVec.ofNat 64 1588355597135269909), (BitVec.ofNat 64 13267745488528017060), (BitVec.ofNat 64 3543771205339361536), (BitVec.ofNat 64 16664966914023393040), (BitVec.ofNat 64 2423079682076257920), (BitVec.ofNat 64 264)] none 395 [(BitVec.ofNat 64 15078123091961987075), (BitVec.ofNat 64 7537363317040581684), (BitVec.ofNat 64 15284507455443249742), (BitVec.ofNat 64 4630138194424438445), (BitVec.ofNat 64 1322684343495739265), (BitVec.ofNat 64 2914961250148846235), (BitVec.ofNat 64 1570)] none 0 22100)
theorem corp_check_80 : checkCaseB CORP_CASE_80 = true := by decide
theorem corp_runGoodOn_80 : RunGoodOn CORP_CASE_80 (evalFn PROG CORP_CASE_80.fuel (if CORP_CASE_80.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_80) (makeArgs CORP_CASE_80.algTag)) :=
  checkCaseB_sound CORP_CASE_80 corp_check_80
theorem corp_parsed_runGood_80 : RunGoodOn CORP_CASE_80 (evalParsedFromWhole CORP_CASE_80.fuel (if CORP_CASE_80.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_80) (makeArgs CORP_CASE_80.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_80

def CORP_CASE_90 : CaseInput := (CaseInput.mk false 65 [(BitVec.ofNat 64 8099903219313942798), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 10020602536521535201), (BitVec.ofNat 64 0)]) 65 [(BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 1)] (some [(BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 0)]) 0 20600)
theorem corp_check_90 : checkCaseB CORP_CASE_90 = true := by decide
theorem corp_runGoodOn_90 : RunGoodOn CORP_CASE_90 (evalFn PROG CORP_CASE_90.fuel (if CORP_CASE_90.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_90) (makeArgs CORP_CASE_90.algTag)) :=
  checkCaseB_sound CORP_CASE_90 corp_check_90
theorem corp_parsed_runGood_90 : RunGoodOn CORP_CASE_90 (evalParsedFromWhole CORP_CASE_90.fuel (if CORP_CASE_90.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_90) (makeArgs CORP_CASE_90.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_90

def CORP_CASE_92 : CaseInput := (CaseInput.mk false 255 [(BitVec.ofNat 64 2644739213099614849), (BitVec.ofNat 64 38615971032228354), (BitVec.ofNat 64 4901788129117122658), (BitVec.ofNat 64 72111483429291041)] none 255 [(BitVec.ofNat 64 9223372036854775808), (BitVec.ofNat 64 9223372036854775808), (BitVec.ofNat 64 9223372036854775808), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 1190112520884487201), (BitVec.ofNat 64 2380225041768974402), (BitVec.ofNat 64 4760450083537948804), (BitVec.ofNat 64 297528130221121800)]) 1 21200)
theorem corp_check_92 : checkCaseB CORP_CASE_92 = true := by decide
theorem corp_runGoodOn_92 : RunGoodOn CORP_CASE_92 (evalFn PROG CORP_CASE_92.fuel (if CORP_CASE_92.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_92) (makeArgs CORP_CASE_92.algTag)) :=
  checkCaseB_sound CORP_CASE_92 corp_check_92
theorem corp_parsed_runGood_92 : RunGoodOn CORP_CASE_92 (evalParsedFromWhole CORP_CASE_92.fuel (if CORP_CASE_92.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_92) (makeArgs CORP_CASE_92.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_92

def CORP_CASE_104 : CaseInput := (CaseInput.mk false 1024 [(BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802)] (some [(BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604)]) 1024 [(BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209)] (some [(BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802)]) 0 24800)
theorem corp_check_104 : checkCaseB CORP_CASE_104 = true := by decide
theorem corp_runGoodOn_104 : RunGoodOn CORP_CASE_104 (evalFn PROG CORP_CASE_104.fuel (if CORP_CASE_104.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_104) (makeArgs CORP_CASE_104.algTag)) :=
  checkCaseB_sound CORP_CASE_104 corp_check_104
theorem corp_parsed_runGood_104 : RunGoodOn CORP_CASE_104 (evalParsedFromWhole CORP_CASE_104.fuel (if CORP_CASE_104.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_104) (makeArgs CORP_CASE_104.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_104

def CORP_CASE_112 : CaseInput := (CaseInput.mk true 63 [(BitVec.ofNat 64 2635249153387078802)] (some [(BitVec.ofNat 64 5270498306774157604)]) 64 [(BitVec.ofNat 64 2635249153387078802)] (some [(BitVec.ofNat 64 5270498306774157604)]) 0 20300)
theorem corp_check_112 : checkCaseB CORP_CASE_112 = true := by decide
theorem corp_runGoodOn_112 : RunGoodOn CORP_CASE_112 (evalFn PROG CORP_CASE_112.fuel (if CORP_CASE_112.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_112) (makeArgs CORP_CASE_112.algTag)) :=
  checkCaseB_sound CORP_CASE_112 corp_check_112
theorem corp_parsed_runGood_112 : RunGoodOn CORP_CASE_112 (evalParsedFromWhole CORP_CASE_112.fuel (if CORP_CASE_112.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_112) (makeArgs CORP_CASE_112.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_112

end MirAlloc
