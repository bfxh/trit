import MirAllocWholeBridge

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 100000
set_option maxHeartbeats 200000000

namespace MirAlloc

def CORP_CASE_27 : CaseInput := (CaseInput.mk false 1 [(BitVec.ofNat 64 0)] none 1 [(BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 1)]) 1 20300)
theorem corp_check_27 : checkCaseB CORP_CASE_27 = true := by decide
theorem corp_runGoodOn_27 : RunGoodOn CORP_CASE_27 (evalFn PROG CORP_CASE_27.fuel (if CORP_CASE_27.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_27) (makeArgs CORP_CASE_27.algTag)) :=
  checkCaseB_sound CORP_CASE_27 corp_check_27
theorem corp_parsed_runGood_27 : RunGoodOn CORP_CASE_27 (evalParsedFromWhole CORP_CASE_27.fuel (if CORP_CASE_27.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_27) (makeArgs CORP_CASE_27.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_27

def CORP_CASE_42 : CaseInput := (CaseInput.mk true 513 [(BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0)] none 513 [(BitVec.ofNat 64 327787242254385411), (BitVec.ofNat 64 4259516721924919), (BitVec.ofNat 64 5805549015854226698), (BitVec.ofNat 64 3560166697040521217), (BitVec.ofNat 64 4655129939055628808), (BitVec.ofNat 64 20409177919395043), (BitVec.ofNat 64 649056613129987266), (BitVec.ofNat 64 2605364569623391424), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 17311855732366312116), (BitVec.ofNat 64 5692788648790925448), (BitVec.ofNat 64 166073554509619845), (BitVec.ofNat 64 9511953157351604716), (BitVec.ofNat 64 12638547010585886967), (BitVec.ofNat 64 9922407795548809988), (BitVec.ofNat 64 13005274300490451001), (BitVec.ofNat 64 6558156649989673482), (BitVec.ofNat 64 0)]) 2 22700)
theorem corp_check_42 : checkCaseB CORP_CASE_42 = true := by decide
theorem corp_runGoodOn_42 : RunGoodOn CORP_CASE_42 (evalFn PROG CORP_CASE_42.fuel (if CORP_CASE_42.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_42) (makeArgs CORP_CASE_42.algTag)) :=
  checkCaseB_sound CORP_CASE_42 corp_check_42
theorem corp_parsed_runGood_42 : RunGoodOn CORP_CASE_42 (evalParsedFromWhole CORP_CASE_42.fuel (if CORP_CASE_42.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_42) (makeArgs CORP_CASE_42.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_42

def CORP_CASE_49 : CaseInput := (CaseInput.mk false 191 [(BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0)] none 191 [(BitVec.ofNat 64 9223372036854775808), (BitVec.ofNat 64 9223372036854775808), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 1190112520884487201), (BitVec.ofNat 64 2380225041768974402), (BitVec.ofNat 64 4760450083537948804)]) 1 20900)
theorem corp_check_49 : checkCaseB CORP_CASE_49 = true := by decide
theorem corp_runGoodOn_49 : RunGoodOn CORP_CASE_49 (evalFn PROG CORP_CASE_49.fuel (if CORP_CASE_49.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_49) (makeArgs CORP_CASE_49.algTag)) :=
  checkCaseB_sound CORP_CASE_49 corp_check_49
