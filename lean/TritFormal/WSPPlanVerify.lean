/-
trit-formal / WSPPlanVerify.lean

`crates/trit-wspace/src/plan/mod.rs::verify_plan` 的小内核模型：证明“验证器接受计划
⇒ 计划补丁可应用且最终网络在验证集上精确命中 oracle”。

模型范围（如实）：
- `PlanLayer` / `PlanNet`：带残差跳连开关的前馈层与网络，前向逐行按
  `sign(Σ w·x + b)`（残差层再与输入逐位 `sign(act + skip)`）；
- `RowCheck` / `PlanStep` / `PlanEdit`：对应 `plan::row::RowCheck`、`plan::PlanStep`
  与 `compile_patch` 产出的 `SetTrit` / `SetBias` 编辑；
- `verifyPlan`：镜像 Rust `verify_plan` 的布尔检查——补丁与步骤重新编译一致、
  补丁可事务应用、步骤行唯一、原值 / 最终值 / 改动数一致、每条 `RowCheck` 的
  pre-activation 与目标成立、最终 `oracleExact`。

未建模：`PlanOptions` 搜索预算、隐藏层回推搜索、`oracle.check_arch` 的输入/输出维度
错误与 `Patch::apply` 的 `usize` 溢出细节。本文件不声称 Rust 实现的 refinement，只把
验证器接受的证书展开成可复核的语义结论。
-/
import TritFormal.WSP
import Init.RCases
import Init.NotationExtra
import Init.Data.List.Range
import Init.Data.List.Lemmas

namespace TritFormal
namespace WSP
namespace PlanVerify

open Trit

/-! ## 1. 层、网络与三值前向 -/

/-- 规划用的层：行主序权重表、每行偏置与残差跳连开关。 -/
structure PlanLayer where
  /-- 行数。 -/
  rows : Nat
  /-- 列数。 -/
  cols : Nat
  /-- 行表：每行 `cols` 个权重。 -/
  w : List (List Trit)
  /-- 偏置表：每行一个偏置。 -/
  b : List Trit
  /-- 是否打开残差跳连。 -/
  resid : Bool
  deriving DecidableEq

/-- 层良构的布尔判定。 -/
def PlanLayer.wfB (L : PlanLayer) : Bool :=
  decide (L.w.length = L.rows) &&
    L.w.all (fun row => decide (row.length = L.cols)) &&
    decide (L.b.length = L.rows) &&
    (!L.resid || decide (L.rows = L.cols))

/-- 一行的 pre-activation：偏置 + 点积。 -/
def rowPre (ws : List Trit) (bias : Trit) (x : List Trit) : Int :=
  preAct ws x bias

/-- 一行在候选权重 / 偏置下的输出；残差层按 `sign(act + skip)` 与输入第 `row` 位相加。 -/
def rowOut (L : PlanLayer) (row : Nat) (ws : List Trit) (bias : Trit)
    (x : List Trit) : Trit :=
  let act := signOf (preAct ws x bias)
  if L.resid then
    signOf (act.toInt + (x.getD row .Unknown).toInt)
  else
    act

/-- 一层的三值前向：逐行 `rowOut`。 -/
def PlanLayer.act (L : PlanLayer) (x : List Trit) : List Trit :=
  (List.range L.rows).map (fun r =>
    rowOut L r (L.w.getD r []) (L.b.getD r .Unknown) x)

/-- 层前向的第 `r` 行就是 `rowOut`。 -/
theorem act_getElem? (L : PlanLayer) (x : List Trit) {r : Nat} (hr : r < L.rows) :
    (L.act x)[r]? = some (rowOut L r (L.w.getD r []) (L.b.getD r .Unknown) x) := by
  simp [PlanLayer.act, hr]

/-- 网络：从输入到输出的层表。 -/
structure PlanNet where
  /-- 各层。 -/
  layers : List PlanLayer
  deriving DecidableEq

/-- 逐层前向。 -/
def forwardLayers : List PlanLayer → List Trit → List Trit
  | [], x => x
  | L :: ls, x => forwardLayers ls (L.act x)

