import MirAllocWholeBridge

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 100000
set_option maxHeartbeats 200000000

namespace MirAlloc

def CORP_CASE_3 : CaseInput := (CaseInput.mk false 196 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 15)] none 260 [(BitVec.ofNat 64 7246855241836228993), (BitVec.ofNat 64 184666147921136440), (BitVec.ofNat 64 3656953753325699656), (BitVec.ofNat 64 14411739408193567237), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 11042920861520134242), (BitVec.ofNat 64 2102448758923768007), (BitVec.ofNat 64 9528811568641694880), (BitVec.ofNat 64 3803349625239454082), (BitVec.ofNat 64 12)]) 0 21200)
theorem corp_check_3 : checkCaseB CORP_CASE_3 = true := by decide
theorem corp_runGoodOn_3 : RunGoodOn CORP_CASE_3 (evalFn PROG CORP_CASE_3.fuel (if CORP_CASE_3.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_3) (makeArgs CORP_CASE_3.algTag)) :=
  checkCaseB_sound CORP_CASE_3 corp_check_3
theorem corp_parsed_runGood_3 : RunGoodOn CORP_CASE_3 (evalParsedFromWhole CORP_CASE_3.fuel (if CORP_CASE_3.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_3) (makeArgs CORP_CASE_3.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_3

def CORP_CASE_5 : CaseInput := (CaseInput.mk false 257 [(BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0)] none 257 [(BitVec.ofNat 64 2), (BitVec.ofNat 64 2), (BitVec.ofNat 64 2), (BitVec.ofNat 64 2), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 1190112520884487201), (BitVec.ofNat 64 2380225041768974400), (BitVec.ofNat 64 4760450083537948804), (BitVec.ofNat 64 9520900167075897608), (BitVec.ofNat 64 0)]) 1 21500)
theorem corp_check_5 : checkCaseB CORP_CASE_5 = true := by decide
theorem corp_runGoodOn_5 : RunGoodOn CORP_CASE_5 (evalFn PROG CORP_CASE_5.fuel (if CORP_CASE_5.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_5) (makeArgs CORP_CASE_5.algTag)) :=
  checkCaseB_sound CORP_CASE_5 corp_check_5
theorem corp_parsed_runGood_5 : RunGoodOn CORP_CASE_5 (evalParsedFromWhole CORP_CASE_5.fuel (if CORP_CASE_5.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_5) (makeArgs CORP_CASE_5.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_5

def CORP_CASE_70 : CaseInput := (CaseInput.mk false 191 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 9223372036854775807)] none 191 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 9223372036854775807)] none 1 20900)
theorem corp_check_70 : checkCaseB CORP_CASE_70 = true := by decide
theorem corp_runGoodOn_70 : RunGoodOn CORP_CASE_70 (evalFn PROG CORP_CASE_70.fuel (if CORP_CASE_70.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_70) (makeArgs CORP_CASE_70.algTag)) :=
  checkCaseB_sound CORP_CASE_70 corp_check_70
theorem corp_parsed_runGood_70 : RunGoodOn CORP_CASE_70 (evalParsedFromWhole CORP_CASE_70.fuel (if CORP_CASE_70.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_70) (makeArgs CORP_CASE_70.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_70

def CORP_CASE_71 : CaseInput := (CaseInput.mk false 65 [(BitVec.ofNat 64 0), (BitVec.ofNat 64 0)] none 65 [(BitVec.ofNat 64 2), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 1190112520884487201), (BitVec.ofNat 64 0)]) 1 20600)
theorem corp_check_71 : checkCaseB CORP_CASE_71 = true := by decide
theorem corp_runGoodOn_71 : RunGoodOn CORP_CASE_71 (evalFn PROG CORP_CASE_71.fuel (if CORP_CASE_71.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_71) (makeArgs CORP_CASE_71.algTag)) :=
  checkCaseB_sound CORP_CASE_71 corp_check_71
