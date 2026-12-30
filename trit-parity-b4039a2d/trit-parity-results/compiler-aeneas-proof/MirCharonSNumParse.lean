import MirCharonSComb
import MirCharonAstTypes

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

mutual
  def cNumLoop (fuel : Nat) (acc : (Nat)) (buf : List Nat) : Option ((Nat) × List Nat) :=
    match fuel with
    | 0 => none
    | n + 1 => ((sBindCJ sPeekM (fun (b1 : Nat) => (sBoolCJ (isDigCJ b1) (sBindCJ sReadM (fun (u2 : Nat) => (cNumLoop n (acc * 10 + (b1 - 48))))) (sPureCJ (acc : Nat)))))) buf
  def cNat (fuel : Nat) (buf : List Nat) : Option ((Nat) × List Nat) :=
    match fuel with
    | 0 => none
    | n + 1 => ((sBindCJ (sSkipWsM n) (fun (u03 : Unit) => (sBindCJ sPeekM (fun (b4 : Nat) => (sBoolCJ (Nat.beq b4 48) (sBindCJ sReadM (fun (u15 : Nat) => (sBindCJ sPeekM (fun (b26 : Nat) => (sBoolCJ (isDigCJ b26) (@sFailCJ (Nat)) (sPureCJ (0 : Nat))))))) (sBoolCJ (isDigCJ b4) (sBindCJ sReadM (fun (u7 : Nat) => (cNumLoop n ((b4 - 48))))) (@sFailCJ (Nat))))))))) buf
end

theorem cNumG_SS_all (fuel : Nat) : (∀ (acc : (Nat)), SSuffix (cNumLoop fuel acc)) ∧ SSuffix (cNat fuel) := by
  induction fuel with
  | zero =>
      exact ⟨fun (acc : (Nat)) => (@sFail_S (Nat)), (@sFail_S (Nat))⟩
  | succ n ih =>
      obtain ⟨ihs_0, ihs_1⟩ := ih
      exact ⟨fun (acc : (Nat)) => ((sBind_Sp sPeek_S (fun (b8 : Nat) => (sBool_Sp (b := (isDigCJ b8)) (sBind_Sp sRead_S (fun (u9 : Nat) => (ihs_0 (acc * 10 + (b8 - 48))))) (sPure_Sp (acc : Nat)))))), ((sBind_Sp (sSkipWs_Sp n) (fun (u010 : Unit) => (sBind_Sp sPeek_S (fun (b11 : Nat) => (sBool_Sp (b := (Nat.beq b11 48)) (sBind_Sp sRead_S (fun (u112 : Nat) => (sBind_Sp sPeek_S (fun (b213 : Nat) => (sBool_Sp (b := (isDigCJ b213)) (@sFail_S (Nat)) (sPure_Sp (0 : Nat))))))) (sBool_Sp (b := (isDigCJ b11)) (sBind_Sp sRead_S (fun (u14 : Nat) => (ihs_0 ((b11 - 48))))) (@sFail_S (Nat)))))))))⟩

theorem cNumLoop_SS (fuel : Nat) (acc : (Nat)) : SSuffix (cNumLoop fuel acc) :=
  (cNumG_SS_all fuel).1 acc

theorem cNat_SS (fuel : Nat) : SSuffix (cNat fuel) :=
  (cNumG_SS_all fuel).2

theorem cNumG_SM_all (fuel : Nat) : (∀ (acc : (Nat)), SMMono (cNumLoop fuel acc)) ∧ SMMono (cNat fuel) := by
  induction fuel with
  | zero =>
      exact ⟨fun (acc : (Nat)) => (@sFail_SM (Nat)), (@sFail_SM (Nat))⟩
  | succ n ih =>
      obtain ⟨ihm_0, ihm_1⟩ := ih
      have hs_all := cNumG_SS_all n
      obtain ⟨ihs_0, ihs_1⟩ := hs_all
      exact ⟨fun (acc : (Nat)) => ((sBind_Mp sPeek_SM (fun (b15 : Nat) => (sBool_Mp (b := (isDigCJ b15)) (sBind_Mp sRead_SM (fun (u16 : Nat) => (ihm_0 (acc * 10 + (b15 - 48)))) sRead_S (fun (u16 : Nat) => (ihs_0 (acc * 10 + (b15 - 48))))) (sPure_Mp (acc : Nat)))) sPeek_S (fun (b15 : Nat) => (sBool_Sp (b := (isDigCJ b15)) (sBind_Sp sRead_S (fun (u16 : Nat) => (ihs_0 (acc * 10 + (b15 - 48))))) (sPure_Sp (acc : Nat)))))), ((sBind_Mp (sSkipWs_Mp n) (fun (u017 : Unit) => (sBind_Mp sPeek_SM (fun (b18 : Nat) => (sBool_Mp (b := (Nat.beq b18 48)) (sBind_Mp sRead_SM (fun (u119 : Nat) => (sBind_Mp sPeek_SM (fun (b220 : Nat) => (sBool_Mp (b := (isDigCJ b220)) (@sFail_SM (Nat)) (sPure_Mp (0 : Nat)))) sPeek_S (fun (b220 : Nat) => (sBool_Sp (b := (isDigCJ b220)) (@sFail_S (Nat)) (sPure_Sp (0 : Nat)))))) sRead_S (fun (u119 : Nat) => (sBind_Sp sPeek_S (fun (b220 : Nat) => (sBool_Sp (b := (isDigCJ b220)) (@sFail_S (Nat)) (sPure_Sp (0 : Nat))))))) (sBool_Mp (b := (isDigCJ b18)) (sBind_Mp sRead_SM (fun (u21 : Nat) => (ihm_0 ((b18 - 48)))) sRead_S (fun (u21 : Nat) => (ihs_0 ((b18 - 48))))) (@sFail_SM (Nat))))) sPeek_S (fun (b18 : Nat) => (sBool_Sp (b := (Nat.beq b18 48)) (sBind_Sp sRead_S (fun (u119 : Nat) => (sBind_Sp sPeek_S (fun (b220 : Nat) => (sBool_Sp (b := (isDigCJ b220)) (@sFail_S (Nat)) (sPure_Sp (0 : Nat))))))) (sBool_Sp (b := (isDigCJ b18)) (sBind_Sp sRead_S (fun (u21 : Nat) => (ihs_0 ((b18 - 48))))) (@sFail_S (Nat))))))) (sSkipWs_Sp n) (fun (u017 : Unit) => (sBind_Sp sPeek_S (fun (b18 : Nat) => (sBool_Sp (b := (Nat.beq b18 48)) (sBind_Sp sRead_S (fun (u119 : Nat) => (sBind_Sp sPeek_S (fun (b220 : Nat) => (sBool_Sp (b := (isDigCJ b220)) (@sFail_S (Nat)) (sPure_Sp (0 : Nat))))))) (sBool_Sp (b := (isDigCJ b18)) (sBind_Sp sRead_S (fun (u21 : Nat) => (ihs_0 ((b18 - 48))))) (@sFail_S (Nat)))))))))⟩

theorem cNumLoop_SM (fuel : Nat) (acc : (Nat)) : SMMono (cNumLoop fuel acc) :=
  (cNumG_SM_all fuel).1 acc

theorem cNat_SM (fuel : Nat) : SMMono (cNat fuel) :=
  (cNumG_SM_all fuel).2

end MirAlloc