/-- 整网前向。 -/
def PlanNet.forward (N : PlanNet) (x : List Trit) : List Trit :=
  forwardLayers N.layers x

/-- 网络相邻层形状的布尔判定。 -/
def chainWfB : List PlanLayer → Bool
  | [] => true
  | [_] => true
  | L :: L' :: rest => decide (L.rows = L'.cols) && chainWfB (L' :: rest)

/-- 整网良构的布尔判定。 -/
def PlanNet.wfB (N : PlanNet) : Bool :=
  N.layers.all PlanLayer.wfB && chainWfB N.layers

/-! ## 2. 验证集与行证书 -/

/-- 一个验证样本。 -/
structure Sample where
  /-- 输入向量。 -/
  input : List Trit
  /-- 期望输出向量。 -/
  output : List Trit
  deriving DecidableEq

/-- 验证样本集合上的精确命中。 -/
def oracleExact (oracle : List Sample) (N : PlanNet) : Bool :=
  oracle.all (fun s => decide (N.forward s.input = s.output))

/-- `oracleExact = true` 蕴含每个样本的输出逐位相等。 -/
theorem oracleExact_sound {oracle : List Sample} {N : PlanNet}
    (h : oracleExact oracle N = true) :
    ∀ s ∈ oracle, N.forward s.input = s.output := by
  intro s hs
  have h1 := (List.all_eq_true.mp h) s hs
  exact of_decide_eq_true h1

/-- 行级见证：输入、目标输出与期望的 pre-activation。 -/
structure RowCheck where
  /-- 输入向量。 -/
  input : List Trit
  /-- 目标输出。 -/
  target : Trit
  /-- 求解时记录的 pre-activation。 -/
  preactivation : Int
  deriving DecidableEq

/-- 复核一组行级见证：pre-activation 与目标输出都必须成立。 -/
def verifyRowChecks (L : PlanLayer) (row : Nat) (ws : List Trit) (bias : Trit)
    (checks : List RowCheck) : Bool :=
  checks.all (fun check =>
    decide (rowPre ws bias check.input = check.preactivation) &&
      decide (rowOut L row ws bias check.input = check.target))

/-- `verifyRowChecks = true` 蕴含每条见证的 pre-activation 与目标成立。 -/
theorem verifyRowChecks_sound {L : PlanLayer} {row : Nat} {ws : List Trit}
    {bias : Trit} {checks : List RowCheck}
    (h : verifyRowChecks L row ws bias checks = true) :
    ∀ check ∈ checks,
      rowPre ws bias check.input = check.preactivation ∧
        rowOut L row ws bias check.input = check.target := by
  intro check hmem
  have h1 := (List.all_eq_true.mp h) check hmem
  have h2 := Bool.and_eq_true_iff.mp h1
  exact ⟨of_decide_eq_true h2.1, of_decide_eq_true h2.2⟩

/-! ## 3. 计划步骤、补丁应用与验证器 -/

/-- 计划中的一步行替换。 -/
structure PlanStep where
  /-- 层号。 -/
  layer : Nat
  /-- 行号。 -/
  row : Nat
  /-- 编辑前权重。 -/
  beforeW : List Trit
  /-- 编辑前偏置。 -/
  beforeB : Trit
  /-- 编辑后权重。 -/
  afterW : List Trit
  /-- 编辑后偏置。 -/
  afterB : Trit
  /-- 改动的三值位置数。 -/
  changed : Nat
  /-- 行级见证。 -/
  checks : List RowCheck
  deriving DecidableEq

/-- 事务性补丁中的一条编辑。 -/
inductive PlanEdit where
  /-- 写一个权重坐标。 -/
  | setTrit (layer row col : Nat) (to : Trit)
  /-- 写一个偏置。 -/
  | setBias (layer row : Nat) (to : Trit)
  deriving DecidableEq

/-- 一组补丁编辑。 -/
abbrev PlanPatch := List PlanEdit

/-- 一条步骤编译出的逐点编辑：按列序发出变化坐标，最后在偏置变化时发 `setBias`。 -/
def compileStep (s : PlanStep) : PlanPatch :=
  (List.range s.afterW.length).filterMap (fun col =>
    match s.beforeW[col]?, s.afterW[col]? with
    | some before, some after =>
        if before = after then none
        else some (.setTrit s.layer s.row col after)
    | _, _ => none) ++
  (if s.beforeB = s.afterB then [] else [.setBias s.layer s.row s.afterB])

/-- 全部步骤编译成一个补丁。 -/
def compilePatch (steps : List PlanStep) : PlanPatch :=
  steps.flatMap compileStep

/-- 改动数：权重逐列差异数 + 偏置是否变化。 -/
def changedCount (beforeW afterW : List Trit) (beforeB afterB : Trit) : Nat :=
  (beforeW.zip afterW).countP (fun pair => decide (pair.1 ≠ pair.2)) +
    (if beforeB = afterB then 0 else 1)

/-- 层内写一个权重；越界返回 `none`。 -/
def PlanLayer.setTrit? (L : PlanLayer) (row col : Nat) (to : Trit) : Option PlanLayer :=
  if row < L.rows ∧ col < L.cols then
    some { L with w := L.w.set row ((L.w.getD row []).set col to) }
  else
    none

/-- 层内写一个偏置；越界返回 `none`。 -/
def PlanLayer.setBias? (L : PlanLayer) (row : Nat) (to : Trit) : Option PlanLayer :=
  if row < L.rows then
    some { L with b := L.b.set row to }
  else
    none

/-- 在整网上应用一条编辑；层号或行号越界返回 `none`。 -/
def applyEdit (N : PlanNet) : PlanEdit → Option PlanNet
  | .setTrit layer row col to =>
      match N.layers[layer]? with
      | none => none
      | some L =>
          match L.setTrit? row col to with
          | none => none
          | some L' => some { N with layers := N.layers.set layer L' }
  | .setBias layer row to =>
      match N.layers[layer]? with
      | none => none
      | some L =>
          match L.setBias? row to with
          | none => none
          | some L' => some { N with layers := N.layers.set layer L' }

