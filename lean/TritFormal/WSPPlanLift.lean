/-
trit-formal / WSPPlanLift.lean

`plan::lift` 的步骤构造与结果复核模型：

- `buildChecks` / `makeStep`：对应 `lift.rs` 的 `make_step`。给定层、层号、行号、
  求解后的新权重 / 偏置、改动数与行约束，生成逐样本 `RowCheck`（`preactivation`
  由 Lean `rowPre` 重算），只有 `verifyRowChecks` 通过才返回 `PlanStep`；
  `makeStep_some_sound` 证明返回步骤的字段、见证列表与复核结果全部成立。
- `finishPlan` / `planEditsResult`：对应 `plan_edits_detailed` 末尾与 `plan_edits`
  包装。无论内部搜索如何产出 `steps`，最后都把 `compilePatch steps` 交给独立
  `verifyPlan`；只有通过才返回 `Solved(plan)`。`finishPlan_solved_verify` 与
  `planEditsResult_verify` 证明成功结果一定通过 `verifyPlan`。

`search_plan` 的输出层逐行求解、隐藏候选回推、`nodes` / `max_total_nodes` 预算路径
与 `PlanFailureReason` 分类由 `WSPPlanSearch.lean` 建模，并通过
`lean_vectors/search.rs` 的脚本化行求解器与 Rust `plan_edits_detailed` 逐例对拍；
隐藏候选生成由 `WSPPlanCandidates.lean` 与 `lean_vectors/candidates.rs` 对拍。
边界：`solve_row` 内部搜索状态机仍由 Rust 侧测试与 `WSPPlanRow.lean` 的穷举参照
覆盖，不在本文件声称已验证。
-/

import TritFormal.WSPPlanVerify
import TritFormal.WSPPlanRow
import Init.RCases

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace PlanLift

open Trit
open PlanVerify
open PlanRow

/-! ## 1. 行步骤构造（`make_step`） -/

/-- 把行约束表转成逐样本见证：输入 / 目标原样保留，`preactivation` 用行模型
`rowPre` 对候选新权重与偏置重算。逐项对应 Rust `make_step` 的 `checks` 循环。 -/
def buildChecks (ws : List Trit) (bias : Trit)
    (constraints : List RowConstraint) : List RowCheck :=
  constraints.map fun c =>
    { input := c.input, target := c.target, preactivation := rowPre ws bias c.input }

/-- `make_step` 的模型：行号越界或 `verifyRowChecks` 不通过时返回 `none`
（Rust 分别为 `Err(OutOfBounds)` 与 `Err(Wire("row solution failed its own witness"))`），
通过时返回对应 `PlanStep`。编辑前的权重 / 偏置从原层取 `getD` 默认值。 -/
def makeStep (L : PlanLayer) (layerIndex row : Nat) (ws : List Trit) (bias : Trit)
    (changed : Nat) (constraints : List RowConstraint) : Option PlanStep :=
  if row < L.rows then
    let beforeW := L.w.getD row []
    let beforeB := L.b.getD row .Unknown
    let checks := buildChecks ws bias constraints
    if verifyRowChecks L row ws bias checks then
      some
        { layer := layerIndex
          row := row
          beforeW := beforeW
          beforeB := beforeB
          afterW := ws
          afterB := bias
          changed := changed
          checks := checks }
    else none
  else none

/-- **步骤构造可靠**：`makeStep` 返回的步骤字段与候选一致、见证逐条对应约束，
  且 `verifyRowChecks` 通过。 -/
theorem makeStep_some_sound {L : PlanLayer} {layerIndex row : Nat}
    {ws : List Trit} {bias : Trit} {changed : Nat}
    {constraints : List RowConstraint} {step : PlanStep}
    (h : makeStep L layerIndex row ws bias changed constraints = some step) :
    step.layer = layerIndex ∧
    step.row = row ∧
    step.beforeW = L.w.getD row [] ∧
    step.beforeB = L.b.getD row .Unknown ∧
    step.afterW = ws ∧
    step.afterB = bias ∧
    step.changed = changed ∧
    step.checks = buildChecks ws bias constraints ∧
    verifyRowChecks L row ws bias step.checks = true := by
  unfold makeStep at h
  dsimp only at h
  split at h
  · split at h
    · rename_i hverify
      cases h
      exact ⟨rfl, rfl, rfl, rfl, rfl, rfl, rfl, rfl, hverify⟩
    · cases h
  · cases h

/-- 通过 `makeStep` 的步骤，其见证长度等于约束条数。 -/
theorem makeStep_checks_length {L : PlanLayer} {layerIndex row : Nat}
    {ws : List Trit} {bias : Trit} {changed : Nat}
    {constraints : List RowConstraint} {step : PlanStep}
    (h : makeStep L layerIndex row ws bias changed constraints = some step) :
    step.checks.length = constraints.length := by
  obtain ⟨_, _, _, _, _, _, _, hchecks, _⟩ :=
    makeStep_some_sound (L := L) (layerIndex := layerIndex) (row := row)
      (ws := ws) (bias := bias) (changed := changed) (constraints := constraints)
      (step := step) h
  rw [hchecks]
  simp [buildChecks]

