/-
trit-formal / TriPlaneShape.lean

**形状检查层**：对应 `crates/trit-core/src/bulk.rs` 的
`TriVec::check_shape` / `and_assign` / `or_assign` 前置长度检查。

Rust 的 `and_assign` / `or_assign` 在进入位运算前先 `check_shape`：
`self.len == other.len` 才继续，否则返回 `ShapeError { left, right }`。
Lean 用 `Except ShapeError Packed` 表示四个入口；成功分支直接复用已证的
`andK` / `orK` / `andB` / `orB`，错误分支携带左右长度。

边界：不建模 `&mut self` 的原地写回与 `ShapeError` 的 `Display` / `Error`
trait；只覆盖 `check_shape` 的判定与四个入口的 ok/error 分支。
-/

import TritFormal.TriPlane

namespace TriPlane

/-- 对应 `bulk.rs::ShapeError`：左右长度不匹配。 -/
structure ShapeError where
  /-- 左操作数长度。 -/
  left : Nat
  /-- 右操作数长度。 -/
  right : Nat
deriving DecidableEq, Repr

/-- 对应 `TriVec::check_shape`：长度相等返回 `ok`，否则返回带左右长度的错误。 -/
def checkShape (a b : Packed) : Except ShapeError Unit :=
  if a.len = b.len then .ok () else .error ⟨a.len, b.len⟩

/-- 长度相等时 `check_shape` 成功。 -/
theorem checkShape_ok (a b : Packed) (h : a.len = b.len) :
    checkShape a b = .ok () := by
  simp [checkShape, h]

/-- 长度不等时 `check_shape` 返回 `ShapeError`。 -/
theorem checkShape_error (a b : Packed) (h : a.len ≠ b.len) :
    checkShape a b = .error ⟨a.len, b.len⟩ := by
  simp [checkShape, h]

namespace Packed

/-! ## `and_assign` -/

/-- 对应 `and_assign @ Kleene|Lukasiewicz`：先查形状，再走 `andK`。 -/
def andAssignK (a b : Packed) : Except ShapeError Packed :=
  if h : a.len = b.len then .ok (andK a b h) else .error ⟨a.len, b.len⟩

/-- 长度相等时走成功分支。 -/
theorem andAssignK_ok (a b : Packed) (h : a.len = b.len) :
    andAssignK a b = .ok (andK a b h) := by
  simp [andAssignK, h]

/-- 长度不等时返回 `ShapeError`。 -/
theorem andAssignK_error (a b : Packed) (h : a.len ≠ b.len) :
    andAssignK a b = .error ⟨a.len, b.len⟩ := by
  simp [andAssignK, h]

/-- `and_assign @ Kleene` 的成功判定恰好是长度相等。 -/
theorem andAssignK_isOk (a b : Packed) :
    (andAssignK a b).isOk = decide (a.len = b.len) := by
  by_cases h : a.len = b.len <;> simp [andAssignK, h, Except.isOk, Except.toBool]

/-- 对应 `and_assign @ Bochvar`：先查形状，再走 `andB`。 -/
def andAssignB (a b : Packed) : Except ShapeError Packed :=
  if h : a.len = b.len then .ok (andB a b h) else .error ⟨a.len, b.len⟩

/-- 长度相等时走成功分支。 -/
theorem andAssignB_ok (a b : Packed) (h : a.len = b.len) :
    andAssignB a b = .ok (andB a b h) := by
  simp [andAssignB, h]

/-- 长度不等时返回 `ShapeError`。 -/
theorem andAssignB_error (a b : Packed) (h : a.len ≠ b.len) :
    andAssignB a b = .error ⟨a.len, b.len⟩ := by
  simp [andAssignB, h]

/-- `and_assign @ Bochvar` 的成功判定恰好是长度相等。 -/
theorem andAssignB_isOk (a b : Packed) :
    (andAssignB a b).isOk = decide (a.len = b.len) := by
  by_cases h : a.len = b.len <;> simp [andAssignB, h, Except.isOk, Except.toBool]

/-! ## `or_assign` -/

/-- 对应 `or_assign @ Kleene|Lukasiewicz`：先查形状，再走 `orK`。 -/
def orAssignK (a b : Packed) : Except ShapeError Packed :=
  if h : a.len = b.len then .ok (orK a b h) else .error ⟨a.len, b.len⟩

/-- 长度相等时走成功分支。 -/
theorem orAssignK_ok (a b : Packed) (h : a.len = b.len) :
    orAssignK a b = .ok (orK a b h) := by
  simp [orAssignK, h]

/-- 长度不等时返回 `ShapeError`。 -/
theorem orAssignK_error (a b : Packed) (h : a.len ≠ b.len) :
    orAssignK a b = .error ⟨a.len, b.len⟩ := by
  simp [orAssignK, h]

/-- `or_assign @ Kleene` 的成功判定恰好是长度相等。 -/
theorem orAssignK_isOk (a b : Packed) :
    (orAssignK a b).isOk = decide (a.len = b.len) := by
  by_cases h : a.len = b.len <;> simp [orAssignK, h, Except.isOk, Except.toBool]

/-- 对应 `or_assign @ Bochvar`：先查形状，再走 `orB`。 -/
def orAssignB (a b : Packed) : Except ShapeError Packed :=
  if h : a.len = b.len then .ok (orB a b h) else .error ⟨a.len, b.len⟩

/-- 长度相等时走成功分支。 -/
theorem orAssignB_ok (a b : Packed) (h : a.len = b.len) :
    orAssignB a b = .ok (orB a b h) := by
  simp [orAssignB, h]

/-- 长度不等时返回 `ShapeError`。 -/
theorem orAssignB_error (a b : Packed) (h : a.len ≠ b.len) :
    orAssignB a b = .error ⟨a.len, b.len⟩ := by
  simp [orAssignB, h]

/-- `or_assign @ Bochvar` 的成功判定恰好是长度相等。 -/
theorem orAssignB_isOk (a b : Packed) :
    (orAssignB a b).isOk = decide (a.len = b.len) := by
  by_cases h : a.len = b.len <;> simp [orAssignB, h, Except.isOk, Except.toBool]

/-! ## 示例 -/

/-- 等长向量 `and_assign` 成功。 -/
example : (andAssignK (constant 2 .True) (constant 2 .True)).isOk = true := by
  native_decide

/-- 不等长向量 `and_assign` 返回形状错误。 -/
example : (andAssignK (constant 2 .True) (constant 3 .True)).isOk = false := by
  native_decide

/-- 等长向量 `or_assign @ Bochvar` 成功。 -/
example : (orAssignB (constant 2 .Unknown) (constant 2 .True)).isOk = true := by
  native_decide

end Packed
end TriPlane

-- @proof-triple positive: andAssignK_ok
-- @proof-triple negative: orAssignK_error
-- @proof-triple hardened: checkShape_ok