/-- 顺序应用补丁；任一条失败整批返回 `none`。 -/
def applyPatch (N : PlanNet) : PlanPatch → Option PlanNet
  | [] => some N
  | e :: rest =>
      match applyEdit N e with
      | none => none
      | some N' => applyPatch N' rest

/-- 一步与原始网络 / 补丁应用后的网络逐字段一致性的布尔判定。 -/
def stepOk (net trial : PlanNet) (step : PlanStep) : Bool :=
  match net.layers[step.layer]?, trial.layers[step.layer]? with
  | some orig, some after =>
      decide (step.row < orig.rows) &&
        decide (step.row < after.rows) &&
        decide (orig.w.getD step.row [] = step.beforeW) &&
        decide (orig.b.getD step.row .Unknown = step.beforeB) &&
        decide (step.afterW.length = orig.cols) &&
        decide (after.w.getD step.row [] = step.afterW) &&
        decide (after.b.getD step.row .Unknown = step.afterB) &&
        decide (changedCount step.beforeW step.afterW step.beforeB step.afterB = step.changed) &&
        verifyRowChecks after step.row step.afterW step.afterB step.checks
  | _, _ => false

/-- 所有步骤的 `(layer, row)` 互不重复，且每条 `stepOk` 成立。 -/
def stepsOk (net trial : PlanNet) (steps : List PlanStep) : Bool :=
  decide ((steps.map (fun s => (s.layer, s.row))).Nodup) &&
    steps.all (stepOk net trial)

/-- 编辑计划：步骤列表与编译好的补丁。 -/
structure Plan where
  /-- 步骤。 -/
  steps : List PlanStep
  /-- 由步骤编译出的补丁。 -/
  patch : PlanPatch
  deriving DecidableEq

