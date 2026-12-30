import MirCharonSSkipParse
import MirCharonSNumParse

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

mutual
  def cStrBodyB (fuel : Nat) (acc : (List Nat)) (buf : List Nat) : Option ((List Nat) × List Nat) :=
    match fuel with
    | 0 => none
    | n + 1 => ((sBindCJ sPeekM (fun (b1 : Nat) => (sBoolCJ (Nat.beq b1 34) (sBindCJ sReadM (fun (u2 : Nat) => (sPureCJ ((List.reverse acc) : List Nat)))) (sBoolCJ (Nat.beq b1 92) (sBindCJ sReadM (fun (u8 : Nat) => (sBindCJ sReadM (fun (e3 : Nat) => (sBoolCJ (Nat.beq e3 117) (sBindCJ sReadM (fun (h4 : Nat) => (sBindCJ sReadM (fun (h5 : Nat) => (sBindCJ sReadM (fun (h6 : Nat) => (sBindCJ sReadM (fun (h7 : Nat) => (sBoolCJ (((isHexCJ h4 && isHexCJ h5 && isHexCJ h6 && isHexCJ h7) && Nat.ble (4096 * hexValCJ h4 + 256 * hexValCJ h5 + 16 * hexValCJ h6 + hexValCJ h7) 127)) (cStrBodyB n (((4096 * hexValCJ h4 + 256 * hexValCJ h5 + 16 * hexValCJ h6 + hexValCJ h7) :: acc))) (@sFailCJ (List Nat))))))))))) (sBoolCJ (Option.isSome (cjEscapeByte e3)) (cStrBodyB n (((Option.getD (cjEscapeByte e3) 0) :: acc))) (@sFailCJ (List Nat)))))))) (sBoolCJ (Nat.ble b1 31) (@sFailCJ (List Nat)) (sBindCJ sReadM (fun (u9 : Nat) => (cStrBodyB n ((b1 :: acc))))))))))) buf
  def cStrBytes (fuel : Nat) (buf : List Nat) : Option ((List Nat) × List Nat) :=
    match fuel with
    | 0 => none
    | n + 1 => ((sBindCJ (sSkipWsM n) (fun (u11 : Unit) => (sBindCJ (sExpectLitM [34] n) (fun (u10 : Unit) => (cStrBodyB n (([] : List Nat)))))))) buf
  def cDecLoop (fuel : Nat) (acc : (Nat)) (buf : List Nat) : Option ((Nat) × List Nat) :=
    match fuel with
    | 0 => none
    | n + 1 => ((sBindCJ sPeekM (fun (b12 : Nat) => (sBoolCJ (Nat.beq b12 34) (sBindCJ sReadM (fun (u13 : Nat) => (sPureCJ (acc : Nat)))) (sBoolCJ (isDigCJ b12) (sBindCJ sReadM (fun (u14 : Nat) => (cDecLoop n ((acc * 10 + (b12 - 48)))))) (@sFailCJ (Nat))))))) buf
  def cDecStrNat (fuel : Nat) (buf : List Nat) : Option ((Nat) × List Nat) :=
    match fuel with
    | 0 => none
    | n + 1 => ((sBindCJ (sSkipWsM n) (fun (u18 : Unit) => (sBindCJ (sExpectLitM [34] n) (fun (u17 : Unit) => (sBindCJ sPeekM (fun (d15 : Nat) => (sBoolCJ (isDigCJ d15) (sBindCJ sReadM (fun (u16 : Nat) => (cDecLoop n ((d15 - 48))))) (@sFailCJ (Nat)))))))))) buf
end

