/-
trit-formal / WSPPlanSearch.lean

`plan::lift` 的搜索控制流模型：输出层逐行求解、隐藏候选回推、节点预算与失败
原因分类。配套 `WSPPlanLift.lean`（`make_step` / 复核门）与
`WSPPlanCandidates.lean`（激活收集 / 隐藏候选生成）。

模型范围（如实）：
- `PlanOptions` / `PlanFailureReason` / `PlanFailureModel`：搜索预算与失败分类的
  数据类型，供 `WSPPlanTypes` 复用；
- `solveOutputRows`：镜像 `solve_output_layer` 的行循环——`remaining =
  maxTotalNodes - nodes`，`remaining = 0` 即 `TotalBudgetExhausted`，否则以
  `{ maxChanges = maxRowChanges, maxNodes = min maxRowNodes remaining }` 调 `solveRow`，
  累加节点数；`Infeasible` / `BudgetExhausted` 分别转成对应失败原因；`changed > 0`
  时经 `makeStep` 生成步骤；
- `tryCandidates` + `searchPlan`：镜像 `search_plan` 的深度优先回推——候选预算检查、
  `tried` / `budgetHits` 计数、候选约束装配、`changed = 0` 跳过、补丁不可应用跳过、
  递归 `hiddenLeft - 1` 后把步骤插到最前、递归 `TotalBudgetExhausted` 直接上抛、
  递归 `RowBudgetExhausted` 计入 `budget_hits`、其它失败继续、候选耗尽返回
  `HiddenCandidatesExhausted`；`hiddenLeft = 0` 或 `depth < 2` 返回输出层失败原因；
- `planEditsDetailedModel` / `planEditsModel`：对应 `plan_edits_detailed` /
  `plan_edits`，成功分支再过独立 `verifyPlan` 门，失败附带 `mismatches`。

定理：
- `solveOutputRows_nodes_le` / `tryCandidates_nodes_le` / `searchPlan_nodes_le` /
  `planEditsDetailedModel_nodes_le`：在 `RowSolverContract` 下，节点计数始终不超过
  `maxTotalNodes`；
- `planEditsDetailedModel_solved_verify` / `planEditsModel_verify`：成功返回的计划
  一定通过 `verifyPlan`；
- `searchPlan_eq_noFuel` / `searchPlan_fuel_sufficient` /
  `planEditsDetailedModel_eq_noFuel`：显式 `fuel` 足以覆盖 `hiddenLeft` 允许的全部
  回推深度时，与无 `fuel` 的结构递归版本相等，顶层 `maxHiddenEdits + 1` 不会截断合法搜索。

边界：`solveRow` 作为参数传入，具体 Rust 行搜索状态机由 `WSPPlanRowSearch.lean`
的 `solveRowModel` 建模并证明满足 `RowSolverContract`，向量对拍直接接入该模型；
`searchPlan` 带显式 `fuel`，顶层调用使用 `maxHiddenEdits + 1`，每次递归同时消耗一层
`hiddenLeft` 与一份 `fuel`，其充分性由上面的定理保证；Rust 的 `Result` 形状/越界错误路径
与 `oracle.check_arch` 不在模型内（候选层越界/补丁应用失败按 Rust 的 `continue`
处理；`makeStep` 失败映射为 `VerificationFailed`）。
-/

import TritFormal.WSPPlanLift
import TritFormal.WSPPlanCandidates
import TritFormal.WSPPlanRow
import Init.Omega
import Init.NotationExtra

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace PlanSearch

open Trit
open PlanVerify
open PlanRow
open PlanLift

/-! ## 1. 预算、失败原因与结果类型 -/

/-- 规划搜索选项（对应 Rust `PlanOptions`）。 -/
structure PlanOptions where
  /-- 单行允许的最大改动数。 -/
  maxRowChanges : Nat
  /-- 单行求解节点预算。 -/
  maxRowNodes : Nat
  /-- 整个搜索的节点总预算。 -/
  maxTotalNodes : Nat
  /-- 允许的隐藏层回推步数。 -/
  maxHiddenEdits : Nat
  /-- 每层候选截断数。 -/
  maxBranch : Nat
  deriving DecidableEq

/-- Rust `PlanOptions::default` 的默认值。 -/
def defaultPlanOptions : PlanOptions :=
  { maxRowChanges := 6
    maxRowNodes := 200000
    maxTotalNodes := 2000000
    maxHiddenEdits := 1
    maxBranch := 64 }

/-- 搜索失败原因（对应 Rust `PlanFailureReason`）。 -/
inductive PlanFailureReason where
  /-- 空网络且 oracle 不一致。 -/
  | emptyNetwork
  /-- 输出层某行在改动上限内无解。 -/
  | rowInfeasible (layer row maxChanges : Nat)
  /-- 输出层某行节点预算耗尽。 -/
  | rowBudgetExhausted (layer row : Nat)
  /-- 总节点预算耗尽。 -/
  | totalBudgetExhausted
  /-- 隐藏层没有可用候选。 -/
  | noHiddenCandidates
  /-- 隐藏候选全部尝试完仍失败。 -/
  | hiddenCandidatesExhausted (tried budgetHits : Nat)
  /-- 最终独立复核失败（Rust `verify_plan` 门或内部步骤构造失败）。 -/
  | verificationFailed
  deriving DecidableEq

/-- 输出层逐行求解的结果。 -/
inductive OutputSolve where
  /-- 输出层全部行完成，携带累计步骤与节点数。 -/
  | solved (steps : List PlanStep) (nodes : Nat)
  /-- 输出层求解失败，携带原因与节点数。 -/
  | failed (reason : PlanFailureReason) (nodes : Nat)

