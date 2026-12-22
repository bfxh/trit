/-
trit-formal / Spec/BulkNotSpec.lean

**规格隔离层**：这里只放 `TriVec::not` 的纯定义与契约，不放任何 `theorem`、
`lemma`、`axiom`、`partial` 或证明脚本。`BulkNotRefines.lean` 负责证明堆布局
实现与这份标量语义规格之间的 refinement；规格文件由
`scripts/lean_proof_triple.py` 锁定，不能混入证明或绕过公理门。

规格口径：
- `notScalar` 是单个 lane 的三值取反（`TriVec::not` 与 `Algebra` 无关，
  K3 / Ł3 / B3 共用同一个 `Ternary.knot`）；
- `Canonical` 是堆布局进入 refinement 定理的良构前提；
- `NotRefines` 是端到端契约：输出等长、逐位等于标量取反、输出保持良构。
-/
import TritFormal.TriPlaneHeapNot
import TritFormal.TriPlaneAssign
import TritFormal.K3

namespace TritFormal
namespace BulkNotSpec

open TriPlane
open TriPlane.HeapVec

/-- 单个 lane 的 `not` 标量语义规格。 -/
def notScalar (x : Ternary) : Ternary := Ternary.knot x

/-- 堆布局进入端到端 refinement 契约的良构前提。 -/
def Canonical (h : HeapVec) : Prop :=
  h.WellFormed ∧ Packed.WellFormed h.toPacked

/-- `TriVec::not` 的端到端 refinement 契约（纯 Prop，不含证明）。 -/
structure NotRefines (input out : HeapVec) : Prop where
  /-- `not` 不改变向量长度。 -/
  output_len : out.len = input.len
  /-- 每个有效 lane 的输出等于标量语义规格。 -/
  pointwise : ∀ i, i < input.len → out.get i = notScalar (input.get i)
  /-- 输出仍满足堆布局 / `Packed` 良构。 -/
  canonical : Canonical out

end BulkNotSpec
end TritFormal