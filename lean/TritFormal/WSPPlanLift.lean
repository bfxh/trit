/-
trit-formal / WSPPlanLift.lean

`plan::lift` / `plan::candidates` / `plan::types` 的模型（诚实边界）：

- `buildChecks` / `makeStep`：对应 `lift.rs` 的 `make_step`。给定层、层号、行号、
  求解后的新权重 / 偏置、改动数与行约束，生成逐样本 `RowCheck`（`preactivation`
  由 Lean `rowPre` 重算），只有 `verifyRowChecks` 通过才返回 `PlanStep`；
  `makeStep_some_sound` 证明返回步骤的字段、见证列表与复核结果全部成立。
- `PlanOptions` / `PlanFailureReason` / `PlanFailure` / `PlanOutcome`：对应
  `types.rs` 的搜索预算与失败诊断类型。
- `Activations` / `collectActivations` / `hiddenCandidates`：对应 `candidates.rs`
  的逐层激活收集、模式生成、去重、得分、稳定排序与 `maxBranch` 截断。
- `solveOutputLayer` / `searchPlan` / `planEditsDetailed` / `planEdits`：对应
  `lift.rs` 的完整搜索——输出层逐行求解、隐藏候选回推与 `usedRows` 递归、行/总
  节点预算、`PlanFailureReason` 全部分类与末尾的独立 `verifyPlan` 复核门。
  `planEditsDetailed_solved_verify` / `planEdits_some_verify` 证明成功结果必过
  `verifyPlan`。
- `finishPlan` / `planEditsResult` 保留为早期部分模型的复核门；完整搜索模型在
  §4–§7，向量对拍直接比较 `planEditsDetailed` 的完整结果（含步骤、节点数、失败
  原因、失配数）。

边界：`oracle.check_arch` / 形状错误的 `Result::Err` 路径未建模（假设网络、层、
oracle 形状合法且互配）；Rust `solve_row` 的哈希 `seen` 去重沿用 `WSPPlanRow`
的规范化列表近似（忽略哈希碰撞）。`EmptyNetwork` 与 `VerificationFailed` 分支已
在模型中定义，但公共构造器 `Net::new`（禁止空层）/ `Oracle::new`（禁止零维）与
自洽搜索步骤使它们无法用合法公开夹具触发，向量不覆盖。
-/

import TritFormal.WSPPlanVerify
import TritFormal.WSPPlanRow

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

/-! ## 4. 计划搜索公共类型（`plan::types`） -/

/-- 搜索预算（对应 Rust `PlanOptions`）。 -/
structure PlanOptions where
  /-- 单行允许改动的三值位置数上限。 -/
  maxRowChanges : Nat
  /-- 单次行求解节点上限。 -/
  maxRowNodes : Nat
  /-- 整个计划节点上限。 -/
  maxTotalNodes : Nat
  /-- 最多允许回推修改多少个隐藏行。 -/
  maxHiddenEdits : Nat
  /-- 每个回推节点尝试的隐藏行候选数上限。 -/
  maxBranch : Nat
  deriving DecidableEq, Repr

/-- `PlanOptions::default`。 -/
def PlanOptions.default : PlanOptions :=
  { maxRowChanges := 6
    maxRowNodes := 200000
    maxTotalNodes := 2000000
    maxHiddenEdits := 1
    maxBranch := 64 }

/-- 失败原因分类（对应 Rust `PlanFailureReason`）。 -/
inductive PlanFailureReason where
  /-- 空网不满足 oracle 且无层可编辑。 -/
  | emptyNetwork
  /-- 某行在改动上限内无解。 -/
  | rowInfeasible (layer row maxChanges : Nat)
  /-- 某行节点预算耗尽。 -/
  | rowBudgetExhausted (layer row : Nat)
  /-- 全局节点预算耗尽。 -/
  | totalBudgetExhausted
  /-- 需要回推但没有隐藏候选。 -/
  | noHiddenCandidates
  /-- 全部隐藏候选都尝试过仍无完整计划。 -/
  | hiddenCandidatesExhausted (tried budgetHits : Nat)
  /-- 独立复核拒绝（内部一致性错误）。 -/
  | verificationFailed
  deriving DecidableEq, Repr

