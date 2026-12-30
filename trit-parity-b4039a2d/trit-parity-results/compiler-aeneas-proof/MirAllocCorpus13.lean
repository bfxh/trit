import MirAllocWholeBridge

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 100000
set_option maxHeartbeats 200000000

namespace MirAlloc

def CORP_CASE_17 : CaseInput := (CaseInput.mk true 63 [(BitVec.ofNat 64 7144119954579752)] none 63 [(BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 1190112520884487201)]) 1 20300)
theorem corp_check_17 : checkCaseB CORP_CASE_17 = true := by decide
theorem corp_runGoodOn_17 : RunGoodOn CORP_CASE_17 (evalFn PROG CORP_CASE_17.fuel (if CORP_CASE_17.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_17) (makeArgs CORP_CASE_17.algTag)) :=
  checkCaseB_sound CORP_CASE_17 corp_check_17
theorem corp_parsed_runGood_17 : RunGoodOn CORP_CASE_17 (evalParsedFromWhole CORP_CASE_17.fuel (if CORP_CASE_17.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_17) (makeArgs CORP_CASE_17.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_17

def CORP_CASE_22 : CaseInput := (CaseInput.mk false 191 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 9223372036854775807)] none 191 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 9223372036854775807)] none 0 20900)
theorem corp_check_22 : checkCaseB CORP_CASE_22 = true := by decide
theorem corp_runGoodOn_22 : RunGoodOn CORP_CASE_22 (evalFn PROG CORP_CASE_22.fuel (if CORP_CASE_22.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_22) (makeArgs CORP_CASE_22.algTag)) :=
  checkCaseB_sound CORP_CASE_22 corp_check_22
theorem corp_parsed_runGood_22 : RunGoodOn CORP_CASE_22 (evalParsedFromWhole CORP_CASE_22.fuel (if CORP_CASE_22.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_22) (makeArgs CORP_CASE_22.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_22

def CORP_CASE_24 : CaseInput := (CaseInput.mk false 567 [(BitVec.ofNat 64 4622172581330555424), (BitVec.ofNat 64 16482898129111495184), (BitVec.ofNat 64 12977313642376686094), (BitVec.ofNat 64 14490410664181549575), (BitVec.ofNat 64 18055154327454025), (BitVec.ofNat 64 12218268214639014007), (BitVec.ofNat 64 3468933916199485452), (BitVec.ofNat 64 4343167849953626372), (BitVec.ofNat 64 6315904338648145)] (some [(BitVec.ofNat 64 13259309812454313226), (BitVec.ofNat 64 666594598038077542), (BitVec.ofNat 64 90988635377505680), (BitVec.ofNat 64 37885057181955440), (BitVec.ofNat 64 9728569207896935046), (BitVec.ofNat 64 451438068988397312), (BitVec.ofNat 64 10071058227124053619), (BitVec.ofNat 64 9344986888496797282), (BitVec.ofNat 64 9442289731576228)]) 567 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 36028797018963967)] none 0 22700)
theorem corp_check_24 : checkCaseB CORP_CASE_24 = true := by decide
theorem corp_runGoodOn_24 : RunGoodOn CORP_CASE_24 (evalFn PROG CORP_CASE_24.fuel (if CORP_CASE_24.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_24) (makeArgs CORP_CASE_24.algTag)) :=
  checkCaseB_sound CORP_CASE_24 corp_check_24
theorem corp_parsed_runGood_24 : RunGoodOn CORP_CASE_24 (evalParsedFromWhole CORP_CASE_24.fuel (if CORP_CASE_24.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_24) (makeArgs CORP_CASE_24.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_24

def CORP_CASE_44 : CaseInput := (CaseInput.mk false 66 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 3)] none 66 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 3)] none 0 20600)
theorem corp_check_44 : checkCaseB CORP_CASE_44 = true := by decide
theorem corp_runGoodOn_44 : RunGoodOn CORP_CASE_44 (evalFn PROG CORP_CASE_44.fuel (if CORP_CASE_44.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_44) (makeArgs CORP_CASE_44.algTag)) :=
  checkCaseB_sound CORP_CASE_44 corp_check_44
