import MirAllocWholeBridge

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 100000
set_option maxHeartbeats 200000000

namespace MirAlloc

def CORP_CASE_37 : CaseInput := (CaseInput.mk true 0 [] none 0 [] none 1 20000)
theorem corp_check_37 : checkCaseB CORP_CASE_37 = true := by decide
theorem corp_runGoodOn_37 : RunGoodOn CORP_CASE_37 (evalFn PROG CORP_CASE_37.fuel (if CORP_CASE_37.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_37) (makeArgs CORP_CASE_37.algTag)) :=
  checkCaseB_sound CORP_CASE_37 corp_check_37
theorem corp_parsed_runGood_37 : RunGoodOn CORP_CASE_37 (evalParsedFromWhole CORP_CASE_37.fuel (if CORP_CASE_37.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_37) (makeArgs CORP_CASE_37.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_37

def CORP_CASE_47 : CaseInput := (CaseInput.mk false 362 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 4398046511103)] none 426 [(BitVec.ofNat 64 2991772343984341818), (BitVec.ofNat 64 1154074384761751585), (BitVec.ofNat 64 5341889669330914056), (BitVec.ofNat 64 12432200053631774085), (BitVec.ofNat 64 16445019423406834712), (BitVec.ofNat 64 17376031131808342040), (BitVec.ofNat 64 585735684672)] (some [(BitVec.ofNat 64 10691834027411879108), (BitVec.ofNat 64 14657816430244803478), (BitVec.ofNat 64 10684941865821671665), (BitVec.ofNat 64 4834139632806138400), (BitVec.ofNat 64 127796049770715876), (BitVec.ofNat 64 723437638978061284), (BitVec.ofNat 64 3730537846789)]) 0 21800)
theorem corp_check_47 : checkCaseB CORP_CASE_47 = true := by decide
theorem corp_runGoodOn_47 : RunGoodOn CORP_CASE_47 (evalFn PROG CORP_CASE_47.fuel (if CORP_CASE_47.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_47) (makeArgs CORP_CASE_47.algTag)) :=
  checkCaseB_sound CORP_CASE_47 corp_check_47