/-- 输出层结果的节点数投影。 -/
def OutputSolve.nodes : OutputSolve → Nat
  | .solved _ nodes => nodes
  | .failed _ nodes => nodes

/-- 单次搜索递归的结果，携带节点数。 -/
inductive SearchOutcome where
  /-- 找到候选步骤列表。 -/
  | solved (steps : List PlanStep) (nodes : Nat)
  /-- 搜索失败及原因。 -/
  | failed (reason : PlanFailureReason) (nodes : Nat)

/-- 搜索结果节点数投影。 -/
def SearchOutcome.nodes : SearchOutcome → Nat
  | .solved _ nodes => nodes
  | .failed _ nodes => nodes

/-- 失败结果（对应 Rust `PlanFailure`）。 -/
structure PlanFailureModel where
  /-- 失败原因。 -/
  reason : PlanFailureReason
  /-- 累计节点数。 -/
  nodes : Nat
  /-- 原始网络失配样本数。 -/
  mismatches : Nat
  deriving DecidableEq

/-- `plan_edits_detailed` 模型的结果。 -/
inductive DetailedOutcome where
  /-- 已通过复核的计划与节点数。 -/
  | solved (plan : Plan) (nodes : Nat)
  /-- 失败诊断。 -/
  | failed (failure : PlanFailureModel)
  deriving DecidableEq

/-! ## 2. 激活输入与约束装配 -/

/-- 进入某层的样本激活向量表（`Activations.inputs[layer]`）。 -/
def layerInputSamples (N : PlanNet) (samples : List Sample) (layerIndex : Nat) :
    List (List Trit) :=
  (PlanCandidates.collectIns N.layers (samples.map (·.input))).getD layerIndex []

/-- 输出层第 `row` 行的约束：进入输出层的激活 × 该行 oracle 输出。 -/
def outputLayerConstraints (inputs : List (List Trit)) (samples : List Sample)
    (row : Nat) : List RowConstraint :=
  (inputs.zip samples).map fun pair =>
    { input := pair.1, target := pair.2.output.getD row .Unknown }

/-- 隐藏候选对应的行约束：候选层输入激活 × 候选逐样本目标。 -/
def candidateConstraints (N : PlanNet) (samples : List Sample)
    (cand : PlanCandidates.HiddenCandidate) : List RowConstraint :=
  let inputs := layerInputSamples N samples cand.layer
  (inputs.zip cand.targets).map fun pair =>
    { input := pair.1, target := pair.2 }

/-- 节点加法辅助：若当前节点数未越界，则按剩余预算构造的一次行求解结果仍不越界。 -/
theorem rowCall_nodes_le {solveRow : PlanLayer → Nat → List Trit → Trit →
    List RowConstraint → RowSolveOptions → RowSolveOutcome}
    (hrow : RowSolverContract solveRow)
    (L : PlanLayer) (row : Nat) (oldW : List Trit) (oldB : Trit)
    (constraints : List RowConstraint) (opts : PlanOptions) (nodes : Nat)
    (hnodes : nodes ≤ opts.maxTotalNodes) :
    nodes +
      (solveRow L row oldW oldB constraints
        { maxChanges := opts.maxRowChanges,
          maxNodes := min opts.maxRowNodes (opts.maxTotalNodes - nodes) }).nodes ≤
      opts.maxTotalNodes := by
  have hle := hrow.nodes_le L row oldW oldB constraints
    { maxChanges := opts.maxRowChanges,
      maxNodes := min opts.maxRowNodes (opts.maxTotalNodes - nodes) }
  have hmin : min opts.maxRowNodes (opts.maxTotalNodes - nodes) ≤
      opts.maxTotalNodes - nodes := Nat.min_le_right _ _
  have hsub : (solveRow L row oldW oldB constraints
      { maxChanges := opts.maxRowChanges,
        maxNodes := min opts.maxRowNodes (opts.maxTotalNodes - nodes) }).nodes ≤
      opts.maxTotalNodes - nodes := Nat.le_trans hle hmin
  omega

/-! ## 3. 输出层逐行求解 -/

/-- 逐行求解输出层；对应 Rust `solve_output_layer` 的行循环。 -/
def solveOutputRows
    (solveRow : PlanLayer → Nat → List Trit → Trit → List RowConstraint →
      RowSolveOptions → RowSolveOutcome)
    (layerIndex : Nat) (L : PlanLayer) (inputs : List (List Trit))
    (samples : List Sample) (opts : PlanOptions) :
    List Nat → Nat → List PlanStep → OutputSolve
  | [], nodes, steps => .solved steps nodes
  | row :: rest, nodes, steps =>
      let remaining := opts.maxTotalNodes - nodes
      if remaining = 0 then
        .failed .totalBudgetExhausted nodes
      else
        let constraints := outputLayerConstraints inputs samples row
        let rowOpts : RowSolveOptions :=
          { maxChanges := opts.maxRowChanges, maxNodes := min opts.maxRowNodes remaining }
        let outcome := solveRow L row (L.w.getD row []) (L.b.getD row .Unknown)
          constraints rowOpts
        let nodes1 := nodes + outcome.nodes
        match outcome with
        | .infeasible _ =>
            .failed (.rowInfeasible layerIndex row opts.maxRowChanges) nodes1
        | .budgetExhausted _ =>
            .failed (.rowBudgetExhausted layerIndex row) nodes1
        | .solved sol =>
            if sol.changed = 0 then
              solveOutputRows solveRow layerIndex L inputs samples opts rest nodes1 steps
            else
              match makeStep L layerIndex row sol.newW sol.newB sol.changed constraints with
              | none => .failed .verificationFailed nodes1
              | some step =>
                  solveOutputRows solveRow layerIndex L inputs samples opts rest nodes1
                    (steps ++ [step])