theorem cStrG_SS_all (fuel : Nat) : (∀ (acc : (List Nat)), SSuffix (cStrBodyB fuel acc)) ∧ SSuffix (cStrBytes fuel) ∧ (∀ (acc : (Nat)), SSuffix (cDecLoop fuel acc)) ∧ SSuffix (cDecStrNat fuel) := by
  induction fuel with
  | zero =>
      exact ⟨fun (acc : (List Nat)) => (@sFail_S (List Nat)), (@sFail_S (List Nat)), fun (acc : (Nat)) => (@sFail_S (Nat)), (@sFail_S (Nat))⟩
  | succ n ih =>
      obtain ⟨ihs_0, ihs_1, ihs_2, ihs_3⟩ := ih
      exact ⟨fun (acc : (List Nat)) => ((sBind_Sp sPeek_S (fun (b19 : Nat) => (sBool_Sp (b := (Nat.beq b19 34)) (sBind_Sp sRead_S (fun (u20 : Nat) => (sPure_Sp ((List.reverse acc) : List Nat)))) (sBool_Sp (b := (Nat.beq b19 92)) (sBind_Sp sRead_S (fun (u26 : Nat) => (sBind_Sp sRead_S (fun (e21 : Nat) => (sBool_Sp (b := (Nat.beq e21 117)) (sBind_Sp sRead_S (fun (h22 : Nat) => (sBind_Sp sRead_S (fun (h23 : Nat) => (sBind_Sp sRead_S (fun (h24 : Nat) => (sBind_Sp sRead_S (fun (h25 : Nat) => (sBool_Sp (b := (((isHexCJ h22 && isHexCJ h23 && isHexCJ h24 && isHexCJ h25) && Nat.ble (4096 * hexValCJ h22 + 256 * hexValCJ h23 + 16 * hexValCJ h24 + hexValCJ h25) 127))) (ihs_0 (((4096 * hexValCJ h22 + 256 * hexValCJ h23 + 16 * hexValCJ h24 + hexValCJ h25) :: acc))) (@sFail_S (List Nat))))))))))) (sBool_Sp (b := (Option.isSome (cjEscapeByte e21))) (ihs_0 (((Option.getD (cjEscapeByte e21) 0) :: acc))) (@sFail_S (List Nat)))))))) (sBool_Sp (b := (Nat.ble b19 31)) (@sFail_S (List Nat)) (sBind_Sp sRead_S (fun (u27 : Nat) => (ihs_0 ((b19 :: acc))))))))))), ((sBind_Sp (sSkipWs_Sp n) (fun (u29 : Unit) => (sBind_Sp (sLit_Sp [34] n) (fun (u28 : Unit) => (ihs_0 (([] : List Nat)))))))), fun (acc : (Nat)) => ((sBind_Sp sPeek_S (fun (b30 : Nat) => (sBool_Sp (b := (Nat.beq b30 34)) (sBind_Sp sRead_S (fun (u31 : Nat) => (sPure_Sp (acc : Nat)))) (sBool_Sp (b := (isDigCJ b30)) (sBind_Sp sRead_S (fun (u32 : Nat) => (ihs_2 ((acc * 10 + (b30 - 48)))))) (@sFail_S (Nat))))))), ((sBind_Sp (sSkipWs_Sp n) (fun (u36 : Unit) => (sBind_Sp (sLit_Sp [34] n) (fun (u35 : Unit) => (sBind_Sp sPeek_S (fun (d33 : Nat) => (sBool_Sp (b := (isDigCJ d33)) (sBind_Sp sRead_S (fun (u34 : Nat) => (ihs_2 ((d33 - 48))))) (@sFail_S (Nat))))))))))⟩

theorem cStrBodyB_SS (fuel : Nat) (acc : (List Nat)) : SSuffix (cStrBodyB fuel acc) :=
  (cStrG_SS_all fuel).1 acc

theorem cStrBytes_SS (fuel : Nat) : SSuffix (cStrBytes fuel) :=
  (cStrG_SS_all fuel).2.1

theorem cDecLoop_SS (fuel : Nat) (acc : (Nat)) : SSuffix (cDecLoop fuel acc) :=
  (cStrG_SS_all fuel).2.2.1 acc

theorem cDecStrNat_SS (fuel : Nat) : SSuffix (cDecStrNat fuel) :=
  (cStrG_SS_all fuel).2.2.2