theorem corp_parsed_runGood_44 : RunGoodOn CORP_CASE_44 (evalParsedFromWhole CORP_CASE_44.fuel (if CORP_CASE_44.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_44) (makeArgs CORP_CASE_44.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_44

def CORP_CASE_50 : CaseInput := (CaseInput.mk false 670 [(BitVec.ofNat 64 1564268800258478056), (BitVec.ofNat 64 9282704746880342504), (BitVec.ofNat 64 7210725264515691162), (BitVec.ofNat 64 6199262133665749256), (BitVec.ofNat 64 189191386325849623), (BitVec.ofNat 64 310823202288888832), (BitVec.ofNat 64 18706005313724624), (BitVec.ofNat 64 5012634628222148771), (BitVec.ofNat 64 803649626887979392), (BitVec.ofNat 64 2648830194189746819), (BitVec.ofNat 64 50352658)] none 670 [(BitVec.ofNat 64 11358519187913122833), (BitVec.ofNat 64 11529348173030229347), (BitVec.ofNat 64 1919389439454353576), (BitVec.ofNat 64 3209945399898808324), (BitVec.ofNat 64 196502532515105543), (BitVec.ofNat 64 650858321336350088), (BitVec.ofNat 64 2489540725415215876), (BitVec.ofNat 64 5462973093390188576), (BitVec.ofNat 64 10676918044612759962), (BitVec.ofNat 64 320648727345842222), (BitVec.ofNat 64 2138)] (some [(BitVec.ofNat 64 4778966645200702176), (BitVec.ofNat 64 1127870514655858824), (BitVec.ofNat 64 13854251233378435350), (BitVec.ofNat 64 1310996136602897706), (BitVec.ofNat 64 7277924322653533208), (BitVec.ofNat 64 4945145097917483553), (BitVec.ofNat 64 2090327333209671713), (BitVec.ofNat 64 2307562792535833885), (BitVec.ofNat 64 2954472441138675744), (BitVec.ofNat 64 4795436590644625793), (BitVec.ofNat 64 825243172)]) 1 23300)
theorem corp_check_50 : checkCaseB CORP_CASE_50 = true := by decide
theorem corp_runGoodOn_50 : RunGoodOn CORP_CASE_50 (evalFn PROG CORP_CASE_50.fuel (if CORP_CASE_50.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_50) (makeArgs CORP_CASE_50.algTag)) :=
  checkCaseB_sound CORP_CASE_50 corp_check_50
theorem corp_parsed_runGood_50 : RunGoodOn CORP_CASE_50 (evalParsedFromWhole CORP_CASE_50.fuel (if CORP_CASE_50.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_50) (makeArgs CORP_CASE_50.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_50

def CORP_CASE_53 : CaseInput := (CaseInput.mk false 257 [(BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0), (BitVec.ofNat 64 0)] none 257 [(BitVec.ofNat 64 826874805237927), (BitVec.ofNat 64 2543842409209768068), (BitVec.ofNat 64 6130143707721769005), (BitVec.ofNat 64 11614955341841744593), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 16642217086518838280), (BitVec.ofNat 64 4913462395020531568), (BitVec.ofNat 64 11539631822820382786), (BitVec.ofNat 64 722091207866188838), (BitVec.ofNat 64 1)]) 2 21500)
theorem corp_check_53 : checkCaseB CORP_CASE_53 = true := by decide
theorem corp_runGoodOn_53 : RunGoodOn CORP_CASE_53 (evalFn PROG CORP_CASE_53.fuel (if CORP_CASE_53.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_53) (makeArgs CORP_CASE_53.algTag)) :=
  checkCaseB_sound CORP_CASE_53 corp_check_53
theorem corp_parsed_runGood_53 : RunGoodOn CORP_CASE_53 (evalParsedFromWhole CORP_CASE_53.fuel (if CORP_CASE_53.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_53) (makeArgs CORP_CASE_53.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_53

def CORP_CASE_59 : CaseInput := (CaseInput.mk true 2 [(BitVec.ofNat 64 3)] none 2 [(BitVec.ofNat 64 3)] none 1 20300)
theorem corp_check_59 : checkCaseB CORP_CASE_59 = true := by decide
theorem corp_runGoodOn_59 : RunGoodOn CORP_CASE_59 (evalFn PROG CORP_CASE_59.fuel (if CORP_CASE_59.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_59) (makeArgs CORP_CASE_59.algTag)) :=
  checkCaseB_sound CORP_CASE_59 corp_check_59
theorem corp_parsed_runGood_59 : RunGoodOn CORP_CASE_59 (evalParsedFromWhole CORP_CASE_59.fuel (if CORP_CASE_59.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_59) (makeArgs CORP_CASE_59.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_59

def CORP_CASE_76 : CaseInput := (CaseInput.mk false 484 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 68719476735)] none 548 [(BitVec.ofNat 64 441531022573750656), (BitVec.ofNat 64 2978260446061215745), (BitVec.ofNat 64 828896649924011087), (BitVec.ofNat 64 1891591043497898073), (BitVec.ofNat 64 9262140739578593302), (BitVec.ofNat 64 6935632635095566355), (BitVec.ofNat 64 13794207064577356), (BitVec.ofNat 64 3186510274364580388), (BitVec.ofNat 64 2857416769)] none 2 22400)
theorem corp_check_76 : checkCaseB CORP_CASE_76 = true := by decide
theorem corp_runGoodOn_76 : RunGoodOn CORP_CASE_76 (evalFn PROG CORP_CASE_76.fuel (if CORP_CASE_76.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_76) (makeArgs CORP_CASE_76.algTag)) :=
  checkCaseB_sound CORP_CASE_76 corp_check_76
theorem corp_parsed_runGood_76 : RunGoodOn CORP_CASE_76 (evalParsedFromWhole CORP_CASE_76.fuel (if CORP_CASE_76.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_76) (makeArgs CORP_CASE_76.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_76

def CORP_CASE_117 : CaseInput := (CaseInput.mk true 1 [(BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 1)]) 1 [(BitVec.ofNat 64 1)] none 0 20300)
theorem corp_check_117 : checkCaseB CORP_CASE_117 = true := by decide
theorem corp_runGoodOn_117 : RunGoodOn CORP_CASE_117 (evalFn PROG CORP_CASE_117.fuel (if CORP_CASE_117.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_117) (makeArgs CORP_CASE_117.algTag)) :=
  checkCaseB_sound CORP_CASE_117 corp_check_117
theorem corp_parsed_runGood_117 : RunGoodOn CORP_CASE_117 (evalParsedFromWhole CORP_CASE_117.fuel (if CORP_CASE_117.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_117) (makeArgs CORP_CASE_117.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_117

end MirAlloc
