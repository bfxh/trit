import MirAllocWholeBridge

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 100000
set_option maxHeartbeats 200000000

namespace MirAlloc

def CORP_CASE_0 : CaseInput := (CaseInput.mk false 3 [(BitVec.ofNat 64 7)] none 3 [(BitVec.ofNat 64 7)] none 0 20300)
theorem corp_check_0 : checkCaseB CORP_CASE_0 = true := by decide
theorem corp_runGoodOn_0 : RunGoodOn CORP_CASE_0 (evalFn PROG CORP_CASE_0.fuel (if CORP_CASE_0.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_0) (makeArgs CORP_CASE_0.algTag)) :=
  checkCaseB_sound CORP_CASE_0 corp_check_0
theorem corp_parsed_runGood_0 : RunGoodOn CORP_CASE_0 (evalParsedFromWhole CORP_CASE_0.fuel (if CORP_CASE_0.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_0) (makeArgs CORP_CASE_0.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_0

def CORP_CASE_18 : CaseInput := (CaseInput.mk true 531 [(BitVec.ofNat 64 4852067967900353773), (BitVec.ofNat 64 13848605697644457106), (BitVec.ofNat 64 327257649022241529), (BitVec.ofNat 64 8718968878601666668), (BitVec.ofNat 64 15009949690068998535), (BitVec.ofNat 64 9555877090894696808), (BitVec.ofNat 64 1199057055798022972), (BitVec.ofNat 64 1319366477313017249), (BitVec.ofNat 64 361022)] none 532 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 1048575)] none 1 22700)
theorem corp_check_18 : checkCaseB CORP_CASE_18 = true := by decide
theorem corp_runGoodOn_18 : RunGoodOn CORP_CASE_18 (evalFn PROG CORP_CASE_18.fuel (if CORP_CASE_18.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_18) (makeArgs CORP_CASE_18.algTag)) :=
  checkCaseB_sound CORP_CASE_18 corp_check_18
theorem corp_parsed_runGood_18 : RunGoodOn CORP_CASE_18 (evalParsedFromWhole CORP_CASE_18.fuel (if CORP_CASE_18.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_18) (makeArgs CORP_CASE_18.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_18

def CORP_CASE_20 : CaseInput := (CaseInput.mk true 153 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 33554431)] none 153 [(BitVec.ofNat 64 4867284573402202760), (BitVec.ofNat 64 8541310891613102224), (BitVec.ofNat 64 4260385)] (some [(BitVec.ofNat 64 13263749897533745441), (BitVec.ofNat 64 22836895248112227), (BitVec.ofNat 64 28998088)]) 2 20900)
theorem corp_check_20 : checkCaseB CORP_CASE_20 = true := by decide
theorem corp_runGoodOn_20 : RunGoodOn CORP_CASE_20 (evalFn PROG CORP_CASE_20.fuel (if CORP_CASE_20.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_20) (makeArgs CORP_CASE_20.algTag)) :=
  checkCaseB_sound CORP_CASE_20 corp_check_20
theorem corp_parsed_runGood_20 : RunGoodOn CORP_CASE_20 (evalParsedFromWhole CORP_CASE_20.fuel (if CORP_CASE_20.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_20) (makeArgs CORP_CASE_20.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_20

def CORP_CASE_40 : CaseInput := (CaseInput.mk true 667 [(BitVec.ofNat 64 4751046370817790355), (BitVec.ofNat 64 16393351975764346830), (BitVec.ofNat 64 126382412130436100), (BitVec.ofNat 64 97676769259229728), (BitVec.ofNat 64 5337192968096318222), (BitVec.ofNat 64 14007891288814280717), (BitVec.ofNat 64 8239340618281701442), (BitVec.ofNat 64 2716215835362633), (BitVec.ofNat 64 9799978779531023606), (BitVec.ofNat 64 1253343518003891559), (BitVec.ofNat 64 71316002)] (some [(BitVec.ofNat 64 864695939956867652), (BitVec.ofNat 64 309059698374481937), (BitVec.ofNat 64 7646817882608960378), (BitVec.ofNat 64 16862737322781328796), (BitVec.ofNat 64 589340587755616), (BitVec.ofNat 64 365232564114069746), (BitVec.ofNat 64 73394668972475568), (BitVec.ofNat 64 4922436133100304928), (BitVec.ofNat 64 5180908754533564672), (BitVec.ofNat 64 7644871369213259784), (BitVec.ofNat 64 18696)]) 672 [(BitVec.ofNat 64 1370798999542180904), (BitVec.ofNat 64 2428728999003336768), (BitVec.ofNat 64 18946958384701952), (BitVec.ofNat 64 9568470357091297739), (BitVec.ofNat 64 10809010775148215174), (BitVec.ofNat 64 14720867093557845400), (BitVec.ofNat 64 2792268633747753284), (BitVec.ofNat 64 5480954416098974784), (BitVec.ofNat 64 580443270059028929), (BitVec.ofNat 64 1044996089188714628), (BitVec.ofNat 64 2504591480)] none 1 23300)
theorem corp_check_40 : checkCaseB CORP_CASE_40 = true := by decide
theorem corp_runGoodOn_40 : RunGoodOn CORP_CASE_40 (evalFn PROG CORP_CASE_40.fuel (if CORP_CASE_40.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_40) (makeArgs CORP_CASE_40.algTag)) :=
  checkCaseB_sound CORP_CASE_40 corp_check_40
theorem corp_parsed_runGood_40 : RunGoodOn CORP_CASE_40 (evalParsedFromWhole CORP_CASE_40.fuel (if CORP_CASE_40.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_40) (makeArgs CORP_CASE_40.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_40

def CORP_CASE_41 : CaseInput := (CaseInput.mk true 66 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 3)] none 66 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 3)] none 2 20600)
theorem corp_check_41 : checkCaseB CORP_CASE_41 = true := by decide
theorem corp_runGoodOn_41 : RunGoodOn CORP_CASE_41 (evalFn PROG CORP_CASE_41.fuel (if CORP_CASE_41.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_41) (makeArgs CORP_CASE_41.algTag)) :=
  checkCaseB_sound CORP_CASE_41 corp_check_41