/-- 失败诊断（对应 Rust `PlanFailure`）。 -/
structure PlanFailure where
  /-- 失败原因。 -/
  reason : PlanFailureReason
  /-- 累计节点数。 -/
  nodes : Nat
  /-- 原网络上 oracle 的失配样本数。 -/
  mismatches : Nat
  deriving DecidableEq, Repr

/-- `plan_edits_detailed` 的完整结果（对应 Rust `PlanOutcome`）。 -/
inductive PlanOutcome where
  /-- 找到并通过 `verifyPlan` 的计划；附带总节点数。 -/
  | solved (plan : Plan) (nodes : Nat)
  /-- 未找到完整计划。 -/
  | failed (failure : PlanFailure)
  deriving DecidableEq

/-! ## 5. 激活收集与隐藏候选（`plan::candidates`） -/

/-- 空层占位（越界读取时使用；合法夹具不会走到）。 -/
def emptyPlanLayer : PlanLayer :=
  { rows := 0, cols := 0, w := [], b := [], resid := false }

/-- 按层号取层；越界返回空层。 -/
def layerAt (net : PlanNet) (index : Nat) : PlanLayer :=
  net.layers.getD index emptyPlanLayer

/-- 逐层激活：`inputs[layer][sample]` 是进入该层的激活，`outputs[layer][sample]`
是该层输出激活。 -/
structure Activations where
  /-- `[layer][sample]` 输入激活。 -/
  inputs : List (List (List Trit))
  /-- `[layer][sample]` 输出激活。 -/
  outputs : List (List (List Trit))
  deriving DecidableEq

/-- 读 `acts.inputs[layer][sample]`。 -/
def activationInput (acts : Activations) (layer sample : Nat) : List Trit :=
  (acts.inputs.getD layer []).getD sample []

/-- 读 `acts.outputs[layer][sample]`。 -/
def activationOutput (acts : Activations) (layer sample : Nat) : List Trit :=
  (acts.outputs.getD layer []).getD sample []

/-- `layer_outputs`：逐行 `rowOut` 的一层前向。 -/
def layerOutputs (L : PlanLayer) (input : List Trit) : List Trit :=
  L.act input

/-- 逐层收集全部样本的输入 / 输出激活；对应 Rust `collect_activations`。 -/
def collectActivationsAux : List PlanLayer → List (List Trit) → Activations
  | [], _ => { inputs := [], outputs := [] }
  | L :: ls, prev =>
      let outs := prev.map fun sample => layerOutputs L sample
      let rest := collectActivationsAux ls outs
      { inputs := prev :: rest.inputs, outputs := outs :: rest.outputs }

/-- 从 oracle 输入收集各层激活。 -/
def collectActivations (net : PlanNet) (oracle : List Sample) : Activations :=
  collectActivationsAux net.layers (oracle.map fun sample => sample.input)

/-- 三值翻转选项；逐行对应 Rust `flip_options`。 -/
def flipOptions : Trit → List Trit
  | .True => [.False]
  | .False => [.True]
  | .Unknown => [.True, .False]

/-- 改写隐藏层某行后向前推到底；对应 Rust `forward_with_hidden_patch`。 -/
def forwardWithHiddenPatch (net : PlanNet) (acts : Activations)
    (layer row : Nat) (targets : List Trit) (sample : Nat) : List Trit :=
  let current := activationOutput acts layer sample
  let patched := current.set row (targets.getD sample .Unknown)
  PlanVerify.forwardLayers (net.layers.drop (layer + 1)) patched

/-- 隐藏候选得分：全样本最终输出与 oracle 输出逐位相等的总数。 -/
def scoreCandidate (net : PlanNet) (oracle : List Sample) (acts : Activations)
    (layer row : Nat) (targets : List Trit) : Nat :=
  (List.range targets.length).foldl (fun acc sample =>
    let output := forwardWithHiddenPatch net acts layer row targets sample
    let wanted := (oracle.getD sample { input := [], output := [] }).output
    acc + (output.zip wanted).countP (fun p => decide (p.1 = p.2))) 0

/-- 对当前行输出向量的失配样本单独翻转得到的模式。 -/
def flipTargetsForSample (current : List Trit) (sample : Nat) : List (List Trit) :=
  let value := current.getD sample .Unknown
  (flipOptions value).map fun option => current.set sample option

