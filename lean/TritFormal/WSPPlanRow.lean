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
- `RowSolveOptions` / `RowSolution` / `RowSolveOutcome` / `solveRow`：逐行复刻
  Rust `solve_row` 的完整搜索状态机——`target_clauses` 约束装配、`rem_counts`
  增益剪枝、冲突约束分支排序、迭代加深 `0..=min maxChanges (cols+1)`、共享节点
  预算、`seen` 去重与 `nodes` 计数；`solveRow_no_constraints` 给出空约束直接零改动
  解的语义锚点，RowSolve 向量逐例比较完整结果（含解、节点数、Infeasible /
  BudgetExhausted 分类）。

边界：Rust `solve_row` 的端点形状 / 越界错误路径与 `Trit::from_i8` 错误路径未建模
（模型假设合法层、约束输入长度等于 `cols`）；`seen` 在 Rust 用 `DefaultHasher`
哈希 `chosen`，本模型用排序后的 `(变量, 增量)` 列表作为规范化键，忽略哈希碰撞。
-/

import TritFormal.WSPPlanVerify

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

/-! ## 4. 求解器内部搜索状态机（`solve_row` / `search`） -/

/-- 行求解预算（对应 Rust `RowSolveOptions`）。 -/
structure RowSolveOptions where
  /-- 允许改动的三值位置数上限（权重 + 偏置）。 -/
  maxChanges : Nat
  /-- 搜索节点上限；不同迭代深度共享。 -/
  maxNodes : Nat
  deriving DecidableEq, Repr

/-- 行求解成功时的解（对应 Rust `RowSolution`）。 -/
structure RowSolution where
  /-- 编辑后的整行权重。 -/
  newWeights : List Trit
  /-- 编辑后的偏置。 -/
  newBias : Trit
  /-- 改动的三值位置数。 -/
  changed : Nat
  /-- 搜索过的节点数。 -/
  nodes : Nat
  deriving DecidableEq

/-- 行求解结果（对应 Rust `RowSolveOutcome`）。 -/
inductive RowSolveOutcome where
  /-- 找到最小改动解。 -/
  | solved (solution : RowSolution)
  /-- 在 `maxChanges` 上限内无解。 -/
  | infeasible (nodes : Nat)
  /-- 节点预算耗尽。 -/
  | budgetExhausted (nodes : Nat)
  deriving DecidableEq

/-- 结果携带的节点数。 -/
def RowSolveOutcome.nodes : RowSolveOutcome → Nat
  | .solved sol => sol.nodes
  | .infeasible n => n
  | .budgetExhausted n => n

/-- `old` 取值下的全部候选增量；逐行对应 Rust `deltas_for`。 -/
def deltasFor (old : Int) : List Int :=
  if old = -1 then [0, 1, 2]
  else if old = 0 then [-1, 0, 1]
  else [-2, -1, 0]

/-- 三值取值域内的整数增益上界；逐行对应 Rust `max_gain`。 -/
def maxGainNat (coeff old : Int) : Nat :=
  if 0 < coeff then (1 - old).toNat
  else if coeff < 0 then (1 + old).toNat
  else 0

/-- 合法整数转回三值；求解器不会产生越界值。 -/
def tritOfInt (v : Int) : Trit :=
  if v = 1 then .True else if v = -1 then .False else .Unknown

/-- 三值权重与输入的点积（整数）。 -/
def dotTrits (ws xs : List Trit) : Int :=
  (ws.zip xs).foldl (fun acc (w, x) => acc + w.toInt * x.toInt) 0

/-- 一条约束的系数行：`sign * input` 再接 `sign`（偏置变量）。 -/
def clauseCoeffRow (sign : Int) (input : List Trit) : List Int :=
  input.map (fun x => sign * x.toInt) ++ [sign]

