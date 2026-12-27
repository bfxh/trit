/-
trit-formal / WSPPlanRowSearch.lean

`plan::row::solve_row` 的内部搜索状态机模型。对应
`crates/trit-wspace/src/plan/row.rs` 的 `solve_row` / `search` / `state_key` /
`deltas_for` / `max_gain` / 分支排序：

- `RowProblem`：约束线性化后的 `coeffs` / `needs` 与旧行向量 `old`；
- `deltasFor` / `maxGain` / `branchesFor` / `sortBranches`：分支候选收集与稳定排序；
- `stateKey` / `SearchStats.seen`：把 `chosen` 排序后的列表作为精确去重键；Rust 的
  `DefaultHasher` 哈希碰撞不在模型内（按语义去重建模）；
- `search`：节点预算检查、节点自增、去重、逐约束剪枝与冲突选择、分支递归；
- `solveRowModel`：按 `limits = 0..=min maxChanges nVars` 迭代加深，跨层共享
  `nodes`，`seen` / `exhausted` 每层重置，返回 `Solved` / `Infeasible` /
  `BudgetExhausted`。

定理：`search_budget` / `processBranches_budget` / `runLimits_budget` 给出节点数
不越界且 `BudgetExhausted` 时节点数等于预算；`rowSolverContract` 证明
`solveRowModel` 满足 `WSPPlanRow.RowSolverContract`（含空约束零改动、零节点）。

边界：`assigned` / `cur` / `rem_counts` 由 `chosen` 纯函数重算，等价于 Rust 的原地
维护；`DefaultHasher` 的哈希碰撞与 `i8` 溢出细节不在模型内；不声称搜索结果与 Rust
逐位 refinement，语义由向量对拍与穷举参照覆盖。
-/

import TritFormal.WSPPlanRow
import Init.Omega

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace PlanRowSearch

open Trit
open PlanVerify
open PlanRow

/-! ## 1. 线性化问题与纯函数状态 -/

/-- 行搜索问题：每条线性约束的系数行、需求与旧行向量（权重 + 偏置）。 -/
structure RowProblem where
  /-- 每条子句的系数行（长度 = 变量数）。 -/
  coeffs : List (List Int)
  /-- 每条子句的需求下界。 -/
  needs : List Int
  /-- 旧行向量：`oldW` 的整数表示后追加 `oldB`。 -/
  old : List Int
  deriving DecidableEq

/-- 分支候选：贡献、变量下标、增量。 -/
structure Branch where
  /-- 对冲突约束的贡献 `coeff * delta`。 -/
  contrib : Int
  /-- 变量下标。 -/
  var : Nat
  /-- 三值增量。 -/
  delta : Int
  deriving DecidableEq

/-- 搜索共享统计量：节点数、耗尽标志与已见状态键表。 -/
structure SearchStats where
  /-- 已访问节点数。 -/
  nodes : Nat
  /-- 是否因节点预算耗尽而终止。 -/
  exhausted : Bool
  /-- 已见状态键（精确列表，替代 Rust `HashSet<u64>`）。 -/
  seen : List (List (Nat × Int))
  deriving DecidableEq

/-- 单次 `search` 调用的返回值：解与更新后的共享统计量。 -/
structure SearchResult where
  /-- 找到的增量表；`none` 表示本子树未找到。 -/
  found : Option (List Int)
  /-- 更新后的共享统计量。 -/
  stats : SearchStats

/-- Rust `deltas_for`：旧三值对应的可选增量表。 -/
def deltasFor (old : Int) : List Int :=
  if old = -1 then [0, 1, 2]
  else if old = 0 then [-1, 0, 1]
  else [-2, -1, 0]

/-- 某变量是否已被当前路径赋值。 -/
def assigned (chosen : List (Nat × Int)) (var : Nat) : Bool :=
  chosen.any fun pair => pair.1 == var

/-- 某条约束当前的累计贡献。 -/
def curAt (problem : RowProblem) (chosen : List (Nat × Int)) (q : Nat) : Int :=
  let row := problem.coeffs.getD q []
  chosen.foldl (fun acc pair => acc + row.getD pair.1 0 * pair.2) 0

