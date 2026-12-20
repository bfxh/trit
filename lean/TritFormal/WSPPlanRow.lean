/-
trit-formal / WSPPlanRow.lean

`plan::row` 的行级 margin 约束模型。对应
`crates/trit-wspace/src/plan/row.rs`：

- `Clause` / `targetClauses`：把一个目标输出（普通层或残差层带跳连）化成对
  pre-activation 的整数线性不等式 `sign * p ≥ threshold`；残差层的不可达组合
  （`skip = Neg, target = Pos` 与 `skip = Pos, target = Neg`）化成一对矛盾约束；
- `clausesHold` / `rowResult`：约束集合成立与行真实最终输出；
  `targetClauses_iff` 证两者逐位等价；
- `maxGain` / `maxGain_ge_gain`：单变量在剩余预算下最多可贡献的增益界，是 Rust
  求解器 `rem_counts` 剪枝的依据；
- `feasibleWithin` / `minimalChanges`：小网穷举参照解，按答案路径穷举全部三值
  行向量（权重 + 偏置），给出 `max_changes` 内的最小改动数；向量对拍用它核对
  `solve_row` 的 `Solved.changed` / `Infeasible` 分类与解的有效性。

边界：本模型不逐行复刻 Rust `search` 的高阶状态机（`DefaultHasher` 的 `seen`
去重、分支排序与具体搜索树的分支），而是建模其节点预算协议：`visitNode` 对应
`search` 入口的 `nodes >= max_nodes` 检查与自增，`runVisitNodes` 的定理给出
“节点数不越界、耗尽标志成立时节点数等于预算”。搜索器是不可信前端，
`targetClauses_iff` 与 `maxGain_ge_gain` 给出它使用的约束与剪枝判据的语义锚点，
`decide` 向量负责结果与节点计数对拍。
-/

import Init.Data.Int.Repr
import TritFormal.WSPPlanVerify
import Init.RCases
import Init.Omega

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace PlanRow

open Trit
open PlanVerify

/-! ## 1. 目标输出到整数约束 -/

/-- 一条整数线性约束：`sign * p ≥ threshold`。 -/
structure Clause where
  /-- 系数（Rust 中为 `i8`，取值 `±1`；这里用整数统一表达）。 -/
  sign : Int
  /-- 阈值。 -/
  threshold : Int
  deriving DecidableEq, Repr

/-- 把一个目标输出化成对 pre-activation 的约束表；`none` 为普通层，`some skip`
为残差层。逐行对应 Rust `target_clauses`。 -/
def targetClauses (target : Trit) : Option Trit → List Clause
  | none =>
      match target with
      | .True => [⟨1, 1⟩]
      | .False => [⟨-1, 1⟩]
      | .Unknown => [⟨1, 0⟩, ⟨-1, 0⟩]
  | some .False =>
      match target with
      | .True => [⟨1, 1⟩, ⟨-1, 1⟩]
      | .False => [⟨-1, 0⟩]
      | .Unknown => [⟨1, 1⟩]
  | some .Unknown =>
      match target with
      | .True => [⟨1, 1⟩]
      | .False => [⟨-1, 1⟩]
      | .Unknown => [⟨1, 0⟩, ⟨-1, 0⟩]
  | some .True =>
      match target with
      | .True => [⟨1, 0⟩]
      | .False => [⟨1, 1⟩, ⟨-1, 1⟩]
      | .Unknown => [⟨-1, 1⟩]

/-- 一条约束在给定 pre-activation 上是否成立。 -/
def clauseHolds (p : Int) (c : Clause) : Bool :=
  decide (c.threshold ≤ c.sign * p)

/-- 一组约束全部成立。 -/
def clausesHold (p : Int) (cs : List Clause) : Bool :=
  cs.all (clauseHolds p)

/-- 行在给定 pre-activation 下的真实最终输出：普通层直接取符号；残差层把
`sign(pre)` 与跳连三值逐位相加后再取符号。 -/
def rowResult (p : Int) : Option Trit → Trit
  | none => signOf p
  | some skip => signOf ((signOf p).toInt + skip.toInt)

/-- `signOf p = .True` 当且仅当 `p > 0`。 -/
theorem signOf_eq_true_iff (p : Int) : signOf p = .True ↔ 0 < p := by
  rcases signOf_trichotomy p with ⟨h, hlt⟩ | ⟨h, heq⟩ | ⟨h, hgt⟩
  · constructor
    · intro hh; rw [h] at hh; cases hh
    · intro hh; omega
  · constructor
    · intro hh; rw [h] at hh; cases hh
    · intro hh; omega
  · constructor
    · intro _; exact hgt
    · intro _; exact h

