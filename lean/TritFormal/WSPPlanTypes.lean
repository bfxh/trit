/-
trit-formal / WSPPlanTypes.lean

`plan::types` 的公共数据类型模型：`PlanStep`、`EditPlan`、`PlanOptions`、
`PlanOutcome`、`PlanFailure` 与 `PlanFailureReason`。

模型复用既有定义：`PlanStep` 复用 `WSPPlanVerify.PlanStep`，`PlanOptions`、
`PlanFailureReason`、`PlanFailure` 复用 `WSPPlanSearch` 的同构定义；
本模块补齐 `EditPlan`、`PlanOutcome` 以及默认选项与字段投影定理。
-/

import TritFormal.WSPPlanSearch
import Init.NotationExtra

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace PlanTypes

open PlanVerify
open PlanSearch

/-- 编辑计划的一步（对应 Rust `PlanStep`）。 -/
abbrev PlanStep := PlanVerify.PlanStep

/-- 编译后的编辑计划：步骤、事务补丁与节点数（对应 Rust `EditPlan`）。 -/
structure EditPlan where
  /-- 按执行顺序排列的行级步骤。 -/
  steps : List PlanStep
  /-- 由步骤编译出的补丁。 -/
  patch : PlanPatch
  /-- 求解过程中搜索过的节点数。 -/
  nodes : Nat
  deriving DecidableEq

/-- 编辑计划的搜索预算（对应 Rust `PlanOptions`）。 -/
abbrev PlanOptions := PlanSearch.PlanOptions

/-- Rust `PlanOptions::default` 的默认值。 -/
abbrev defaultPlanOptions : PlanOptions := PlanSearch.defaultPlanOptions

/-- 默认选项与 Rust `PlanOptions::default` 的五项数值逐字段相等。 -/
theorem defaultPlanOptions_fields :
    defaultPlanOptions.maxRowChanges = 6 ∧
      defaultPlanOptions.maxRowNodes = 200000 ∧
      defaultPlanOptions.maxTotalNodes = 2000000 ∧
      defaultPlanOptions.maxHiddenEdits = 1 ∧
      defaultPlanOptions.maxBranch = 64 :=
  ⟨rfl, rfl, rfl, rfl, rfl⟩

/-- 失败原因分类（对应 Rust `PlanFailureReason`）。 -/
abbrev PlanFailureReason := PlanSearch.PlanFailureReason

/-- 失败诊断：原因、节点数与失配样本数（对应 Rust `PlanFailure`）。 -/
abbrev PlanFailure := PlanSearch.PlanFailureModel

/-- 编辑计划搜索的结果（对应 Rust `PlanOutcome`）。 -/
inductive PlanOutcome where
  /-- 找到完整编辑计划。 -/
  | solved (plan : EditPlan)
  /-- 未找到完整计划及诊断。 -/
  | failed (failure : PlanFailure)
  deriving DecidableEq

/-- 把 `EditPlan` 投影到复核器使用的 `Plan`（丢掉节点统计）。 -/
def EditPlan.toPlan (p : EditPlan) : Plan :=
  { steps := p.steps, patch := p.patch }

/-- `EditPlan.toPlan` 保留步骤与补丁两项。 -/
theorem editPlan_toPlan_steps (p : EditPlan) :
    p.toPlan.steps = p.steps ∧ p.toPlan.patch = p.patch :=
  ⟨rfl, rfl⟩

/-- 结果是否为成功分支。 -/
def PlanOutcome.isSolved : PlanOutcome → Bool
  | .solved _ => true
  | .failed _ => false

/-- 成功结果的计划与失败结果的诊断都可取回。 -/
theorem planOutcome_cases (outcome : PlanOutcome) :
    (∃ plan, outcome = .solved plan ∧ outcome.isSolved = true) ∨
      (∃ failure, outcome = .failed failure ∧ outcome.isSolved = false) := by
  cases outcome with
  | solved plan => exact Or.inl ⟨plan, rfl, rfl⟩
  | failed failure => exact Or.inr ⟨failure, rfl, rfl⟩

end PlanTypes
end WSP
end TritFormal

-- @proof-triple positive: editPlan_toPlan_steps
-- @proof-triple negative: planOutcome_cases
-- @proof-triple hardened: defaultPlanOptions_fields