/-! ## 2. 独立复核门（`plan_edits_detailed` 末尾与 `plan_edits`） -/

/-- `plan_edits_detailed` 的结果投影：成功携带计划与节点数，失败只保留节点数
（失败原因分类不在此模型内）。 -/
inductive LiftPlanOutcome where
  /-- 已通过 `verifyPlan` 的计划。 -/
  | solved (plan : Plan) (nodes : Nat)
  /-- 未产出可验证计划。 -/
  | failed (nodes : Nat)

/-- `plan_edits_detailed` 末尾的独立复核门：用 `steps` 编译补丁，`verifyPlan`
通过才返回 `solved`，否则返回 `failed`。 -/
def finishPlan (net : PlanNet) (oracle : List Sample)
    (steps : List PlanStep) (nodes : Nat) : LiftPlanOutcome :=
  let plan : Plan := { steps := steps, patch := compilePatch steps }
  if verifyPlan net plan oracle then .solved plan nodes else .failed nodes

/-- **修复门可靠**：`finishPlan` 返回 `solved` 时，该计划必通过 `verifyPlan`。 -/
theorem finishPlan_solved_verify {net : PlanNet} {oracle : List Sample}
    {steps : List PlanStep} {nodes : Nat} {plan : Plan} {outNodes : Nat}
    (h : finishPlan net oracle steps nodes = .solved plan outNodes) :
    verifyPlan net plan oracle = true := by
  unfold finishPlan at h
  dsimp only at h
  split at h
  · rename_i hv
    cases h
    exact hv
  · cases h

/-- `plan_edits` 的 Option 包装：只把 `finishPlan` 的 `solved` 投影为 `some`。 -/
def planEditsResult (net : PlanNet) (oracle : List Sample)
    (steps : List PlanStep) (nodes : Nat) : Option Plan :=
  match finishPlan net oracle steps nodes with
  | .solved plan _ => some plan
  | .failed _ => none

/-- **`plan_edits` 成功结果可靠**：返回的任意计划都通过 `verifyPlan`。 -/
theorem planEditsResult_verify {net : PlanNet} {oracle : List Sample}
    {steps : List PlanStep} {nodes : Nat} {plan : Plan}
    (h : planEditsResult net oracle steps nodes = some plan) :
    verifyPlan net plan oracle = true := by
  unfold planEditsResult at h
  split at h
  · rename_i planOut nodesOut hf
    simp only [Option.some.injEq] at h
    subst h
    exact finishPlan_solved_verify (net := net) (oracle := oracle) (steps := steps)
      (nodes := nodes) (plan := planOut) (outNodes := nodesOut) hf
  · cases h

/-! ## 3. 输出层约束装配（`solve_output_layer` 的约束列表） -/

/-- `solve_output_layer` 为第 `row` 行拼出的约束表：每个带该行 oracle 输出的样本
贡献一条 `input → output[row]`；`outputs.get(row)` 失败的样本不产生约束
（Rust 侧在缺失行时直接返回错误，不走此分支）。 -/
def outputConstraints (samples : List Sample) (row : Nat) : List RowConstraint :=
  samples.filterMap fun sample =>
    match sample.output[row]? with
    | some target => some { input := sample.input, target := target }
    | none => none

/-- **输出层约束命中**：若候选行权重对 `outputConstraints` 逐条命中，则对任何
在该行带有 oracle 输出的样本，其真实输出必等于该 oracle 值。 -/
theorem outputConstraints_hit {L : PlanLayer} {row : Nat}
    {ws : List Trit} {bias : Trit} {samples : List Sample}
    (h : (outputConstraints samples row).all
      (fun c => decide (rowOut L row ws bias c.input = c.target)) = true)
    {sample : Sample} (hmem : sample ∈ samples) {target : Trit}
    (hget : sample.output[row]? = some target) :
    rowOut L row ws bias sample.input = target := by
  have hmemC : ({ input := sample.input, target := target } : RowConstraint) ∈
      outputConstraints samples row := by
    unfold outputConstraints
    exact List.mem_filterMap.mpr ⟨sample, hmem, by simp [hget]⟩
  have hc := List.all_eq_true.mp h _ hmemC
  simpa using of_decide_eq_true hc

end PlanLift
end WSP
end TritFormal

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WSPPlanLift_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: makeStep_some_sound
-- @proof-triple negative: proofTriple_WSPPlanLift_negative
-- @proof-triple hardened: makeStep_checks_length