/-- 把约束表化成 Rust `solve_row` 中的 `(coeffs, needs)` 两组对齐列表。 -/
def solveRowClauses (L : PlanLayer) (row : Nat) (oldW : List Trit) (oldB : Trit)
    (constraints : List RowConstraint) : List (List Int × Int) :=
  constraints.flatMap fun c =>
    let pre := oldB.toInt + dotTrits oldW c.input
    let skip := if L.resid then some (c.input.getD row .Unknown) else none
    (targetClauses c.target skip).map fun cl =>
      (clauseCoeffRow cl.sign c.input, cl.threshold - cl.sign * pre)

/-- 单条约束上 `rem_counts` 的三个桶。 -/
structure GainCount where
  /-- 增益 0 的变量数。 -/
  c0 : Nat
  /-- 增益 1 的变量数。 -/
  c1 : Nat
  /-- 增益 2 的变量数。 -/
  c2 : Nat
  deriving DecidableEq, Repr

/-- 空桶。 -/
def GainCount.zero : GainCount :=
  { c0 := 0, c1 := 0, c2 := 0 }

/-- 桶计数加一。 -/
def GainCount.inc (g : GainCount) : Nat → GainCount
  | 0 => { g with c0 := g.c0 + 1 }
  | 1 => { g with c1 := g.c1 + 1 }
  | _ => { g with c2 := g.c2 + 1 }

/-- 桶计数减一（`Nat` 截断减法；合法状态不会下溢）。 -/
def GainCount.dec (g : GainCount) : Nat → GainCount
  | 0 => { g with c0 := g.c0 - 1 }
  | 1 => { g with c1 := g.c1 - 1 }
  | _ => { g with c2 := g.c2 - 1 }

/-- 按增益取桶。 -/
def GainCount.get (g : GainCount) : Nat → Nat
  | 0 => g.c0
  | 1 => g.c1
  | _ => g.c2

/-- 一行系数对应的初始 `rem_counts` 条目。 -/
def countGains (coeffRow old : List Int) : GainCount :=
  (List.range coeffRow.length).foldl (fun g j =>
    g.inc (maxGainNat (coeffRow.getD j 0) (old.getD j 0))) GainCount.zero

/-- 全部约束的初始 `rem_counts`。 -/
def initRemCounts (coeffs : List (List Int)) (old : List Int) : List GainCount :=
  coeffs.map fun coeffRow => countGains coeffRow old

/-- 冲突约束上的一个分支 `(贡献, 变量, 增量)`。 -/
structure RowBranch where
  /-- 对当前约束的贡献。 -/
  contrib : Int
  /-- 变量下标。 -/
  var : Nat
  /-- 增量。 -/
  delta : Int
  deriving DecidableEq, Repr

/-- 分支排序：贡献降序、变量升序、增量降序（Rust `branches.sort_unstable_by`）。 -/
def branchBefore (a b : RowBranch) : Bool :=
  decide (a.contrib > b.contrib) ||
    (decide (a.contrib = b.contrib) &&
      (decide (a.var < b.var) ||
        (decide (a.var = b.var) && decide (a.delta > b.delta))))

/-- 稳定插入排序的单步。 -/
def insertBranch (branch : RowBranch) : List RowBranch → List RowBranch
  | [] => [branch]
  | x :: xs =>
      if branchBefore branch x then branch :: x :: xs
      else x :: insertBranch branch xs

/-- 稳定分支排序。 -/
def sortBranches (branches : List RowBranch) : List RowBranch :=
  branches.foldl (fun acc branch => insertBranch branch acc) []

/-- 为冲突约束收集正贡献且未赋值的分支。 -/
def collectBranches (coeffsRow old : List Int) (assigned : List (Option Int)) :
    List RowBranch :=
  (List.range coeffsRow.length).flatMap fun j =>
    let coeff := coeffsRow.getD j 0
    if coeff = 0 then []
    else
      match assigned.getD j none with
      | some _ => []
      | none =>
          let oldVal := old.getD j 0
          (deltasFor oldVal).filterMap fun delta =>
            if delta = 0 then none
            else
              let contrib := coeff * delta
              if 0 < contrib then
                some { contrib := contrib, var := j, delta := delta }
              else none

