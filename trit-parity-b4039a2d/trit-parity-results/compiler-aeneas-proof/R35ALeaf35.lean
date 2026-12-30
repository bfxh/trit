import MirCharonSRunExtra

set_option linter.unusedVariables false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

def R35ACS_560 : List Nat := [123, 34, 85, 110, 116, 97, 103, 103, 101, 100, 34, 58, 123, 34, 100, 97, 116, 97, 34, 58, 123, 34, 102, 105, 108, 101, 95, 105, 100, 34, 58, 57, 44, 34, 98, 101, 103, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 57, 44, 34, 99, 111, 108, 34, 58, 50, 54, 125, 44, 34, 101, 110, 100, 34, 58, 123, 34, 108, 105, 110, 101, 34, 58, 51, 50, 57, 44, 34, 99, 111, 108, 34, 58, 55, 55, 125, 125, 44, 34, 103, 101, 110, 101, 114, 97, 116, 101, 100, 95, 102, 114, 111, 109, 95, 115, 112, 97, 110, 34, 58, 110, 117, 108, 108, 125, 125]
def R35ACA_560 : (Unit) := (())
theorem R35Ahclosed_560 : (cSkipVal 999968 (R35ACS_560 ++ [44])) = some (R35ACA_560, [44]) := by rfl
theorem hlift_R35A_560 : ∀ extra : List Nat, (cSkipVal 999968 (R35ACS_560 ++ 44 :: extra)) = some (R35ACA_560, 44 :: extra) :=
  SMMono_lift_cons (cSkipVal_SM 999968) R35ACS_560 44 R35ACA_560 R35Ahclosed_560

def R35ACS_561 : List Nat := [44]
def R35ACA_561 : (Unit) := (())
theorem R35Ahclosed_561 : ((sExpectLitM [44] (999968)) (R35ACS_561 ++ [34])) = some (R35ACA_561, [34]) := by rfl
theorem hlift_R35A_561 : ∀ extra : List Nat, ((sExpectLitM [44] (999968)) (R35ACS_561 ++ 34 :: extra)) = some (R35ACA_561, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999968)) R35ACS_561 34 R35ACA_561 R35Ahclosed_561

def R35ACS_562 : List Nat := [34, 105, 100, 34]
def R35ACA_562 : (Unit) := (())
theorem R35Ahclosed_562 : ((sExpectLitM [34, 105, 100, 34] (999968)) (R35ACS_562 ++ [58])) = some (R35ACA_562, [58]) := by rfl
theorem hlift_R35A_562 : ∀ extra : List Nat, ((sExpectLitM [34, 105, 100, 34] (999968)) (R35ACS_562 ++ 58 :: extra)) = some (R35ACA_562, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 105, 100, 34] (999968)) R35ACS_562 58 R35ACA_562 R35Ahclosed_562

def R35ACS_563 : List Nat := [58]
def R35ACA_563 : (Unit) := (())
theorem R35Ahclosed_563 : ((sExpectLitM [58] (999968)) (R35ACS_563 ++ [49])) = some (R35ACA_563, [49]) := by rfl
theorem hlift_R35A_563 : ∀ extra : List Nat, ((sExpectLitM [58] (999968)) (R35ACS_563 ++ 49 :: extra)) = some (R35ACA_563, 49 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999968)) R35ACS_563 49 R35ACA_563 R35Ahclosed_563

def R35ACS_564 : List Nat := [49, 50, 55]
def R35ACA_564 : (Nat) := (127)
theorem R35Ahclosed_564 : (cNat 999968 (R35ACS_564 ++ [44])) = some (R35ACA_564, [44]) := by rfl
theorem hlift_R35A_564 : ∀ extra : List Nat, (cNat 999968 (R35ACS_564 ++ 44 :: extra)) = some (R35ACA_564, 44 :: extra) :=
  SMMono_lift_cons (cNat_SM 999968) R35ACS_564 44 R35ACA_564 R35Ahclosed_564

def R35ACS_565 : List Nat := [44]
def R35ACA_565 : (Unit) := (())
theorem R35Ahclosed_565 : ((sExpectLitM [44] (999968)) (R35ACS_565 ++ [34])) = some (R35ACA_565, [34]) := by rfl
theorem hlift_R35A_565 : ∀ extra : List Nat, ((sExpectLitM [44] (999968)) (R35ACS_565 ++ 34 :: extra)) = some (R35ACA_565, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [44] (999968)) R35ACS_565 34 R35ACA_565 R35Ahclosed_565

def R35ACS_566 : List Nat := [34, 107, 105, 110, 100, 34]
def R35ACA_566 : (Unit) := (())
theorem R35Ahclosed_566 : ((sExpectLitM [34, 107, 105, 110, 100, 34] (999968)) (R35ACS_566 ++ [58])) = some (R35ACA_566, [58]) := by rfl
theorem hlift_R35A_566 : ∀ extra : List Nat, ((sExpectLitM [34, 107, 105, 110, 100, 34] (999968)) (R35ACS_566 ++ 58 :: extra)) = some (R35ACA_566, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 107, 105, 110, 100, 34] (999968)) R35ACS_566 58 R35ACA_566 R35Ahclosed_566