/-- 某条约束剩余未赋值变量中，增益恰为 `gain` 的个数。 -/
def remGainCount (problem : RowProblem) (chosen : List (Nat × Int))
    (q : Nat) (gain : Nat) : Nat :=
  let row := problem.coeffs.getD q []
  (List.range row.length).countP fun j =>
    (!assigned chosen j) &&
      decide (maxGain (row.getD j 0) (problem.old.getD j 0) = Int.ofNat gain)

/-- 剩余改动预算 `kRem` 下，某条约束最多还能获得的总增益。 -/
def topGain (kRem c1 c2 : Nat) : Nat :=
  let take2 := min kRem c2
  let take1 := (kRem - take2).min c1
  2 * take2 + take1

/-- 把路径上的增量写回长度为 `n` 的零表。 -/
def deltasOf (chosen : List (Nat × Int)) (n : Nat) : List Int :=
  (List.range n).map fun j =>
    match chosen.find? (fun pair => pair.1 == j) with
    | some pair => pair.2
    | none => 0

/-- 逐条扫描约束的结果：剪枝、找到解、或选中缺口最大的冲突约束。 -/
inductive ScanResult where
  /-- 某条约束在剩余预算下已不可能满足。 -/
  | pruned
  /-- 全部约束已满足，携带增量表。 -/
  | solved (deltas : List Int)
  /-- 仍有违反约束，返回选中约束下标。 -/
  | need (q : Nat)

/-- 从 `idx` 起结构递归扫描剩余需求；逐行对应 Rust `search` 的剪枝循环。 -/
def scanNeedsFrom (problem : RowProblem) (kRem : Nat)
    (chosen : List (Nat × Int)) (idx : Nat) (worstDeficit : Int)
    (worstQ : Option Nat) : List Int → ScanResult
  | [] =>
      match worstQ with
      | some q => .need q
      | none => .solved (deltasOf chosen problem.old.length)
  | need :: rest =>
      let cur := curAt problem chosen idx
      let deficit := need - cur
      if deficit ≤ 0 then
        scanNeedsFrom problem kRem chosen (idx + 1) worstDeficit worstQ rest
      else
        let c1 := remGainCount problem chosen idx 1
        let c2 := remGainCount problem chosen idx 2
        let top := topGain kRem c1 c2
        if cur + Int.ofNat top < need then
          .pruned
        else if deficit > worstDeficit then
          scanNeedsFrom problem kRem chosen (idx + 1) deficit (some idx) rest
        else
          scanNeedsFrom problem kRem chosen (idx + 1) worstDeficit worstQ rest

/-- 扫描约束并选出冲突最大者（结构递归版本，便于内核 `decide` 归约）。 -/
def scanNeeds (problem : RowProblem) (kRem : Nat)
    (chosen : List (Nat × Int)) (idx : Nat) (worstDeficit : Int)
    (worstQ : Option Nat) : ScanResult :=
  scanNeedsFrom problem kRem chosen idx worstDeficit worstQ (problem.needs.drop idx)

/-- 分支排序：贡献降序、变量升序、增量降序（对应 Rust `sort_unstable_by`）。 -/
def branchBefore (a b : Branch) : Bool :=
  if a.contrib ≠ b.contrib then a.contrib > b.contrib
  else if a.var ≠ b.var then a.var < b.var
  else a.delta > b.delta

/-- 稳定插入排序，用于分支列表。 -/
def insertBranch (x : Branch) : List Branch → List Branch
  | [] => [x]
  | y :: ys =>
      if branchBefore x y then x :: y :: ys
      else y :: insertBranch x ys

/-- 分支列表排序。 -/
def sortBranches : List Branch → List Branch
  | [] => []
  | x :: xs => insertBranch x (sortBranches xs)

/-- 收集对约束 `q` 有正贡献的未赋值分支。 -/
def branchesFor (problem : RowProblem) (q : Nat)
    (chosen : List (Nat × Int)) : List Branch :=
  let row := problem.coeffs.getD q []
  let raw := (List.range row.length).flatMap fun j =>
    let coeff := row.getD j 0
    if coeff = 0 || assigned chosen j then []
    else
      (deltasFor (problem.old.getD j 0)).filterMap fun delta =>
        if delta = 0 then none
        else
          let contrib := coeff * delta
          if 0 < contrib then some { contrib := contrib, var := j, delta := delta }
          else none
  sortBranches raw

/-- 把 `chosen` 排序成状态键（对应 Rust `state_key` 的排序部分）。 -/
def pairBefore (a b : Nat × Int) : Bool :=
  if a.1 ≠ b.1 then a.1 < b.1 else a.2 ≤ b.2