/-- `verify_plan` 的小内核模型：补丁一致、可应用、步骤一致、行见证成立且命中 oracle。 -/
def verifyPlan (net : PlanNet) (plan : Plan) (oracle : List Sample) : Bool :=
  decide (compilePatch plan.steps = plan.patch) &&
  match applyPatch net plan.patch with
  | none => false
  | some trial => stepsOk net trial plan.steps && oracleExact oracle trial

/-! ## 4. 内核可靠性 -/

/-- 单步 `stepOk` 展开成原层 / 最终层与改动数字段。 -/
theorem stepOk_sound {net trial : PlanNet} {step : PlanStep}
    (h : stepOk net trial step = true) :
    ∃ orig after : PlanLayer,
      net.layers[step.layer]? = some orig ∧
      trial.layers[step.layer]? = some after ∧
      step.row < orig.rows ∧
      step.row < after.rows ∧
      orig.w.getD step.row [] = step.beforeW ∧
      orig.b.getD step.row .Unknown = step.beforeB ∧
      step.afterW.length = orig.cols ∧
      after.w.getD step.row [] = step.afterW ∧
      after.b.getD step.row .Unknown = step.afterB ∧
      changedCount step.beforeW step.afterW step.beforeB step.afterB = step.changed ∧
      verifyRowChecks after step.row step.afterW step.afterB step.checks = true := by
  unfold stepOk at h
  cases hn : net.layers[step.layer]? with
  | none => simp [hn] at h
  | some orig =>
      cases ht : trial.layers[step.layer]? with
      | none => simp [hn, ht] at h
      | some after =>
          simp only [hn, ht, Bool.and_eq_true_iff] at h
          rcases h with ⟨⟨⟨⟨⟨⟨⟨⟨h1, h2⟩, h3⟩, h4⟩, h5⟩, h6⟩, h7⟩, h8⟩, h9⟩
          refine ⟨orig, after, rfl, rfl, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_, ?_⟩
          · exact of_decide_eq_true h1
          · exact of_decide_eq_true h2
          · exact of_decide_eq_true h3
          · exact of_decide_eq_true h4
          · exact of_decide_eq_true h5
          · exact of_decide_eq_true h6
          · exact of_decide_eq_true h7
          · exact of_decide_eq_true h8
          · exact h9

