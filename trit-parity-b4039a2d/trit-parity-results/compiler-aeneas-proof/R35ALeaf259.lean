import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_4144 : List Nat := []
def R35ACA_4144 : (Unit) := (())
theorem R35Ahclosed_4144 : ((sSkipWsM (999988)) (R35ACS_4144 ++ [123])) = some (R35ACA_4144, [123]) := by rfl
theorem hlift_R35A_4144 : ∀ extra : List Nat, ((sSkipWsM (999988)) (R35ACS_4144 ++ 123 :: extra)) = some (R35ACA_4144, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999988)) R35ACS_4144 123 R35ACA_4144 R35Ahclosed_4144

def R35ACS_4145 : List Nat := [123]
def R35ACA_4145 : (Unit) := (())
theorem R35Ahclosed_4145 : ((sExpectLitM [123] (999988)) (R35ACS_4145 ++ [34])) = some (R35ACA_4145, [34]) := by rfl
theorem hlift_R35A_4145 : ∀ extra : List Nat, ((sExpectLitM [123] (999988)) (R35ACS_4145 ++ 34 :: extra)) = some (R35ACA_4145, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999988)) R35ACS_4145 34 R35ACA_4145 R35Ahclosed_4145

def R35ACS_4146 : List Nat := [34, 83, 119, 105, 116, 99, 104, 34]
def R35ACA_4146 : (List Nat) := ([83, 119, 105, 116, 99, 104])
theorem R35Ahclosed_4146 : (cStrBytes 999988 (R35ACS_4146 ++ [58])) = some (R35ACA_4146, [58]) := by rfl
theorem hlift_R35A_4146 : ∀ extra : List Nat, (cStrBytes 999988 (R35ACS_4146 ++ 58 :: extra)) = some (R35ACA_4146, 58 :: extra) :=
  SMMono_lift_cons (cStrBytes_SM 999988) R35ACS_4146 58 R35ACA_4146 R35Ahclosed_4146

def R35ACS_4147 : List Nat := [58]
def R35ACA_4147 : (Unit) := (())
theorem R35Ahclosed_4147 : ((sExpectLitM [58] (999988)) (R35ACS_4147 ++ [123])) = some (R35ACA_4147, [123]) := by rfl
theorem hlift_R35A_4147 : ∀ extra : List Nat, ((sExpectLitM [58] (999988)) (R35ACS_4147 ++ 123 :: extra)) = some (R35ACA_4147, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999988)) R35ACS_4147 123 R35ACA_4147 R35Ahclosed_4147

def R35ACS_4148 : List Nat := [123]
def R35ACA_4148 : (Unit) := (())
theorem R35Ahclosed_4148 : ((sExpectLitM [123] (999988)) (R35ACS_4148 ++ [34])) = some (R35ACA_4148, [34]) := by rfl
theorem hlift_R35A_4148 : ∀ extra : List Nat, ((sExpectLitM [123] (999988)) (R35ACS_4148 ++ 34 :: extra)) = some (R35ACA_4148, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999988)) R35ACS_4148 34 R35ACA_4148 R35Ahclosed_4148

def R35ACS_4149 : List Nat := [34, 100, 97, 116, 97, 34]
def R35ACA_4149 : (Unit) := (())
theorem R35Ahclosed_4149 : ((sExpectLitM [34, 100, 97, 116, 97, 34] (999988)) (R35ACS_4149 ++ [58])) = some (R35ACA_4149, [58]) := by rfl
theorem hlift_R35A_4149 : ∀ extra : List Nat, ((sExpectLitM [34, 100, 97, 116, 97, 34] (999988)) (R35ACS_4149 ++ 58 :: extra)) = some (R35ACA_4149, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 100, 97, 116, 97, 34] (999988)) R35ACS_4149 58 R35ACA_4149 R35Ahclosed_4149

def R35ACS_4150 : List Nat := [58]
def R35ACA_4150 : (Unit) := (())
theorem R35Ahclosed_4150 : ((sExpectLitM [58] (999988)) (R35ACS_4150 ++ [123])) = some (R35ACA_4150, [123]) := by rfl
theorem hlift_R35A_4150 : ∀ extra : List Nat, ((sExpectLitM [58] (999988)) (R35ACS_4150 ++ 123 :: extra)) = some (R35ACA_4150, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999988)) R35ACS_4150 123 R35ACA_4150 R35Ahclosed_4150

def R35ACS_4151 : List Nat := [123]
def R35ACA_4151 : (Unit) := (())
theorem R35Ahclosed_4151 : ((sExpectLitM [123] (999988)) (R35ACS_4151 ++ [34])) = some (R35ACA_4151, [34]) := by rfl
theorem hlift_R35A_4151 : ∀ extra : List Nat, ((sExpectLitM [123] (999988)) (R35ACS_4151 ++ 34 :: extra)) = some (R35ACA_4151, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999988)) R35ACS_4151 34 R35ACA_4151 R35Ahclosed_4151

def R35ACS_4152 : List Nat := [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34]
def R35ACA_4152 : (Unit) := (())
theorem R35Ahclosed_4152 : ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999988)) (R35ACS_4152 ++ [58])) = some (R35ACA_4152, [58]) := by rfl
theorem hlift_R35A_4152 : ∀ extra : List Nat, ((sExpectLitM [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999988)) (R35ACS_4152 ++ 58 :: extra)) = some (R35ACA_4152, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 115, 99, 114, 117, 116, 105, 110, 101, 101, 34] (999988)) R35ACS_4152 58 R35ACA_4152 R35Ahclosed_4152

