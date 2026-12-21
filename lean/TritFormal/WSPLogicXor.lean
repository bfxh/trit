/-
trit-formal / WSPLogicXor.lean

第二个 L-C / L-D 案例：`WSP.lean` 里 `program_xor.rs` 的 `xorNet`。
它是 **2-bit parity**（异或），不是 `benchmarks/wsp-internal-logic` 的编译
parity 网络；后者是展开式多层网络，仍待单独处理。

- L-C：2 状态 DFA（状态 0/1 = 偶数/奇数个 1），在四个布尔输入上
  网络输出 = DFA 判决。
- L-D：2 个 hidden 单元、2 状态；hidden 决定状态；替换任一 hidden
  单元（2 位置 × 三值）后尾部 = 显式 `xorProgramPre`；另给一个
  “同一 hidden 对应两个不同输入”的非单射负结果。

零依赖：只用 Lean 核心库。
-/

import TritFormal.WSPLogic
import Init.NotationExtra
import TritFormal.WSPNetLayers

namespace TritFormal
namespace WSP
namespace LogicXor

open Trit
open Logic

/-- 四个 2-bit 输入，顺序与 `oracle` 的布尔枚举一致。 -/
def allPairs : List (List Trit) :=
  [[.False, .False], [.False, .True], [.True, .False], [.True, .True]]

/-- 2-bit parity 的显式 DFA：状态 0 = 偶数个 1，状态 1 = 奇数个 1。 -/
def xorDfa : Dfa where
  start := 0
  accept := [false, true]
  delta := [(0, 1), (1, 0)]

/-- 参考语言：奇数个 1。 -/
def xorLang (w : List Trit) : Bool :=
  decide (countPos w % 2 = 1)

/-- L-C 锚点：`xorNet` 在四个 2-bit 输入上 = 2 状态 DFA 的判决。 -/
theorem xor_net_eq_dfa :
    ∀ w ∈ allPairs,
      netOutputBit xorNet w = [if xorDfa.run w then 1 else 0] := by
  decide

/-- 显式 DFA 与参考语言在四个输入上一致。 -/
theorem xor_dfa_eq_lang :
    ∀ w ∈ allPairs, xorDfa.run w = xorLang w := by
  decide

/-- 网络输出 = 参考语言（L-C 的端到端读法）。 -/
theorem xor_net_eq_lang :
    ∀ w ∈ allPairs,
      netOutputBit xorNet w = [if xorLang w then 1 else 0] := by
  intro w hw
  rw [xor_net_eq_dfa w hw, xor_dfa_eq_lang w hw]

/-- 2 状态见证：接受集正好 2 个条目。 -/
theorem xorDfa_accept_length : xorDfa.accept.length = 2 := rfl

/-- 2 状态见证：转移表正好 2 个状态。 -/
theorem xorDfa_delta_length : xorDfa.delta.length = 2 := rfl

/-- 四个输入互不相同。 -/
theorem allPairs_length : allPairs.length = 4 := by
  decide

/-- 四个输入互不相同。 -/
theorem allPairs_nodup : allPairs.Nodup := by
  decide

/-! ## L-D：hidden → state → 干预 -/

/-- 层 0 的 2 个 hidden 激活。 -/
def xorHidden (w : List Trit) : List Trit :=
  (layerPre xorLayer0 w).map signOf

/-- 只跑层 1 的尾部网络。 -/
def xorTailOut (h : List Trit) : List Trit := xorLayer1.act h

/-- 层 1 的真实前激活（单行）。 -/
def xorTailPre (h : List Trit) : Int :=
  preAct (xorLayer1.w.getD 0 []) h (xorLayer1.b.getD 0 .False)

/-- 显式程序：`-h0 + h1 - 1`。 -/
def xorProgramPre (h : List Trit) : Int :=
  -(h.getD 0 .Unknown).toInt + (h.getD 1 .Unknown).toInt - 1

/-- hidden 的三个可能值。 -/
def xorAllTrits : List Trit := [.False, .Unknown, .True]

/-- 尾部输出 = 单个前激活取符号。 -/
theorem xorTailOut_eq_sign (h : List Trit) :
    xorTailOut h = [signOf (xorTailPre h)] := by
  simp [xorTailOut, xorTailPre, Layer.act, xorLayer1]