/-- `signOf p = .False` 当且仅当 `p < 0`。 -/
theorem signOf_eq_false_iff (p : Int) : signOf p = .False ↔ p < 0 := by
  rcases signOf_trichotomy p with ⟨h, hlt⟩ | ⟨h, heq⟩ | ⟨h, hgt⟩
  · constructor
    · intro _; exact hlt
    · intro _; exact h
  · constructor
    · intro hh; rw [h] at hh; cases hh
    · intro hh; omega
  · constructor
    · intro hh; rw [h] at hh; cases hh
    · intro hh; omega

/-- `signOf p = .Unknown` 当且仅当 `p = 0`。 -/
theorem signOf_eq_unknown_iff (p : Int) : signOf p = .Unknown ↔ p = 0 := by
  rcases signOf_trichotomy p with ⟨h, hlt⟩ | ⟨h, heq⟩ | ⟨h, hgt⟩
  · constructor
    · intro hh; rw [h] at hh; cases hh
    · intro hh; omega
  · constructor
    · intro _; exact heq
    · intro _; exact h
  · constructor
    · intro hh; rw [h] at hh; cases hh
    · intro hh; omega

/-- **约束转换可靠**：约束表全部成立 ⇔ 行真实最终输出等于目标。覆盖普通层与
残差层全部 9 种 `(skip, target)` 组合。 -/
theorem targetClauses_iff (target : Trit) (skip : Option Trit) (p : Int) :
    clausesHold p (targetClauses target skip) = true ↔ rowResult p skip = target := by
  cases skip with
  | none =>
      cases target <;>
        simp [targetClauses, clausesHold, clauseHolds, rowResult, signOf_eq_true_iff,
          signOf_eq_false_iff, signOf_eq_unknown_iff, decide_eq_true_eq] <;>
        omega
  | some skip =>
      rcases signOf_trichotomy p with ⟨hp, hbound⟩ | ⟨hp, hbound⟩ | ⟨hp, hbound⟩ <;>
        cases skip <;> cases target <;>
        simp only [targetClauses, clausesHold, rowResult, hp] <;>
        simp [signOf, Trit.toInt, decide_eq_true_eq, clauseHolds] <;>
        omega

/-! ## 2. 剪枝增益界 -/

/-- 单变量在当前取值 `old` 下、系数为 `coeff` 时最多还能获得的增益；逐行对应
Rust `max_gain`（旧值 ∈ {-1,0,1}，结果非负）。 -/
def maxGain (coeff old : Int) : Int :=
  if 0 < coeff then 1 - old
  else if coeff < 0 then 1 + old
  else 0

/-- **剪枝界可靠**：系数是 `±1` 或 `0`（目标约束符号乘输入 trit）时，任意把旧
trit 改成新 trit 带来的贡献增量都不超过 `maxGain`。Rust 求解器用每条约束的
`rem_counts[q][1/2]` 估算剩余预算下最多还能拿到的贡献，此定理保证该上界不会低估
可行增量的最大值。 -/
theorem maxGain_ge_gain (coeff : Int) (old new : Trit)
    (hcoeff : coeff = -1 ∨ coeff = 0 ∨ coeff = 1) :
    coeff * new.toInt - coeff * old.toInt ≤ maxGain coeff old.toInt := by
  rcases hcoeff with rfl | rfl | rfl <;> cases old <;> cases new <;> decide

/-! ## 3. 小网穷举参照模型 -/

/-- 一行约束（对应 Rust `RowConstraint`）。 -/
structure RowConstraint where
  /-- 该层输入三值向量。 -/
  input : List Trit
  /-- 期望最终输出（残差层是加过跳连之后的输出）。 -/
  target : Trit
  deriving DecidableEq

/-- 全部三值取值，顺序固定为 `[-1, 0, +1]`。 -/
def allTrits : List Trit := [.False, .Unknown, .True]

/-- 长度固定为 `n` 的全部三值向量（用于穷举行权重）。 -/
def tritVecs : Nat → List (List Trit)
  | 0 => [[]]
  | n + 1 =>
      (tritVecs n).flatMap fun tail => allTrits.map fun head => head :: tail