def R35ACS_4153 : List Nat := [58]
def R35ACA_4153 : (Unit) := (())
theorem R35Ahclosed_4153 : ((sExpectLitM [58] (999988)) (R35ACS_4153 ++ [123])) = some (R35ACA_4153, [123]) := by rfl
theorem hlift_R35A_4153 : ∀ extra : List Nat, ((sExpectLitM [58] (999988)) (R35ACS_4153 ++ 123 :: extra)) = some (R35ACA_4153, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999988)) R35ACS_4153 123 R35ACA_4153 R35Ahclosed_4153

def R35ACS_4154 : List Nat := [123, 34, 86, 97, 108, 117, 101, 34, 58, 123, 34, 77, 111, 118, 101, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 76, 111, 99, 97, 108, 34, 58, 51, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 34, 66, 111, 111, 108, 34, 125, 125, 125, 125, 125]
def R35ACA_4154 : (CScrutinee) := ((CScrutinee.csVal (COperand.coMove (CPlace.mk 3 []))))
theorem R35Ahclosed_4154 : (cScr 999988 (R35ACS_4154 ++ [44])) = some (R35ACA_4154, [44]) := by rfl
theorem hlift_R35A_4154 : ∀ extra : List Nat, (cScr 999988 (R35ACS_4154 ++ 44 :: extra)) = some (R35ACA_4154, 44 :: extra) :=
  SMMono_lift_cons (cScr_SM 999988) R35ACS_4154 44 R35ACA_4154 R35Ahclosed_4154

def R35ACS_4155 : List Nat := [44]
def R35ACA_4155 : (Unit) := (())
theorem R35Ahclosed_4155 : ((sExpectLitM [44] (999988)) (R35ACS_4155 ++ [34])) = some (R35ACA_4155, [34]) := by rfl
theorem hlift_R35A_4155 : ∀ extra : List Nat, ((sExpectLitM [44] (999988)) (R35ACS_4155 ++ 34 :: extra)) = some (R35ACA_4155, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999988)) R35ACS_4155 34 R35ACA_4155 R35Ahclosed_4155

def R35ACS_4156 : List Nat := [34, 98, 114, 97, 110, 99, 104, 101, 115, 34]
def R35ACA_4156 : (Unit) := (())
theorem R35Ahclosed_4156 : ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999988)) (R35ACS_4156 ++ [58])) = some (R35ACA_4156, [58]) := by rfl
theorem hlift_R35A_4156 : ∀ extra : List Nat, ((sExpectLitM [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999988)) (R35ACS_4156 ++ 58 :: extra)) = some (R35ACA_4156, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 98, 114, 97, 110, 99, 104, 101, 115, 34] (999988)) R35ACS_4156 58 R35ACA_4156 R35Ahclosed_4156

def R35ACS_4157 : List Nat := [58]
def R35ACA_4157 : (Unit) := (())
theorem R35Ahclosed_4157 : ((sExpectLitM [58] (999988)) (R35ACS_4157 ++ [91])) = some (R35ACA_4157, [91]) := by rfl
theorem hlift_R35A_4157 : ∀ extra : List Nat, ((sExpectLitM [58] (999988)) (R35ACS_4157 ++ 91 :: extra)) = some (R35ACA_4157, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999988)) R35ACS_4157 91 R35ACA_4157 R35Ahclosed_4157

def R35ACS_4158 : List Nat := [91]
def R35ACA_4158 : (Unit) := (())
theorem R35Ahclosed_4158 : ((sExpectLitM [91] (999988)) (R35ACS_4158 ++ [91])) = some (R35ACA_4158, [91]) := by rfl
theorem hlift_R35A_4158 : ∀ extra : List Nat, ((sExpectLitM [91] (999988)) (R35ACS_4158 ++ 91 :: extra)) = some (R35ACA_4158, 91 :: extra) :=
  SMMono_lift_cons (sLit_Mp [91] (999988)) R35ACS_4158 91 R35ACA_4158 R35Ahclosed_4158

def R35ACS_4159 : List Nat := [91, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 107, 105, 110, 100, 34, 58, 123, 34, 66, 111, 111, 108, 34, 58, 102, 97, 108, 115, 101, 125, 44, 34, 116, 121, 34, 58, 123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 83, 99, 97, 108, 97, 114, 34, 58, 34, 66, 111, 111, 108, 34, 125, 125, 125, 125, 44, 49, 93, 93]
def R35ACA_4159 : (List (CPat × Nat)) := ([(Prod.mk (CPat.cpBool false) 1)])
theorem R35Ahclosed_4159 : (cPatBrListLoop 999988 (true) (([] : List (CPat × Nat))) (R35ACS_4159 ++ [44])) = some (R35ACA_4159, [44]) := by rfl
theorem hlift_R35A_4159 : ∀ extra : List Nat, (cPatBrListLoop 999988 (true) (([] : List (CPat × Nat))) (R35ACS_4159 ++ 44 :: extra)) = some (R35ACA_4159, 44 :: extra) :=
  SMMono_lift_cons (cPatBrListLoop_SM 999988 (true) (([] : List (CPat × Nat)))) R35ACS_4159 44 R35ACA_4159 R35Ahclosed_4159

end MirAlloc
