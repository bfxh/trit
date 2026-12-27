/-
trit-formal / Spec/BulkOrSpec.lean

**规格隔离层**：这里只放 `TriVec::or_assign` 的纯定义与契约，不放任何 `theorem`、
`lemma`、`axiom`、`partial` 或证明脚本。`BulkOrRefines.lean` 负责证明堆布局实现与
这份标量语义规格之间的 refinement；规格文件由 `scripts/lean_proof_triple.py`
锁定，不能混入证明或绕过公理门。

规格口径：
- `orScalar` 把 `Algebra` 分派写成逐位标量语义：Kleene / Lukasiewicz 用 K3 析取，
  Bochvar 用 B3 毒值析取；
- `Canonical` 是堆布局进入 refinement 定理的良构前提；
- `OrRefines` 是端到端契约：输入等长、输出等长、逐位等于标量规格、输出保持良构。
-/
import TritFormal.TriPlaneHeapAssignDispatch
import TritFormal.K3
import TritFormal.B3

namespace TritFormal
namespace BulkOrSpec

open TriPlane
open TriPlane.HeapVec

/-- 单个 lane 的 `or_assign` 标量语义规格。 -/
def orScalar (alg : Algebra) (x y : Ternary) : Ternary :=
  match alg with
  | .Bochvar => B3.bor x y
  | .Kleene => K3.kor x y
  | .Lukasiewicz => K3.kor x y

/-- 堆布局进入端到端 refinement 契约的良构前提。 -/
def Canonical (h : HeapVec) : Prop :=
  h.WellFormed ∧ Packed.WellFormed h.toPacked

/-- `TriVec::or_assign` 的端到端 refinement 契约（纯 Prop，不含证明）。 -/
structure OrRefines (a b out : HeapVec) (alg : Algebra) : Prop where
  /-- Rust `check_shape` 接收的输入等长条件。 -/
  input_len : a.len = b.len
  /-- `or_assign` 不改变向量长度。 -/
  output_len : out.len = a.len
  /-- 每个有效 lane 的输出等于标量语义规格。 -/
  pointwise : ∀ i, i < a.len → out.get i = orScalar alg (a.get i) (b.get i)
  /-- 输出仍满足堆布局 / `Packed` 良构。 -/
  canonical : Canonical out

end BulkOrSpec
end TritFormal