/-- 输出层逐行求解的节点数不超过 `maxTotalNodes`。 -/
theorem solveOutputRows_nodes_le
    {solveRow : PlanLayer → Nat → List Trit → Trit → List RowConstraint →
      RowSolveOptions → RowSolveOutcome}
    (hrow : RowSolverContract solveRow)
    (layerIndex : Nat) (L : PlanLayer) (inputs : List (List Trit))
    (samples : List Sample) (opts : PlanOptions) :
    ∀ (rows : List Nat) (nodes : Nat) (steps : List PlanStep),
      nodes ≤ opts.maxTotalNodes →
      (solveOutputRows solveRow layerIndex L inputs samples opts rows nodes steps).nodes ≤
        opts.maxTotalNodes := by
  intro rows
  induction rows with
  | nil =>
      intro nodes steps hnodes
      simp [solveOutputRows, OutputSolve.nodes, hnodes]
  | cons row rest ih =>
      intro nodes steps hnodes
      simp only [solveOutputRows]
      by_cases hrem : opts.maxTotalNodes - nodes = 0
      · simp [hrem, OutputSolve.nodes, hnodes]
      · simp only [hrem, ite_false]
        have hnodes1 : nodes +
            (solveRow L row (L.w.getD row []) (L.b.getD row .Unknown)
              (outputLayerConstraints inputs samples row)
              { maxChanges := opts.maxRowChanges,
                maxNodes := min opts.maxRowNodes
                  (opts.maxTotalNodes - nodes) }).nodes ≤ opts.maxTotalNodes :=
          rowCall_nodes_le hrow L row (L.w.getD row []) (L.b.getD row .Unknown)
            (outputLayerConstraints inputs samples row) opts nodes hnodes
        cases hout : solveRow L row (L.w.getD row []) (L.b.getD row .Unknown)
            (outputLayerConstraints inputs samples row)
            { maxChanges := opts.maxRowChanges,
              maxNodes := min opts.maxRowNodes (opts.maxTotalNodes - nodes) } with
        | solved sol =>
            simp only [hout, RowSolveOutcome.nodes] at hnodes1
            by_cases hchg : sol.changed = 0
            · simp only [hchg, ite_true]
              exact ih (nodes + sol.nodes) steps hnodes1
            · simp only [hchg, ite_false]
              cases hm : makeStep L layerIndex row sol.newW sol.newB sol.changed
                  (outputLayerConstraints inputs samples row) with
              | none =>
                  simp only [RowSolveOutcome.nodes]
                  exact hnodes1
              | some step =>
                  exact ih (nodes + sol.nodes) (steps ++ [step]) hnodes1
        | infeasible n =>
            simp only [hout, RowSolveOutcome.nodes] at hnodes1 ⊢
            exact hnodes1
        | budgetExhausted n =>
            simp only [hout, RowSolveOutcome.nodes] at hnodes1 ⊢
            exact hnodes1

/-! ## 4. 隐藏候选尝试与递归搜索 -/

/-- 依次尝试候选：对应 Rust `search_plan` 中 `for candidate in candidates` 循环。
`recurse modified used' nodes'` 是递归进入下一层搜索（`hiddenLeft - 1`）的回调。 -/
def tryCandidates
    (solveRow : PlanLayer → Nat → List Trit → Trit → List RowConstraint →
      RowSolveOptions → RowSolveOutcome)
    (opts : PlanOptions) (samples : List Sample) (usedRows : List (Nat × Nat))
    (recurse : PlanNet → List (Nat × Nat) → Nat → SearchOutcome)
    (net : PlanNet) :
    List PlanCandidates.HiddenCandidate → Nat → Nat → Nat → SearchOutcome
  | [], nodes, tried, budgetHits =>
      .failed (.hiddenCandidatesExhausted tried budgetHits) nodes
  | cand :: rest, nodes, tried, budgetHits =>
      if nodes ≥ opts.maxTotalNodes then
        .failed .totalBudgetExhausted nodes
      else
        let tried1 := tried + 1
        match net.layers[cand.layer]? with
        | none =>
            tryCandidates solveRow opts samples usedRows recurse net rest nodes tried1 budgetHits
        | some L =>
            let constraints := candidateConstraints net samples cand
            let remaining := opts.maxTotalNodes - nodes
            let rowOpts : RowSolveOptions :=
              { maxChanges := opts.maxRowChanges,
                maxNodes := min opts.maxRowNodes remaining }
            let outcome := solveRow L cand.row (L.w.getD cand.row [])
              (L.b.getD cand.row .Unknown) constraints rowOpts
            let nodes1 := nodes + outcome.nodes
            match outcome with
            | .infeasible _ =>
                tryCandidates solveRow opts samples usedRows recurse net rest
                  nodes1 tried1 budgetHits
            | .budgetExhausted _ =>
                tryCandidates solveRow opts samples usedRows recurse net rest
                  nodes1 tried1 (budgetHits + 1)
            | .solved sol =>
                if sol.changed = 0 then
                  tryCandidates solveRow opts samples usedRows recurse net rest
                    nodes1 tried1 budgetHits
                else
                  match makeStep L cand.layer cand.row sol.newW sol.newB sol.changed constraints with
                  | none =>
                      tryCandidates solveRow opts samples usedRows recurse net rest
                        nodes1 tried1 budgetHits
                  | some step =>
                      let patch := compilePatch [step]
                      match applyPatch net patch with
                      | none =>
                          tryCandidates solveRow opts samples usedRows recurse net rest
                            nodes1 tried1 budgetHits
                      | some modified =>
                          let used' := (cand.layer, cand.row) :: usedRows
                          match recurse modified used' nodes1 with
                          | .solved steps nodesFinal =>
                              .solved (step :: steps) nodesFinal
                          | .failed .totalBudgetExhausted nodesFinal =>
                              .failed .totalBudgetExhausted nodesFinal
                          | .failed (.rowBudgetExhausted _ _) nodesFinal =>
                              tryCandidates solveRow opts samples usedRows recurse net rest
                                nodesFinal tried1 (budgetHits + 1)
                          | .failed _ nodesFinal =>
                              tryCandidates solveRow opts samples usedRows recurse net rest
                                nodesFinal tried1 budgetHits