/-- **验证器接受 ⇒ 可取到最终网络且补丁、步骤、行见证与 oracle 全部成立。** -/
theorem verifyPlan_sound {net : PlanNet} {plan : Plan} {oracle : List Sample}
    (h : verifyPlan net plan oracle = true) :
    compilePatch plan.steps = plan.patch ∧
    ∃ trial : PlanNet,
      applyPatch net plan.patch = some trial ∧
      (plan.steps.map (fun s => (s.layer, s.row))).Nodup ∧
      (∀ step ∈ plan.steps, stepOk net trial step = true) ∧
      oracleExact oracle trial = true := by
  unfold verifyPlan at h
  rw [Bool.and_eq_true_iff] at h
  obtain ⟨hpatch, hrest⟩ := h
  have hpatchEq : compilePatch plan.steps = plan.patch := of_decide_eq_true hpatch
  cases happly : applyPatch net plan.patch with
  | none => simp [happly] at hrest
  | some trial =>
      simp only [happly, Bool.and_eq_true_iff] at hrest
      obtain ⟨hsteps, horacle⟩ := hrest
      have hsteps' : decide ((plan.steps.map (fun s => (s.layer, s.row))).Nodup) = true ∧
          plan.steps.all (stepOk net trial) = true := by
        unfold stepsOk at hsteps
        simpa only [Bool.and_eq_true_iff] using hsteps
      have hnodup : (plan.steps.map (fun s => (s.layer, s.row))).Nodup :=
        of_decide_eq_true hsteps'.1
      have hall : ∀ step ∈ plan.steps, stepOk net trial step = true := by
        intro step hmem
        exact (List.all_eq_true.mp hsteps'.2) step hmem
      refine ⟨hpatchEq, trial, rfl, hnodup, hall, horacle⟩

/-- **核心语义结论**：验证器接受 ⇒ 补丁应用后的网络在每个验证样本上精确命中 oracle。 -/
theorem verifyPlan_oracle_exact {net : PlanNet} {plan : Plan} {oracle : List Sample}
    (h : verifyPlan net plan oracle = true) :
    ∃ trial : PlanNet,
      applyPatch net plan.patch = some trial ∧
      ∀ sample ∈ oracle, trial.forward sample.input = sample.output := by
  obtain ⟨_, trial, happly, _, _, horacle⟩ := verifyPlan_sound h
  exact ⟨trial, happly, oracleExact_sound horacle⟩

/-- 验证器接受 ⇒ 每个步骤的每条 `RowCheck` 在该步之后的层上成立。 -/
theorem verifyPlan_row_checks_sound {net : PlanNet} {plan : Plan} {oracle : List Sample}
    (h : verifyPlan net plan oracle = true) :
    ∃ trial : PlanNet,
      applyPatch net plan.patch = some trial ∧
      ∀ step ∈ plan.steps, ∃ after : PlanLayer,
        trial.layers[step.layer]? = some after ∧
        ∀ check ∈ step.checks,
          rowPre step.afterW step.afterB check.input = check.preactivation ∧
            rowOut after step.row step.afterW step.afterB check.input = check.target := by
  obtain ⟨_, trial, happly, _, hall, _⟩ := verifyPlan_sound h
  refine ⟨trial, happly, ?_⟩
  intro step hstep
  have hok : stepOk net trial step = true := hall step hstep
  obtain ⟨orig, after, _, ht, _, _, _, _, _, _, _, _, hrow⟩ := stepOk_sound hok
  refine ⟨after, ht, ?_⟩
  intro check hcheck
  exact verifyRowChecks_sound hrow check hcheck
/-! ## 5. 固定最小夹具：接受与篡改拒绝（`by decide`） -/

/-- 1×1 单层网：`w = [[+1]]`、`b = 0`。 -/
def demoNet : PlanNet :=
  { layers := [{ rows := 1, cols := 1, w := [[.True]], b := [.Unknown], resid := false }] }

/-- 验证集：`[+1] ↦ [+1]`。 -/
def demoSamples : List Sample :=
  [{ input := [.True], output := [.True] }]

/-- 恒等步骤：原层就是 `[+1] / 0`，步骤记录同一行与一条见证。 -/
def demoStep : PlanStep :=
  { layer := 0, row := 0,
    beforeW := [.True], beforeB := .Unknown,
    afterW := [.True], afterB := .Unknown,
    changed := 0,
    checks := [{ input := [.True], target := .True, preactivation := 1 }] }

/-- 空补丁（步骤无变化）。 -/
def demoPlan : Plan :=
  { steps := [demoStep], patch := [] }

/-- 验证器接受一个正确的恒等步骤。 -/
theorem demo_verifyPlan_accepts : verifyPlan demoNet demoPlan demoSamples = true := by
  decide

/-- 改动数被篡改（实际 0 写成 1）时验证器拒绝。 -/
theorem demo_verifyPlan_rejects_changed : verifyPlan demoNet
    { steps := [{ demoStep with changed := 1 }], patch := [] } demoSamples = false := by
  decide

/-- 行见证目标被篡改时验证器拒绝。 -/
theorem demo_verifyPlan_rejects_witness : verifyPlan demoNet
    { steps := [{ demoStep with
        checks := [{ input := [.True], target := .False, preactivation := 1 }] }],
      patch := [] } demoSamples = false := by
  decide

/-- 补丁与步骤重新编译结果不一致时验证器拒绝。 -/
theorem demo_verifyPlan_rejects_patch : verifyPlan demoNet
    { steps := [demoStep], patch := [.setBias 0 0 .True] } demoSamples = false := by
  decide

end PlanVerify
end WSP
end TritFormal

-- @proof-triple positive: oracleExact_sound
-- @proof-triple negative: verifyPlan_sound
-- @proof-triple hardened: verifyRowChecks_sound