theorem cStrG_SM_all (fuel : Nat) : (∀ (acc : (List Nat)), SMMono (cStrBodyB fuel acc)) ∧ SMMono (cStrBytes fuel) ∧ (∀ (acc : (Nat)), SMMono (cDecLoop fuel acc)) ∧ SMMono (cDecStrNat fuel) := by
  induction fuel with
  | zero =>
      exact ⟨fun (acc : (List Nat)) => (@sFail_SM (List Nat)), (@sFail_SM (List Nat)), fun (acc : (Nat)) => (@sFail_SM (Nat)), (@sFail_SM (Nat))⟩
  | succ n ih =>
      obtain ⟨ihm_0, ihm_1, ihm_2, ihm_3⟩ := ih
      have hs_all := cStrG_SS_all n
      obtain ⟨ihs_0, ihs_1, ihs_2, ihs_3⟩ := hs_all
      exact ⟨fun (acc : (List Nat)) => ((sBind_Mp sPeek_SM (fun (b37 : Nat) => (sBool_Mp (b := (Nat.beq b37 34)) (sBind_Mp sRead_SM (fun (u38 : Nat) => (sPure_Mp ((List.reverse acc) : List Nat))) sRead_S (fun (u38 : Nat) => (sPure_Sp ((List.reverse acc) : List Nat)))) (sBool_Mp (b := (Nat.beq b37 92)) (sBind_Mp sRead_SM (fun (u44 : Nat) => (sBind_Mp sRead_SM (fun (e39 : Nat) => (sBool_Mp (b := (Nat.beq e39 117)) (sBind_Mp sRead_SM (fun (h40 : Nat) => (sBind_Mp sRead_SM (fun (h41 : Nat) => (sBind_Mp sRead_SM (fun (h42 : Nat) => (sBind_Mp sRead_SM (fun (h43 : Nat) => (sBool_Mp (b := (((isHexCJ h40 && isHexCJ h41 && isHexCJ h42 && isHexCJ h43) && Nat.ble (4096 * hexValCJ h40 + 256 * hexValCJ h41 + 16 * hexValCJ h42 + hexValCJ h43) 127))) (ihm_0 (((4096 * hexValCJ h40 + 256 * hexValCJ h41 + 16 * hexValCJ h42 + hexValCJ h43) :: acc))) (@sFail_SM (List Nat)))) sRead_S (fun (h43 : Nat) => (sBool_Sp (b := (((isHexCJ h40 && isHexCJ h41 && isHexCJ h42 && isHexCJ h43) && Nat.ble (4096 * hexValCJ h40 + 256 * hexValCJ h41 + 16 * hexValCJ h42 + hexValCJ h43) 127))) (ihs_0 (((4096 * hexValCJ h40 + 256 * hexValCJ h41 + 16 * hexValCJ h42 + hexValCJ h43) :: acc))) (@sFail_S (List Nat)))))) sRead_S (fun (h42 : Nat) => (sBind_Sp sRead_S (fun (h43 : Nat) => (sBool_Sp (b := (((isHexCJ h40 && isHexCJ h41 && isHexCJ h42 && isHexCJ h43) && Nat.ble (4096 * hexValCJ h40 + 256 * hexValCJ h41 + 16 * hexValCJ h42 + hexValCJ h43) 127))) (ihs_0 (((4096 * hexValCJ h40 + 256 * hexValCJ h41 + 16 * hexValCJ h42 + hexValCJ h43) :: acc))) (@sFail_S (List Nat)))))))) sRead_S (fun (h41 : Nat) => (sBind_Sp sRead_S (fun (h42 : Nat) => (sBind_Sp sRead_S (fun (h43 : Nat) => (sBool_Sp (b := (((isHexCJ h40 && isHexCJ h41 && isHexCJ h42 && isHexCJ h43) && Nat.ble (4096 * hexValCJ h40 + 256 * hexValCJ h41 + 16 * hexValCJ h42 + hexValCJ h43) 127))) (ihs_0 (((4096 * hexValCJ h40 + 256 * hexValCJ h41 + 16 * hexValCJ h42 + hexValCJ h43) :: acc))) (@sFail_S (List Nat)))))))))) sRead_S (fun (h40 : Nat) => (sBind_Sp sRead_S (fun (h41 : Nat) => (sBind_Sp sRead_S (fun (h42 : Nat) => (sBind_Sp sRead_S (fun (h43 : Nat) => (sBool_Sp (b := (((isHexCJ h40 && isHexCJ h41 && isHexCJ h42 && isHexCJ h43) && Nat.ble (4096 * hexValCJ h40 + 256 * hexValCJ h41 + 16 * hexValCJ h42 + hexValCJ h43) 127))) (ihs_0 (((4096 * hexValCJ h40 + 256 * hexValCJ h41 + 16 * hexValCJ h42 + hexValCJ h43) :: acc))) (@sFail_S (List Nat))))))))))) (sBool_Mp (b := (Option.isSome (cjEscapeByte e39))) (ihm_0 (((Option.getD (cjEscapeByte e39) 0) :: acc))) (@sFail_SM (List Nat))))) sRead_S (fun (e39 : Nat) => (sBool_Sp (b := (Nat.beq e39 117)) (sBind_Sp sRead_S (fun (h40 : Nat) => (sBind_Sp sRead_S (fun (h41 : Nat) => (sBind_Sp sRead_S (fun (h42 : Nat) => (sBind_Sp sRead_S (fun (h43 : Nat) => (sBool_Sp (b := (((isHexCJ h40 && isHexCJ h41 && isHexCJ h42 && isHexCJ h43) && Nat.ble (4096 * hexValCJ h40 + 256 * hexValCJ h41 + 16 * hexValCJ h42 + hexValCJ h43) 127))) (ihs_0 (((4096 * hexValCJ h40 + 256 * hexValCJ h41 + 16 * hexValCJ h42 + hexValCJ h43) :: acc))) (@sFail_S (List Nat))))))))))) (sBool_Sp (b := (Option.isSome (cjEscapeByte e39))) (ihs_0 (((Option.getD (cjEscapeByte e39) 0) :: acc))) (@sFail_S (List Nat))))))) sRead_S (fun (u44 : Nat) => (sBind_Sp sRead_S (fun (e39 : Nat) => (sBool_Sp (b := (Nat.beq e39 117)) (sBind_Sp sRead_S (fun (h40 : Nat) => (sBind_Sp sRead_S (fun (h41 : Nat) => (sBind_Sp sRead_S (fun (h42 : Nat) => (sBind_Sp sRead_S (fun (h43 : Nat) => (sBool_Sp (b := (((isHexCJ h40 && isHexCJ h41 && isHexCJ h42 && isHexCJ h43) && Nat.ble (4096 * hexValCJ h40 + 256 * hexValCJ h41 + 16 * hexValCJ h42 + hexValCJ h43) 127))) (ihs_0 (((4096 * hexValCJ h40 + 256 * hexValCJ h41 + 16 * hexValCJ h42 + hexValCJ h43) :: acc))) (@sFail_S (List Nat))))))))))) (sBool_Sp (b := (Option.isSome (cjEscapeByte e39))) (ihs_0 (((Option.getD (cjEscapeByte e39) 0) :: acc))) (@sFail_S (List Nat)))))))) (sBool_Mp (b := (Nat.ble b37 31)) (@sFail_SM (List Nat)) (sBind_Mp sRead_SM (fun (u45 : Nat) => (ihm_0 ((b37 :: acc)))) sRead_S (fun (u45 : Nat) => (ihs_0 ((b37 :: acc))))))))) sPeek_S (fun (b37 : Nat) => (sBool_Sp (b := (Nat.beq b37 34)) (sBind_Sp sRead_S (fun (u38 : Nat) => (sPure_Sp ((List.reverse acc) : List Nat)))) (sBool_Sp (b := (Nat.beq b37 92)) (sBind_Sp sRead_S (fun (u44 : Nat) => (sBind_Sp sRead_S (fun (e39 : Nat) => (sBool_Sp (b := (Nat.beq e39 117)) (sBind_Sp sRead_S (fun (h40 : Nat) => (sBind_Sp sRead_S (fun (h41 : Nat) => (sBind_Sp sRead_S (fun (h42 : Nat) => (sBind_Sp sRead_S (fun (h43 : Nat) => (sBool_Sp (b := (((isHexCJ h40 && isHexCJ h41 && isHexCJ h42 && isHexCJ h43) && Nat.ble (4096 * hexValCJ h40 + 256 * hexValCJ h41 + 16 * hexValCJ h42 + hexValCJ h43) 127))) (ihs_0 (((4096 * hexValCJ h40 + 256 * hexValCJ h41 + 16 * hexValCJ h42 + hexValCJ h43) :: acc))) (@sFail_S (List Nat))))))))))) (sBool_Sp (b := (Option.isSome (cjEscapeByte e39))) (ihs_0 (((Option.getD (cjEscapeByte e39) 0) :: acc))) (@sFail_S (List Nat)))))))) (sBool_Sp (b := (Nat.ble b37 31)) (@sFail_S (List Nat)) (sBind_Sp sRead_S (fun (u45 : Nat) => (ihs_0 ((b37 :: acc))))))))))), ((sBind_Mp (sSkipWs_Mp n) (fun (u47 : Unit) => (sBind_Mp (sLit_Mp [34] n) (fun (u46 : Unit) => (ihm_0 (([] : List Nat)))) (sLit_Sp [34] n) (fun (u46 : Unit) => (ihs_0 (([] : List Nat)))))) (sSkipWs_Sp n) (fun (u47 : Unit) => (sBind_Sp (sLit_Sp [34] n) (fun (u46 : Unit) => (ihs_0 (([] : List Nat)))))))), fun (acc : (Nat)) => ((sBind_Mp sPeek_SM (fun (b48 : Nat) => (sBool_Mp (b := (Nat.beq b48 34)) (sBind_Mp sRead_SM (fun (u49 : Nat) => (sPure_Mp (acc : Nat))) sRead_S (fun (u49 : Nat) => (sPure_Sp (acc : Nat)))) (sBool_Mp (b := (isDigCJ b48)) (sBind_Mp sRead_SM (fun (u50 : Nat) => (ihm_2 ((acc * 10 + (b48 - 48))))) sRead_S (fun (u50 : Nat) => (ihs_2 ((acc * 10 + (b48 - 48)))))) (@sFail_SM (Nat))))) sPeek_S (fun (b48 : Nat) => (sBool_Sp (b := (Nat.beq b48 34)) (sBind_Sp sRead_S (fun (u49 : Nat) => (sPure_Sp (acc : Nat)))) (sBool_Sp (b := (isDigCJ b48)) (sBind_Sp sRead_S (fun (u50 : Nat) => (ihs_2 ((acc * 10 + (b48 - 48)))))) (@sFail_S (Nat))))))), ((sBind_Mp (sSkipWs_Mp n) (fun (u54 : Unit) => (sBind_Mp (sLit_Mp [34] n) (fun (u53 : Unit) => (sBind_Mp sPeek_SM (fun (d51 : Nat) => (sBool_Mp (b := (isDigCJ d51)) (sBind_Mp sRead_SM (fun (u52 : Nat) => (ihm_2 ((d51 - 48)))) sRead_S (fun (u52 : Nat) => (ihs_2 ((d51 - 48))))) (@sFail_SM (Nat)))) sPeek_S (fun (d51 : Nat) => (sBool_Sp (b := (isDigCJ d51)) (sBind_Sp sRead_S (fun (u52 : Nat) => (ihs_2 ((d51 - 48))))) (@sFail_S (Nat)))))) (sLit_Sp [34] n) (fun (u53 : Unit) => (sBind_Sp sPeek_S (fun (d51 : Nat) => (sBool_Sp (b := (isDigCJ d51)) (sBind_Sp sRead_S (fun (u52 : Nat) => (ihs_2 ((d51 - 48))))) (@sFail_S (Nat)))))))) (sSkipWs_Sp n) (fun (u54 : Unit) => (sBind_Sp (sLit_Sp [34] n) (fun (u53 : Unit) => (sBind_Sp sPeek_S (fun (d51 : Nat) => (sBool_Sp (b := (isDigCJ d51)) (sBind_Sp sRead_S (fun (u52 : Nat) => (ihs_2 ((d51 - 48))))) (@sFail_S (Nat))))))))))⟩

theorem cStrBodyB_SM (fuel : Nat) (acc : (List Nat)) : SMMono (cStrBodyB fuel acc) :=
  (cStrG_SM_all fuel).1 acc

theorem cStrBytes_SM (fuel : Nat) : SMMono (cStrBytes fuel) :=
  (cStrG_SM_all fuel).2.1

theorem cDecLoop_SM (fuel : Nat) (acc : (Nat)) : SMMono (cDecLoop fuel acc) :=
  (cStrG_SM_all fuel).2.2.1 acc

theorem cDecStrNat_SM (fuel : Nat) : SMMono (cDecStrNat fuel) :=
  (cStrG_SM_all fuel).2.2.2

end MirAlloc