/-- `(变量, 增量)` 对的升序比较。 -/
def pairBefore (a b : Nat × Int) : Bool :=
  decide (a.1 < b.1) || (decide (a.1 = b.1) && decide (a.2 ≤ b.2))

/-- 对 `(变量, 增量)` 做稳定插入排序。 -/
def insertPair (pair : Nat × Int) : List (Nat × Int) → List (Nat × Int)
  | [] => [pair]
  | x :: xs => if pairBefore pair x then pair :: x :: xs else x :: insertPair pair xs

/-- `state_key` 的规范化状态：把 `chosen` 按 `(var, delta)` 升序排序。 -/
def canonicalChosen (chosen : List (Nat × Int)) : List (Nat × Int) :=
  chosen.foldl (fun acc pair => insertPair pair acc) []

/-- 列表中是否含有给定对（判定等价）。 -/
def memPair (xs : List (Nat × Int)) (x : Nat × Int) : Bool :=
  xs.any fun y => decide (y = x)

/-- `seen` 集合是否含给定规范化状态。 -/
def seenContains (seen : List (List (Nat × Int))) (key : List (Nat × Int)) : Bool :=
  seen.any fun k => decide (k = key)

/-- 搜索状态机（对应 Rust `search` 的可变参数打包）。 -/
structure RowSearchState where
  /-- 每个变量是否已赋值及其增量。 -/
  assigned : List (Option Int)
  /-- 每条约束当前累计贡献。 -/
  cur : List Int
  /-- 每条约束剩余变量的增益桶计数。 -/
  rem : List GainCount
  /-- 当前分支选择（逆序存放，规范化时排序）。 -/
  chosen : List (Nat × Int)
  /-- 已访问状态（规范化 `chosen`；哈希碰撞不计，见文件头边界）。 -/
  seen : List (List (Nat × Int))
  /-- 累计节点数。 -/
  nodes : Nat
  /-- 是否触发节点预算。 -/
  exhausted : Bool
  deriving Repr

/-- 固定一次 `search` 调用的只读上下文。 -/
structure RowSearchCtx where
  /-- 全部约束系数行。 -/
  coeffs : List (List Int)
  /-- 每条约束的阈值差。 -/
  needs : List Int
  /-- 旧值（权重 + 偏置）。 -/
  old : List Int
  /-- 单次行求解节点预算。 -/
  maxNodes : Nat

/-- 约束扫描结果：剪枝或完成（可带最坏违反约束下标）。 -/
inductive ScanResult where
  /-- 某条约束剩余上界不足，立即剪枝。 -/
  | pruned
  /-- 扫描完成；`violated` 为最坏违反约束下标。 -/
  | checked (violated : Option Nat)
  deriving DecidableEq

/-- 扫描全部约束，镜像 Rust `search` 的剪枝循环。 -/
def scanNeedsAux : List Int → List Int → List GainCount → Nat →
    Nat → Option Nat → Int → ScanResult
  | need :: needs, cur :: curs, rem :: rems, kRem, q, bestQ, bestDef =>
      let deficit := need - cur
      if deficit ≤ 0 then
        scanNeedsAux needs curs rems kRem (q + 1) bestQ bestDef
      else
        let take2 := min kRem rem.c2
        let take1 := min (kRem - take2) rem.c1
        let top : Int := ↑(2 * take2 + take1)
        if cur + top < need then .pruned
        else
          let (bestQ', bestDef') :=
            if deficit > bestDef then (some q, deficit) else (bestQ, bestDef)
          scanNeedsAux needs curs rems kRem (q + 1) bestQ' bestDef'
  | _, _, _, _, _, bestQ, _ => .checked bestQ

/-- 扫描入口。 -/
def scanNeeds (ctx : RowSearchCtx) (kRem : Nat) (st : RowSearchState) : ScanResult :=
  scanNeedsAux ctx.needs st.cur st.rem kRem 0 none 0

