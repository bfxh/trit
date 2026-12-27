/-
trit-formal / Spec/BulkQuerySpec.lean

**规格隔离层**：这里只放 `TriVec` 查询/相等接口的纯定义与契约，不放任何
`theorem`、`lemma`、`axiom`、`partial` 或证明脚本。`BulkQueryRefines.lean`
负责证明 `to_bools` / `count_unknowns` / `PartialEq` 的堆布局模型满足这份
隔离规格；规格文件由 `scripts/lean_proof_triple.py` 锁定，不能混入证明或
绕过公理门。

规格口径：
- `Canonical` 汇总三个前提：堆布局字数正确、两条平面互不重叠、`len` 之后
  尾部清零。对应 Rust 构造 / 写入后规范化为 `TriVec` 的不变式；其中
  `TailZero` 把 Rust `is_binary` / `count_unknowns` 对整字的检查与有效位
  语义接起来。
- `ToBoolsRefines`：`to_bools` 返回 `some` 当且仅当有效位中没有 `Unknown`；
  返回列表长度等于向量长度，逐位等于 `get(i) == True`。
- `CountUnknownsRefines`：`count_unknowns` 等于有效位中未知平面为真的个数。
- `EqRefines`：`PartialEq` 为真当且仅当长度相同且每个有效位的三值相同，
  与内部是否分配全零 `unknowns` 平面无关。
-/
import TritFormal.TriPlaneHeapCount
import TritFormal.TriPlaneAssign

namespace TritFormal
namespace BulkQuerySpec

open TriPlane
open TriPlane.HeapVec

/-- 堆布局进入查询/相等 refinement 契约的规范化前提。 -/
def Canonical (h : HeapVec) : Prop :=
  h.WellFormed ∧ Packed.WellFormed h.toPacked ∧ h.TailZero

/-- 有效位中没有 `Unknown`。 -/
def IsBinary (h : HeapVec) : Prop :=
  ∀ i, i < h.len → h.get i ≠ .Unknown

/-- `TriVec::to_bools` 的端到端 refinement 契约（纯 Prop，不含证明）。 -/
structure ToBoolsRefines (input : HeapVec) (out : Option (List Bool)) : Prop where
  /-- 返回 `some` 恰好等价于有效位全为二值。 -/
  some_iff_binary : out.isSome ↔ IsBinary input
  /-- 返回的列表长度等于向量长度。 -/
  output_len : ∀ bs, out = some bs → bs.length = input.len
  /-- 返回列表的每个有效位等于 `get(i) == True`。 -/
  pointwise : ∀ bs, out = some bs → ∀ i, i < input.len →
    bs.getD i false = (input.get i == .True)

/-- `TriVec::count_unknowns` 的端到端 refinement 契约。 -/
def CountUnknownsRefines (input : HeapVec) (count : Nat) : Prop :=
  count = (List.range input.len).countP input.unknownBit

/-- 按值的相等语义：长度相同且每个有效位三值相同。 -/
def SameValue (a b : HeapVec) : Prop :=
  a.len = b.len ∧ ∀ i, i < a.len → a.get i = b.get i

/-- `TriVec` 的 `PartialEq` 端到端 refinement 契约。 -/
def EqRefines (a b : HeapVec) (same : Bool) : Prop :=
  same = true ↔ SameValue a b

end BulkQuerySpec
end TritFormal