/-- 把所有失配样本一起翻转（零激活统一取 `zeroChoice`）。 -/
def allMismatchTargets (current : List Trit) (mismatches : List Nat)
    (zeroChoice : Trit) : List Trit :=
  mismatches.foldl (fun targets sample =>
    let value := current.getD sample .Unknown
    let next :=
      match value with
      | .True => .False
      | .False => .True
      | .Unknown => zeroChoice
    targets.set sample next) current

/-- 一行的模式序列：逐失配样本翻转，再追加两个“全体失配一起翻”变体。 -/
def rowPatterns (current : List Trit) (mismatches : List Nat) : List (List Trit) :=
  mismatches.flatMap (fun sample => flipTargetsForSample current sample) ++
    [allMismatchTargets current mismatches .True,
     allMismatchTargets current mismatches .False]

/-- 过滤与当前行输出相同的模式并按首次出现去重（对应 Rust `seen`）。 -/
def dedupPatternsAux (seen : List (List Trit)) :
    List (List Trit) → List (List Trit) → List (List Trit)
  | [], acc => acc.reverse
  | pattern :: rest, acc =>
      if seen.any (fun s => decide (s = pattern)) then
        dedupPatternsAux seen rest acc
      else
        dedupPatternsAux (pattern :: seen) rest (pattern :: acc)

/-- 一行候选模式：先丢弃等于当前输出的项，再按首次出现去重。 -/
def dedupPatterns (current : List Trit) (patterns : List (List Trit)) : List (List Trit) :=
  dedupPatternsAux [] (patterns.filter fun p => decide (p ≠ current)) []

/-- 一行在全部样本上的当前输出。 -/
def rowOutputsAcross (acts : Activations) (layer row count : Nat) : List Trit :=
  (List.range count).map fun sample =>
    (activationOutput acts layer sample).getD row .Unknown

/-- 隐藏行候选（对应 Rust `HiddenCandidate`）。 -/
structure HiddenCandidate where
  /-- 层号。 -/
  layer : Nat
  /-- 行号。 -/
  row : Nat
  /-- 目标行输出（每样本一个）。 -/
  targets : List Trit
  /-- 补丁后最终输出与 oracle 的逐位命中数。 -/
  score : Nat
  deriving DecidableEq

/-- 候选排序：得分降序、层号降序、行号升序。 -/
def candidateBefore (a b : HiddenCandidate) : Bool :=
  decide (a.score > b.score) ||
    (decide (a.score = b.score) &&
      (decide (a.layer > b.layer) ||
        (decide (a.layer = b.layer) && decide (a.row < b.row))))

/-- 候选稳定插入排序的单步。 -/
def insertCandidate (candidate : HiddenCandidate) :
    List HiddenCandidate → List HiddenCandidate
  | [] => [candidate]
  | x :: xs =>
      if candidateBefore candidate x then candidate :: x :: xs
      else x :: insertCandidate candidate xs

/-- 候选稳定排序。 -/
def sortCandidates (candidates : List HiddenCandidate) : List HiddenCandidate :=
  candidates.foldl (fun acc candidate => insertCandidate candidate acc) []

/-- 已用行列表中是否含给定 `(层号, 行号)`。 -/
def memLayerRow (xs : List (Nat × Nat)) (x : Nat × Nat) : Bool :=
  xs.any fun y => decide (y = x)

/-- 未截断的隐藏候选：按层号降序、行号升序、模式出现序生成。 -/
def rawHiddenCandidates (net : PlanNet) (oracle : List Sample) (acts : Activations)
    (mismatches : List Nat) (usedRows : List (Nat × Nat)) : List HiddenCandidate :=
  ((List.range (net.layers.length - 1)).reverse).flatMap fun layerIndex =>
    let layer := layerAt net layerIndex
    (List.range layer.rows).flatMap fun row =>
      if memLayerRow usedRows (layerIndex, row) then []
      else
        let current := rowOutputsAcross acts layerIndex row oracle.length
        let patterns := dedupPatterns current (rowPatterns current mismatches)
        patterns.map fun targets =>
          { layer := layerIndex
            row := row
            targets := targets
            score := scoreCandidate net oracle acts layerIndex row targets }