/-- 给 `cur` 加上 `scale * coeffs[q][var] * delta`。 -/
def shiftCur (coeffs : List (List Int)) (var : Nat) (delta : Int) (scale : Int)
    (cur : List Int) : List Int :=
  (List.range cur.length).map fun q =>
    let c := (coeffs.getD q []).getD var 0
    cur.getD q 0 + scale * (c * delta)

/-- 给每条约束的 `rem_counts` 对应增益桶加一或减一。 -/
def shiftRem (coeffs : List (List Int)) (oldVal : Int) (var : Nat) (increase : Bool)
    (rem : List GainCount) : List GainCount :=
  (List.range rem.length).map fun q =>
    let c := (coeffs.getD q []).getD var 0
    let gain := maxGainNat c oldVal
    let bucket := rem.getD q GainCount.zero
    if increase then bucket.inc gain else bucket.dec gain

/-- 尝试一个分支后的状态更新（赋值、入栈、更新 `cur` 与 `rem_counts`）。 -/
def assignState (ctx : RowSearchCtx) (var : Nat) (delta : Int)
    (st : RowSearchState) : RowSearchState :=
  { st with
    assigned := st.assigned.set var (some delta)
    chosen := (var, delta) :: st.chosen
    cur := shiftCur ctx.coeffs var delta 1 st.cur
    rem := shiftRem ctx.coeffs (ctx.old.getD var 0) var false st.rem }

/-- 回溯一个分支（恢复 `assigned` / `chosen` / `cur` / `rem_counts`）。 -/
def undoState (ctx : RowSearchCtx) (var : Nat) (delta : Int)
    (st : RowSearchState) : RowSearchState :=
  { st with
    assigned := st.assigned.set var none
    chosen := st.chosen.drop 1
    cur := shiftCur ctx.coeffs var delta (-1) st.cur
    rem := shiftRem ctx.coeffs (ctx.old.getD var 0) var true st.rem }

/-- 遍历排序后的分支；命中解或预算耗尽即停。 -/
def runBranches (ctx : RowSearchCtx)
    (next : RowSearchState → Option (List Int) × RowSearchState) :
    List RowBranch → RowSearchState → Option (List Int) × RowSearchState
  | [], st => (none, st)
  | branch :: rest, st =>
      match st.assigned.getD branch.var none with
      | some _ => runBranches ctx next rest st
      | none =>
          let st1 := assignState ctx branch.var branch.delta st
          let (found, st2) := next st1
          let st3 := undoState ctx branch.var branch.delta st2
          match found with
          | some deltas => (some deltas, st3)
          | none =>
              if st3.exhausted then (none, st3)
              else runBranches ctx next rest st3

/-- 一次进入搜索节点的结果：终局（解或剪枝/重复）或需继续分支。 -/
inductive SearchStep where
  /-- 已得到结果（`none` 表示剪枝 / 重复 / 预算耗尽）。 -/
  | done (result : Option (List Int)) (state : RowSearchState)
  /-- 命中冲突约束 `q`，需要在余额下分支。 -/
  | branch (q : Nat) (state : RowSearchState)

/-- 节点入口：预算检查、`seen` 去重、约束扫描与“全满足即返回增量”。 -/
def enterSearch (ctx : RowSearchCtx) (kRem : Nat) (st : RowSearchState) : SearchStep :=
  if st.nodes ≥ ctx.maxNodes then
    .done none { st with exhausted := true }
  else
    let st1 := { st with nodes := st.nodes + 1 }
    let key := canonicalChosen st1.chosen
    if seenContains st1.seen key then
      .done none st1
    else
      let st2 := { st1 with seen := key :: st1.seen }
      match scanNeeds ctx kRem st2 with
      | .pruned => .done none st2
      | .checked none =>
          let deltas := st2.chosen.foldl
            (fun ds (entry : Nat × Int) => ds.set entry.1 entry.2)
            (List.replicate ctx.old.length 0)
          .done (some deltas) st2
      | .checked (some q) =>
          if kRem = 0 then .done none st2
          else .branch q st2

