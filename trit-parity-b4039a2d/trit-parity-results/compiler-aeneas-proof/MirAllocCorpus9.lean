import MirAllocWholeBridge

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 100000
set_option maxHeartbeats 200000000

namespace MirAlloc

def CORP_CASE_2 : CaseInput := (CaseInput.mk false 651 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 2047)] none 651 [(BitVec.ofNat 64 2612404511981530496), (BitVec.ofNat 64 635512532624769032), (BitVec.ofNat 64 11605921414045304168), (BitVec.ofNat 64 9840401306690522152), (BitVec.ofNat 64 9486639457586824066), (BitVec.ofNat 64 74738826702078160), (BitVec.ofNat 64 12343365924626467232), (BitVec.ofNat 64 12685801259974886416), (BitVec.ofNat 64 4927194728746254375), (BitVec.ofNat 64 10665163292385740293), (BitVec.ofNat 64 6)] (some [(BitVec.ofNat 64 828894655075881512), (BitVec.ofNat 64 2739332829141093894), (BitVec.ofNat 64 2066116489289818756), (BitVec.ofNat 64 74903267592663830), (BitVec.ofNat 64 2889236217495552000), (BitVec.ofNat 64 14843918440558889504), (BitVec.ofNat 64 4620838448266900490), (BitVec.ofNat 64 5391398796750491811), (BitVec.ofNat 64 10991883808153851456), (BitVec.ofNat 64 277000256804493418), (BitVec.ofNat 64 1137)]) 0 23300)
theorem corp_check_2 : checkCaseB CORP_CASE_2 = true := by decide
theorem corp_runGoodOn_2 : RunGoodOn CORP_CASE_2 (evalFn PROG CORP_CASE_2.fuel (if CORP_CASE_2.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_2) (makeArgs CORP_CASE_2.algTag)) :=
  checkCaseB_sound CORP_CASE_2 corp_check_2
theorem corp_parsed_runGood_2 : RunGoodOn CORP_CASE_2 (evalParsedFromWhole CORP_CASE_2.fuel (if CORP_CASE_2.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_2) (makeArgs CORP_CASE_2.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_2

def CORP_CASE_8 : CaseInput := (CaseInput.mk false 257 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 1)] none 257 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 1)] none 2 21500)
theorem corp_check_8 : checkCaseB CORP_CASE_8 = true := by decide
theorem corp_runGoodOn_8 : RunGoodOn CORP_CASE_8 (evalFn PROG CORP_CASE_8.fuel (if CORP_CASE_8.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_8) (makeArgs CORP_CASE_8.algTag)) :=
  checkCaseB_sound CORP_CASE_8 corp_check_8
theorem corp_parsed_runGood_8 : RunGoodOn CORP_CASE_8 (evalParsedFromWhole CORP_CASE_8.fuel (if CORP_CASE_8.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_8) (makeArgs CORP_CASE_8.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_8

def CORP_CASE_11 : CaseInput := (CaseInput.mk true 192 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615)] none 192 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615)] none 0 20900)
theorem corp_check_11 : checkCaseB CORP_CASE_11 = true := by decide
theorem corp_runGoodOn_11 : RunGoodOn CORP_CASE_11 (evalFn PROG CORP_CASE_11.fuel (if CORP_CASE_11.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_11) (makeArgs CORP_CASE_11.algTag)) :=
  checkCaseB_sound CORP_CASE_11 corp_check_11
theorem corp_parsed_runGood_11 : RunGoodOn CORP_CASE_11 (evalParsedFromWhole CORP_CASE_11.fuel (if CORP_CASE_11.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_11) (makeArgs CORP_CASE_11.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_11

def CORP_CASE_19 : CaseInput := (CaseInput.mk true 65 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 1)] none 65 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 1)] none 2 20600)
theorem corp_check_19 : checkCaseB CORP_CASE_19 = true := by decide
theorem corp_runGoodOn_19 : RunGoodOn CORP_CASE_19 (evalFn PROG CORP_CASE_19.fuel (if CORP_CASE_19.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_19) (makeArgs CORP_CASE_19.algTag)) :=
  checkCaseB_sound CORP_CASE_19 corp_check_19