theorem corp_parsed_runGood_41 : RunGoodOn CORP_CASE_41 (evalParsedFromWhole CORP_CASE_41.fuel (if CORP_CASE_41.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_41) (makeArgs CORP_CASE_41.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_41

def CORP_CASE_43 : CaseInput := (CaseInput.mk true 311 [(BitVec.ofNat 64 363077535494934560), (BitVec.ofNat 64 1180627037298397445), (BitVec.ofNat 64 4439591427070333312), (BitVec.ofNat 64 5802926002044209705), (BitVec.ofNat 64 673259885584425)] (some [(BitVec.ofNat 64 15192352813262047128), (BitVec.ofNat 64 11893305019086169736), (BitVec.ofNat 64 9250995103601934882), (BitVec.ofNat 64 18732423663891908), (BitVec.ofNat 64 28150246763499398)]) 312 [(BitVec.ofNat 64 16627659836644987556), (BitVec.ofNat 64 2125736702093957157), (BitVec.ofNat 64 4935965153633051593), (BitVec.ofNat 64 4774273009785507840), (BitVec.ofNat 64 20975867333744272)] none 2 21500)
theorem corp_check_43 : checkCaseB CORP_CASE_43 = true := by decide
theorem corp_runGoodOn_43 : RunGoodOn CORP_CASE_43 (evalFn PROG CORP_CASE_43.fuel (if CORP_CASE_43.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_43) (makeArgs CORP_CASE_43.algTag)) :=
  checkCaseB_sound CORP_CASE_43 corp_check_43
theorem corp_parsed_runGood_43 : RunGoodOn CORP_CASE_43 (evalParsedFromWhole CORP_CASE_43.fuel (if CORP_CASE_43.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_43) (makeArgs CORP_CASE_43.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_43

def CORP_CASE_45 : CaseInput := (CaseInput.mk false 512 [(BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615)]) 512 [(BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0)] none 0 22400)
theorem corp_check_45 : checkCaseB CORP_CASE_45 = true := by decide
theorem corp_runGoodOn_45 : RunGoodOn CORP_CASE_45 (evalFn PROG CORP_CASE_45.fuel (if CORP_CASE_45.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_45) (makeArgs CORP_CASE_45.algTag)) :=
  checkCaseB_sound CORP_CASE_45 corp_check_45
theorem corp_parsed_runGood_45 : RunGoodOn CORP_CASE_45 (evalParsedFromWhole CORP_CASE_45.fuel (if CORP_CASE_45.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_45) (makeArgs CORP_CASE_45.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_45

def CORP_CASE_56 : CaseInput := (CaseInput.mk true 64 [(BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 1190112520884487201)]) 64 [(BitVec.ofNat 64 18446744073709551615)] none 0 20300)
theorem corp_check_56 : checkCaseB CORP_CASE_56 = true := by decide
theorem corp_runGoodOn_56 : RunGoodOn CORP_CASE_56 (evalFn PROG CORP_CASE_56.fuel (if CORP_CASE_56.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_56) (makeArgs CORP_CASE_56.algTag)) :=
  checkCaseB_sound CORP_CASE_56 corp_check_56
theorem corp_parsed_runGood_56 : RunGoodOn CORP_CASE_56 (evalParsedFromWhole CORP_CASE_56.fuel (if CORP_CASE_56.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_56) (makeArgs CORP_CASE_56.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_56

def CORP_CASE_116 : CaseInput := (CaseInput.mk false 1 [(BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 1)]) 1 [(BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 1)]) 2 20300)
theorem corp_check_116 : checkCaseB CORP_CASE_116 = true := by decide
theorem corp_runGoodOn_116 : RunGoodOn CORP_CASE_116 (evalFn PROG CORP_CASE_116.fuel (if CORP_CASE_116.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_116) (makeArgs CORP_CASE_116.algTag)) :=
  checkCaseB_sound CORP_CASE_116 corp_check_116
theorem corp_parsed_runGood_116 : RunGoodOn CORP_CASE_116 (evalParsedFromWhole CORP_CASE_116.fuel (if CORP_CASE_116.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_116) (makeArgs CORP_CASE_116.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_116

end MirAlloc
