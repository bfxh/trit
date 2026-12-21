/-
trit-formal / TriPlaneSet.lean

**`try_set` 的纯函数模型**：对应 `crates/trit-core/src/bulk.rs::TriVec::try_set`
的已定位写入与 unknown 平面规范化。

Rust 的 `try_set` 在写入后检查 `unknowns` 是否全零；最后一个 `Unknown`
被清掉时把 `unknowns` 折回 `None`。`TriPlane.Packed` 始终保留两条平面，
因此这里用 `isBinary`（`∀ i, unknowns i = false`）表示“等价于 None 的
规范化状态”，并证明：

- 写入本位的读出等于新值；
- 其他位不变；
- 写 `Unknown` 会置未知平面、清真平面；
- 写已知值会清未知平面；
- 若其他位本来就没有 `Unknown`，写已知值后整向量 `isBinary`（对应
  `cleared_last_unknown` 后 `unknowns = None`）。

边界：不建模 `try_set` 的越界错误返回（本文件用 `hi : i < v.len` 前提），
也不建模 `Vec<u64>` 的分字写入与 `Option<Vec<u64>>` 的堆分配本身。
-/

import TritFormal.TriPlane
import Init.Omega

namespace TriPlane
namespace Packed

/-- 纯函数写入：有效位 `i` 改成 `x`，其余位保持。 -/
def set (v : Packed) (i : Nat) (hi : i < v.len) (x : Ternary) : Packed where
  len := v.len
  ones := fun j => if j = i then laneOnes x else v.ones j
  unknowns := fun j => if j = i then laneUnknowns x else v.unknowns j
  ones_padded := by
    intro j hj
    have hne : j ≠ i := by
      intro h
      subst j
      omega
    simpa [hne] using v.ones_padded j hj
  unknowns_padded := by
    intro j hj
    have hne : j ≠ i := by
      intro h
      subst j
      omega
    simpa [hne] using v.unknowns_padded j hj

/-- 写入不改变长度。 -/
@[simp]
theorem set_len (v : Packed) (i : Nat) (hi : i < v.len) (x : Ternary) :
    (set v i hi x).len = v.len := rfl

/-- 写在有效位 `i` 上，读出就是新值。 -/
theorem get_set_self (v : Packed) (i : Nat) (hi : i < v.len) (x : Ternary) :
    (set v i hi x).get i = x := by
  cases x <;> simp [set, get, laneOnes, laneUnknowns]

/-- 写 `i` 不影响其他有效位 `j`。 -/
theorem get_set_other (v : Packed) (i j : Nat) (hi : i < v.len) (x : Ternary)
    (hne : j ≠ i) : (set v i hi x).get j = v.get j := by
  simp [set, get, hne]

/-- 写 `Unknown`：未知平面该位为 1。 -/
theorem set_unknown_unknowns (v : Packed) (i : Nat) (hi : i < v.len) :
    (set v i hi .Unknown).unknowns i = true := by
  simp [set, laneUnknowns]

/-- 写 `Unknown`：真平面该位必须清掉，避免非法的 `(1,1)`。 -/
theorem set_unknown_ones (v : Packed) (i : Nat) (hi : i < v.len) :
    (set v i hi .Unknown).ones i = false := by
  simp [set, laneOnes]

/-- 写已知值：未知平面该位清掉。 -/
theorem set_known_unknowns (v : Packed) (i : Nat) (hi : i < v.len) (x : Ternary)
    (hx : x ≠ .Unknown) : (set v i hi x).unknowns i = false := by
  cases x <;> simp [set, laneUnknowns] at *

/-- “整向量没有 `Unknown`”：对应 Rust `unknowns = None` 的规范化状态。 -/
def isBinary (v : Packed) : Prop :=
  ∀ i, v.unknowns i = false

/-- 若其他位本来就没有 `Unknown`，写已知值后整向量归一为二值。
这对应 `try_set` 的 `cleared_last_unknown` 后把 `unknowns` 折回 `None`。 -/
theorem set_known_isBinary (v : Packed) (i : Nat) (hi : i < v.len)
    (x : Ternary) (hx : x ≠ .Unknown)
    (hother : ∀ j, j ≠ i → v.unknowns j = false) :
    isBinary (set v i hi x) := by
  intro j
  by_cases h : j = i
  · subst j
    cases x <;> simp [set, laneUnknowns] at *
  · simp [set, h, hother j h]

/-- 写 `Unknown` 后整向量一定不是二值。 -/
theorem set_unknown_not_isBinary (v : Packed) (i : Nat) (hi : i < v.len) :
    ¬ isBinary (set v i hi .Unknown) := by
  intro h
  have hfalse : (set v i hi .Unknown).unknowns i = false := h i
  simp [set, laneUnknowns] at hfalse

/-! ## 示例 -/

/-- 64 lane 二值向量写 `Unknown` 后，该位是 `Unknown`。 -/
example : (set (constant 64 .False) 63 (by decide) .Unknown).get 63 = .Unknown := by
  simp [get_set_self]

/-- 把唯一的 `Unknown` 写回 `False`，整向量归一为二值。 -/
example :
    isBinary (set (set (constant 64 .False) 0 (by decide) .Unknown) 0 (by decide) .False) := by
  apply set_known_isBinary
  · decide
  · intro j hj
    simp [set, constant, laneUnknowns, hj]

end Packed
end TriPlane

-- @proof-triple positive: get_set_self
-- @proof-triple negative: set_unknown_not_isBinary
-- @proof-triple hardened: set_len