theorem corp_parsed_runGood_49 : RunGoodOn CORP_CASE_49 (evalParsedFromWhole CORP_CASE_49.fuel (if CORP_CASE_49.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_49) (makeArgs CORP_CASE_49.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_49

def CORP_CASE_57 : CaseInput := (CaseInput.mk true 65 [(BitVec.ofNat 64 0), (BitVec.ofNat 64 0)] none 65 [(BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 1)] (some [(BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 0)]) 0 20600)
theorem corp_check_57 : checkCaseB CORP_CASE_57 = true := by decide
theorem corp_runGoodOn_57 : RunGoodOn CORP_CASE_57 (evalFn PROG CORP_CASE_57.fuel (if CORP_CASE_57.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_57) (makeArgs CORP_CASE_57.algTag)) :=
  checkCaseB_sound CORP_CASE_57 corp_check_57
theorem corp_parsed_runGood_57 : RunGoodOn CORP_CASE_57 (evalParsedFromWhole CORP_CASE_57.fuel (if CORP_CASE_57.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_57) (makeArgs CORP_CASE_57.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_57

def CORP_CASE_63 : CaseInput := (CaseInput.mk true 3 [(BitVec.ofNat 64 7)] none 3 [(BitVec.ofNat 64 7)] none 2 20300)
theorem corp_check_63 : checkCaseB CORP_CASE_63 = true := by decide
theorem corp_runGoodOn_63 : RunGoodOn CORP_CASE_63 (evalFn PROG CORP_CASE_63.fuel (if CORP_CASE_63.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_63) (makeArgs CORP_CASE_63.algTag)) :=
  checkCaseB_sound CORP_CASE_63 corp_check_63
theorem corp_parsed_runGood_63 : RunGoodOn CORP_CASE_63 (evalParsedFromWhole CORP_CASE_63.fuel (if CORP_CASE_63.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_63) (makeArgs CORP_CASE_63.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_63

def CORP_CASE_94 : CaseInput := (CaseInput.mk false 257 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 1)] none 257 [(BitVec.ofNat 64 4638707644727986826), (BitVec.ofNat 64 4640157069443898452), (BitVec.ofNat 64 2605073183230134440), (BitVec.ofNat 64 4445618922631201410), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 2386735389953585456), (BitVec.ofNat 64 3099058400122839840), (BitVec.ofNat 64 1772211248455946771), (BitVec.ofNat 64 18112394845142017), (BitVec.ofNat 64 0)]) 2 21500)
theorem corp_check_94 : checkCaseB CORP_CASE_94 = true := by decide
theorem corp_runGoodOn_94 : RunGoodOn CORP_CASE_94 (evalFn PROG CORP_CASE_94.fuel (if CORP_CASE_94.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_94) (makeArgs CORP_CASE_94.algTag)) :=
  checkCaseB_sound CORP_CASE_94 corp_check_94
theorem corp_parsed_runGood_94 : RunGoodOn CORP_CASE_94 (evalParsedFromWhole CORP_CASE_94.fuel (if CORP_CASE_94.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_94) (makeArgs CORP_CASE_94.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_94

def CORP_CASE_96 : CaseInput := (CaseInput.mk true 511 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 9223372036854775807)] none 511 [(BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 1317624576693539401)] (some [(BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802)]) 0 22400)
theorem corp_check_96 : checkCaseB CORP_CASE_96 = true := by decide
theorem corp_runGoodOn_96 : RunGoodOn CORP_CASE_96 (evalFn PROG CORP_CASE_96.fuel (if CORP_CASE_96.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_96) (makeArgs CORP_CASE_96.algTag)) :=
  checkCaseB_sound CORP_CASE_96 corp_check_96
theorem corp_parsed_runGood_96 : RunGoodOn CORP_CASE_96 (evalParsedFromWhole CORP_CASE_96.fuel (if CORP_CASE_96.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_96) (makeArgs CORP_CASE_96.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_96

def CORP_CASE_102 : CaseInput := (CaseInput.mk true 698 [(BitVec.ofNat 64 509521459023060352), (BitVec.ofNat 64 1747723099056505364), (BitVec.ofNat 64 4734420125436113411), (BitVec.ofNat 64 2954523000972519224), (BitVec.ofNat 64 9368146521940103366), (BitVec.ofNat 64 2240303368451784836), (BitVec.ofNat 64 10694219690940572611), (BitVec.ofNat 64 12790526759701255429), (BitVec.ofNat 64 11570636131648152962), (BitVec.ofNat 64 461681359117160473), (BitVec.ofNat 64 172334498549273369)] none 698 [(BitVec.ofNat 64 6922192118756214181), (BitVec.ofNat 64 6206607117597739014), (BitVec.ofNat 64 3531103997690642433), (BitVec.ofNat 64 1447954297207915028), (BitVec.ofNat 64 11243680881077952956), (BitVec.ofNat 64 3496260613407578721), (BitVec.ofNat 64 1597793961665888257), (BitVec.ofNat 64 2472760093586948264), (BitVec.ofNat 64 1760918520981373313), (BitVec.ofNat 64 15156189726703354960), (BitVec.ofNat 64 277573379064595736)] (some [(BitVec.ofNat 64 1524801077474632210), (BitVec.ofNat 64 2436500956213686961), (BitVec.ofNat 64 9802704825341925832), (BitVec.ofNat 64 5198984880239253536), (BitVec.ofNat 64 2361016238057013251), (BitVec.ofNat 64 10333730720341615872), (BitVec.ofNat 64 7516611134053524536), (BitVec.ofNat 64 15898278985836566853), (BitVec.ofNat 64 2633625907071168034), (BitVec.ofNat 64 981895297018096128), (BitVec.ofNat 64 453377698633893)]) 2 23300)
theorem corp_check_102 : checkCaseB CORP_CASE_102 = true := by decide
theorem corp_runGoodOn_102 : RunGoodOn CORP_CASE_102 (evalFn PROG CORP_CASE_102.fuel (if CORP_CASE_102.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_102) (makeArgs CORP_CASE_102.algTag)) :=
  checkCaseB_sound CORP_CASE_102 corp_check_102
theorem corp_parsed_runGood_102 : RunGoodOn CORP_CASE_102 (evalParsedFromWhole CORP_CASE_102.fuel (if CORP_CASE_102.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_102) (makeArgs CORP_CASE_102.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_102

def CORP_CASE_119 : CaseInput := (CaseInput.mk true 1 [(BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 1)]) 1 [(BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 1)]) 2 20300)
theorem corp_check_119 : checkCaseB CORP_CASE_119 = true := by decide
theorem corp_runGoodOn_119 : RunGoodOn CORP_CASE_119 (evalFn PROG CORP_CASE_119.fuel (if CORP_CASE_119.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_119) (makeArgs CORP_CASE_119.algTag)) :=
  checkCaseB_sound CORP_CASE_119 corp_check_119
theorem corp_parsed_runGood_119 : RunGoodOn CORP_CASE_119 (evalParsedFromWhole CORP_CASE_119.fuel (if CORP_CASE_119.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_119) (makeArgs CORP_CASE_119.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_119

end MirAlloc