theorem corp_parsed_runGood_71 : RunGoodOn CORP_CASE_71 (evalParsedFromWhole CORP_CASE_71.fuel (if CORP_CASE_71.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_71) (makeArgs CORP_CASE_71.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_71

def CORP_CASE_87 : CaseInput := (CaseInput.mk true 535 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 8388607)] none 536 [(BitVec.ofNat 64 12774613253537538176), (BitVec.ofNat 64 10187737399200006210), (BitVec.ofNat 64 1244195020002754797), (BitVec.ofNat 64 333449998253954848), (BitVec.ofNat 64 11278580496497795078), (BitVec.ofNat 64 509916120932182666), (BitVec.ofNat 64 4779012841910440961), (BitVec.ofNat 64 1925530241582895211), (BitVec.ofNat 64 12386731)] (some [(BitVec.ofNat 64 5477014915638136668), (BitVec.ofNat 64 5953019901950071937), (BitVec.ofNat 64 10284956114665889794), (BitVec.ofNat 64 3533153587914194962), (BitVec.ofNat 64 78826201141021713), (BitVec.ofNat 64 14999248421545837856), (BitVec.ofNat 64 577878175477263146), (BitVec.ofNat 64 9225382365287770132), (BitVec.ofNat 64 4213844)]) 2 22700)
theorem corp_check_87 : checkCaseB CORP_CASE_87 = true := by decide
theorem corp_runGoodOn_87 : RunGoodOn CORP_CASE_87 (evalFn PROG CORP_CASE_87.fuel (if CORP_CASE_87.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_87) (makeArgs CORP_CASE_87.algTag)) :=
  checkCaseB_sound CORP_CASE_87 corp_check_87
theorem corp_parsed_runGood_87 : RunGoodOn CORP_CASE_87 (evalParsedFromWhole CORP_CASE_87.fuel (if CORP_CASE_87.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_87) (makeArgs CORP_CASE_87.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_87

def CORP_CASE_99 : CaseInput := (CaseInput.mk true 1 [(BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 1)]) 1 [(BitVec.ofNat 64 1)] none 1 20300)
theorem corp_check_99 : checkCaseB CORP_CASE_99 = true := by decide
theorem corp_runGoodOn_99 : RunGoodOn CORP_CASE_99 (evalFn PROG CORP_CASE_99.fuel (if CORP_CASE_99.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_99) (makeArgs CORP_CASE_99.algTag)) :=
  checkCaseB_sound CORP_CASE_99 corp_check_99
theorem corp_parsed_runGood_99 : RunGoodOn CORP_CASE_99 (evalParsedFromWhole CORP_CASE_99.fuel (if CORP_CASE_99.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_99) (makeArgs CORP_CASE_99.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_99

def CORP_CASE_110 : CaseInput := (CaseInput.mk false 1025 [(BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 0)]) 1025 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 1)] none 2 25100)
theorem corp_check_110 : checkCaseB CORP_CASE_110 = true := by decide
theorem corp_runGoodOn_110 : RunGoodOn CORP_CASE_110 (evalFn PROG CORP_CASE_110.fuel (if CORP_CASE_110.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_110) (makeArgs CORP_CASE_110.algTag)) :=
  checkCaseB_sound CORP_CASE_110 corp_check_110
theorem corp_parsed_runGood_110 : RunGoodOn CORP_CASE_110 (evalParsedFromWhole CORP_CASE_110.fuel (if CORP_CASE_110.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_110) (makeArgs CORP_CASE_110.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_110

def CORP_CASE_125 : CaseInput := (CaseInput.mk true 0 [] none 0 [] none 2 20000)
theorem corp_check_125 : checkCaseB CORP_CASE_125 = true := by decide
theorem corp_runGoodOn_125 : RunGoodOn CORP_CASE_125 (evalFn PROG CORP_CASE_125.fuel (if CORP_CASE_125.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_125) (makeArgs CORP_CASE_125.algTag)) :=
  checkCaseB_sound CORP_CASE_125 corp_check_125
theorem corp_parsed_runGood_125 : RunGoodOn CORP_CASE_125 (evalParsedFromWhole CORP_CASE_125.fuel (if CORP_CASE_125.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_125) (makeArgs CORP_CASE_125.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_125

end MirAlloc
