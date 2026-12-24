/-
trit-formal / CheckerAnchorRefines.lean

把独立第二实现检查器（`IrCert` / `ProveCert` / `ModNCert`）的格式/槽位/字母表
实际函数，逐项对到 `CheckerAnchorSpec` 的隔离模型。
-/
import TritFormal.Spec.CheckerAnchorSpec
import TritFormal.IrCert
import TritFormal.ProveCert
import TritFormal.ModNCert

namespace TritFormal.CheckerAnchorRefines

open TritFormal.CheckerAnchorSpec

theorem irCertAnchor_refines :
    IrCertAnchor ∧
      IrCert.digitChar .False = irDigitCharModel .False ∧
      IrCert.digitChar .Unknown = irDigitCharModel .Unknown ∧
      IrCert.digitChar .True = irDigitCharModel .True ∧
      IrCert.parseAlg "k3" = some .k3 ∧
      IrCert.parseAlg "bad" = none := by
  refine ⟨⟨rfl, rfl, rfl, rfl⟩, ?_, ?_, ?_, ?_, ?_⟩ <;> decide

theorem proveCertAnchor_refines :
    ProveCertAnchor ∧
      ProveCert.varSlot "x" = proveVarSlotModel "x" ∧
      ProveCert.varSlot "y" = proveVarSlotModel "y" ∧
      ProveCert.varSlot "z" = proveVarSlotModel "z" ∧
      ProveCert.varSlot "w" = proveVarSlotModel "w" := by
  refine ⟨⟨rfl, rfl, rfl, rfl⟩, ?_, ?_, ?_, ?_⟩ <;> decide

theorem modnCertAnchor_refines :
    ModNCertAnchor ∧
      ModNCert.digitOf 'A' = some modnDigitA ∧
      ModNCert.digitOf '0' = some modnDigit0 ∧
      ModNCert.digitOf '_' = some modnDigitUnderscore ∧
      ModNCert.decodeCoeff "A" = modnDecodeA ∧
      ModNCert.alphabet.length = modnAlphabetLength := by
  refine ⟨⟨rfl, rfl, rfl, rfl, rfl⟩, ?_, ?_, ?_, ?_, ?_⟩ <;> decide

theorem checkerAnchor_positive :
    ProveCert.varSlot "x" = some 0 ∧ ModNCert.digitOf 'A' = some 0 := by
  decide

theorem checkerAnchor_negative :
    ProveCert.varSlot "w" ≠ some 0 ∧ ModNCert.digitOf '!' ≠ some 0 := by
  decide

theorem checkerAnchor_refines :
    (IrCertAnchor ∧ IrCert.parseAlg "k3" = some .k3) ∧
      (ProveCertAnchor ∧ ProveCert.varSlot "x" = some 0) ∧
      (ModNCertAnchor ∧ ModNCert.digitOf 'A' = some 0) :=
  ⟨⟨irCertAnchor_refines.1, irCertAnchor_refines.2.2.2.2.1⟩,
    ⟨proveCertAnchor_refines.1, by decide⟩,
    ⟨modnCertAnchor_refines.1, by decide⟩⟩

-- @proof-triple positive: checkerAnchor_positive
-- @proof-triple negative: checkerAnchor_negative
-- @proof-triple hardened: checkerAnchor_refines

end TritFormal.CheckerAnchorRefines