/-- 长度 `cols` 的全部行候选：权重向量 × 偏置。 -/
def rowCandidates (cols : Nat) : List (List Trit × Trit) :=
  (tritVecs cols).flatMap fun ws => allTrits.map fun b => (ws, b)

/-- 一组约束在候选行 `(ws, b)` 上是否全部命中目标。 -/
def rowSatisfies (L : PlanLayer) (row : Nat) (ws : List Trit) (b : Trit)
    (constraints : List RowConstraint) : Bool :=
  constraints.all fun c => decide (rowOut L row ws b c.input = c.target)

/-- 在改动数不超过 `limit` 的候选行中是否存在满足全部约束的行。 -/
def feasibleWithin (L : PlanLayer) (row : Nat) (oldW : List Trit) (oldB : Trit)
    (constraints : List RowConstraint) (limit : Nat) : Bool :=
  (rowCandidates oldW.length).any fun cand =>
    decide (changedCount oldW cand.1 oldB cand.2 ≤ limit) &&
      rowSatisfies L row cand.1 cand.2 constraints

/-- `0..maxChanges` 内最小的可行改动数；没有可行行时为 `none`。 -/
def minimalChanges (L : PlanLayer) (row : Nat) (oldW : List Trit) (oldB : Trit)
    (constraints : List RowConstraint) (maxChanges : Nat) : Option Nat :=
  (List.range (maxChanges + 1)).find? fun k =>
    feasibleWithin L row oldW oldB constraints k

/-- 每个三值都在穷举表里。 -/
theorem mem_allTrits (t : Trit) : t ∈ allTrits := by
  cases t <;> simp [allTrits]

/-- 任意给定三值向量都在其长度对应的穷举表里（穷举表不漏项）。 -/
theorem mem_tritVecs {v : List Trit} : v ∈ tritVecs v.length := by
  induction v with
  | nil => simp [tritVecs]
  | cons head tail ih =>
      simp only [List.length_cons, tritVecs, List.mem_flatMap]
      refine ⟨tail, ?_, ?_⟩
      · simpa using ih
      · exact List.mem_map.mpr ⟨head, mem_allTrits head, rfl⟩

/-- `zip` 自比的每个位置的左右分量相等。 -/
theorem zip_self_eq {l : List Trit} {pair : Trit × Trit}
    (h : pair ∈ l.zip l) : pair.1 = pair.2 := by
  induction l with
  | nil => simp at h
  | cons a as ih =>
      simp only [List.zip_cons_cons, List.mem_cons] at h
      rcases h with rfl | h
      · rfl
      · exact ih h

/-- 默认改动数：`zip` 自比时没有差异项。 -/
theorem countP_zip_self (l : List Trit) :
    (l.zip l).countP (fun pair => decide (pair.1 ≠ pair.2)) = 0 := by
  induction l with
  | nil => simp
  | cons a as ih =>
      rw [List.zip_cons_cons, List.countP_cons]
      have hp : decide ((a, a).fst ≠ (a, a).snd) = false := by simp
      rw [hp]
      simp only [Bool.false_eq_true, ite_false, Nat.add_zero]
      exact ih

/-- 空约束集合在改动数 0 就可满足：与 Rust `coeffs.is_empty()` 直接返回零改动解一致。 -/
theorem feasibleWithin_empty (L : PlanLayer) (row : Nat) (oldW : List Trit)
    (oldB : Trit) : feasibleWithin L row oldW oldB [] 0 = true := by
  unfold feasibleWithin rowSatisfies
  apply List.any_eq_true.mpr
  refine ⟨(oldW, oldB), ?_, ?_⟩
  · unfold rowCandidates
    exact List.mem_flatMap.mpr ⟨oldW, mem_tritVecs,
      List.mem_map.mpr ⟨oldB, mem_allTrits oldB, rfl⟩⟩
  · unfold changedCount
    rw [countP_zip_self]
    simp

/-! ## 4. 行求解节点预算协议 -/

/-- 行求解选项模型（对应 Rust `RowSolveOptions`）。 -/
structure RowSolveOptions where
  /-- 允许的最大改动数。 -/
  maxChanges : Nat
  /-- 单次 `solve_row` 的节点预算。 -/
  maxNodes : Nat
  deriving DecidableEq

/-- 行解：新权重、新偏置、改动数与累计节点数（对应 Rust `RowSolution`）。 -/
structure RowSolution where
  /-- 新权重。 -/
  newW : List Trit
  /-- 新偏置。 -/
  newB : Trit
  /-- 改动数。 -/
  changed : Nat
  /-- 累计节点数。 -/
  nodes : Nat
  deriving DecidableEq

