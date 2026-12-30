import MirAllocWholeBridge

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 100000
set_option maxHeartbeats 200000000

namespace MirAlloc

def CORP_CASE_6 : CaseInput := (CaseInput.mk false 512 [(BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209)] (some [(BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802)]) 512 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615)] none 1 22400)
theorem corp_check_6 : checkCaseB CORP_CASE_6 = true := by decide
theorem corp_runGoodOn_6 : RunGoodOn CORP_CASE_6 (evalFn PROG CORP_CASE_6.fuel (if CORP_CASE_6.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_6) (makeArgs CORP_CASE_6.algTag)) :=
  checkCaseB_sound CORP_CASE_6 corp_check_6
theorem corp_parsed_runGood_6 : RunGoodOn CORP_CASE_6 (evalParsedFromWhole CORP_CASE_6.fuel (if CORP_CASE_6.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_6) (makeArgs CORP_CASE_6.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_6

def CORP_CASE_7 : CaseInput := (CaseInput.mk false 539 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 134217727)] none 544 [(BitVec.ofNat 64 25060246461121570), (BitVec.ofNat 64 81170879020087779), (BitVec.ofNat 64 12068859120005189272), (BitVec.ofNat 64 723338621801243074), (BitVec.ofNat 64 9955709214362501251), (BitVec.ofNat 64 10822467004985283841), (BitVec.ofNat 64 4509913482282116), (BitVec.ofNat 64 5768286562022326972), (BitVec.ofNat 64 604126208)] none 1 22700)
theorem corp_check_7 : checkCaseB CORP_CASE_7 = true := by decide
theorem corp_runGoodOn_7 : RunGoodOn CORP_CASE_7 (evalFn PROG CORP_CASE_7.fuel (if CORP_CASE_7.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_7) (makeArgs CORP_CASE_7.algTag)) :=
  checkCaseB_sound CORP_CASE_7 corp_check_7
theorem corp_parsed_runGood_7 : RunGoodOn CORP_CASE_7 (evalParsedFromWhole CORP_CASE_7.fuel (if CORP_CASE_7.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_7) (makeArgs CORP_CASE_7.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_7

def CORP_CASE_15 : CaseInput := (CaseInput.mk true 129 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 1)] none 129 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 1)] none 1 20900)
theorem corp_check_15 : checkCaseB CORP_CASE_15 = true := by decide
theorem corp_runGoodOn_15 : RunGoodOn CORP_CASE_15 (evalFn PROG CORP_CASE_15.fuel (if CORP_CASE_15.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_15) (makeArgs CORP_CASE_15.algTag)) :=
  checkCaseB_sound CORP_CASE_15 corp_check_15
theorem corp_parsed_runGood_15 : RunGoodOn CORP_CASE_15 (evalParsedFromWhole CORP_CASE_15.fuel (if CORP_CASE_15.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_15) (makeArgs CORP_CASE_15.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_15

def CORP_CASE_21 : CaseInput := (CaseInput.mk true 644 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 15)] none 645 [(BitVec.ofNat 64 6963842590834787660), (BitVec.ofNat 64 7047291195799685226), (BitVec.ofNat 64 2383953871808758146), (BitVec.ofNat 64 12065179561575608020), (BitVec.ofNat 64 9800575613147547712), (BitVec.ofNat 64 114672630997680232), (BitVec.ofNat 64 11534303350736760876), (BitVec.ofNat 64 9752021891857580387), (BitVec.ofNat 64 12184929150087611094), (BitVec.ofNat 64 4949606927464503845), (BitVec.ofNat 64 21)] (some [(BitVec.ofNat 64 9531921414757165107), (BitVec.ofNat 64 1302333258516858373), (BitVec.ofNat 64 10820540223862234120), (BitVec.ofNat 64 576620182564405289), (BitVec.ofNat 64 1536866729193526544), (BitVec.ofNat 64 9943974988319588099), (BitVec.ofNat 64 5920237022978261699), (BitVec.ofNat 64 6965179943701739136), (BitVec.ofNat 64 171708729740244232), (BitVec.ofNat 64 11531280517727536280), (BitVec.ofNat 64 2)]) 2 23300)
theorem corp_check_21 : checkCaseB CORP_CASE_21 = true := by decide
theorem corp_runGoodOn_21 : RunGoodOn CORP_CASE_21 (evalFn PROG CORP_CASE_21.fuel (if CORP_CASE_21.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_21) (makeArgs CORP_CASE_21.algTag)) :=
  checkCaseB_sound CORP_CASE_21 corp_check_21
