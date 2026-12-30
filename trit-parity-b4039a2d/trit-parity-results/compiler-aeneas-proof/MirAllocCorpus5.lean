import MirAllocWholeBridge

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxRecDepth 100000
set_option maxHeartbeats 200000000

namespace MirAlloc

def CORP_CASE_4 : CaseInput := (CaseInput.mk false 128 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615)] none 128 [(BitVec.ofNat 64 18446744073709551615), (BitVec.ofNat 64 18446744073709551615)] none 1 20600)
theorem corp_check_4 : checkCaseB CORP_CASE_4 = true := by decide
theorem corp_runGoodOn_4 : RunGoodOn CORP_CASE_4 (evalFn PROG CORP_CASE_4.fuel (if CORP_CASE_4.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_4) (makeArgs CORP_CASE_4.algTag)) :=
  checkCaseB_sound CORP_CASE_4 corp_check_4
theorem corp_parsed_runGood_4 : RunGoodOn CORP_CASE_4 (evalParsedFromWhole CORP_CASE_4.fuel (if CORP_CASE_4.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_4) (makeArgs CORP_CASE_4.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_4

def CORP_CASE_69 : CaseInput := (CaseInput.mk false 118 [(BitVec.ofNat 64 12754985802561655873), (BitVec.ofNat 64 12191456375341264)] (some [(BitVec.ofNat 64 343441393689641734), (BitVec.ofNat 64 1174597743647755)]) 182 [(BitVec.ofNat 64 1444688125780575437), (BitVec.ofNat 64 452630180578473986), (BitVec.ofNat 64 5125974854503238)] none 0 20600)
theorem corp_check_69 : checkCaseB CORP_CASE_69 = true := by decide
theorem corp_runGoodOn_69 : RunGoodOn CORP_CASE_69 (evalFn PROG CORP_CASE_69.fuel (if CORP_CASE_69.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_69) (makeArgs CORP_CASE_69.algTag)) :=
  checkCaseB_sound CORP_CASE_69 corp_check_69
theorem corp_parsed_runGood_69 : RunGoodOn CORP_CASE_69 (evalParsedFromWhole CORP_CASE_69.fuel (if CORP_CASE_69.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_69) (makeArgs CORP_CASE_69.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_69

def CORP_CASE_75 : CaseInput := (CaseInput.mk false 513 [(BitVec.ofNat 64 10696207702982013473), (BitVec.ofNat 64 9831415370804756812), (BitVec.ofNat 64 1734976920373730777), (BitVec.ofNat 64 4686085160561598896), (BitVec.ofNat 64 5440782401003946962), (BitVec.ofNat 64 20439993194940210), (BitVec.ofNat 64 8179247347480958019), (BitVec.ofNat 64 613923527296294953), (BitVec.ofNat 64 1)] (some [(BitVec.ofNat 64 6955570497231078874), (BitVec.ofNat 64 504684934440784433), (BitVec.ofNat 64 4777219342000218656), (BitVec.ofNat 64 3798645630088711176), (BitVec.ofNat 64 3758835773738337313), (BitVec.ofNat 64 10130040110090506380), (BitVec.ofNat 64 10257256320932725544), (BitVec.ofNat 64 12846518489313610576), (BitVec.ofNat 64 0)]) 513 [(BitVec.ofNat 64 17060295267523766480), (BitVec.ofNat 64 585468436410307141), (BitVec.ofNat 64 5548576976484735158), (BitVec.ofNat 64 180265174488337501), (BitVec.ofNat 64 3464839393770090580), (BitVec.ofNat 64 207174963701294097), (BitVec.ofNat 64 15618659430929309832), (BitVec.ofNat 64 9716524953516517489), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 151158192197572396), (BitVec.ofNat 64 9387415353761934634), (BitVec.ofNat 64 3465355674294558720), (BitVec.ofNat 64 15085811661835469218), (BitVec.ofNat 64 5062655404988434857), (BitVec.ofNat 64 8647284521675837924), (BitVec.ofNat 64 2819913013809910823), (BitVec.ofNat 64 4108400002534539274), (BitVec.ofNat 64 1)]) 2 22700)
theorem corp_check_75 : checkCaseB CORP_CASE_75 = true := by decide
theorem corp_runGoodOn_75 : RunGoodOn CORP_CASE_75 (evalFn PROG CORP_CASE_75.fuel (if CORP_CASE_75.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_75) (makeArgs CORP_CASE_75.algTag)) :=
  checkCaseB_sound CORP_CASE_75 corp_check_75
theorem corp_parsed_runGood_75 : RunGoodOn CORP_CASE_75 (evalParsedFromWhole CORP_CASE_75.fuel (if CORP_CASE_75.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_75) (makeArgs CORP_CASE_75.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_75

def CORP_CASE_79 : CaseInput := (CaseInput.mk true 370 [(BitVec.ofNat 64 5496047586672443447), (BitVec.ofNat 64 9300008281605934577), (BitVec.ofNat 64 353040541870838005), (BitVec.ofNat 64 4689771207169485826), (BitVec.ofNat 64 2459915864840491944), (BitVec.ofNat 64 9967881324861)] (some [(BitVec.ofNat 64 2380747326141953472), (BitVec.ofNat 64 1190562345704456204), (BitVec.ofNat 64 2382890355165626626), (BitVec.ofNat 64 1883231984147681716), (BitVec.ofNat 64 10995561580272323590), (BitVec.ofNat 64 500054643789952)]) 370 [(BitVec.ofNat 64 4098706671700995722), (BitVec.ofNat 64 14717200776602824081), (BitVec.ofNat 64 5841806803884639908), (BitVec.ofNat 64 312029253981507588), (BitVec.ofNat 64 10467234433863002626), (BitVec.ofNat 64 686920501855095)] none 0 21800)
theorem corp_check_79 : checkCaseB CORP_CASE_79 = true := by decide
theorem corp_runGoodOn_79 : RunGoodOn CORP_CASE_79 (evalFn PROG CORP_CASE_79.fuel (if CORP_CASE_79.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_79) (makeArgs CORP_CASE_79.algTag)) :=
  checkCaseB_sound CORP_CASE_79 corp_check_79
theorem corp_parsed_runGood_79 : RunGoodOn CORP_CASE_79 (evalParsedFromWhole CORP_CASE_79.fuel (if CORP_CASE_79.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_79) (makeArgs CORP_CASE_79.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_79

def CORP_CASE_86 : CaseInput := (CaseInput.mk true 255 [(BitVec.ofNat 64 1227591590243479824), (BitVec.ofNat 64 2655371474960187776), (BitVec.ofNat 64 15043156393077244036), (BitVec.ofNat 64 2459003952785523462)] (some [(BitVec.ofNat 64 2622418399489624066), (BitVec.ofNat 64 6485184709226823738), (BitVec.ofNat 64 2385747706098986761), (BitVec.ofNat 64 61880575159479392)]) 255 [(BitVec.ofNat 64 17467008863973737537), (BitVec.ofNat 64 4665847497900954645), (BitVec.ofNat 64 5775877990654680208), (BitVec.ofNat 64 231075565430907039)] (some [(BitVec.ofNat 64 578767057335507774), (BitVec.ofNat 64 720593961180605376), (BitVec.ofNat 64 10143145951313978187), (BitVec.ofNat 64 6073667692986095168)]) 2 21200)
theorem corp_check_86 : checkCaseB CORP_CASE_86 = true := by decide
theorem corp_runGoodOn_86 : RunGoodOn CORP_CASE_86 (evalFn PROG CORP_CASE_86.fuel (if CORP_CASE_86.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_86) (makeArgs CORP_CASE_86.algTag)) :=
  checkCaseB_sound CORP_CASE_86 corp_check_86
theorem corp_parsed_runGood_86 : RunGoodOn CORP_CASE_86 (evalParsedFromWhole CORP_CASE_86.fuel (if CORP_CASE_86.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_86) (makeArgs CORP_CASE_86.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_86

def CORP_CASE_93 : CaseInput := (CaseInput.mk false 1 [(BitVec.ofNat 64 0)] none 1 [(BitVec.ofNat 64 0)] none 2 20300)
theorem corp_check_93 : checkCaseB CORP_CASE_93 = true := by decide
theorem corp_runGoodOn_93 : RunGoodOn CORP_CASE_93 (evalFn PROG CORP_CASE_93.fuel (if CORP_CASE_93.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_93) (makeArgs CORP_CASE_93.algTag)) :=
  checkCaseB_sound CORP_CASE_93 corp_check_93
theorem corp_parsed_runGood_93 : RunGoodOn CORP_CASE_93 (evalParsedFromWhole CORP_CASE_93.fuel (if CORP_CASE_93.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_93) (makeArgs CORP_CASE_93.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_93

def CORP_CASE_107 : CaseInput := (CaseInput.mk true 1025 [(BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 1)] (some [(BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 0)]) 1025 [(BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 0)] (some [(BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 5270498306774157604), (BitVec.ofNat 64 2635249153387078802), (BitVec.ofNat 64 10540996613548315209), (BitVec.ofNat 64 0)]) 0 25100)
theorem corp_check_107 : checkCaseB CORP_CASE_107 = true := by decide
theorem corp_runGoodOn_107 : RunGoodOn CORP_CASE_107 (evalFn PROG CORP_CASE_107.fuel (if CORP_CASE_107.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_107) (makeArgs CORP_CASE_107.algTag)) :=
  checkCaseB_sound CORP_CASE_107 corp_check_107
theorem corp_parsed_runGood_107 : RunGoodOn CORP_CASE_107 (evalParsedFromWhole CORP_CASE_107.fuel (if CORP_CASE_107.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_107) (makeArgs CORP_CASE_107.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_107

def CORP_CASE_124 : CaseInput := (CaseInput.mk false 0 [] none 0 [] none 0 20000)
theorem corp_check_124 : checkCaseB CORP_CASE_124 = true := by decide
theorem corp_runGoodOn_124 : RunGoodOn CORP_CASE_124 (evalFn PROG CORP_CASE_124.fuel (if CORP_CASE_124.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_124) (makeArgs CORP_CASE_124.algTag)) :=
  checkCaseB_sound CORP_CASE_124 corp_check_124
theorem corp_parsed_runGood_124 : RunGoodOn CORP_CASE_124 (evalParsedFromWhole CORP_CASE_124.fuel (if CORP_CASE_124.isOr then FID_OR else FID_AND) (s0Of CORP_CASE_124) (makeArgs CORP_CASE_124.algTag)) := by
  rw [evalParsedFromWhole_eq]
  exact corp_runGoodOn_124

end MirAlloc
