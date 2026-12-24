/-
trit-formal / Spec/CheckerAnchorSpec.lean

**规格隔离层**：独立第二实现检查器（`IrCert` / `ProveCert` / `ModNCert`）的
格式与槽位契约。Rust ↔ Lean 的整份证书对拍由 `ir_align` / `prove_align` 承担；
本规格固定各检查器共享的文本标识、真值字符与槽位/字母表映射，防止两套实现
在格式层悄悄漂移。
-/
import TritFormal.Trit

namespace TritFormal.CheckerAnchorSpec

open TritFormal

/-- IR 证书头字面量（`trit-ir::cert::HEADER` 与 `IrCert.parse` 共用）。 -/
def irHeaderModel : String := "# trit-ir-cert 1"

/-- IR 证书真值位的 ASCII 字符：`0/1/2`。 -/
def irDigitCharModel : Ternary → Char
  | .False => '0'
  | .Unknown => '1'
  | .True => '2'

/-- 证明证书变量槽：`x=0, y=1, z=2`，其余拒绝。 -/
def proveVarSlotModel : String → Option Nat
  | "x" => some 0
  | "y" => some 1
  | "z" => some 2
  | _ => none

/-- ModN 检查器的 6-bit 字母表长度与若干哨兵映射。 -/
def modnAlphabetLength : Nat := 64
def modnDigitA : Nat := 0
def modnDigit0 : Nat := 52
def modnDigitUnderscore : Nat := 63
def modnDecodeA : Option Nat := some 0

/-- IR 证书检查器格式契约。 -/
structure IrCertAnchor : Prop where
  header : irHeaderModel = "# trit-ir-cert 1"
  digitFalse : irDigitCharModel .False = '0'
  digitUnknown : irDigitCharModel .Unknown = '1'
  digitTrue : irDigitCharModel .True = '2'

/-- 证明证书检查器槽位契约。 -/
structure ProveCertAnchor : Prop where
  slotX : proveVarSlotModel "x" = some 0
  slotY : proveVarSlotModel "y" = some 1
  slotZ : proveVarSlotModel "z" = some 2
  slotOther : proveVarSlotModel "w" = none

/-- ModN 检查器字母表/系数解码契约。 -/
structure ModNCertAnchor : Prop where
  alphabetLength : modnAlphabetLength = 64
  digitA : modnDigitA = 0
  digit0 : modnDigit0 = 52
  digitUnderscore : modnDigitUnderscore = 63
  decodeA : modnDecodeA = some 0

end TritFormal.CheckerAnchorSpec