theorem corp_parsed_runGood_47 : RunGoodOn CORP_CASE_47 (evalParsedFromWhole CORP_CASE_47.fuel (if CORP_CASE_47.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_47) (makeArgs CORP_CASE_47.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_47

def CORP_CASE_55 : CaseInput := (CaseInput.mk true 2 [(BitVec.ofNat 64 2)] none 2 [(BitVec.ofNat 64 3)] none 0 20300)
theorem corp_check_55 : checkCaseB CORP_CASE_55 = true := by decide
theorem corp_runGoodOn_55 : RunGoodOn CORP_CASE_55 (evalFn PROG CORP_CASE_55.fuel (if CORP_CASE_55.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_55) (makeArgs CORP_CASE_55.algTag)) :=
  checkCaseB_sound CORP_CASE_55 corp_check_55
theorem corp_parsed_runGood_55 : RunGoodOn CORP_CASE_55 (evalParsedFromWhole CORP_CASE_55.fuel (if CORP_CASE_55.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_55) (makeArgs CORP_CASE_55.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_55

def CORP_CASE_60 : CaseInput := (CaseInput.mk true 193 [(BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 1)]) 193 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 1)] none 1 21200)
theorem corp_check_60 : checkCaseB CORP_CASE_60 = true := by decide
theorem corp_runGoodOn_60 : RunGoodOn CORP_CASE_60 (evalFn PROG CORP_CASE_60.fuel (if CORP_CASE_60.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_60) (makeArgs CORP_CASE_60.algTag)) :=
  checkCaseB_sound CORP_CASE_60 corp_check_60
theorem corp_parsed_runGood_60 : RunGoodOn CORP_CASE_60 (evalParsedFromWhole CORP_CASE_60.fuel (if CORP_CASE_60.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_60) (makeArgs CORP_CASE_60.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_60

def CORP_CASE_65 : CaseInput := (CaseInput.mk true 536 [(BitVec.ofNat 64 3175042446387381633), (BitVec.ofNat 64 81441531618805288), (BitVec.ofNat 64 17870400999292776977), (BitVec.ofNat 64 4757513146147741764), (BitVec.ofNat 64 9300540109475021356), (BitVec.ofNat 64 13943505163480301800), (BitVec.ofNat 64 734196209566123182), (BitVec.ofNat 64 34923697139717248), (BitVec.ofNat 64 4923461)] none 600 [(BitVec.ofNat 64 10597111541730600324), (BitVec.ofNat 64 7498663284606897876), (BitVec.ofNat 64 910884090408501248), (BitVec.ofNat 64 76562720252602528), (BitVec.ofNat 64 5784148491539327884), (BitVec.ofNat 64 9228584337252943960), (BitVec.ofNat 64 255641261914227849), (BitVec.ofNat 64 10021262514823639346), (BitVec.ofNat 64 991082507126442883), (BitVec.ofNat 64 13008902)] none 2 22700)
theorem corp_check_65 : checkCaseB CORP_CASE_65 = true := by decide
theorem corp_runGoodOn_65 : RunGoodOn CORP_CASE_65 (evalFn PROG CORP_CASE_65.fuel (if CORP_CASE_65.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_65) (makeArgs CORP_CASE_65.algTag)) :=
  checkCaseB_sound CORP_CASE_65 corp_check_65
theorem corp_parsed_runGood_65 : RunGoodOn CORP_CASE_65 (evalParsedFromWhole CORP_CASE_65.fuel (if CORP_CASE_65.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_65) (makeArgs CORP_CASE_65.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_65

def CORP_CASE_89 : CaseInput := (CaseInput.mk false 63 [(BitVec.ofNat 64 0)] none 63 [(BitVec.ofNat 64 2635249153387078802)] (some [(BitVec.ofNat 64 5270498306774157604)]) 0 20300)
theorem corp_check_89 : checkCaseB CORP_CASE_89 = true := by decide
theorem corp_runGoodOn_89 : RunGoodOn CORP_CASE_89 (evalFn PROG CORP_CASE_89.fuel (if CORP_CASE_89.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_89) (makeArgs CORP_CASE_89.algTag)) :=
  checkCaseB_sound CORP_CASE_89 corp_check_89
theorem corp_parsed_runGood_89 : RunGoodOn CORP_CASE_89 (evalParsedFromWhole CORP_CASE_89.fuel (if CORP_CASE_89.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_89) (makeArgs CORP_CASE_89.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_89

def CORP_CASE_91 : CaseInput := (CaseInput.mk false 129 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 1)] none 129 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 1)] none 1 20900)
theorem corp_check_91 : checkCaseB CORP_CASE_91 = true := by decide
theorem corp_runGoodOn_91 : RunGoodOn CORP_CASE_91 (evalFn PROG CORP_CASE_91.fuel (if CORP_CASE_91.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_91) (makeArgs CORP_CASE_91.algTag)) :=
  checkCaseB_sound CORP_CASE_91 corp_check_91
theorem corp_parsed_runGood_91 : RunGoodOn CORP_CASE_91 (evalParsedFromWhole CORP_CASE_91.fuel (if CORP_CASE_91.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_91) (makeArgs CORP_CASE_91.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_91

def CORP_CASE_106 : CaseInput := (CaseInput.mk false 1025 [(BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 1)]) 1025 [(BitVec.ofNat 64 12297829382473034410), (BitVec.ofNat 64 12297829382473034410), (BitVec.ofNat 64 12297829382473034410), (BitVec.ofNat 64 12297829382473034410), (BitVec.ofNat 64 12297829382473034410), (BitVec.ofNat 64 12297829382473034410), (BitVec.ofNat 64 12297829382473034410), (BitVec.ofNat 64 12297829382473034410), (BitVec.ofNat 64 12297829382473034410), (BitVec.ofNat 64 12297829382473034410), (BitVec.ofNat 64 12297829382473034410), (BitVec.ofNat 64 12297829382473034410), (BitVec.ofNat 64 12297829382473034410), (BitVec.ofNat 64 12297829382473034410), (BitVec.ofNat 64 12297829382473034410), (BitVec.ofNat 64 12297829382473034410), (BitVec.ofNat 64 0)] none 2 25100)
theorem corp_check_106 : checkCaseB CORP_CASE_106 = true := by decide
theorem corp_runGoodOn_106 : RunGoodOn CORP_CASE_106 (evalFn PROG CORP_CASE_106.fuel (if CORP_CASE_106.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_106) (makeArgs CORP_CASE_106.algTag)) :=
  checkCaseB_sound CORP_CASE_106 corp_check_106
theorem corp_parsed_runGood_106 : RunGoodOn CORP_CASE_106 (evalParsedFromWhole CORP_CASE_106.fuel (if CORP_CASE_106.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_106) (makeArgs CORP_CASE_106.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_106

end MirAlloc