/-- `search` 的递归模型：按剩余改动数 `kRem` 结构递归，返回找到的 `deltas`
（若有）与更新后的状态。 -/
def searchRow (ctx : RowSearchCtx) :
    Nat → RowSearchState → Option (List Int) × RowSearchState
  | 0, st =>
      match enterSearch ctx 0 st with
      | .done result st' => (result, st')
      | .branch _ st' => (none, st')
  | k + 1, st =>
      match enterSearch ctx (k + 1) st with
      | .done result st' => (result, st')
      | .branch q st' =>
          let branches := sortBranches
            (collectBranches (ctx.coeffs.getD q []) ctx.old st'.assigned)
          runBranches ctx (fun st'' => searchRow ctx k st'') branches st'

/-- 一次迭代深度扫描后的累积器。 -/
structure LimitAccum where
  /-- 是否已得出终局结果。 -/
  done : Bool
  /-- 终局结果。 -/
  outcome : RowSolveOutcome
  /-- 累计节点数。 -/
  nodes : Nat

/-- 在单个迭代深度 `limit` 下跑一次完整 `search`。 -/
def runLimit (ctx : RowSearchCtx)
    (oldW : List Trit) (oldB : Trit) (cols limit nodes : Nat) : LimitAccum :=
  let nVars := cols + 1
  let st0 : RowSearchState :=
    { assigned := List.replicate nVars none
      cur := List.replicate ctx.needs.length 0
      rem := initRemCounts ctx.coeffs ctx.old
      chosen := []
      seen := []
      nodes := nodes
      exhausted := false }
  let (found, st1) := searchRow ctx limit st0
  match found with
  | none =>
      if st1.exhausted then
        { done := true, outcome := .budgetExhausted st1.nodes, nodes := st1.nodes }
      else
        { done := false, outcome := .infeasible st1.nodes, nodes := st1.nodes }
  | some deltas =>
      let newWeights := (List.range cols).map fun j =>
        tritOfInt ((oldW.getD j .Unknown).toInt + deltas.getD j 0)
      let newBias := tritOfInt (oldB.toInt + deltas.getD cols 0)
      let changed := changedCount oldW newWeights oldB newBias
      { done := true
        outcome := .solved
          { newWeights := newWeights
            newBias := newBias
            changed := changed
            nodes := st1.nodes }
        nodes := st1.nodes }

/-- `solve_row` 的模型：逐迭代深度 `0..=min maxChanges (cols+1)` 运行 `search`，
共享节点预算；返回精确解 / 无解 / 预算耗尽。 -/
def solveRow (L : PlanLayer) (row : Nat) (constraints : List RowConstraint)
    (options : RowSolveOptions) : RowSolveOutcome :=
  let oldW := L.w.getD row []
  let oldB := L.b.getD row .Unknown
  let old := oldW.map Trit.toInt ++ [oldB.toInt]
  let clauses := solveRowClauses L row oldW oldB constraints
  let coeffs := clauses.map Prod.fst
  let needs := clauses.map Prod.snd
  if coeffs.isEmpty then
    .solved { newWeights := oldW, newBias := oldB, changed := 0, nodes := 0 }
  else
    let ctx : RowSearchCtx :=
      { coeffs := coeffs, needs := needs, old := old, maxNodes := options.maxNodes }
    let maxK := min options.maxChanges (L.cols + 1)
    let acc := (List.range (maxK + 1)).foldl (fun acc limit =>
      if acc.done then acc
      else runLimit ctx oldW oldB L.cols limit acc.nodes)
      { done := false, outcome := .infeasible 0, nodes := 0 }
    if acc.done then acc.outcome else .infeasible acc.nodes

/-- 空约束表直接返回零改动解（对应 Rust `coeffs.is_empty()` 分支）。 -/
theorem solveRow_no_constraints (L : PlanLayer) (row : Nat)
    (options : RowSolveOptions) :
    solveRow L row [] options =
      .solved
        { newWeights := L.w.getD row []
          newBias := L.b.getD row .Unknown
          changed := 0
          nodes := 0 } := by
  simp [solveRow, solveRowClauses]

end PlanRow
end WSP
end TritFormal