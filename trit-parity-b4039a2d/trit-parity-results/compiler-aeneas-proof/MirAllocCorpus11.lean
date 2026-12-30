import MirAllocWholeBridge

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 100000
set_option maxHeartbeats 200000000

namespace MirAlloc

def CORP_CASE_12 : CaseInput := (CaseInput.mk true 515 [(BitVec.ofNat 64 9511688533174804610), (BitVec.ofNat 64 3640958231878570306), (BitVec.ofNat 64 1486540846890554380), (BitVec.ofNat 64 1802329914779813569), (BitVec.ofNat 64 9334449720229104710), (BitVec.ofNat 64 14891739524576060429), (BitVec.ofNat 64 10547047980874670356), (BitVec.ofNat 64 4929502333211390668), (BitVec.ofNat 64 4)] (some [(BitVec.ofNat 64 5337522591817368073), (BitVec.ofNat 64 9543292013333881985), (BitVec.ofNat 64 16880237942792568977), (BitVec.ofNat 64 11554143689426417706), (BitVec.ofNat 64 5189302658399592592), (BitVec.ofNat 64 1225447254652209794), (BitVec.ofNat 64 333631000151477832), (BitVec.ofNat 64 13299201435517929728), (BitVec.ofNat 64 1)]) 515 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 7)] none 0 22700)
theorem corp_check_12 : checkCaseB CORP_CASE_12 = true := by decide
theorem corp_runGoodOn_12 : RunGoodOn CORP_CASE_12 (evalFn PROG CORP_CASE_12.fuel (if CORP_CASE_12.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_12) (makeArgs CORP_CASE_12.algTag)) :=
  checkCaseB_sound CORP_CASE_12 corp_check_12
theorem corp_parsed_runGood_12 : RunGoodOn CORP_CASE_12 (evalParsedFromWhole CORP_CASE_12.fuel (if CORP_CASE_12.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_12) (makeArgs CORP_CASE_12.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_12

def CORP_CASE_16 : CaseInput := (CaseInput.mk true 188 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 1152921504606846975)] none 188 [(BitVec.ofNat 64 603559643105105953), (BitVec.ofNat 64 16267567660273799749), (BitVec.ofNat 64 22125544997165106)] (some [(BitVec.ofNat 64 7135725053151282384), (BitVec.ofNat 64 2033561350818785554), (BitVec.ofNat 64 653128379961852941)]) 1 20900)
theorem corp_check_16 : checkCaseB CORP_CASE_16 = true := by decide
theorem corp_runGoodOn_16 : RunGoodOn CORP_CASE_16 (evalFn PROG CORP_CASE_16.fuel (if CORP_CASE_16.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_16) (makeArgs CORP_CASE_16.algTag)) :=
  checkCaseB_sound CORP_CASE_16 corp_check_16
theorem corp_parsed_runGood_16 : RunGoodOn CORP_CASE_16 (evalParsedFromWhole CORP_CASE_16.fuel (if CORP_CASE_16.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_16) (makeArgs CORP_CASE_16.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_16

def CORP_CASE_25 : CaseInput := (CaseInput.mk false 646 [(BitVec.ofNat 64 541954013362280040), (BitVec.ofNat 64 2324495134139679473), (BitVec.ofNat 64 9370342118222665347), (BitVec.ofNat 64 36152251562131792), (BitVec.ofNat 64 5282939362379424856), (BitVec.ofNat 64 11615529309264412884), (BitVec.ofNat 64 7298087939963443472), (BitVec.ofNat 64 1172206295420593836), (BitVec.ofNat 64 9656863192225964785), (BitVec.ofNat 64 9462098414128317471), (BitVec.ofNat 64 12)] none 651 [(BitVec.ofNat 64 7347113331589121), (BitVec.ofNat 64 9529944592296479374), (BitVec.ofNat 64 9661054690706114696), (BitVec.ofNat 64 1345210875551885577), (BitVec.ofNat 64 4689042025462000236), (BitVec.ofNat 64 4751339388369855508), (BitVec.ofNat 64 1230945736703935029), (BitVec.ofNat 64 9412528195254788225), (BitVec.ofNat 64 9673776262454628708), (BitVec.ofNat 64 9300224373521941028), (BitVec.ofNat 64 1224)] (some [(BitVec.ofNat 64 4018337876873901894), (BitVec.ofNat 64 4875727974457954576), (BitVec.ofNat 64 3596407083237508098), (BitVec.ofNat 64 5279363704665670772), (BitVec.ofNat 64 12881747466721268739), (BitVec.ofNat 64 2308666771911217739), (BitVec.ofNat 64 11979651216574139522), (BitVec.ofNat 64 2962474658873021300), (BitVec.ofNat 64 1838049877675289104), (BitVec.ofNat 64 632356695603637379), (BitVec.ofNat 64 263)]) 0 23300)
theorem corp_check_25 : checkCaseB CORP_CASE_25 = true := by decide
theorem corp_runGoodOn_25 : RunGoodOn CORP_CASE_25 (evalFn PROG CORP_CASE_25.fuel (if CORP_CASE_25.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_25) (makeArgs CORP_CASE_25.algTag)) :=
  checkCaseB_sound CORP_CASE_25 corp_check_25
theorem corp_parsed_runGood_25 : RunGoodOn CORP_CASE_25 (evalParsedFromWhole CORP_CASE_25.fuel (if CORP_CASE_25.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_25) (makeArgs CORP_CASE_25.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_25

def CORP_CASE_30 : CaseInput := (CaseInput.mk false 512 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615)] none 512 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615)] none 2 22400)
theorem corp_check_30 : checkCaseB CORP_CASE_30 = true := by decide
theorem corp_runGoodOn_30 : RunGoodOn CORP_CASE_30 (evalFn PROG CORP_CASE_30.fuel (if CORP_CASE_30.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_30) (makeArgs CORP_CASE_30.algTag)) :=
  checkCaseB_sound CORP_CASE_30 corp_check_30
