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
去重、分支排序与 `nodes` 计数），也不建模 `BudgetExhausted` 的具体节点数；搜索
器是不可信前端，`targetClauses_iff` 与 `maxGain_ge_gain` 给出它使用的约束与剪枝
判据的语义锚点，`decide` 向量负责结果对拍。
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

end PlanRow
end WSP
end TritFormal