/-- 隐藏候选入口：生成、排序并按 `maxBranch` 截断。 -/
def hiddenCandidates (net : PlanNet) (oracle : List Sample) (acts : Activations)
    (mismatches : List Nat) (options : PlanOptions)
    (usedRows : List (Nat × Nat)) : List HiddenCandidate :=
  (sortCandidates (rawHiddenCandidates net oracle acts mismatches usedRows)).take
    options.maxBranch

/-! ## 6. 输出层求解、隐藏回推与失败分类（`search_plan`） -/

/-- `solve_output_layer` 的结果。 -/
inductive OutputSolve where
  /-- 输出层已解出（可能为空步骤表，表示无需编辑）。 -/
  | solved (steps : List PlanStep)
  /-- 输出层某个失败原因（随后可能进入隐藏回推）。 -/
  | failed (reason : PlanFailureReason)
  deriving DecidableEq

/-- `search_plan` 的结果。 -/
inductive SearchOutcome where
  /-- 找到候选步骤列表。 -/
  | solved (steps : List PlanStep)
  /-- 失败原因。 -/
  | failed (reason : PlanFailureReason)
  deriving DecidableEq

/-- 输出层某行的约束：输入取该层输入激活，目标取 oracle 输出第 `row` 位。 -/
def solveOutputConstraints (acts : Activations) (oracle : List Sample)
    (layerIndex row : Nat) : List RowConstraint :=
  let inputs := acts.inputs.getD layerIndex []
  (List.range inputs.length).map fun sample =>
    let input := inputs.getD sample []
    let target :=
      ((oracle.getD sample { input := [], output := [] }).output).getD row .Unknown
    { input := input, target := target }

/-- `solve_output_layer` 的逐行循环：`fuel` 为剩余行数。 -/
def solveOutputRows (net : PlanNet) (acts : Activations) (oracle : List Sample)
    (options : PlanOptions) (layerIndex : Nat) :
    Nat → Nat → List PlanStep → Nat → OutputSolve × Nat
  | 0, _, steps, nodes => (.solved steps, nodes)
  | fuel + 1, row, steps, nodes =>
      let layer := layerAt net layerIndex
      let constraints := solveOutputConstraints acts oracle layerIndex row
      let remaining := options.maxTotalNodes - nodes
      if remaining = 0 then
        (.failed .totalBudgetExhausted, nodes)
      else
        let rowOptions : RowSolveOptions :=
          { maxChanges := options.maxRowChanges
            maxNodes := min options.maxRowNodes remaining }
        let outcome := solveRow layer row constraints rowOptions
        let nodes1 := nodes + outcome.nodes
        match outcome with
        | .infeasible _ =>
            (.failed (.rowInfeasible layerIndex row options.maxRowChanges), nodes1)
        | .budgetExhausted _ =>
            (.failed (.rowBudgetExhausted layerIndex row), nodes1)
        | .solved solution =>
            if solution.changed = 0 then
              solveOutputRows net acts oracle options layerIndex fuel (row + 1)
                steps nodes1
            else
              match makeStep layer layerIndex row solution.newWeights solution.newBias
                  solution.changed constraints with
              | some step =>
                  solveOutputRows net acts oracle options layerIndex fuel (row + 1)
                    (steps ++ [step]) nodes1
              | none => (.failed .verificationFailed, nodes1)

/-- `solve_output_layer`：从最后一层起逐行求解。 -/
def solveOutputLayer (net : PlanNet) (acts : Activations) (oracle : List Sample)
    (options : PlanOptions) (nodes : Nat) : OutputSolve × Nat :=
  let layerIndex := net.layers.length - 1
  let layer := layerAt net layerIndex
  solveOutputRows net acts oracle options layerIndex layer.rows 0 [] nodes

/-- oracle 在给定网络上的失配样本下标（升序）。 -/
def oracleMismatches (oracle : List Sample) (net : PlanNet) : List Nat :=
  (List.range oracle.length).filter fun sample =>
    let s := oracle.getD sample { input := [], output := [] }
    decide (net.forward s.input ≠ s.output)