/-- 原网络前向 = 先取 hidden，再跑尾部层。 -/
theorem xor_forward_eq_hidden (w : List Trit) :
    Net.forward xorNet w = xorTailOut (xorHidden w) := by
  simp [xorNet, Net.forward, forwardLayers, xorHidden, xorTailOut,
    layer_act_eq_sign_pre]

/-- 原 hidden 的显式程序读数：偶数个 1 给 `-1`，奇数个 1 给 `+1`。 -/
theorem xor_programPre_hidden :
    ∀ w ∈ allPairs,
      xorProgramPre (xorHidden w) =
        (if xorLang w then 1 else -1) := by
  decide

/-- 层 0 的 hidden 决定 DFA 状态。 -/
theorem xor_hidden_determines_state :
    ∀ w₁ ∈ allPairs, ∀ w₂ ∈ allPairs,
      xorHidden w₁ = xorHidden w₂ →
        xorDfa.stateOf w₁ = xorDfa.stateOf w₂ := by
  decide

/-- 实际 `layerPre` 版本：不经过 `xorHidden` 中转。 -/
theorem xor_layer0_determines_state :
    ∀ w₁ ∈ allPairs, ∀ w₂ ∈ allPairs,
      layerPre xorLayer0 w₁ = layerPre xorLayer0 w₂ →
        xorDfa.stateOf w₁ = xorDfa.stateOf w₂ := by
  decide

/-- **干预锚点**：层 0 的 2 个单元 × 三值任意替换后，尾部真实前激活 =
显式 `xorProgramPre`。 -/
theorem xor_tailPre_eq_program :
    ∀ w ∈ allPairs, ∀ i ∈ List.range 2, ∀ v ∈ xorAllTrits,
      xorTailPre (replaceAt (xorHidden w) i v) =
        xorProgramPre (replaceAt (xorHidden w) i v) := by
  decide

/-- 干预后的输出 = `sign(xorProgramPre(替换后的 hidden))`。 -/
theorem xor_intervention_output :
    ∀ w ∈ allPairs, ∀ i ∈ List.range 2, ∀ v ∈ xorAllTrits,
      xorTailOut (replaceAt (xorHidden w) i v) =
        [signOf (xorProgramPre (replaceAt (xorHidden w) i v))] := by
  intro w hw i hi v hv
  rw [xorTailOut_eq_sign, xor_tailPre_eq_program w hw i hi v hv]

/-- 原 hidden 直接给出的输出符号。 -/
theorem xor_tailOut_hidden :
    ∀ w ∈ allPairs,
      xorTailOut (xorHidden w) =
        [if xorDfa.run w then .True else .False] := by
  decide

/-- 交换整条 hidden：输出只由源串的显式程序决定，与目标串无关。 -/
theorem xor_interchange :
    ∀ w₁ ∈ allPairs, ∀ w₂ ∈ allPairs,
      xorTailOut (xorHidden w₁) =
        [if xorDfa.run w₁ then .True else .False] := by
  intro w₁ h₁ _w₂ _h₂
  exact xor_tailOut_hidden w₁ h₁

/-- **负结果**：`(True,False)` 与 `(False,True)` 共享同一条 hidden，但输入不同；
2-bit parity 的 hidden 是 3 类，不是 4 个输入的单射。 -/
theorem xor_hidden_not_injective :
    ∃ w₁ w₂, w₁ ∈ allPairs ∧ w₂ ∈ allPairs ∧ w₁ ≠ w₂ ∧
      xorHidden w₁ = xorHidden w₂ := by
  refine ⟨[.True, .False], [.False, .True], ?_, ?_, ?_, ?_⟩ <;> decide

/-- **具体承重**：`(False,False)` 的 hidden 第 0 个单元是 `True`；
把它改成 `False`，输出从拒绝翻成接受。 -/
theorem xor_unit0_load_bearing :
    xorTailOut (replaceAt (xorHidden [.False, .False]) 0 .False) = [.True] ∧
      xorTailOut (xorHidden [.False, .False]) = [.False] := by
  constructor <;> decide

end LogicXor
end WSP
end TritFormal

-- @proof-triple positive: xor_forward_eq_hidden
-- @proof-triple negative: xor_hidden_not_injective
-- @proof-triple hardened: xor_net_eq_dfa