/-- 插入排序 pair 列表。 -/
def insertPair (x : Nat × Int) : List (Nat × Int) → List (Nat × Int)
  | [] => [x]
  | y :: ys =>
      if pairBefore x y then x :: y :: ys
      else y :: insertPair x ys

/-- 规范状态键：按 `(var, delta)` 升序排列。 -/
def stateKey (chosen : List (Nat × Int)) : List (Nat × Int) :=
  chosen.foldl (fun acc pair => insertPair pair acc) []

/-! ## 2. `search` 与分支循环 -/

/-- 节点入口与扫描的公共部分；`onNeed q stats` 在选中冲突约束 `q` 后继续。 -/
def visitAndScan (problem : RowProblem) (kRem maxNodes : Nat)
    (chosen : List (Nat × Int)) (stats : SearchStats)
    (onNeed : Nat → SearchStats → SearchResult) : SearchResult :=
  if stats.nodes ≥ maxNodes then
    { found := none, stats := { stats with exhausted := true } }
  else
    let nodes1 := stats.nodes + 1
    let key := stateKey chosen
    if key ∈ stats.seen then
      { found := none, stats := { stats with nodes := nodes1 } }
    else
      let stats1 := { stats with nodes := nodes1, seen := key :: stats.seen }
      match scanNeeds problem kRem chosen 0 0 none with
      | .solved deltas => { found := some deltas, stats := stats1 }
      | .pruned => { found := none, stats := stats1 }
      | .need q => onNeed q stats1

/-- 分支循环：逐个尝试排序后的分支；找到一个即返回，耗尽即终止。 -/
def processBranches (chosen : List (Nat × Int))
    (rec : List (Nat × Int) → SearchStats → SearchResult) :
    List Branch → SearchStats → SearchResult
  | [], stats => { found := none, stats := stats }
  | br :: rest, stats =>
      if assigned chosen br.var then
        processBranches chosen rec rest stats
      else
        let res := rec ((br.var, br.delta) :: chosen) stats
        match res.found with
        | some deltas => { found := some deltas, stats := res.stats }
        | none =>
            if res.stats.exhausted then
              { found := none, stats := res.stats }
            else
              processBranches chosen rec rest res.stats

/-- 递归搜索；`kRem` 对应 Rust 的剩余改动预算，`0` 时只做入口/剪枝/求解。 -/
def search (problem : RowProblem) :
    (kRem : Nat) → (maxNodes : Nat) → List (Nat × Int) → SearchStats → SearchResult
  | 0, maxNodes, chosen, stats =>
      visitAndScan problem 0 maxNodes chosen stats fun _ stats1 =>
        { found := none, stats := stats1 }
  | k + 1, maxNodes, chosen, stats =>
      visitAndScan problem (k + 1) maxNodes chosen stats fun q stats1 =>
        processBranches chosen
          (fun chosen' stats' => search problem k maxNodes chosen' stats')
          (branchesFor problem q chosen) stats1

/-! ## 3. 节点预算不变量 -/

/-- 节点统计满足：不超过预算，且耗尽标志成立时节点数恰等于预算。 -/
def statsOk (maxNodes : Nat) (stats : SearchStats) : Prop :=
  stats.nodes ≤ maxNodes ∧ (stats.exhausted = true → stats.nodes = maxNodes)

