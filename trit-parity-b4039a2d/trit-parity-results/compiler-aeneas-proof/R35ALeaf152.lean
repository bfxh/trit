import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_2432 : List Nat := [58]
def R35ACA_2432 : (Unit) := (())
theorem R35Ahclosed_2432 : ((sExpectLitM [58] (999984)) (R35ACS_2432 ++ [123])) = some (R35ACA_2432, [123]) := by rfl
theorem hlift_R35A_2432 : ∀ extra : List Nat, ((sExpectLitM [58] (999984)) (R35ACS_2432 ++ 123 :: extra)) = some (R35ACA_2432, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999984)) R35ACS_2432 123 R35ACA_2432 R35Ahclosed_2432

def R35ACS_2433 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 54, 56, 44, 34, 99, 111, 108, 34, 58, 56, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 52, 48, 53, 44, 34, 99, 111, 108, 34, 58, 53, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_2433 : (Unit) := (())
theorem R35Ahclosed_2433 : (cSkipVal 999984 (R35ACS_2433 ++ [44])) = some (R35ACA_2433, [44]) := by rfl
theorem hlift_R35A_2433 : ∀ extra : List Nat, (cSkipVal 999984 (R35ACS_2433 ++ 44 :: extra)) = some (R35ACA_2433, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999984) R35ACS_2433 44 R35ACA_2433 R35Ahclosed_2433

def R35ACS_2434 : List Nat := [44]
def R35ACA_2434 : (Unit) := (())
theorem R35Ahclosed_2434 : ((sExpectLitM [44] (999984)) (R35ACS_2434 ++ [34])) = some (R35ACA_2434, [34]) := by rfl
theorem hlift_R35A_2434 : ∀ extra : List Nat, ((sExpectLitM [44] (999984)) (R35ACS_2434 ++ 34 :: extra)) = some (R35ACA_2434, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999984)) R35ACS_2434 34 R35ACA_2434 R35Ahclosed_2434

def R35ACS_2435 : List Nat := [34, 105, 100, 34]
def R35ACA_2435 : (Unit) := (())
theorem R35Ahclosed_2435 : ((sExpectLitM [34, 105, 100, 34] (999984)) (R35ACS_2435 ++ [58])) = some (R35ACA_2435, [58]) := by rfl
theorem hlift_R35A_2435 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999984)) (R35ACS_2435 ++ 58 :: extra)) = some (R35ACA_2435, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999984)) R35ACS_2435 58 R35ACA_2435 R35Ahclosed_2435

def R35ACS_2436 : List Nat := [58]
def R35ACA_2436 : (Unit) := (())
theorem R35Ahclosed_2436 : ((sExpectLitM [58] (999984)) (R35ACS_2436 ++ [57])) = some (R35ACA_2436, [57]) := by rfl
theorem hlift_R35A_2436 : ∀ extra : List Nat, ((sExpectLitM [58] (999984)) (R35ACS_2436 ++ 57 :: extra)) = some (R35ACA_2436, 57 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999984)) R35ACS_2436 57 R35ACA_2436 R35Ahclosed_2436

def R35ACS_2437 : List Nat := [57, 54, 50]
def R35ACA_2437 : (Nat) := (962)
theorem R35Ahclosed_2437 : (cNat 999984 (R35ACS_2437 ++ [44])) = some (R35ACA_2437, [44]) := by rfl
theorem hlift_R35A_2437 : ∀ extra : List Nat, (cNat 999984 (R35ACS_2437 ++ 44 :: extra)) = some (R35ACA_2437, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999984) R35ACS_2437 44 R35ACA_2437 R35Ahclosed_2437

def R35ACS_2438 : List Nat := [44]
def R35ACA_2438 : (Unit) := (())
theorem R35Ahclosed_2438 : ((sExpectLitM [44] (999984)) (R35ACS_2438 ++ [34])) = some (R35ACA_2438, [34]) := by rfl
theorem hlift_R35A_2438 : ∀ extra : List Nat, ((sExpectLitM [44] (999984)) (R35ACS_2438 ++ 34 :: extra)) = some (R35ACA_2438, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999984)) R35ACS_2438 34 R35ACA_2438 R35Ahclosed_2438

def R35ACS_2439 : List Nat := [34, 107, 105, 110, 100, 34]
def R35ACA_2439 : (Unit) := (())
theorem R35Ahclosed_2439 : ((sExpectLitM [34, 107, 105, 110, 100, 34] (999984)) (R35ACS_2439 ++ [58])) = some (R35ACA_2439, [58]) := by rfl
theorem hlift_R35A_2439 : ∀ extra : List Nat, ((sExpectLitM [34, 107, 105, 110, 100, 34] (999984)) (R35ACS_2439 ++ 58 :: extra)) = some (R35ACA_2439, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 107, 105, 110, 100, 34] (999984)) R35ACS_2439 58 R35ACA_2439 R35Ahclosed_2439

