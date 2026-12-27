/-
trit-formal / WSPNetRest.lean

`crates/trit-wspace/src/net/{access,shape,residual}.rs` 与 `Net::forward` 的模型：

- `biasF32` / `scales` / `restoreBiasF32`：对齐 `net/access.rs` 的只读访问与撤销写回
  （`restore_bias_f32` 不校验、直接覆盖 `bias_f32`）；
- `usizeMax` / `checkedAreaF`：对齐 `net/shape.rs::checked_area`（零维报 `EmptyLayer`，
  `rows * cols` 超过 64 位 `usize` 报溢出，否则返回面积）；
- `residualF` / `isResidualF` / `forwardLayersF` / `forwardF`：对齐
  `net/residual.rs` 的 `residual` / `is_residual` / `skip` 与 `Net::forward` 的残差
  跳连分支：`y = sign(act(x) + x)`，长度不等返回 `none`（对应 `Error::Shape`）。

边界：`checkedAreaF` 按 64 位 `usize` 建模（仓库 CI 与发布目标均为 64 位）；
`Net::forward` 的输入长度检查与残差跳连长度检查都塌缩成 `Option.none`，不区分
`Error` 的具体载荷。
-/

import TritFormal.WSPNetF32
import TritFormal.WSPSkip
import Init.RCases
import Init.Omega
import TritFormal.WSPNetLayers

-- @proof-triple positive: forwardF_single_resid_off
-- @proof-triple negative: forwardF_single_resid_shape_none
-- @proof-triple hardened: restoreBiasF32_biasF

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace NetRest

open NetF32
open SkipConn

/-- `Layer::bias_f32()` 的返回切片。 -/
def biasF32 (l : LayerF) : List Bits := l.biasF

/-- `Layer::scales()` 的返回切片。 -/
def layerScales (l : LayerF) : List Bits := l.scales

/-- `Layer::restore_bias_f32(values)`：直接覆盖 `bias_f32`，不动其余字段。 -/
def restoreBiasF32 (l : LayerF) (values : List Bits) : LayerF :=
  { l with biasF := values }

theorem restoreBiasF32_biasF (l : LayerF) (values : List Bits) :
    (restoreBiasF32 l values).biasF = values := rfl

theorem restoreBiasF32_trits (l : LayerF) (values : List Bits) :
    (restoreBiasF32 l values).trits = l.trits := rfl

/-- `Layer::residual()`：置位残差跳连标志。 -/
def residualF (l : LayerF) : LayerF := { l with resid := true }

/-- `Layer::is_residual()`。 -/
def isResidualF (l : LayerF) : Bool := l.resid

theorem residualF_isResidualF (l : LayerF) : isResidualF (residualF l) = true := rfl

/-! ## `net/shape.rs::checked_area` -/

/-- 64 位 `usize` 最大值。 -/
def usizeMax : Nat := 2 ^ 64 - 1

/-- `checked_area` 的三种结果。 -/
inductive AreaOutcome where
  | empty
  | overflow
  | ok (area : Nat)
  deriving DecidableEq

/-- `net/shape.rs::checked_area`：零维报空层，面积超过 `usizeMax` 报溢出。 -/
def checkedAreaF (rows cols : Nat) : AreaOutcome :=
  if rows == 0 || cols == 0 then .empty
  else if rows * cols > usizeMax then .overflow
  else .ok (rows * cols)

theorem checkedAreaF_empty_iff {rows cols : Nat} :
    checkedAreaF rows cols = .empty ↔ rows = 0 ∨ cols = 0 := by
  by_cases hr : rows = 0
  · have hb : (rows == 0 || cols == 0) = true := by simp [hr]
    simp [checkedAreaF, hr]
  · by_cases hc : cols = 0
    · have hb : (rows == 0 || cols == 0) = true := by simp [hc]
      simp [checkedAreaF, hc]
    · have hb : (rows == 0 || cols == 0) = false := by simp [hr, hc]
      have hbase : checkedAreaF rows cols =
          (if rows * cols > usizeMax then AreaOutcome.overflow else .ok (rows * cols)) := by
        simp [checkedAreaF, hb]
      constructor
      · intro h
        rw [hbase] at h
        split at h <;> cases h
      · intro h
        rcases h with rfl | rfl
        · exact False.elim (hr rfl)
        · exact False.elim (hc rfl)