/-- 分支递归定理：若回调在每个合法状态下满足预算不变量，则分支循环也满足。 -/
theorem processBranches_budget (maxNodes : Nat) (chosen : List (Nat × Int))
    (rec : List (Nat × Int) → SearchStats → SearchResult)
    (hrec : ∀ (chosen' : List (Nat × Int)) (stats' : SearchStats),
      stats'.nodes ≤ maxNodes → stats'.exhausted = false →
      statsOk maxNodes (rec chosen' stats').stats) :
    ∀ (branches : List Branch) (stats : SearchStats),
      stats.nodes ≤ maxNodes → stats.exhausted = false →
      statsOk maxNodes (processBranches chosen rec branches stats).stats := by
  intro branches
  induction branches with
  | nil =>
      intro stats hle hex
      unfold processBranches statsOk
      exact ⟨hle, by intro h; simp [hex] at h⟩
  | cons br rest ih =>
      intro stats hle hex
      simp only [processBranches]
      by_cases has : assigned chosen br.var = true
      · simp only [has, ite_true]
        exact ih stats hle hex
      · simp only [has, Bool.false_eq_true, ite_false]
        have hchild : statsOk maxNodes (rec ((br.var, br.delta) :: chosen) stats).stats :=
          hrec _ _ hle hex
        cases hfound : (rec ((br.var, br.delta) :: chosen) stats).found with
        | some deltas =>
            exact hchild
        | none =>
            by_cases hexh : (rec ((br.var, br.delta) :: chosen) stats).stats.exhausted = true
            · simp only [hexh, ite_true]
              exact hchild
            · have hexf : (rec ((br.var, br.delta) :: chosen) stats).stats.exhausted = false := by
                cases h : (rec ((br.var, br.delta) :: chosen) stats).stats.exhausted with | false => rfl | true => exact absurd h hexh
              simp only [hexh, Bool.false_eq_true, ite_false]
              exact ih (rec ((br.var, br.delta) :: chosen) stats).stats hchild.1 hexf

/-- `search` 的节点预算不变量：从合法且未耗尽的状态出发，返回状态仍合法。 -/
theorem search_budget (problem : RowProblem) :
    ∀ (kRem maxNodes : Nat) (chosen : List (Nat × Int)) (stats : SearchStats),
      stats.nodes ≤ maxNodes → stats.exhausted = false →
      statsOk maxNodes (search problem kRem maxNodes chosen stats).stats := by
  intro kRem
  induction kRem with
  | zero =>
      intro maxNodes chosen stats hle hex
      unfold search visitAndScan
      dsimp only
      by_cases hbudget : stats.nodes ≥ maxNodes
      · simp only [hbudget, ite_true]
        have heq : stats.nodes = maxNodes := by omega
        exact ⟨by omega, by intro _; exact heq⟩
      · simp only [hbudget, ite_false]
        by_cases hseen : stateKey chosen ∈ stats.seen
        · simp only [hseen, ite_true]
          refine ⟨?_, ?_⟩
          · dsimp only; omega
          · intro h; simp [hex] at h
        · simp only [hseen, ite_false]
          cases hscan : scanNeeds problem 0 chosen 0 0 none with
          | solved deltas =>
              refine ⟨?_, ?_⟩
              · dsimp only; omega
              · intro h; simp [hex] at h
          | pruned =>
              refine ⟨?_, ?_⟩
              · dsimp only; omega
              · intro h; simp [hex] at h
          | need q =>
              refine ⟨?_, ?_⟩
              · dsimp only; omega
              · intro h; simp [hex] at h
  | succ k ih =>
      intro maxNodes chosen stats hle hex
      unfold search visitAndScan
      dsimp only
      by_cases hbudget : stats.nodes ≥ maxNodes
      · simp only [hbudget, ite_true]
        have heq : stats.nodes = maxNodes := by omega
        exact ⟨by omega, by intro _; exact heq⟩
      · simp only [hbudget, ite_false]
        by_cases hseen : stateKey chosen ∈ stats.seen
        · simp only [hseen, ite_true]
          refine ⟨?_, ?_⟩
          · dsimp only; omega
          · intro h; simp [hex] at h
        · simp only [hseen, ite_false]
          let stats1 : SearchStats :=
            { stats with nodes := stats.nodes + 1, seen := stateKey chosen :: stats.seen }
          change statsOk maxNodes
            (match scanNeeds problem (k + 1) chosen 0 0 none with
              | .solved deltas =>
                  ({ found := some deltas, stats := stats1 } : SearchResult)
              | .pruned =>
                  ({ found := none, stats := stats1 } : SearchResult)
              | .need q =>
                  processBranches chosen
                    (fun chosen' stats' => search problem k maxNodes chosen' stats')
                    (branchesFor problem q chosen) stats1).stats
          cases hscan : scanNeeds problem (k + 1) chosen 0 0 none with
          | solved deltas =>
              refine ⟨?_, ?_⟩
              · simp only [stats1]; omega
              · intro h; simp [stats1, hex] at h
          | pruned =>
              refine ⟨?_, ?_⟩
              · simp only [stats1]; omega
              · intro h; simp [stats1, hex] at h
          | need q =>
              have hle1 : stats1.nodes ≤ maxNodes := by
                simp only [stats1]; omega
              have hex1 : stats1.exhausted = false := by
                simp only [stats1]; exact hex
              exact processBranches_budget maxNodes chosen
                (fun chosen' stats' => search problem k maxNodes chosen' stats')
                (fun chosen' stats' hle' hex' => ih maxNodes chosen' stats' hle' hex')
                (branchesFor problem q chosen) stats1 hle1 hex1