theorem corp_parsed_runGood_30 : RunGoodOn CORP_CASE_30 (evalParsedFromWhole CORP_CASE_30.fuel (if CORP_CASE_30.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_30) (makeArgs CORP_CASE_30.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_30

def CORP_CASE_35 : CaseInput := (CaseInput.mk true 257 [(BitVec.ofNat 64 9719940192421741628), (BitVec.ofNat 64 7590149392167196310), (BitVec.ofNat 64 596060656362479845), (BitVec.ofNat 64 1463767748323842213), (BitVec.ofNat 64 1)] (some [(BitVec.ofNat 64 6994952944946811331), (BitVec.ofNat 64 183060993817061696), (BitVec.ofNat 64 7286921128064130570), (BitVec.ofNat 64 9980685841663623488), (BitVec.ofNat 64 0)]) 257 [(BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 1)] (some [(BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 0)]) 0 21500)
theorem corp_check_35 : checkCaseB CORP_CASE_35 = true := by decide
theorem corp_runGoodOn_35 : RunGoodOn CORP_CASE_35 (evalFn PROG CORP_CASE_35.fuel (if CORP_CASE_35.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_35) (makeArgs CORP_CASE_35.algTag)) :=
  checkCaseB_sound CORP_CASE_35 corp_check_35
theorem corp_parsed_runGood_35 : RunGoodOn CORP_CASE_35 (evalParsedFromWhole CORP_CASE_35.fuel (if CORP_CASE_35.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_35) (makeArgs CORP_CASE_35.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_35

def CORP_CASE_38 : CaseInput := (CaseInput.mk true 127 [(BitVec.ofNat 64 0), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 9223372036854775807)]) 127 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 9223372036854775807)] none 1 20600)
theorem corp_check_38 : checkCaseB CORP_CASE_38 = true := by decide
theorem corp_runGoodOn_38 : RunGoodOn CORP_CASE_38 (evalFn PROG CORP_CASE_38.fuel (if CORP_CASE_38.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_38) (makeArgs CORP_CASE_38.algTag)) :=
  checkCaseB_sound CORP_CASE_38 corp_check_38
theorem corp_parsed_runGood_38 : RunGoodOn CORP_CASE_38 (evalParsedFromWhole CORP_CASE_38.fuel (if CORP_CASE_38.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_38) (makeArgs CORP_CASE_38.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_38

def CORP_CASE_115 : CaseInput := (CaseInput.mk false 1 [(BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 1)]) 1 [(BitVec.ofNat 64 0)] none 1 20300)
theorem corp_check_115 : checkCaseB CORP_CASE_115 = true := by decide
theorem corp_runGoodOn_115 : RunGoodOn CORP_CASE_115 (evalFn PROG CORP_CASE_115.fuel (if CORP_CASE_115.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_115) (makeArgs CORP_CASE_115.algTag)) :=
  checkCaseB_sound CORP_CASE_115 corp_check_115
theorem corp_parsed_runGood_115 : RunGoodOn CORP_CASE_115 (evalParsedFromWhole CORP_CASE_115.fuel (if CORP_CASE_115.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_115) (makeArgs CORP_CASE_115.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_115

def CORP_CASE_123 : CaseInput := (CaseInput.mk true 65 [(BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 1)] (some [(BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 0)]) 65 [(BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 1)]) 2 20600)
theorem corp_check_123 : checkCaseB CORP_CASE_123 = true := by decide
theorem corp_runGoodOn_123 : RunGoodOn CORP_CASE_123 (evalFn PROG CORP_CASE_123.fuel (if CORP_CASE_123.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_123) (makeArgs CORP_CASE_123.algTag)) :=
  checkCaseB_sound CORP_CASE_123 corp_check_123
theorem corp_parsed_runGood_123 : RunGoodOn CORP_CASE_123 (evalParsedFromWhole CORP_CASE_123.fuel (if CORP_CASE_123.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_123) (makeArgs CORP_CASE_123.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_123

end MirAlloc
