import MirAllocWholeBridge

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 100000
set_option maxHeartbeats 200000000

namespace MirAlloc

def CORP_CASE_23 : CaseInput := (CaseInput.mk false 2 [(BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 3)]) 2 [(BitVec.ofNat 64 0)] none 0 20300)
theorem corp_check_23 : checkCaseB CORP_CASE_23 = true := by decide
theorem corp_runGoodOn_23 : RunGoodOn CORP_CASE_23 (evalFn PROG CORP_CASE_23.fuel (if CORP_CASE_23.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_23) (makeArgs CORP_CASE_23.algTag)) :=
  checkCaseB_sound CORP_CASE_23 corp_check_23
theorem corp_parsed_runGood_23 : RunGoodOn CORP_CASE_23 (evalParsedFromWhole CORP_CASE_23.fuel (if CORP_CASE_23.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_23) (makeArgs CORP_CASE_23.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_23

def CORP_CASE_29 : CaseInput := (CaseInput.mk false 566 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18014398509481983)] none 567 [(BitVec.ofNat 64 15735640117565219329), (BitVec.ofNat 64 297519145258895683), (BitVec.ofNat 64 11243244255286795105), (BitVec.ofNat 64 8325473759746267758), (BitVec.ofNat 64 432372103144582275), (BitVec.ofNat 64 13835498136423076226), (BitVec.ofNat 64 2307674830079527112), (BitVec.ofNat 64 4726634771477829298), (BitVec.ofNat 64 9014210204061745)] (some [(BitVec.ofNat 64 2309790870439887300), (BitVec.ofNat 64 7064674373265003696), (BitVec.ofNat 64 168797850806076430), (BitVec.ofNat 64 9223697667321800080), (BitVec.ofNat 64 9824642754934800652), (BitVec.ofNat 64 2453935203985673268), (BitVec.ofNat 64 9906059240886023175), (BitVec.ofNat 64 13420868247675732229), (BitVec.ofNat 64 21963887231969480)]) 1 22700)
theorem corp_check_29 : checkCaseB CORP_CASE_29 = true := by decide
theorem corp_runGoodOn_29 : RunGoodOn CORP_CASE_29 (evalFn PROG CORP_CASE_29.fuel (if CORP_CASE_29.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_29) (makeArgs CORP_CASE_29.algTag)) :=
  checkCaseB_sound CORP_CASE_29 corp_check_29
theorem corp_parsed_runGood_29 : RunGoodOn CORP_CASE_29 (evalParsedFromWhole CORP_CASE_29.fuel (if CORP_CASE_29.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_29) (makeArgs CORP_CASE_29.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_29

def CORP_CASE_46 : CaseInput := (CaseInput.mk false 129 [(BitVec.ofNat 64 2), (BitVec.ofNat 64 2), (BitVec.ofNat 64 0)] none 129 [(BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 1)]) 0 20900)
theorem corp_check_46 : checkCaseB CORP_CASE_46 = true := by decide
theorem corp_runGoodOn_46 : RunGoodOn CORP_CASE_46 (evalFn PROG CORP_CASE_46.fuel (if CORP_CASE_46.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_46) (makeArgs CORP_CASE_46.algTag)) :=
  checkCaseB_sound CORP_CASE_46 corp_check_46
theorem corp_parsed_runGood_46 : RunGoodOn CORP_CASE_46 (evalParsedFromWhole CORP_CASE_46.fuel (if CORP_CASE_46.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_46) (makeArgs CORP_CASE_46.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_46

def CORP_CASE_54 : CaseInput := (CaseInput.mk false 123 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 576460752303423487)] none 187 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 576460752303423487)] none 2 20600)
theorem corp_check_54 : checkCaseB CORP_CASE_54 = true := by decide
theorem corp_runGoodOn_54 : RunGoodOn CORP_CASE_54 (evalFn PROG CORP_CASE_54.fuel (if CORP_CASE_54.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_54) (makeArgs CORP_CASE_54.algTag)) :=
  checkCaseB_sound CORP_CASE_54 corp_check_54
theorem corp_parsed_runGood_54 : RunGoodOn CORP_CASE_54 (evalParsedFromWhole CORP_CASE_54.fuel (if CORP_CASE_54.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_54) (makeArgs CORP_CASE_54.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_54

def CORP_CASE_61 : CaseInput := (CaseInput.mk true 3 [(BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 1)]) 3 [(BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 1)]) 1 20300)
theorem corp_check_61 : checkCaseB CORP_CASE_61 = true := by decide
theorem corp_runGoodOn_61 : RunGoodOn CORP_CASE_61 (evalFn PROG CORP_CASE_61.fuel (if CORP_CASE_61.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_61) (makeArgs CORP_CASE_61.algTag)) :=
  checkCaseB_sound CORP_CASE_61 corp_check_61