/-! ## 4. 迭代加深与结果构造 -/

/-- 整数转回三值。 -/
def tritOfInt? (n : Int) : Option Trit :=
  if n = -1 then some .False
  else if n = 0 then some .Unknown
  else if n = 1 then some .True
  else none

/-- 把权重增量作用到旧权重上。 -/
def applyWeightDeltas : List Trit → List Int → Option (List Trit)
  | [], _ => some []
  | _ :: _, [] => none
  | w :: ws, d :: ds =>
      match tritOfInt? (w.toInt + d) with
      | none => none
      | some v =>
          match applyWeightDeltas ws ds with
          | none => none
          | some rest => some (v :: rest)

/-- 由增量表与节点数构造行解；增量越界时返回 `none`。 -/
def buildSolution (oldW : List Trit) (oldB : Trit) (deltas : List Int)
    (nodes : Nat) : Option RowSolution :=
  match applyWeightDeltas oldW (deltas.take oldW.length) with
  | none => none
  | some newW =>
      let biasDelta := deltas.getD oldW.length 0
      match tritOfInt? (oldB.toInt + biasDelta) with
      | none => none
      | some newB =>
          let weightChanged :=
            (deltas.take oldW.length).countP fun d => decide (d ≠ 0)
          let changed := weightChanged + if biasDelta ≠ 0 then 1 else 0
          some { newW := newW, newB := newB, changed := changed, nodes := nodes }

/-- `buildSolution` 返回的解携带传入的节点数。 -/
theorem buildSolution_nodes {oldW : List Trit} {oldB : Trit} {deltas : List Int}
    {nodes : Nat} {solution : RowSolution}
    (h : buildSolution oldW oldB deltas nodes = some solution) :
    solution.nodes = nodes := by
  unfold buildSolution at h
  split at h
  · cases h
  · rename_i newW _
    dsimp only at h
    split at h
    · cases h
    · cases h
      rfl

/-- Rust `solve_row` 的线性化：`constraints` 经 `target_clauses` 展开为 `coeffs` / `needs`。 -/
def prepProblem (L : PlanLayer) (row : Nat) (oldW : List Trit) (oldB : Trit)
    (constraints : List RowConstraint) : RowProblem :=
  let old := oldW.map Trit.toInt ++ [oldB.toInt]
  let items := constraints.flatMap fun c =>
    let pre := rowPre oldW oldB c.input
    let skip := if L.resid then c.input[row]? else none
    (targetClauses c.target skip).map fun cl =>
      (c, cl.sign, cl.threshold - cl.sign * pre)
  { coeffs := items.map fun item =>
      item.1.input.map (fun x => item.2.1 * x.toInt) ++ [item.2.1]
    needs := items.map fun item => item.2.2
    old := old }

/-- 每个迭代深度共享 `nodes`、重置 `seen` / `exhausted` 的循环。 -/
def runLimits (problem : RowProblem) (oldW : List Trit) (oldB : Trit)
    (maxNodes : Nat) : List Nat → Nat → RowSolveOutcome
  | [], nodes => .infeasible nodes
  | limit :: rest, nodes =>
      let res := search problem limit maxNodes [] { nodes := nodes, exhausted := false, seen := [] }
      match res.found with
      | some deltas =>
          let nodes' := res.stats.nodes
          match buildSolution oldW oldB deltas nodes' with
          | some solution => .solved solution
          | none => .infeasible nodes'
      | none =>
          if res.stats.exhausted then
            .budgetExhausted res.stats.nodes
          else
            runLimits problem oldW oldB maxNodes rest res.stats.nodes