/-- 行求解结果模型（对应 Rust `RowSolveOutcome`）。 -/
inductive RowSolveOutcome where
  /-- 找到解。 -/
  | solved (solution : RowSolution)
  /-- 在改动上限内无解：累计节点数。 -/
  | infeasible (nodes : Nat)
  /-- 节点预算耗尽：累计节点数。 -/
  | budgetExhausted (nodes : Nat)
  deriving DecidableEq

/-- 结果携带的节点数，对应 Rust `RowSolveOutcome::nodes`。 -/
def RowSolveOutcome.nodes : RowSolveOutcome → Nat
  | .solved solution => solution.nodes
  | .infeasible nodes => nodes
  | .budgetExhausted nodes => nodes

/-- 节点预算不变量：节点数不超过预算，且 `budgetExhausted` 时恰等于预算。 -/
def RowSolveOutcome.budgetOk (outcome : RowSolveOutcome) (maxNodes : Nat) : Bool :=
  decide (outcome.nodes ≤ maxNodes) &&
    match outcome with
    | .budgetExhausted nodes => decide (nodes = maxNodes)
    | _ => true

/-- `budgetOk = true` 蕴含节点数不超过预算。 -/
theorem budgetOk_nodes_le {outcome : RowSolveOutcome} {maxNodes : Nat}
    (h : outcome.budgetOk maxNodes = true) : outcome.nodes ≤ maxNodes := by
  unfold RowSolveOutcome.budgetOk at h
  rw [Bool.and_eq_true] at h
  exact of_decide_eq_true h.1

/-- `budgetOk = true` 蕴含预算耗尽时节点数等于预算。 -/
theorem budgetOk_budgetExhausted_nodes {nodes maxNodes : Nat}
    (h : (RowSolveOutcome.budgetExhausted nodes).budgetOk maxNodes = true) :
    nodes = maxNodes := by
  unfold RowSolveOutcome.budgetOk at h
  simp only [RowSolveOutcome.nodes, Bool.and_eq_true, decide_eq_true_eq] at h
  exact h.2

/-- Rust `search` 入口的节点访问协议：若 `nodes < maxNodes` 则自增 1 并继续，
否则置耗尽标志且不再自增；返回 `(新节点数, 是否耗尽)`。 -/
def visitNode (nodes maxNodes : Nat) : Nat × Bool :=
  if nodes < maxNodes then (nodes + 1, false) else (nodes, true)

/-- 节点访问不越过预算。 -/
theorem visitNode_nodes_le {nodes maxNodes : Nat} (h : nodes ≤ maxNodes) :
    (visitNode nodes maxNodes).1 ≤ maxNodes := by
  unfold visitNode
  split <;> omega

/-- 在未越界的前提下，访问后耗尽标志成立当且仅当访问前已到预算。 -/
theorem visitNode_exhausted_iff {nodes maxNodes : Nat} (h : nodes ≤ maxNodes) :
    (visitNode nodes maxNodes).2 = true ↔ nodes = maxNodes := by
  unfold visitNode
  by_cases hlt : nodes < maxNodes
  · simp [hlt, show nodes ≠ maxNodes by omega]
  · have heq : nodes = maxNodes := by omega
    simp [heq]

/-- 访问后耗尽标志成立时，节点数恰为预算。 -/
theorem visitNode_exhausted_nodes {nodes maxNodes : Nat} (h : nodes ≤ maxNodes)
    (he : (visitNode nodes maxNodes).2 = true) :
    (visitNode nodes maxNodes).1 = maxNodes := by
  have heq := (visitNode_exhausted_iff h).mp he
  rw [heq]
  unfold visitNode
  simp

/-- 按节点访问协议顺序执行一串访问（每项对应一次 `search` 调用入口）。 -/
def runVisitNodes (maxNodes : Nat) : Nat → List Unit → Nat × Bool
  | nodes, [] => (nodes, false)
  | nodes, _ :: rest =>
      let step := visitNode nodes maxNodes
      if step.2 then (step.1, true) else runVisitNodes maxNodes step.1 rest

