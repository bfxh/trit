/-
trit-formal / WSPPlanErrors.lean

`plan_edits_detailed` / `solve_row` / `verify_plan` 在进入搜索或布尔复核前会拒绝
形状错误：`oracle.check_arch` 检查网络输入/输出维，行求解器先查行号越界，再查
残差层方阵，再查约束输入宽度；`plan` 搜索在收集激活时对残差坏层报
`Shape { what := "residual" }`。本文件把这些错误分类成结构化 `PlanError`，给出
`checkArch` / `rowError` / `planGate` 的精确判定与顺序锚点。

`verify_plan` 的 `Patch::apply` 失败分支（包括越界编辑）已在 `WSPPlanVerify.verifyPlan`
里建模为 `applyPatch = none => false`；这里补一条门定理并说明 plan 生成的补丁只有
`SetTrit` / `SetBias`，没有 tile 校验的 `checked_add` / `checked_mul` 溢出路径。

边界：不建模 `Oracle::new` 的 `EmptyOracle` / `EmptySizes` 构造期错误（向量只从
合法 oracle 走入 `check_arch`）；不建模 `row_preactivation` 的 `i32` 溢出（行维度
规模远小于 `i32` 范围）。主定理 `[propext, Quot.sound]`，无 `Classical.choice`。
-/

-- @proof-triple positive: rowError_residual_before_constraint
-- @proof-triple negative: rowError_outOfBounds_ne_residual
-- @proof-triple hardened: planGate_of_checkArch


import TritFormal.WSPPlanVerify
import TritFormal.WSPPlanRow

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace PlanErrors

open Trit
open PlanVerify
open PlanRow

inductive PlanErrorKind where
  | inputDim
  | outputDim
  | emptyOracle
  | residual
  | rowOutOfBounds
  | constraintInput
  deriving DecidableEq, Repr

structure PlanError where
  kind : PlanErrorKind
  expected : Nat
  got : Nat
  deriving DecidableEq, Repr

/-- Rust `Net::input_dim`：首层列数；空层栈在 Lean 里记 0（Rust `Net::new` 拒绝空栈）。 -/
def netInputDim (net : PlanNet) : Nat :=
  match net.layers with
  | [] => 0
  | l :: _ => l.cols

/-- Rust `Net::output_dim`：末层行数。 -/
def lastRows : List PlanLayer → Nat
  | [] => 0
  | l :: rest =>
      match rest with
      | [] => l.rows
      | _ => lastRows rest

def netOutputDim (net : PlanNet) : Nat := lastRows net.layers

/-- Rust `Oracle::check_arch`：先输入维，后输出维。`samples` 取首样本维度，
    与合法 `Oracle` 的等长样本一致。 -/
def checkArch (net : PlanNet) (samples : List Sample) : Option PlanError :=
  match samples with
  | [] => some { kind := .emptyOracle, expected := 0, got := 0 }
  | s :: _ =>
      if netInputDim net ≠ s.input.length then
        some { kind := .inputDim, expected := s.input.length, got := netInputDim net }
      else if netOutputDim net ≠ s.output.length then
        some { kind := .outputDim, expected := s.output.length, got := netOutputDim net }
      else
        none

theorem checkArch_none_iff {net : PlanNet} {samples : List Sample} {s : Sample}
    {rest : List Sample} (h : samples = s :: rest) :
    checkArch net samples = none ↔
      netInputDim net = s.input.length ∧ netOutputDim net = s.output.length := by
  rw [h]
  unfold checkArch
  by_cases hin : netInputDim net = s.input.length
  · by_cases hout : netOutputDim net = s.output.length
    · simp [hin, hout]
    · simp [hin, hout]
  · simp [hin]

/-- 单行首个约束输入长度不匹配的读数。 -/
def firstBadConstraint (cols : Nat) : List RowConstraint → Option Nat
  | [] => none
  | c :: cs =>
      if c.input.length ≠ cols then some c.input.length else firstBadConstraint cols cs

/-- Rust `solve_row` 的错误门顺序：行号越界 → 残差层非方阵 → 约束输入宽度。 -/
def rowError (layer : PlanLayer) (row : Nat) (constraints : List RowConstraint) :
    Option PlanError :=
  if layer.rows ≤ row then
    some { kind := .rowOutOfBounds, expected := layer.rows, got := row }
  else if layer.resid && layer.rows ≠ layer.cols then
    some { kind := .residual, expected := layer.rows, got := layer.cols }
  else
    match firstBadConstraint layer.cols constraints with
    | some got => some { kind := .constraintInput, expected := layer.cols, got := got }
    | none => none

theorem rowError_outOfBounds_first {layer : PlanLayer} {row : Nat}
    {constraints : List RowConstraint} (hrow : layer.rows ≤ row) :
    rowError layer row constraints =
      some { kind := .rowOutOfBounds, expected := layer.rows, got := row } := by
  simp [rowError, hrow]

theorem rowError_outOfBounds_ne_residual {layer : PlanLayer} {row : Nat}
    {constraints : List RowConstraint} (hrow : layer.rows ≤ row) :
    rowError layer row constraints ≠
      some { kind := .residual, expected := layer.rows, got := layer.cols } := by
  rw [rowError_outOfBounds_first hrow]
  simp

theorem rowError_residual_before_constraint {layer : PlanLayer} {row : Nat}
    {constraints : List RowConstraint} (hrow : row < layer.rows)
    (hresid : layer.resid = true) (hsquare : layer.rows ≠ layer.cols) :
    rowError layer row constraints =
      some { kind := .residual, expected := layer.rows, got := layer.cols } := by
  simp [rowError, Nat.not_le.mpr hrow, hresid, hsquare]

/-- 搜索收集激活时遇到的第一个残差坏层。 -/
def firstResidualError : List PlanLayer → Option PlanError
  | [] => none
  | l :: ls =>
      if l.resid && l.rows ≠ l.cols then
        some { kind := .residual, expected := l.rows, got := l.cols }
      else firstResidualError ls

/-- `plan_edits_detailed` 在进入搜索前的错误门：`check_arch` 优先，其次残差坏层。 -/
def planGate (net : PlanNet) (samples : List Sample) : Option PlanError :=
  match checkArch net samples with
  | some e => some e
  | none => firstResidualError net.layers

theorem planGate_of_checkArch {net : PlanNet} {samples : List Sample} {e : PlanError}
    (h : checkArch net samples = some e) : planGate net samples = some e := by
  simp [planGate, h]

theorem planGate_residual {net : PlanNet} {samples : List Sample} {e : PlanError}
    (hcheck : checkArch net samples = none)
    (hresid : firstResidualError net.layers = some e) : planGate net samples = some e := by
  simp [planGate, hcheck, hresid]

/-- `verify_plan` 的补丁事务失败分支：`Patch::apply` 返回 `Err` 时复核直接为 false。 -/
theorem verifyPlan_false_of_applyPatch_none {net : PlanNet} {plan : Plan} {oracle : List Sample}
    (h : applyPatch net plan.patch = none) :
    verifyPlan net plan oracle = false := by
  simp [verifyPlan, h]

end PlanErrors
end WSP
end TritFormal