theorem corp_parsed_runGood_61 : RunGoodOn CORP_CASE_61 (evalParsedFromWhole CORP_CASE_61.fuel (if CORP_CASE_61.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_61) (makeArgs CORP_CASE_61.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_61

def CORP_CASE_68 : CaseInput := (CaseInput.mk false 649 [(BitVec.ofNat 64 16335119213701644368), (BitVec.ofNat 64 6341498350849979540), (BitVec.ofNat 64 9241989385774351493), (BitVec.ofNat 64 4623790131544208262), (BitVec.ofNat 64 5769115935474583078), (BitVec.ofNat 64 5694825536231236067), (BitVec.ofNat 64 7945775552775602240), (BitVec.ofNat 64 7533427302491802120), (BitVec.ofNat 64 85361914335596295), (BitVec.ofNat 64 10466506326279265024), (BitVec.ofNat 64 4)] (some [(BitVec.ofNat 64 361764117197299330), (BitVec.ofNat 64 494939220118602240), (BitVec.ofNat 64 769439457573353760), (BitVec.ofNat 64 13096515126541992968), (BitVec.ofNat 64 10043813947072385225), (BitVec.ofNat 64 11597657517278697988), (BitVec.ofNat 64 9300158815402998582), (BitVec.ofNat 64 9683445360887268630), (BitVec.ofNat 64 12592261413796110512), (BitVec.ofNat 64 2631849654823716095), (BitVec.ofNat 64 9)]) 649 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 511)] none 0 23300)
theorem corp_check_68 : checkCaseB CORP_CASE_68 = true := by decide
theorem corp_runGoodOn_68 : RunGoodOn CORP_CASE_68 (evalFn PROG CORP_CASE_68.fuel (if CORP_CASE_68.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_68) (makeArgs CORP_CASE_68.algTag)) :=
  checkCaseB_sound CORP_CASE_68 corp_check_68
theorem corp_parsed_runGood_68 : RunGoodOn CORP_CASE_68 (evalParsedFromWhole CORP_CASE_68.fuel (if CORP_CASE_68.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_68) (makeArgs CORP_CASE_68.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_68

def CORP_CASE_73 : CaseInput := (CaseInput.mk false 283 [(BitVec.ofNat 64 13148497315508174852), (BitVec.ofNat 64 2326713985908453965), (BitVec.ofNat 64 14775202418119623396), (BitVec.ofNat 64 550891129473859712), (BitVec.ofNat 64 41976929)] none 288 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 4294967295)] none 1 21500)
theorem corp_check_73 : checkCaseB CORP_CASE_73 = true := by decide
theorem corp_runGoodOn_73 : RunGoodOn CORP_CASE_73 (evalFn PROG CORP_CASE_73.fuel (if CORP_CASE_73.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_73) (makeArgs CORP_CASE_73.algTag)) :=
  checkCaseB_sound CORP_CASE_73 corp_check_73
theorem corp_parsed_runGood_73 : RunGoodOn CORP_CASE_73 (evalParsedFromWhole CORP_CASE_73.fuel (if CORP_CASE_73.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_73) (makeArgs CORP_CASE_73.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_73

def CORP_CASE_84 : CaseInput := (CaseInput.mk true 462 [(BitVec.ofNat 64 6025838957655883845), (BitVec.ofNat 64 1899433071286157605), (BitVec.ofNat 64 3467248625134155846), (BitVec.ofNat 64 16312321531392148776), (BitVec.ofNat 64 1881954974404021140), (BitVec.ofNat 64 18163612830992744677), (BitVec.ofNat 64 17008972726413001872), (BitVec.ofNat 64 1834)] none 463 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 32767)] none 1 22400)
theorem corp_check_84 : checkCaseB CORP_CASE_84 = true := by decide
theorem corp_runGoodOn_84 : RunGoodOn CORP_CASE_84 (evalFn PROG CORP_CASE_84.fuel (if CORP_CASE_84.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_84) (makeArgs CORP_CASE_84.algTag)) :=
  checkCaseB_sound CORP_CASE_84 corp_check_84
theorem corp_parsed_runGood_84 : RunGoodOn CORP_CASE_84 (evalParsedFromWhole CORP_CASE_84.fuel (if CORP_CASE_84.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_84) (makeArgs CORP_CASE_84.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_84

def CORP_CASE_118 : CaseInput := (CaseInput.mk true 1 [(BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 1)]) 1 [(BitVec.ofNat 64 0)] none 1 20300)
theorem corp_check_118 : checkCaseB CORP_CASE_118 = true := by decide
theorem corp_runGoodOn_118 : RunGoodOn CORP_CASE_118 (evalFn PROG CORP_CASE_118.fuel (if CORP_CASE_118.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_118) (makeArgs CORP_CASE_118.algTag)) :=
  checkCaseB_sound CORP_CASE_118 corp_check_118
theorem corp_parsed_runGood_118 : RunGoodOn CORP_CASE_118 (evalParsedFromWhole CORP_CASE_118.fuel (if CORP_CASE_118.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_118) (makeArgs CORP_CASE_118.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_118

end MirAlloc