/-- oracle 在给定网络上的失配样本数（Rust `oracle.loss`）。 -/
def oracleLoss (oracle : List Sample) (net : PlanNet) : Nat :=
  (oracleMismatches oracle net).length

/-- 隐藏候选对应的行约束：样本 `0..oracle.len` 的层输入与候选目标。 -/
def hiddenCandidateConstraints (acts : Activations) (oracle : List Sample)
    (layerIndex : Nat) (targets : List Trit) : List RowConstraint :=
  let inputs := acts.inputs.getD layerIndex []
  (List.range oracle.length).map fun sample =>
    { input := inputs.getD sample []
      target := targets.getD sample .Unknown }

/-- 遍历隐藏候选：行求解、应用补丁、递归回推并累计失败统计。 -/
def searchCandidates (net : PlanNet) (acts : Activations) (oracle : List Sample)
    (options : PlanOptions)
    (recurse : HiddenCandidate → PlanNet → Nat → SearchOutcome × Nat) :
    List HiddenCandidate → Nat → Nat → Nat → SearchOutcome × Nat
  | [], nodes, tried, budgetHits =>
      (.failed (.hiddenCandidatesExhausted tried budgetHits), nodes)
  | candidate :: rest, nodes, tried, budgetHits =>
      if nodes ≥ options.maxTotalNodes then
        (.failed .totalBudgetExhausted, nodes)
      else
        let tried1 := tried + 1
        let layer := layerAt net candidate.layer
        let constraints := hiddenCandidateConstraints acts oracle candidate.layer
          candidate.targets
        let remaining := options.maxTotalNodes - nodes
        let rowOptions : RowSolveOptions :=
          { maxChanges := options.maxRowChanges
            maxNodes := min options.maxRowNodes remaining }
        let outcome := solveRow layer candidate.row constraints rowOptions
        let nodes1 := nodes + outcome.nodes
        match outcome with
        | .infeasible _ =>
            searchCandidates net acts oracle options recurse rest nodes1 tried1 budgetHits
        | .budgetExhausted _ =>
            searchCandidates net acts oracle options recurse rest nodes1 tried1
              (budgetHits + 1)
        | .solved solution =>
            if solution.changed = 0 then
              searchCandidates net acts oracle options recurse rest nodes1 tried1 budgetHits
            else
              match makeStep layer candidate.layer candidate.row solution.newWeights
                  solution.newBias solution.changed constraints with
              | none => (.failed .verificationFailed, nodes1)
              | some step =>
                  let patch := compilePatch [step]
                  match applyPatch net patch with
                  | none =>
                      searchCandidates net acts oracle options recurse rest nodes1 tried1
                        budgetHits
                  | some modified =>
                      let (restOutcome, nodes2) := recurse candidate modified nodes1
                      match restOutcome with
                      | .solved steps => (.solved (step :: steps), nodes2)
                      | .failed reason =>
                          match reason with
                          | .totalBudgetExhausted =>
                              (.failed .totalBudgetExhausted, nodes2)
                          | .rowBudgetExhausted _ _ =>
                              searchCandidates net acts oracle options recurse rest nodes2
                                tried1 (budgetHits + 1)
                          | _ =>
                              searchCandidates net acts oracle options recurse rest nodes2
                                tried1 budgetHits

/-- `searchPlan` 公共前缀的结果：终局，或输出层失败后可供隐藏回推的状态。 -/
inductive SearchPrefix where
  /-- 已经得出结果。 -/
  | done (outcome : SearchOutcome) (nodes : Nat)
  /-- 输出层失败，附带失败原因、激活与当前节点数。 -/
  | hidden (failure : PlanFailureReason) (acts : Activations) (nodes : Nat)

/-- `searchPlan` 的公共前缀：总预算、空网、激活收集与输出层求解。 -/
def searchPlanPrefix (net : PlanNet) (oracle : List Sample) (options : PlanOptions)
    (nodes : Nat) : SearchPrefix :=
  let depth := net.layers.length
  if nodes ≥ options.maxTotalNodes then
    .done (.failed .totalBudgetExhausted) nodes
  else if depth = 0 then
    .done (if oracleExact oracle net then .solved [] else .failed .emptyNetwork) nodes
  else
    let acts := collectActivations net oracle
    let (outSolve, nodes1) := solveOutputLayer net acts oracle options nodes
    match outSolve with
    | .solved steps => .done (.solved steps) nodes1
    | .failed reason => .hidden reason acts nodes1

