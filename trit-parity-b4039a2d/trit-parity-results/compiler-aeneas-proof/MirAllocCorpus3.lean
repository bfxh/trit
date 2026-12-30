import MirAllocWholeBridge

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 100000
set_option maxHeartbeats 200000000

namespace MirAlloc

def CORP_CASE_26 : CaseInput := (CaseInput.mk false 365 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 35184372088831)] none 365 [(BitVec.ofNat 64 4734415936340231083), (BitVec.ofNat 64 2477110087316104008), (BitVec.ofNat 64 5265574447204834369), (BitVec.ofNat 64 5813418248726643362), (BitVec.ofNat 64 36174467683420927), (BitVec.ofNat 64 389224081568)] none 1 21800)
theorem corp_check_26 : checkCaseB CORP_CASE_26 = true := by decide
theorem corp_runGoodOn_26 : RunGoodOn CORP_CASE_26 (evalFn PROG CORP_CASE_26.fuel (if CORP_CASE_26.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_26) (makeArgs CORP_CASE_26.algTag)) :=
  checkCaseB_sound CORP_CASE_26 corp_check_26
theorem corp_parsed_runGood_26 : RunGoodOn CORP_CASE_26 (evalParsedFromWhole CORP_CASE_26.fuel (if CORP_CASE_26.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_26) (makeArgs CORP_CASE_26.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_26

def CORP_CASE_39 : CaseInput := (CaseInput.mk true 37 [(BitVec.ofNat 64 47799468203)] (some [(BitVec.ofNat 64 18765915396)]) 37 [(BitVec.ofNat 64 44629226048)] none 1 20300)
theorem corp_check_39 : checkCaseB CORP_CASE_39 = true := by decide
theorem corp_runGoodOn_39 : RunGoodOn CORP_CASE_39 (evalFn PROG CORP_CASE_39.fuel (if CORP_CASE_39.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_39) (makeArgs CORP_CASE_39.algTag)) :=
  checkCaseB_sound CORP_CASE_39 corp_check_39
theorem corp_parsed_runGood_39 : RunGoodOn CORP_CASE_39 (evalParsedFromWhole CORP_CASE_39.fuel (if CORP_CASE_39.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_39) (makeArgs CORP_CASE_39.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_39

def CORP_CASE_52 : CaseInput := (CaseInput.mk false 255 [(BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0)] none 255 [(BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0)] none 2 21200)
theorem corp_check_52 : checkCaseB CORP_CASE_52 = true := by decide
theorem corp_runGoodOn_52 : RunGoodOn CORP_CASE_52 (evalFn PROG CORP_CASE_52.fuel (if CORP_CASE_52.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_52) (makeArgs CORP_CASE_52.algTag)) :=
  checkCaseB_sound CORP_CASE_52 corp_check_52
theorem corp_parsed_runGood_52 : RunGoodOn CORP_CASE_52 (evalParsedFromWhole CORP_CASE_52.fuel (if CORP_CASE_52.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_52) (makeArgs CORP_CASE_52.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_52

def CORP_CASE_62 : CaseInput := (CaseInput.mk true 561 [(BitVec.ofNat 64 3811180131399054130), (BitVec.ofNat 64 871772259223606870), (BitVec.ofNat 64 12958650291511637521), (BitVec.ofNat 64 2495107115089039365), (BitVec.ofNat 64 10412475044093498156), (BitVec.ofNat 64 594809953325497552), (BitVec.ofNat 64 9237458724282638864), (BitVec.ofNat 64 3795971543706968097), (BitVec.ofNat 64 498147487547592)] none 625 [(BitVec.ofNat 64 16322433769546068675), (BitVec.ofNat 64 5764769153675249709), (BitVec.ofNat 64 9225844462430917726), (BitVec.ofNat 64 6021312761322621592), (BitVec.ofNat 64 5657163342414905800), (BitVec.ofNat 64 4770494043768664142), (BitVec.ofNat 64 14556781896592962208), (BitVec.ofNat 64 10214217985566399055), (BitVec.ofNat 64 8341711131896193170), (BitVec.ofNat 64 28164793553688)] (some [(BitVec.ofNat 64 1732197974929886488), (BitVec.ofNat 64 3311109714364642690), (BitVec.ofNat 64 8860012398544176001), (BitVec.ofNat 64 9236060126703920165), (BitVec.ofNat 64 11548676436648538129), (BitVec.ofNat 64 1549665500970895665), (BitVec.ofNat 64 2722543164876210522), (BitVec.ofNat 64 1156937815014506768), (BitVec.ofNat 64 10100448487945951305), (BitVec.ofNat 64 356663144482915)]) 1 22700)
theorem corp_check_62 : checkCaseB CORP_CASE_62 = true := by decide
theorem corp_runGoodOn_62 : RunGoodOn CORP_CASE_62 (evalFn PROG CORP_CASE_62.fuel (if CORP_CASE_62.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_62) (makeArgs CORP_CASE_62.algTag)) :=
  checkCaseB_sound CORP_CASE_62 corp_check_62
theorem corp_parsed_runGood_62 : RunGoodOn CORP_CASE_62 (evalParsedFromWhole CORP_CASE_62.fuel (if CORP_CASE_62.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_62) (makeArgs CORP_CASE_62.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_62

def CORP_CASE_83 : CaseInput := (CaseInput.mk true 129 [(BitVec.ofNat 64 2), (BitVec.ofNat 64 2), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 1190112520884487201), (BitVec.ofNat 64 2380225041768974400), (BitVec.ofNat 64 0)]) 129 [(BitVec.ofNat 64 2), (BitVec.ofNat 64 2), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 1190112520884487201), (BitVec.ofNat 64 2380225041768974400), (BitVec.ofNat 64 0)]) 1 20900)
theorem corp_check_83 : checkCaseB CORP_CASE_83 = true := by decide
theorem corp_runGoodOn_83 : RunGoodOn CORP_CASE_83 (evalFn PROG CORP_CASE_83.fuel (if CORP_CASE_83.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_83) (makeArgs CORP_CASE_83.algTag)) :=
  checkCaseB_sound CORP_CASE_83 corp_check_83
theorem corp_parsed_runGood_83 : RunGoodOn CORP_CASE_83 (evalParsedFromWhole CORP_CASE_83.fuel (if CORP_CASE_83.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_83) (makeArgs CORP_CASE_83.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_83

def CORP_CASE_85 : CaseInput := (CaseInput.mk true 2 [(BitVec.ofNat 64 3)] none 2 [(BitVec.ofNat 64 3)] none 2 20300)
theorem corp_check_85 : checkCaseB CORP_CASE_85 = true := by decide
theorem corp_runGoodOn_85 : RunGoodOn CORP_CASE_85 (evalFn PROG CORP_CASE_85.fuel (if CORP_CASE_85.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_85) (makeArgs CORP_CASE_85.algTag)) :=
  checkCaseB_sound CORP_CASE_85 corp_check_85
theorem corp_parsed_runGood_85 : RunGoodOn CORP_CASE_85 (evalParsedFromWhole CORP_CASE_85.fuel (if CORP_CASE_85.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_85) (makeArgs CORP_CASE_85.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_85

def CORP_CASE_105 : CaseInput := (CaseInput.mk false 1025 [(BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 0)]) 1025 [(BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 1)] (some [(BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 0)]) 1 25100)
theorem corp_check_105 : checkCaseB CORP_CASE_105 = true := by decide
theorem corp_runGoodOn_105 : RunGoodOn CORP_CASE_105 (evalFn PROG CORP_CASE_105.fuel (if CORP_CASE_105.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_105) (makeArgs CORP_CASE_105.algTag)) :=
  checkCaseB_sound CORP_CASE_105 corp_check_105
theorem corp_parsed_runGood_105 : RunGoodOn CORP_CASE_105 (evalParsedFromWhole CORP_CASE_105.fuel (if CORP_CASE_105.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_105) (makeArgs CORP_CASE_105.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_105

def CORP_CASE_127 : CaseInput := (CaseInput.mk true 1 [(BitVec.ofNat 64 1)] none 0 [] none 2 20300)
theorem corp_check_127 : checkCaseB CORP_CASE_127 = true := by decide
theorem corp_runGoodOn_127 : RunGoodOn CORP_CASE_127 (evalFn PROG CORP_CASE_127.fuel (if CORP_CASE_127.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_127) (makeArgs CORP_CASE_127.algTag)) :=
  checkCaseB_sound CORP_CASE_127 corp_check_127
theorem corp_parsed_runGood_127 : RunGoodOn CORP_CASE_127 (evalParsedFromWhole CORP_CASE_127.fuel (if CORP_CASE_127.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_127) (makeArgs CORP_CASE_127.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_127

end MirAlloc