theorem checkedAreaF_ok_iff {rows cols : Nat} {area : Nat} :
    checkedAreaF rows cols = .ok area ↔
      rows ≠ 0 ∧ cols ≠ 0 ∧ rows * cols ≤ usizeMax ∧ area = rows * cols := by
  by_cases hr : rows = 0
  · have hb : (rows == 0 || cols == 0) = true := by simp [hr]
    have heq : checkedAreaF rows cols = .empty := by simp [checkedAreaF, hb]
    constructor
    · intro h; rw [heq] at h; cases h
    · rintro ⟨hrow, _⟩; exact False.elim (hrow hr)
  · by_cases hc : cols = 0
    · have hb : (rows == 0 || cols == 0) = true := by simp [hc]
      have heq : checkedAreaF rows cols = .empty := by simp [checkedAreaF, hb]
      constructor
      · intro h; rw [heq] at h; cases h
      · rintro ⟨_, hcol, _⟩; exact False.elim (hcol hc)
    · have hb : (rows == 0 || cols == 0) = false := by simp [hr, hc]
      have hbase : checkedAreaF rows cols =
          (if rows * cols > usizeMax then AreaOutcome.overflow else .ok (rows * cols)) := by
        simp [checkedAreaF, hb]
      by_cases hgt : rows * cols > usizeMax
      · have heq : checkedAreaF rows cols = .overflow := by
          rw [hbase]; simp [hgt]
        have hle : ¬ rows * cols ≤ usizeMax := by omega
        constructor
        · intro h; rw [heq] at h; cases h
        · rintro ⟨_, _, hle', _⟩; exact False.elim (hle hle')
      · have hle : rows * cols ≤ usizeMax := Nat.le_of_not_gt hgt
        have heq : checkedAreaF rows cols = .ok (rows * cols) := by
          rw [hbase]; simp [hgt]
        constructor
        · intro h
          rw [heq] at h
          injection h with ha
          exact ⟨hr, hc, hle, ha.symm⟩
        · rintro ⟨_, _, _, rfl⟩
          exact heq

/-! ## 残差跳连与 `Net::forward` -/

/-- 逐层前向（含 `resid` 的 `skipChecked` 长度检查）；失败返回 `none`。 -/
def forwardLayersF : List LayerF → List Trit → Option (List Trit)
  | [], cur => some cur
  | l :: rest, cur =>
      let next := activateF l cur
      match (if l.resid then skipChecked next cur else some next) with
      | none => none
      | some out => forwardLayersF rest out

/-- `Net::forward`：首层输入长度必须是 `cols`；空网络返回 `none`。 -/
def forwardF (layers : List LayerF) (input : List Trit) : Option (List Trit) :=
  match layers with
  | [] => none
  | first :: _ =>
      if input.length == first.cols then forwardLayersF layers input else none

theorem forwardF_nil (input : List Trit) : forwardF [] input = none := rfl

theorem forwardF_bad_input (l : LayerF) (rest : List LayerF) (input : List Trit)
    (h : input.length ≠ l.cols) : forwardF (l :: rest) input = none := by
  simp [forwardF, h]

theorem forwardF_single_resid_off (l : LayerF) (input : List Trit)
    (h : input.length = l.cols) (hr : l.resid = false) :
    forwardF [l] input = some (activateF l input) := by
  simp [forwardF, forwardLayersF, h, hr]

theorem forwardF_single_resid_on (l : LayerF) (input : List Trit) (out : List Trit)
    (h : input.length = l.cols) (hr : l.resid = true)
    (hskip : skipChecked (activateF l input) input = some out) :
    forwardF [l] input = some out := by
  simp [forwardF, forwardLayersF, h, hr, hskip]

theorem forwardF_single_resid_shape_none (l : LayerF) (input : List Trit)
    (h : input.length = l.cols) (hr : l.resid = true) (hshape : l.rows ≠ l.cols) :
    forwardF [l] input = none := by
  have hlen : (activateF l input).length = l.rows := activateF_length l input
  have hne : ¬ (activateF l input).length = l.cols := by
    rw [hlen]; exact hshape
  simp [forwardF, forwardLayersF, h, hr, SkipConn.skipChecked, hne]

theorem forwardF_single_length (l : LayerF) (input : List Trit)
    (h : input.length = l.cols) {out : List Trit}
    (hout : forwardF [l] input = some out) :
    out.length = l.rows := by
  cases hr : l.resid
  · have hf := forwardF_single_resid_off l input h hr
    rw [hf] at hout
    injection hout with hout'
    subst hout'
    exact activateF_length l input
  · have hf : forwardF [l] input =
        (match SkipConn.skipChecked (activateF l input) input with
         | none => none
         | some y => some y) := by
      simp [forwardF, forwardLayersF, h, hr]
    rw [hf] at hout
    cases hsk : SkipConn.skipChecked (activateF l input) input with
    | none => rw [hsk] at hout; cases hout
    | some y =>
        rw [hsk] at hout
        simp only [Option.some.injEq] at hout
        subst hout
        rw [SkipConn.skipChecked_length hsk]
        exact activateF_length l input

end NetRest
end WSP
end TritFormal