def R35ACS_2440 : List Nat := [58]
def R35ACA_2440 : (Unit) := (())
theorem R35Ahclosed_2440 : ((sExpectLitM [58] (999984)) (R35ACS_2440 ++ [123])) = some (R35ACA_2440, [123]) := by rfl
theorem hlift_R35A_2440 : ∀ extra : List Nat, ((sExpectLitM [58] (999984)) (R35ACS_2440 ++ 123 :: extra)) = some (R35ACA_2440, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999984)) R35ACS_2440 123 R35ACA_2440 R35Ahclosed_2440

def R35ACS_2441 : List Nat := []
def R35ACA_2441 : (Unit) := (())
theorem R35Ahclosed_2441 : ((sSkipWsM (999983)) (R35ACS_2441 ++ [123])) = some (R35ACA_2441, [123]) := by rfl
theorem hlift_R35A_2441 : ∀ extra : List Nat, ((sSkipWsM (999983)) (R35ACS_2441 ++ 123 :: extra)) = some (R35ACA_2441, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999983)) R35ACS_2441 123 R35ACA_2441 R35Ahclosed_2441

def R35ACS_2442 : List Nat := [123]
def R35ACA_2442 : (Unit) := (())
theorem R35Ahclosed_2442 : ((sExpectLitM [123] (999983)) (R35ACS_2442 ++ [34])) = some (R35ACA_2442, [34]) := by rfl
theorem hlift_R35A_2442 : ∀ extra : List Nat, ((sExpectLitM [123] (999983)) (R35ACS_2442 ++ 34 :: extra)) = some (R35ACA_2442, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999983)) R35ACS_2442 34 R35ACA_2442 R35Ahclosed_2442

def R35ACS_2443 : List Nat := [34, 83, 119, 105, 116, 99, 104, 34]
def R35ACA_2443 : (List Nat) := ([83, 119, 105, 116, 99, 104])
theorem R35Ahclosed_2443 : (cStrBytes 999983 (R35ACS_2443 ++ [58])) = some (R35ACA_2443, [58]) := by rfl
theorem hlift_R35A_2443 : ∀ extra : List Nat, (cStrBytes 999983 (R35ACS_2443 ++ 58 :: extra)) = some (R35ACA_2443, 58 :: extra) :=
  SMMono_lift_cons (cStrBytes_SM 999983) R35ACS_2443 58 R35ACA_2443 R35Ahclosed_2443

def R35ACS_2444 : List Nat := [58]
def R35ACA_2444 : (Unit) := (())
theorem R35Ahclosed_2444 : ((sExpectLitM [58] (999983)) (R35ACS_2444 ++ [123])) = some (R35ACA_2444, [123]) := by rfl
theorem hlift_R35A_2444 : ∀ extra : List Nat, ((sExpectLitM [58] (999983)) (R35ACS_2444 ++ 123 :: extra)) = some (R35ACA_2444, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999983)) R35ACS_2444 123 R35ACA_2444 R35Ahclosed_2444

def R35ACS_2445 : List Nat := [123]
def R35ACA_2445 : (Unit) := (())
theorem R35Ahclosed_2445 : ((sExpectLitM [123] (999983)) (R35ACS_2445 ++ [34])) = some (R35ACA_2445, [34]) := by rfl
theorem hlift_R35A_2445 : ∀ extra : List Nat, ((sExpectLitM [123] (999983)) (R35ACS_2445 ++ 34 :: extra)) = some (R35ACA_2445, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999983)) R35ACS_2445 34 R35ACA_2445 R35Ahclosed_2445

def R35ACS_2446 : List Nat := [34, 100, 97, 116, 97, 34]
def R35ACA_2446 : (Unit) := (())
theorem R35Ahclosed_2446 : ((sExpectLitM [34, 100, 97, 116, 97, 34] (999983)) (R35ACS_2446 ++ [58])) = some (R35ACA_2446, [58]) := by rfl
theorem hlift_R35A_2446 : ∀ extra : List Nat, ((sExpectLitM [34, 100, 97, 116, 97, 34] (999983)) (R35ACS_2446 ++ 58 :: extra)) = some (R35ACA_2446, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 100, 97, 116, 97, 34] (999983)) R35ACS_2446 58 R35ACA_2446 R35Ahclosed_2446

def R35ACS_2447 : List Nat := [58]
def R35ACA_2447 : (Unit) := (())
theorem R35Ahclosed_2447 : ((sExpectLitM [58] (999983)) (R35ACS_2447 ++ [123])) = some (R35ACA_2447, [123]) := by rfl
theorem hlift_R35A_2447 : ∀ extra : List Nat, ((sExpectLitM [58] (999983)) (R35ACS_2447 ++ 123 :: extra)) = some (R35ACA_2447, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999983)) R35ACS_2447 123 R35ACA_2447 R35Ahclosed_2447

end MirAlloc