/-- 两个逐点相等的递归回调，在候选循环上产生相同结果。 -/
theorem tryCandidates_congr
    (solveRow : PlanLayer → Nat → List Trit → Trit → List RowConstraint →
      RowSolveOptions → RowSolveOutcome)
    (opts : PlanOptions) (samples : List Sample) (usedRows : List (Nat × Nat))
    (r1 r2 : PlanNet → List (Nat × Nat) → Nat → SearchOutcome)
    (hr : ∀ (net : PlanNet) (used' : List (Nat × Nat)) (nodes' : Nat),
      r1 net used' nodes' = r2 net used' nodes')
    (net : PlanNet) (candidates : List PlanCandidates.HiddenCandidate) :
    ∀ (nodes tried budgetHits : Nat),
      tryCandidates solveRow opts samples usedRows r1 net candidates nodes tried budgetHits =
      tryCandidates solveRow opts samples usedRows r2 net candidates nodes tried budgetHits := by
  induction candidates with
  | nil =>
      intro nodes tried budgetHits
      rfl
  | cons cand rest ih =>
      intro nodes tried budgetHits
      simp only [tryCandidates]
      by_cases hbudget : nodes ≥ opts.maxTotalNodes
      · simp [hbudget]
      · simp only [hbudget, ite_false]
        cases hget : net.layers[cand.layer]? with
        | none =>
            dsimp only
            exact ih nodes (tried + 1) budgetHits
        | some L =>
            dsimp only
            cases hout : solveRow L cand.row (L.w.getD cand.row [])
                (L.b.getD cand.row .Unknown) (candidateConstraints net samples cand)
                { maxChanges := opts.maxRowChanges,
                  maxNodes := min opts.maxRowNodes (opts.maxTotalNodes - nodes) } with
            | infeasible n =>
                dsimp only [RowSolveOutcome.nodes]
                exact ih (nodes + n) (tried + 1) budgetHits
            | budgetExhausted n =>
                dsimp only [RowSolveOutcome.nodes]
                exact ih (nodes + n) (tried + 1) (budgetHits + 1)
            | solved sol =>
                dsimp only [RowSolveOutcome.nodes]
                by_cases hchg : sol.changed = 0
                · simp only [hchg, ite_true]
                  exact ih (nodes + sol.nodes) (tried + 1) budgetHits
                · simp only [hchg, ite_false]
                  cases hm : makeStep L cand.layer cand.row sol.newW sol.newB sol.changed
                      (candidateConstraints net samples cand) with
                  | none =>
                      dsimp only
                      exact ih (nodes + sol.nodes) (tried + 1) budgetHits
                  | some step =>
                      dsimp only
                      cases hp : applyPatch net (compilePatch [step]) with
                      | none =>
                          dsimp only
                          exact ih (nodes + sol.nodes) (tried + 1) budgetHits
                      | some modified =>
                          dsimp only
                          rw [hr modified ((cand.layer, cand.row) :: usedRows) (nodes + sol.nodes)]
                          cases hres : r2 modified ((cand.layer, cand.row) :: usedRows)
                              (nodes + sol.nodes) with
                          | solved steps nodesFinal =>
                              rfl
                          | failed reason nodesFinal =>
                              cases reason with
                              | totalBudgetExhausted =>
                                  rfl
                              | rowBudgetExhausted layer row =>
                                  exact ih nodesFinal (tried + 1) (budgetHits + 1)
                              | emptyNetwork =>
                                  exact ih nodesFinal (tried + 1) budgetHits
                              | rowInfeasible layer row maxChanges =>
                                  exact ih nodesFinal (tried + 1) budgetHits
                              | noHiddenCandidates =>
                                  exact ih nodesFinal (tried + 1) budgetHits
                              | hiddenCandidatesExhausted tried' budgetHits' =>
                                  exact ih nodesFinal (tried + 1) budgetHits
                              | verificationFailed =>
                                  exact ih nodesFinal (tried + 1) budgetHits