theorem corp_parsed_runGood_19 : RunGoodOn CORP_CASE_19 (evalParsedFromWhole CORP_CASE_19.fuel (if CORP_CASE_19.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_19) (makeArgs CORP_CASE_19.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_19

def CORP_CASE_58 : CaseInput := (CaseInput.mk true 437 [(BitVec.ofNat 64 6134486009044390177), (BitVec.ofNat 64 2894477660587242786), (BitVec.ofNat 64 9571978813518910332), (BitVec.ofNat 64 1612326077010641024), (BitVec.ofNat 64 3629247830615298243), (BitVec.ofNat 64 1859425077957005362), (BitVec.ofNat 64 273077932197070)] none 501 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 9007199254740991)] none 0 22100)
theorem corp_check_58 : checkCaseB CORP_CASE_58 = true := by decide
theorem corp_runGoodOn_58 : RunGoodOn CORP_CASE_58 (evalFn PROG CORP_CASE_58.fuel (if CORP_CASE_58.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_58) (makeArgs CORP_CASE_58.algTag)) :=
  checkCaseB_sound CORP_CASE_58 corp_check_58
theorem corp_parsed_runGood_58 : RunGoodOn CORP_CASE_58 (evalParsedFromWhole CORP_CASE_58.fuel (if CORP_CASE_58.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_58) (makeArgs CORP_CASE_58.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_58

def CORP_CASE_95 : CaseInput := (CaseInput.mk true 127 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 9223372036854775807)] none 127 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 9223372036854775807)] none 0 20600)
theorem corp_check_95 : checkCaseB CORP_CASE_95 = true := by decide
theorem corp_runGoodOn_95 : RunGoodOn CORP_CASE_95 (evalFn PROG CORP_CASE_95.fuel (if CORP_CASE_95.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_95) (makeArgs CORP_CASE_95.algTag)) :=
  checkCaseB_sound CORP_CASE_95 corp_check_95
theorem corp_parsed_runGood_95 : RunGoodOn CORP_CASE_95 (evalParsedFromWhole CORP_CASE_95.fuel (if CORP_CASE_95.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_95) (makeArgs CORP_CASE_95.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_95

def CORP_CASE_101 : CaseInput := (CaseInput.mk true 632 [(BitVec.ofNat 64 14434331655244090888), (BitVec.ofNat 64 4611899882066940036), (BitVec.ofNat 64 15011060732551811206), (BitVec.ofNat 64 9834023220804086247), (BitVec.ofNat 64 11534366082345675266), (BitVec.ofNat 64 4617392031207604256), (BitVec.ofNat 64 7084277767667287572), (BitVec.ofNat 64 3177595210442752779), (BitVec.ofNat 64 5208756065283408561), (BitVec.ofNat 64 45317823878464520)] none 632 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 72057594037927935)] none 2 23000)
theorem corp_check_101 : checkCaseB CORP_CASE_101 = true := by decide
theorem corp_runGoodOn_101 : RunGoodOn CORP_CASE_101 (evalFn PROG CORP_CASE_101.fuel (if CORP_CASE_101.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_101) (makeArgs CORP_CASE_101.algTag)) :=
  checkCaseB_sound CORP_CASE_101 corp_check_101
theorem corp_parsed_runGood_101 : RunGoodOn CORP_CASE_101 (evalParsedFromWhole CORP_CASE_101.fuel (if CORP_CASE_101.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_101) (makeArgs CORP_CASE_101.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_101

def CORP_CASE_113 : CaseInput := (CaseInput.mk true 64 [(BitVec.ofNat 64 18446744073709551615)] none 63 [(BitVec.ofNat 64 3074457345618258602)] none 1 20300)
theorem corp_check_113 : checkCaseB CORP_CASE_113 = true := by decide
theorem corp_runGoodOn_113 : RunGoodOn CORP_CASE_113 (evalFn PROG CORP_CASE_113.fuel (if CORP_CASE_113.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_113) (makeArgs CORP_CASE_113.algTag)) :=
  checkCaseB_sound CORP_CASE_113 corp_check_113
theorem corp_parsed_runGood_113 : RunGoodOn CORP_CASE_113 (evalParsedFromWhole CORP_CASE_113.fuel (if CORP_CASE_113.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_113) (makeArgs CORP_CASE_113.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_113

end MirAlloc