def R35ACS_567 : List Nat := [58]
def R35ACA_567 : (Unit) := (())
theorem R35Ahclosed_567 : ((sExpectLitM [58] (999968)) (R35ACS_567 ++ [123])) = some (R35ACA_567, [123]) := by rfl
theorem hlift_R35A_567 : ∀ extra : List Nat, ((sExpectLitM [58] (999968)) (R35ACS_567 ++ 123 :: extra)) = some (R35ACA_567, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999968)) R35ACS_567 123 R35ACA_567 R35Ahclosed_567

def R35ACS_568 : List Nat := []
def R35ACA_568 : (Unit) := (())
theorem R35Ahclosed_568 : ((sSkipWsM (999967)) (R35ACS_568 ++ [123])) = some (R35ACA_568, [123]) := by rfl
theorem hlift_R35A_568 : ∀ extra : List Nat, ((sSkipWsM (999967)) (R35ACS_568 ++ 123 :: extra)) = some (R35ACA_568, 123 :: extra) :=
  SMMono_lift_cons (sSkipWs_Mp (999967)) R35ACS_568 123 R35ACA_568 R35Ahclosed_568

def R35ACS_569 : List Nat := [123]
def R35ACA_569 : (Unit) := (())
theorem R35Ahclosed_569 : ((sExpectLitM [123] (999967)) (R35ACS_569 ++ [34])) = some (R35ACA_569, [34]) := by rfl
theorem hlift_R35A_569 : ∀ extra : List Nat, ((sExpectLitM [123] (999967)) (R35ACS_569 ++ 34 :: extra)) = some (R35ACA_569, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999967)) R35ACS_569 34 R35ACA_569 R35Ahclosed_569

def R35ACS_570 : List Nat := [34, 83, 119, 105, 116, 99, 104, 34]
def R35ACA_570 : (List Nat) := ([83, 119, 105, 116, 99, 104])
theorem R35Ahclosed_570 : (cStrBytes 999967 (R35ACS_570 ++ [58])) = some (R35ACA_570, [58]) := by rfl
theorem hlift_R35A_570 : ∀ extra : List Nat, (cStrBytes 999967 (R35ACS_570 ++ 58 :: extra)) = some (R35ACA_570, 58 :: extra) :=
  SMMono_lift_cons (cStrBytes_SM 999967) R35ACS_570 58 R35ACA_570 R35Ahclosed_570

def R35ACS_571 : List Nat := [58]
def R35ACA_571 : (Unit) := (())
theorem R35Ahclosed_571 : ((sExpectLitM [58] (999967)) (R35ACS_571 ++ [123])) = some (R35ACA_571, [123]) := by rfl
theorem hlift_R35A_571 : ∀ extra : List Nat, ((sExpectLitM [58] (999967)) (R35ACS_571 ++ 123 :: extra)) = some (R35ACA_571, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999967)) R35ACS_571 123 R35ACA_571 R35Ahclosed_571

def R35ACS_572 : List Nat := [123]
def R35ACA_572 : (Unit) := (())
theorem R35Ahclosed_572 : ((sExpectLitM [123] (999967)) (R35ACS_572 ++ [34])) = some (R35ACA_572, [34]) := by rfl
theorem hlift_R35A_572 : ∀ extra : List Nat, ((sExpectLitM [123] (999967)) (R35ACS_572 ++ 34 :: extra)) = some (R35ACA_572, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999967)) R35ACS_572 34 R35ACA_572 R35Ahclosed_572

def R35ACS_573 : List Nat := [34, 100, 97, 116, 97, 34]
def R35ACA_573 : (Unit) := (())
theorem R35Ahclosed_573 : ((sExpectLitM [34, 100, 97, 116, 97, 34] (999967)) (R35ACS_573 ++ [58])) = some (R35ACA_573, [58]) := by rfl
theorem hlift_R35A_573 : ∀ extra : List Nat, ((sExpectLitM [34, 100, 97, 116, 97, 34] (999967)) (R35ACS_573 ++ 58 :: extra)) = some (R35ACA_573, 58 :: extra) :=
  SMMono_lift_cons (sLit_Mp [34, 100, 97, 116, 97, 34] (999967)) R35ACS_573 58 R35ACA_573 R35Ahclosed_573

def R35ACS_574 : List Nat := [58]
def R35ACA_574 : (Unit) := (())
theorem R35Ahclosed_574 : ((sExpectLitM [58] (999967)) (R35ACS_574 ++ [123])) = some (R35ACA_574, [123]) := by rfl
theorem hlift_R35A_574 : ∀ extra : List Nat, ((sExpectLitM [58] (999967)) (R35ACS_574 ++ 123 :: extra)) = some (R35ACA_574, 123 :: extra) :=
  SMMono_lift_cons (sLit_Mp [58] (999967)) R35ACS_574 123 R35ACA_574 R35Ahclosed_574

def R35ACS_575 : List Nat := [123]
def R35ACA_575 : (Unit) := (())
theorem R35Ahclosed_575 : ((sExpectLitM [123] (999967)) (R35ACS_575 ++ [34])) = some (R35ACA_575, [34]) := by rfl
theorem hlift_R35A_575 : ∀ extra : List Nat, ((sExpectLitM [123] (999967)) (R35ACS_575 ++ 34 :: extra)) = some (R35ACA_575, 34 :: extra) :=
  SMMono_lift_cons (sLit_Mp [123] (999967)) R35ACS_575 34 R35ACA_575 R35Ahclosed_575

end MirAlloc