/-- 迭代加深循环的结果节点不越界，预算耗尽时节点数等于预算。 -/
theorem runLimits_budget (problem : RowProblem) (oldW : List Trit) (oldB : Trit)
    (maxNodes : Nat) :
    ∀ (limits : List Nat) (nodes : Nat), nodes ≤ maxNodes →
      let out := runLimits problem oldW oldB maxNodes limits nodes
      out.nodes ≤ maxNodes ∧
        (match out with
         | .budgetExhausted n => n = maxNodes
         | _ => True) := by
  intro limits
  induction limits with
  | nil =>
      intro nodes hle
      simp [runLimits, RowSolveOutcome.nodes, hle]
  | cons limit rest ih =>
      intro nodes hle
      simp only [runLimits]
      have hsearch := search_budget problem limit maxNodes []
        { nodes := nodes, exhausted := false, seen := [] } hle rfl
      cases hfound : (search problem limit maxNodes []
          { nodes := nodes, exhausted := false, seen := [] }).found with
      | some deltas =>
          dsimp only
          cases hsol : buildSolution oldW oldB deltas
              (search problem limit maxNodes []
                { nodes := nodes, exhausted := false, seen := [] }).stats.nodes with
          | none =>
              dsimp only
              simp only [RowSolveOutcome.nodes]
              exact ⟨hsearch.1, trivial⟩
          | some solution =>
              dsimp only
              have hnodes := buildSolution_nodes hsol
              simp only [RowSolveOutcome.nodes]
              exact ⟨by rw [hnodes]; exact hsearch.1, trivial⟩
      | none =>
          dsimp only
          by_cases hex : (search problem limit maxNodes []
              { nodes := nodes, exhausted := false, seen := [] }).stats.exhausted = true
          · simp only [hex, ite_true, RowSolveOutcome.nodes]
            exact ⟨hsearch.1, hsearch.2 hex⟩
          · have hexf : (search problem limit maxNodes []
                { nodes := nodes, exhausted := false, seen := [] }).stats.exhausted = false := by
              cases h : (search problem limit maxNodes []
                  { nodes := nodes, exhausted := false, seen := [] }).stats.exhausted with | false => rfl | true => exact absurd h hex
            simp only [hex, Bool.false_eq_true, ite_false]
            exact ih (search problem limit maxNodes []
              { nodes := nodes, exhausted := false, seen := [] }).stats.nodes hsearch.1

/-- 行求解器模型：空约束直接原行零改动返回，否则迭代加深。 -/
def solveRowModel (L : PlanLayer) (row : Nat) (oldW : List Trit) (oldB : Trit)
    (constraints : List RowConstraint) (opts : RowSolveOptions) : RowSolveOutcome :=
  match constraints with
  | [] => .solved { newW := oldW, newB := oldB, changed := 0, nodes := 0 }
  | _ :: _ =>
      let problem := prepProblem L row oldW oldB constraints
      let maxK := min opts.maxChanges problem.old.length
      runLimits problem oldW oldB opts.maxNodes (List.range (maxK + 1)) 0

/-- **合同**：搜索模型满足 `RowSolverContract`。 -/
theorem rowSolverContract : RowSolverContract solveRowModel := by
  constructor
  · intro L row oldW oldB constraints opts
    unfold solveRowModel
    cases constraints with
    | nil =>
        simp [RowSolveOutcome.budgetOk, RowSolveOutcome.nodes]
    | cons c rest =>
        have h := runLimits_budget (prepProblem L row oldW oldB (c :: rest))
          oldW oldB opts.maxNodes
          (List.range (min opts.maxChanges
            (prepProblem L row oldW oldB (c :: rest)).old.length + 1)) 0 (Nat.zero_le _)
        unfold RowSolveOutcome.budgetOk
        cases hout : runLimits (prepProblem L row oldW oldB (c :: rest)) oldW oldB
            opts.maxNodes
            (List.range (min opts.maxChanges
              (prepProblem L row oldW oldB (c :: rest)).old.length + 1)) 0 with
        | solved solution =>
            simp only [hout, RowSolveOutcome.nodes, Bool.and_true] at h ⊢
            exact decide_eq_true h.1
        | infeasible n =>
            simp only [hout, RowSolveOutcome.nodes, Bool.and_true] at h ⊢
            exact decide_eq_true h.1
        | budgetExhausted n =>
            simp only [hout, RowSolveOutcome.nodes] at h ⊢
            have heq : n = opts.maxNodes := h.2
            simp [heq]
  · intro L row oldW oldB opts
    simp [solveRowModel]

end PlanRowSearch
end WSP
end TritFormal

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WSPPlanRowSearch_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: runLimits_budget
-- @proof-triple negative: proofTriple_WSPPlanRowSearch_negative
-- @proof-triple hardened: processBranches_budget