/-- `search_plan` 的递归模型：按剩余隐藏编辑数 `hiddenLeft` 结构递归，先解输出层，
失败时按隐藏候选回推。 -/
def searchPlan (net : PlanNet) (oracle : List Sample) (options : PlanOptions) :
    Nat → List (Nat × Nat) → Nat → SearchOutcome × Nat
  | 0, _, nodes =>
      match searchPlanPrefix net oracle options nodes with
      | .done outcome nodes' => (outcome, nodes')
      | .hidden failure _ nodes' => (.failed failure, nodes')
  | hiddenLeft + 1, usedRows, nodes =>
      match searchPlanPrefix net oracle options nodes with
      | .done outcome nodes' => (outcome, nodes')
      | .hidden outputFailure acts nodes' =>
          if net.layers.length < 2 then
            (.failed outputFailure, nodes')
          else
            let mismatches := oracleMismatches oracle net
            let candidates := hiddenCandidates net oracle acts mismatches options usedRows
            if candidates.isEmpty then
              (.failed .noHiddenCandidates, nodes')
            else
              searchCandidates net acts oracle options
                (fun candidate modified nodes'' =>
                  searchPlan modified oracle options hiddenLeft
                    (usedRows ++ [(candidate.layer, candidate.row)]) nodes'')
                candidates nodes' 0 0

/-- `plan_edits_detailed` 的完整模型：搜索后再交给独立 `verifyPlan` 复核门。 -/
def planEditsDetailed (net : PlanNet) (oracle : List Sample)
    (options : PlanOptions) : PlanOutcome :=
  let (outcome, nodes) :=
    searchPlan net oracle options options.maxHiddenEdits [] 0
  let mismatches := oracleLoss oracle net
  match outcome with
  | .solved steps =>
      let plan : Plan := { steps := steps, patch := compilePatch steps }
      if verifyPlan net plan oracle then
        .solved plan nodes
      else
        .failed { reason := .verificationFailed, nodes := nodes, mismatches := mismatches }
  | .failed reason =>
      .failed { reason := reason, nodes := nodes, mismatches := mismatches }

/-- `plan_edits` 的 Option 包装。 -/
def planEdits (net : PlanNet) (oracle : List Sample)
    (options : PlanOptions) : Option Plan :=
  match planEditsDetailed net oracle options with
  | .solved plan _ => some plan
  | .failed _ => none

/-- 隐藏候选在截断后不超过 `maxBranch`。 -/
theorem hiddenCandidates_length_le (net : PlanNet) (oracle : List Sample)
    (acts : Activations) (mismatches : List Nat) (options : PlanOptions)
    (usedRows : List (Nat × Nat)) :
    (hiddenCandidates net oracle acts mismatches options usedRows).length ≤
      options.maxBranch := by
  unfold hiddenCandidates
  rw [List.length_take]
  exact Nat.min_le_left _ _

/-- **完整搜索模型可靠**：`planEditsDetailed` 返回成功时，计划必通过 `verifyPlan`。 -/
theorem planEditsDetailed_solved_verify {net : PlanNet} {oracle : List Sample}
    {options : PlanOptions} {plan : Plan} {nodes : Nat}
    (h : planEditsDetailed net oracle options = .solved plan nodes) :
    verifyPlan net plan oracle = true := by
  unfold planEditsDetailed at h
  dsimp only at h
  split at h
  · split at h
    · rename_i hv
      cases h
      exact hv
    · cases h
  · cases h

/-- **`plan_edits` 成功结果可靠**：返回的任意计划都通过 `verifyPlan`。 -/
theorem planEdits_some_verify {net : PlanNet} {oracle : List Sample}
    {options : PlanOptions} {plan : Plan}
    (h : planEdits net oracle options = some plan) :
    verifyPlan net plan oracle = true := by
  unfold planEdits at h
  split at h
  · rename_i planOut nodesOut hd
    simp only [Option.some.injEq] at h
    subst h
    exact planEditsDetailed_solved_verify hd
  · cases h

end PlanLift
end WSP
end TritFormal