theorem corp_parsed_runGood_21 : RunGoodOn CORP_CASE_21 (evalParsedFromWhole CORP_CASE_21.fuel (if CORP_CASE_21.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_21) (makeArgs CORP_CASE_21.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_21

def CORP_CASE_31 : CaseInput := (CaseInput.mk false 127 [(BitVec.ofNat 64 9223372036854775808), (BitVec.ofNat 64 0)] none 127 [(BitVec.ofNat 64 5582214074668848849), (BitVec.ofNat 64 3089518289909645339)] (some [(BitVec.ofNat 64 11675376701923926316), (BitVec.ofNat 64 5839482554587815332)]) 2 20600)
theorem corp_check_31 : checkCaseB CORP_CASE_31 = true := by decide
theorem corp_runGoodOn_31 : RunGoodOn CORP_CASE_31 (evalFn PROG CORP_CASE_31.fuel (if CORP_CASE_31.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_31) (makeArgs CORP_CASE_31.algTag)) :=
  checkCaseB_sound CORP_CASE_31 corp_check_31
theorem corp_parsed_runGood_31 : RunGoodOn CORP_CASE_31 (evalParsedFromWhole CORP_CASE_31.fuel (if CORP_CASE_31.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_31) (makeArgs CORP_CASE_31.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_31

def CORP_CASE_32 : CaseInput := (CaseInput.mk false 318 [(BitVec.ofNat 64 5085276690822932069), (BitVec.ofNat 64 11759483716603220238), (BitVec.ofNat 64 4218275480502112520), (BitVec.ofNat 64 3053794274770989912), (BitVec.ofNat 64 3227626486266380928)] none 382 [(BitVec.ofNat 64 10664530706975272069), (BitVec.ofNat 64 2368939331913005087), (BitVec.ofNat 64 7233376456669757640), (BitVec.ofNat 64 8205279501204498433), (BitVec.ofNat 64 1224981301963688804), (BitVec.ofNat 64 1207412314246122697)] none 2 21500)
theorem corp_check_32 : checkCaseB CORP_CASE_32 = true := by decide
theorem corp_runGoodOn_32 : RunGoodOn CORP_CASE_32 (evalFn PROG CORP_CASE_32.fuel (if CORP_CASE_32.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_32) (makeArgs CORP_CASE_32.algTag)) :=
  checkCaseB_sound CORP_CASE_32 corp_check_32
theorem corp_parsed_runGood_32 : RunGoodOn CORP_CASE_32 (evalParsedFromWhole CORP_CASE_32.fuel (if CORP_CASE_32.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_32) (makeArgs CORP_CASE_32.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_32

def CORP_CASE_100 : CaseInput := (CaseInput.mk true 127 [(BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 1317624576693539401)] none 127 [(BitVec.ofNat 64 9223372036854775808), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 1190112520884487201), (BitVec.ofNat 64 2380225041768974402)]) 1 20600)
theorem corp_check_100 : checkCaseB CORP_CASE_100 = true := by decide
theorem corp_runGoodOn_100 : RunGoodOn CORP_CASE_100 (evalFn PROG CORP_CASE_100.fuel (if CORP_CASE_100.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_100) (makeArgs CORP_CASE_100.algTag)) :=
  checkCaseB_sound CORP_CASE_100 corp_check_100
theorem corp_parsed_runGood_100 : RunGoodOn CORP_CASE_100 (evalParsedFromWhole CORP_CASE_100.fuel (if CORP_CASE_100.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_100) (makeArgs CORP_CASE_100.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_100

def CORP_CASE_114 : CaseInput := (CaseInput.mk false 1 [(BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 1)]) 1 [(BitVec.ofNat 64 1)] none 0 20300)
theorem corp_check_114 : checkCaseB CORP_CASE_114 = true := by decide
theorem corp_runGoodOn_114 : RunGoodOn CORP_CASE_114 (evalFn PROG CORP_CASE_114.fuel (if CORP_CASE_114.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_114) (makeArgs CORP_CASE_114.algTag)) :=
  checkCaseB_sound CORP_CASE_114 corp_check_114
theorem corp_parsed_runGood_114 : RunGoodOn CORP_CASE_114 (evalParsedFromWhole CORP_CASE_114.fuel (if CORP_CASE_114.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_114) (makeArgs CORP_CASE_114.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_114

end MirAlloc
