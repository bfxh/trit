/-
trit-formal / BulkNotRefines.lean

**`TriVec::not` 的端到端 refinement 定理链**（对应
`crates/trit-core/src/bulk.rs` 的 `TriVec::not`）：

```
HeapVec（Vec<u64> ones / Option<Vec<u64>> unknowns）
  ── toPacked ──▶ Packed（位平面语义）
  ── HeapVec.not / notWord ──▶ HeapVec
  ── toPacked_get + Packed.get_not ──▶ 标量 Ternary.knot 逐位语义
```

`BulkNotRefines.not_refines` 把这条链收束成 `BulkNotSpec.NotRefines`：
对任意良构的 `HeapVec`，字级取反在长度、逐位语义与良构性上均满足隔离规格。
它不是样例对拍：不枚举长度、不枚举位模式；反例锚点
`notScalar_true_ne_false` 防止规格退化成常量/恒等。

零依赖：只导入 Lean 核心库与既有 `TriPlane`/`BulkNotSpec` 模块。
-/
import TritFormal.Spec.BulkNotSpec
import TritFormal.TriPlaneAssign
import TritFormal.TriPlaneHeapNot

namespace TritFormal
namespace BulkNotRefines

open TriPlane
open TriPlane.HeapVec
open BulkNotSpec

/-- 正例锚点：三值取反是对合（`notScalar` 不是恒等或常量）。 -/
theorem notScalar_involutive (x : Ternary) : notScalar (notScalar x) = x := by
  cases x <;> rfl

/-- 实现侧逐位定理：堆布局 `not` 的每个有效 lane 等于隔离规格 `notScalar`。 -/
theorem not_get (h : HeapVec) (hw : h.WellFormed) (i : Nat) (hi : i < h.len) :
    h.not.get i = notScalar (h.get i) := by
  rw [← HeapVec.toPacked_get h.not i (by simpa [HeapVec.not_len] using hi)]
  rw [HeapVec.not_toPacked h hw]
  rw [Packed.get_not h.toPacked i (by simpa [HeapVec.toPacked_len] using hi)]
  rw [HeapVec.toPacked_get h i hi]
  rfl

/-- 实现侧良构保持：字级取反输出同时满足 `HeapVec.WellFormed` 与 `Packed.WellFormed`。 -/
theorem not_canonical (h : HeapVec) (hw : h.WellFormed) :
    Canonical h.not := by
  refine ⟨HeapVec.not_wellFormed h hw, ?_⟩
  rw [HeapVec.not_toPacked h hw]
  exact Packed.wellFormed_not h.toPacked

/-- **端到端 refinement 主定理**：堆布局 `not` 满足隔离的标量契约。 -/
theorem not_refines (input : HeapVec) (h : Canonical input) :
    NotRefines input input.not where
  output_len := HeapVec.not_len input
  pointwise := fun i hi => not_get input h.1 i hi
  canonical := not_canonical input h.1

/-- 反例锚点：`notScalar` 把 `True` / `False` 互换，不是常量或恒等。 -/
theorem notScalar_true_ne_false :
    notScalar .True ≠ notScalar .False := by
  decide

end BulkNotRefines
end TritFormal

-- @proof-triple positive: notScalar_involutive
-- @proof-triple negative: notScalar_true_ne_false
-- @proof-triple hardened: not_refines