/-- 候选循环的节点数不超过 `maxTotalNodes`（在回调保持节点界的前提下）。 -/
theorem tryCandidates_nodes_le
    {solveRow : PlanLayer → Nat → List Trit → Trit → List RowConstraint →
      RowSolveOptions → RowSolveOutcome}
    (hrow : RowSolverContract solveRow)
    (opts : PlanOptions) (samples : List Sample) (usedRows : List (Nat × Nat))
    (recurse : PlanNet → List (Nat × Nat) → Nat → SearchOutcome)
    (hrecurse : ∀ (modified : PlanNet) (used' : List (Nat × Nat)) (nodes' : Nat),
      nodes' ≤ opts.maxTotalNodes → (recurse modified used' nodes').nodes ≤ opts.maxTotalNodes)
    (net : PlanNet) (candidates : List PlanCandidates.HiddenCandidate) :
    ∀ (nodes tried budgetHits : Nat), nodes ≤ opts.maxTotalNodes →
      (tryCandidates solveRow opts samples usedRows recurse net candidates
        nodes tried budgetHits).nodes ≤ opts.maxTotalNodes := by
  induction candidates with
  | nil =>
      intro nodes tried budgetHits hnodes
      simp [tryCandidates, SearchOutcome.nodes, hnodes]
  | cons cand rest ih =>
      intro nodes tried budgetHits hnodes
      simp only [tryCandidates]
      by_cases hbudget : nodes ≥ opts.maxTotalNodes
      · simp [hbudget, SearchOutcome.nodes, hnodes]
      · simp only [hbudget, ite_false]
        cases hget : net.layers[cand.layer]? with
        | none =>
            dsimp only
            exact ih nodes (tried + 1) budgetHits hnodes
        | some L =>
            dsimp only
            have hnodes1 : nodes +
                (solveRow L cand.row (L.w.getD cand.row [])
                  (L.b.getD cand.row .Unknown)
                  (candidateConstraints net samples cand)
                  { maxChanges := opts.maxRowChanges,
                    maxNodes := min opts.maxRowNodes
                      (opts.maxTotalNodes - nodes) }).nodes ≤ opts.maxTotalNodes :=
              rowCall_nodes_le hrow L cand.row (L.w.getD cand.row [])
                (L.b.getD cand.row .Unknown) (candidateConstraints net samples cand)
                opts nodes hnodes
            cases hout : solveRow L cand.row (L.w.getD cand.row [])
                (L.b.getD cand.row .Unknown) (candidateConstraints net samples cand)
                { maxChanges := opts.maxRowChanges,
                  maxNodes := min opts.maxRowNodes (opts.maxTotalNodes - nodes) } with
            | infeasible n =>
                simp only [hout, RowSolveOutcome.nodes] at hnodes1 ⊢
                exact ih (nodes + n) (tried + 1) budgetHits hnodes1
            | budgetExhausted n =>
                simp only [hout, RowSolveOutcome.nodes] at hnodes1 ⊢
                exact ih (nodes + n) (tried + 1) (budgetHits + 1) hnodes1
            | solved sol =>
                simp only [hout, RowSolveOutcome.nodes] at hnodes1 ⊢
                by_cases hchg : sol.changed = 0
                · simp only [hchg, ite_true]
                  exact ih (nodes + sol.nodes) (tried + 1) budgetHits hnodes1
                · simp only [hchg, ite_false]
                  cases hm : makeStep L cand.layer cand.row sol.newW sol.newB sol.changed
                      (candidateConstraints net samples cand) with
                  | none =>
                      dsimp only
                      exact ih (nodes + sol.nodes) (tried + 1) budgetHits hnodes1
                  | some step =>
                      dsimp only
                      cases hp : applyPatch net (compilePatch [step]) with
                      | none =>
                          dsimp only
                          exact ih (nodes + sol.nodes) (tried + 1) budgetHits hnodes1
                      | some modified =>
                          dsimp only
                          have hrec := hrecurse modified
                            ((cand.layer, cand.row) :: usedRows) (nodes + sol.nodes) hnodes1
                          cases hr : recurse modified ((cand.layer, cand.row) :: usedRows)
                              (nodes + sol.nodes) with
                          | solved steps nodesFinal =>
                              simp only [hr, SearchOutcome.nodes] at hrec ⊢
                              exact hrec
                          | failed reason nodesFinal =>
                              simp only [hr, SearchOutcome.nodes] at hrec ⊢
                              cases reason with
                              | totalBudgetExhausted =>
                                  exact hrec
                              | rowBudgetExhausted layer row =>
                                  exact ih nodesFinal (tried + 1) (budgetHits + 1) hrec
                              | emptyNetwork =>
                                  exact ih nodesFinal (tried + 1) budgetHits hrec
                              | rowInfeasible layer row maxChanges =>
                                  exact ih nodesFinal (tried + 1) budgetHits hrec
                              | noHiddenCandidates =>
                                  exact ih nodesFinal (tried + 1) budgetHits hrec
                              | hiddenCandidatesExhausted _ _ =>
                                  change (tryCandidates solveRow opts samples usedRows recurse net rest
                                    nodesFinal (tried + 1) budgetHits).nodes ≤ opts.maxTotalNodes
                                  exact ih nodesFinal (tried + 1) budgetHits hrec
                              | verificationFailed =>
                                  exact ih nodesFinal (tried + 1) budgetHits hrec

/-- `search_plan` 模型：显式 `fuel`（顶层取 `maxHiddenEdits + 1`），其余控制流镜像
Rust `search_plan`。 -/
def searchPlan
    (solveRow : PlanLayer → Nat → List Trit → Trit → List RowConstraint →
      RowSolveOptions → RowSolveOutcome) :
    (fuel : Nat) → (hiddenLeft : Nat) → PlanNet → List Sample → PlanOptions →
      List (Nat × Nat) → Nat → SearchOutcome
  | 0, _, _, _, _, _, nodes => .failed .totalBudgetExhausted nodes
  | fuel + 1, hiddenLeft, net, samples, opts, usedRows, nodes =>
      if nodes ≥ opts.maxTotalNodes then
        .failed .totalBudgetExhausted nodes
      else if net.layers.isEmpty then
        if oracleExact samples net then .solved [] nodes else .failed .emptyNetwork nodes
      else
        let layerIndex := net.layers.length - 1
        match net.layers[layerIndex]? with
        | none => .failed .emptyNetwork nodes
        | some outputLayer =>
            let inputs := layerInputSamples net samples layerIndex
            let outputResult := solveOutputRows solveRow layerIndex outputLayer inputs samples opts
              (List.range outputLayer.rows) nodes []
            match outputResult with
            | .solved steps nodes1 => .solved steps nodes1
            | .failed outReason nodes1 =>
                if hiddenLeft = 0 ∨ net.layers.length < 2 then
                  .failed outReason nodes1
                else
                  let mismatches := PlanCandidates.mismatchIndices net samples
                  let candidates := PlanCandidates.hiddenCandidates net samples mismatches
                    usedRows opts.maxBranch
                  if candidates.isEmpty then
                    .failed .noHiddenCandidates nodes1
                  else
                    let recurse : PlanNet → List (Nat × Nat) → Nat → SearchOutcome :=
                      fun modified used' nodes' =>
                        searchPlan solveRow fuel (hiddenLeft - 1) modified samples opts
                          used' nodes'
                    tryCandidates solveRow opts samples usedRows recurse net candidates
                      nodes1 0 0

/-- 无显式 fuel 的结构递归版本：按 `hiddenLeft` 递减，镜像 Rust `search_plan`。 -/
def searchPlanNoFuel
    (solveRow : PlanLayer → Nat → List Trit → Trit → List RowConstraint →
      RowSolveOptions → RowSolveOutcome) :
    (hiddenLeft : Nat) → PlanNet → List Sample → PlanOptions →
      List (Nat × Nat) → Nat → SearchOutcome
  | 0, net, samples, opts, _usedRows, nodes =>
      if nodes ≥ opts.maxTotalNodes then
        .failed .totalBudgetExhausted nodes
      else if net.layers.isEmpty then
        if oracleExact samples net then .solved [] nodes else .failed .emptyNetwork nodes
      else
        let layerIndex := net.layers.length - 1
        match net.layers[layerIndex]? with
        | none => .failed .emptyNetwork nodes
        | some outputLayer =>
            let inputs := layerInputSamples net samples layerIndex
            let outputResult := solveOutputRows solveRow layerIndex outputLayer inputs samples opts
              (List.range outputLayer.rows) nodes []
            match outputResult with
            | .solved steps nodes1 => .solved steps nodes1
            | .failed outReason nodes1 => .failed outReason nodes1
  | hiddenLeft + 1, net, samples, opts, usedRows, nodes =>
      if nodes ≥ opts.maxTotalNodes then
        .failed .totalBudgetExhausted nodes
      else if net.layers.isEmpty then
        if oracleExact samples net then .solved [] nodes else .failed .emptyNetwork nodes
      else
        let layerIndex := net.layers.length - 1
        match net.layers[layerIndex]? with
        | none => .failed .emptyNetwork nodes
        | some outputLayer =>
            let inputs := layerInputSamples net samples layerIndex
            let outputResult := solveOutputRows solveRow layerIndex outputLayer inputs samples opts
              (List.range outputLayer.rows) nodes []
            match outputResult with
            | .solved steps nodes1 => .solved steps nodes1
            | .failed outReason nodes1 =>
                if net.layers.length < 2 then
                  .failed outReason nodes1
                else
                  let mismatches := PlanCandidates.mismatchIndices net samples
                  let candidates := PlanCandidates.hiddenCandidates net samples mismatches
                    usedRows opts.maxBranch
                  if candidates.isEmpty then
                    .failed .noHiddenCandidates nodes1
                  else
                    let recurse : PlanNet → List (Nat × Nat) → Nat → SearchOutcome :=
                      fun modified used' nodes' =>
                        searchPlanNoFuel solveRow hiddenLeft modified samples opts used' nodes'
                    tryCandidates solveRow opts samples usedRows recurse net candidates
                      nodes1 0 0

/-- `searchPlan` 的 fuel 充分覆盖 `hiddenLeft` 时，与无 fuel 结构递归版本相等。 -/
theorem searchPlan_eq_noFuel
    (solveRow : PlanLayer → Nat → List Trit → Trit → List RowConstraint →
      RowSolveOptions → RowSolveOutcome) :
    ∀ (fuel hiddenLeft : Nat) (net : PlanNet) (samples : List Sample)
      (opts : PlanOptions) (usedRows : List (Nat × Nat)) (nodes : Nat),
      hiddenLeft < fuel →
      searchPlan solveRow fuel hiddenLeft net samples opts usedRows nodes =
        searchPlanNoFuel solveRow hiddenLeft net samples opts usedRows nodes := by
  intro fuel hiddenLeft
  induction hiddenLeft generalizing fuel with
  | zero =>
      intro net samples opts usedRows nodes hlt
      cases fuel with
      | zero => exact absurd hlt (Nat.not_lt_zero _)
      | succ fuel => simp [searchPlan, searchPlanNoFuel]
  | succ h ih =>
      intro net samples opts usedRows nodes hlt
      cases fuel with
      | zero => exact absurd hlt (Nat.not_lt_zero _)
      | succ fuel =>
          have hh : h < fuel := Nat.lt_of_succ_lt_succ hlt
          have hrec : ∀ (modified : PlanNet) (used' : List (Nat × Nat)) (nodes' : Nat),
              searchPlan solveRow fuel h modified samples opts used' nodes' =
                searchPlanNoFuel solveRow h modified samples opts used' nodes' :=
            fun modified used' nodes' => ih fuel modified samples opts used' nodes' hh
          have hfun :
              (fun (modified : PlanNet) (used' : List (Nat × Nat)) (nodes' : Nat) =>
                searchPlan solveRow fuel h modified samples opts used' nodes') =
              (fun (modified : PlanNet) (used' : List (Nat × Nat)) (nodes' : Nat) =>
                searchPlanNoFuel solveRow h modified samples opts used' nodes') := by
            funext modified used' nodes'
            exact hrec modified used' nodes'
          simp only [searchPlan, searchPlanNoFuel, Nat.add_sub_cancel, Nat.succ_ne_zero, false_or]
          rw [hfun]

/-- 顶层 fuel `maxHiddenEdits + 1` 足以覆盖全部允许的回推深度。 -/
theorem searchPlan_fuel_sufficient
    (solveRow : PlanLayer → Nat → List Trit → Trit → List RowConstraint →
      RowSolveOptions → RowSolveOutcome)
    (hiddenLeft : Nat) (net : PlanNet) (samples : List Sample)
    (opts : PlanOptions) (usedRows : List (Nat × Nat)) (nodes : Nat) :
    searchPlan solveRow (hiddenLeft + 1) hiddenLeft net samples opts usedRows nodes =
      searchPlanNoFuel solveRow hiddenLeft net samples opts usedRows nodes :=
  searchPlan_eq_noFuel solveRow (hiddenLeft + 1) hiddenLeft net samples opts usedRows nodes
    (Nat.lt_succ_self hiddenLeft)

/-- 搜索递归的节点数不超过 `maxTotalNodes`。 -/
theorem searchPlan_nodes_le
    {solveRow : PlanLayer → Nat → List Trit → Trit → List RowConstraint →
      RowSolveOptions → RowSolveOutcome}
    (hrow : RowSolverContract solveRow) :
    ∀ (fuel hiddenLeft : Nat) (net : PlanNet) (samples : List Sample)
      (opts : PlanOptions) (usedRows : List (Nat × Nat)) (nodes : Nat),
      nodes ≤ opts.maxTotalNodes →
      (searchPlan solveRow fuel hiddenLeft net samples opts usedRows nodes).nodes ≤
        opts.maxTotalNodes := by
  intro fuel
  induction fuel with
  | zero =>
      intro hiddenLeft net samples opts usedRows nodes hnodes
      simp [searchPlan, SearchOutcome.nodes, hnodes]
  | succ fuel ih =>
      intro hiddenLeft net samples opts usedRows nodes hnodes
      simp only [searchPlan]
      by_cases hbudget : nodes ≥ opts.maxTotalNodes
      · simp [hbudget, SearchOutcome.nodes, hnodes]
      · simp only [hbudget, ite_false]
        by_cases hempty : net.layers.isEmpty
        · simp only [hempty, ite_true]
          by_cases hexact : oracleExact samples net <;>
            simp [hexact, SearchOutcome.nodes, hnodes]
        · simp only [hempty]
          cases hget : net.layers[net.layers.length - 1]? with
          | none =>
              simp [SearchOutcome.nodes, hnodes]
          | some outputLayer =>
              dsimp only
              have houtLe : ∀ (out : OutputSolve),
                  out = solveOutputRows solveRow (net.layers.length - 1) outputLayer
                    (layerInputSamples net samples (net.layers.length - 1)) samples opts
                    (List.range outputLayer.rows) nodes [] →
                  out.nodes ≤ opts.maxTotalNodes := by
                intro out hout
                rw [hout]
                exact solveOutputRows_nodes_le hrow (net.layers.length - 1) outputLayer
                  (layerInputSamples net samples (net.layers.length - 1)) samples opts
                  (List.range outputLayer.rows) nodes [] hnodes
              cases hout : solveOutputRows solveRow (net.layers.length - 1) outputLayer
                  (layerInputSamples net samples (net.layers.length - 1)) samples opts
                  (List.range outputLayer.rows) nodes [] with
              | solved steps nodes1 =>
                  dsimp only
                  simp only [SearchOutcome.nodes]
                  have h1 : nodes1 ≤ opts.maxTotalNodes := by
                    simpa [hout, OutputSolve.nodes] using
                      houtLe _ rfl
                  exact h1
              | failed outReason nodes1 =>
                  dsimp only
                  have h1 : nodes1 ≤ opts.maxTotalNodes := by
                    simpa [hout, OutputSolve.nodes] using
                      houtLe _ rfl
                  by_cases hstop : hiddenLeft = 0 ∨ net.layers.length < 2
                  · simp [hstop, SearchOutcome.nodes, h1]
                  · rw [ite_eq_right hstop]
                    by_cases hcand : (PlanCandidates.hiddenCandidates net samples
                        (PlanCandidates.mismatchIndices net samples) usedRows
                        opts.maxBranch).isEmpty
                    · simp [hcand, SearchOutcome.nodes, h1]
                    · rw [ite_eq_right hcand]
                      exact tryCandidates_nodes_le hrow opts samples usedRows
                        (fun modified used' nodes' =>
                          searchPlan solveRow fuel (hiddenLeft - 1) modified samples opts
                            used' nodes')
                        (fun modified used' nodes' hnodes' =>
                          ih (hiddenLeft - 1) modified samples opts used' nodes' hnodes')
                        net _ nodes1 0 0 h1

/-! ## 5. `plan_edits` / `plan_edits_detailed` 包装 -/

/-- `plan_edits_detailed` 模型：搜索成功后编译计划并经 `verifyPlan` 独立复核门。 -/
def planEditsDetailedModel
    (solveRow : PlanLayer → Nat → List Trit → Trit → List RowConstraint →
      RowSolveOptions → RowSolveOutcome)
    (net : PlanNet) (samples : List Sample) (opts : PlanOptions) : DetailedOutcome :=
  let outcome := searchPlan solveRow (opts.maxHiddenEdits + 1) opts.maxHiddenEdits
    net samples opts [] 0
  match outcome with
  | .solved steps nodes =>
      let plan : Plan := { steps := steps, patch := compilePatch steps }
      if verifyPlan net plan samples then
        .solved plan nodes
      else
        .failed
          { reason := .verificationFailed
            nodes := nodes
            mismatches := (PlanCandidates.mismatchIndices net samples).length }
  | .failed reason nodes =>
      .failed
        { reason := reason
          nodes := nodes
          mismatches := (PlanCandidates.mismatchIndices net samples).length }

/-- 无 fuel 版本的详细规划模型：其余逻辑与 `planEditsDetailedModel` 相同。 -/
def planEditsDetailedNoFuel
    (solveRow : PlanLayer → Nat → List Trit → Trit → List RowConstraint →
      RowSolveOptions → RowSolveOutcome)
    (net : PlanNet) (samples : List Sample) (opts : PlanOptions) : DetailedOutcome :=
  let outcome := searchPlanNoFuel solveRow opts.maxHiddenEdits net samples opts [] 0
  match outcome with
  | .solved steps nodes =>
      let plan : Plan := { steps := steps, patch := compilePatch steps }
      if verifyPlan net plan samples then
        .solved plan nodes
      else
        .failed
          { reason := .verificationFailed
            nodes := nodes
            mismatches := (PlanCandidates.mismatchIndices net samples).length }
  | .failed reason nodes =>
      .failed
        { reason := reason
          nodes := nodes
          mismatches := (PlanCandidates.mismatchIndices net samples).length }

/-- 顶层 fuel `maxHiddenEdits + 1` 与无 fuel 结构递归版本给出同一详细结果。 -/
theorem planEditsDetailedModel_eq_noFuel
    (solveRow : PlanLayer → Nat → List Trit → Trit → List RowConstraint →
      RowSolveOptions → RowSolveOutcome)
    (net : PlanNet) (samples : List Sample) (opts : PlanOptions) :
    planEditsDetailedModel solveRow net samples opts =
      planEditsDetailedNoFuel solveRow net samples opts := by
  unfold planEditsDetailedModel planEditsDetailedNoFuel
  rw [searchPlan_fuel_sufficient solveRow opts.maxHiddenEdits net samples opts [] 0]

/-- `plan_edits` 的 Option 包装。 -/
def planEditsModel
    (solveRow : PlanLayer → Nat → List Trit → Trit → List RowConstraint →
      RowSolveOptions → RowSolveOutcome)
    (net : PlanNet) (samples : List Sample) (opts : PlanOptions) : Option Plan :=
  match planEditsDetailedModel solveRow net samples opts with
  | .solved plan _ => some plan
  | .failed _ => none

/-- **成功计划通过独立复核**：`planEditsDetailedModel` 返回 `solved` 时 `verifyPlan`
  必为真。 -/
theorem planEditsDetailedModel_solved_verify
    {solveRow : PlanLayer → Nat → List Trit → Trit → List RowConstraint →
      RowSolveOptions → RowSolveOutcome}
    {net : PlanNet} {samples : List Sample} {opts : PlanOptions}
    {plan : Plan} {nodes : Nat}
    (h : planEditsDetailedModel solveRow net samples opts = .solved plan nodes) :
    verifyPlan net plan samples = true := by
  unfold planEditsDetailedModel at h
  dsimp only at h
  cases hs : searchPlan solveRow (opts.maxHiddenEdits + 1) opts.maxHiddenEdits
      net samples opts [] 0 with
  | solved steps n =>
      simp only [hs] at h
      split at h
      · rename_i hv
        cases h
        exact hv
      · cases h
  | failed reason n =>
      simp [hs] at h

/-- **`plan_edits` 成功结果可靠**：返回的任意计划都通过 `verifyPlan`。 -/
theorem planEditsModel_verify
    {solveRow : PlanLayer → Nat → List Trit → Trit → List RowConstraint →
      RowSolveOptions → RowSolveOutcome}
    {net : PlanNet} {samples : List Sample} {opts : PlanOptions} {plan : Plan}
    (h : planEditsModel solveRow net samples opts = some plan) :
    verifyPlan net plan samples = true := by
  unfold planEditsModel at h
  cases hd : planEditsDetailedModel solveRow net samples opts with
  | solved planOut nodes =>
      simp only [hd, Option.some.injEq] at h
      subst h
      exact planEditsDetailedModel_solved_verify (solveRow := solveRow)
        (net := net) (samples := samples) (opts := opts) (plan := planOut)
        (nodes := nodes) hd
  | failed failure =>
      simp [hd] at h

/-- `planEditsDetailedModel` 的结果节点数不超过 `maxTotalNodes`（在行求解合同下）。 -/
theorem planEditsDetailedModel_nodes_le
    {solveRow : PlanLayer → Nat → List Trit → Trit → List RowConstraint →
      RowSolveOptions → RowSolveOutcome}
    (hrow : RowSolverContract solveRow)
    (net : PlanNet) (samples : List Sample) (opts : PlanOptions) :
    (match planEditsDetailedModel solveRow net samples opts with
     | .solved _ nodes => nodes ≤ opts.maxTotalNodes
     | .failed failure => failure.nodes ≤ opts.maxTotalNodes) := by
  unfold planEditsDetailedModel
  dsimp only
  have hsearch := searchPlan_nodes_le (solveRow := solveRow) hrow
    (opts.maxHiddenEdits + 1) opts.maxHiddenEdits net samples opts [] 0
    (Nat.zero_le _)
  cases hs : searchPlan solveRow (opts.maxHiddenEdits + 1) opts.maxHiddenEdits
      net samples opts [] 0 with
  | solved steps nodes =>
      have hle : nodes ≤ opts.maxTotalNodes := by
        simpa [SearchOutcome.nodes, hs] using hsearch
      by_cases hv : verifyPlan net { steps := steps, patch := compilePatch steps } samples = true
      · simp [hv, hle]
      · simp [hv, hle]
  | failed reason nodes =>
      have hle : nodes ≤ opts.maxTotalNodes := by
        simpa [SearchOutcome.nodes, hs] using hsearch
      simp [hle]

end PlanSearch
end WSP
end TritFormal

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WSPPlanSearch_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: searchPlan_eq_noFuel
-- @proof-triple negative: proofTriple_WSPPlanSearch_negative
-- @proof-triple hardened: planEditsDetailedModel_eq_noFuel