/-- 节点数随访问只增不减。 -/
theorem runVisitNodes_ge (steps : List Unit) :
    ∀ {nodes maxNodes : Nat}, nodes ≤ (runVisitNodes maxNodes nodes steps).1 := by
  induction steps with
  | nil => intro nodes maxNodes; simp [runVisitNodes]
  | cons _ rest ih =>
      intro nodes maxNodes
      simp only [runVisitNodes]
      by_cases hex : (visitNode nodes maxNodes).2 = true
      · simp only [hex, ite_true]
        unfold visitNode
        split <;> omega
      · simp only [hex, Bool.false_eq_true, ite_false]
        have h1 : nodes ≤ (visitNode nodes maxNodes).1 := by
          unfold visitNode
          split <;> omega
        exact Nat.le_trans h1 (ih (maxNodes := maxNodes))

/-- 任意访问序列的结果节点数不超过预算（前提是起点不越界）。 -/
theorem runVisitNodes_nodes_le (steps : List Unit) :
    ∀ {nodes maxNodes : Nat}, nodes ≤ maxNodes →
      (runVisitNodes maxNodes nodes steps).1 ≤ maxNodes := by
  induction steps with
  | nil => intro nodes maxNodes h; exact h
  | cons _ rest ih =>
      intro nodes maxNodes h
      simp only [runVisitNodes]
      by_cases hex : (visitNode nodes maxNodes).2 = true
      · simp only [hex, ite_true]
        exact visitNode_nodes_le h
      · simp only [hex, Bool.false_eq_true, ite_false]
        exact ih (visitNode_nodes_le h)

/-- 访问序列耗尽时节点数恰等于预算。 -/
theorem runVisitNodes_exhausted_nodes (steps : List Unit) :
    ∀ {nodes maxNodes : Nat}, nodes ≤ maxNodes →
      (runVisitNodes maxNodes nodes steps).2 = true →
      (runVisitNodes maxNodes nodes steps).1 = maxNodes := by
  induction steps with
  | nil => intro nodes maxNodes h he; simp [runVisitNodes] at he
  | cons _ rest ih =>
      intro nodes maxNodes h he
      simp only [runVisitNodes] at he ⊢
      by_cases hex : (visitNode nodes maxNodes).2 = true
      · simp only [hex, ite_true] at he ⊢
        exact visitNode_exhausted_nodes h hex
      · simp only [hex, Bool.false_eq_true, ite_false] at he ⊢
        exact ih (visitNode_nodes_le h) he

/-- 行求解器节点预算合同：`solveRow` 的每次调用满足 `budgetOk`；空约束直接返回
零改动、零节点（对应 Rust `coeffs.is_empty()` 分支）。 -/
structure RowSolverContract
    (solveRow : PlanLayer → Nat → List Trit → Trit → List RowConstraint →
      RowSolveOptions → RowSolveOutcome) : Prop where
  /-- 任意调用的节点数满足预算合同。 -/
  budgetOk : ∀ L row oldW oldB constraints opts,
    (solveRow L row oldW oldB constraints opts).budgetOk opts.maxNodes = true
  /-- 空约束直接零改动、零节点，权重与偏置保持原值。 -/
  emptyOutcome : ∀ L row oldW oldB opts,
    solveRow L row oldW oldB [] opts =
      .solved { newW := oldW, newB := oldB, changed := 0, nodes := 0 }

/-- 合同的直接推论：任意调用节点数不超过 `opts.maxNodes`。 -/
theorem RowSolverContract.nodes_le {solveRow} (h : RowSolverContract solveRow)
    (L : PlanLayer) (row : Nat) (oldW : List Trit) (oldB : Trit)
    (constraints : List RowConstraint) (opts : RowSolveOptions) :
    (solveRow L row oldW oldB constraints opts).nodes ≤ opts.maxNodes :=
  budgetOk_nodes_le (h.budgetOk L row oldW oldB constraints opts)

/-- 合同的直接推论：空约束返回零改动、零节点的原行解。 -/
theorem RowSolverContract.empty_nodes {solveRow} (h : RowSolverContract solveRow)
    (L : PlanLayer) (row : Nat) (oldW : List Trit) (oldB : Trit)
    (opts : RowSolveOptions) :
    solveRow L row oldW oldB [] opts =
      .solved { newW := oldW, newB := oldB, changed := 0, nodes := 0 } :=
  h.emptyOutcome L row oldW oldB opts

end PlanRow
end WSP
end TritFormal

-- @proof-triple positive: signOf_eq_true_iff
-- @proof-triple negative: signOf_eq_false_iff
-- @proof-triple hardened: budgetOk_nodes_le
