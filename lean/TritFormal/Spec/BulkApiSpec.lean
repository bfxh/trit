/-
trit-formal / Spec/BulkApiSpec.lean

**规格隔离层**：这里只放 `TriVec` 构造、单点读写与字视图的纯契约，不放任何
`theorem`、`lemma`、`axiom`、`partial` 或证明脚本。
`BulkApiRefines.lean` 负责把 `TriPlaneBinary` / `TriPlaneBool` /
`TriPlaneAccess` / `TriPlaneSet` 的模型定理收束到这里的契约。

规格口径：
- `FromBinaryRefines`：`try_from_binary` 在字数不足时给出 `PlaneTooSmall`；
  成功时长度等于 `len`、逐位读出等于源位平面、尾部 padding 恒为 `False`。
- `FromBoolsRefines` / `FromTernaryRefines`：`from_bools` / `from_ternary`
  保留长度与逐位值；三值构造仅在输入无 `Unknown` 时归一为二值并可解包。
- `TryGetRefines` / `TrySetRefines` / `TryWordRefines`：越界错误分支精确，
  成功分支的读出、写后读、frame 与 lane lifting 与模型一致。
-/
import TritFormal.TriPlaneBinary
import TritFormal.TriPlaneAccess
import TritFormal.TriPlaneBool
import TritFormal.TriPlaneSet

namespace TritFormal
namespace BulkApiSpec

open TriPlane

/-- `TriVec::try_from_binary` 的契约：错误分支精确，成功分支保持长度、逐位值与尾部清零。 -/
structure FromBinaryRefines (ws : List Word) (len : Nat)
    (res : Except TriVecError Packed) : Prop where
  /-- 成功当且仅当输入字数足够。 -/
  ok_iff : (∃ v, res = .ok v) ↔ wordCount len ≤ ws.length
  /-- 字数不足时返回精确的 `PlaneTooSmall` 负载。 -/
  error_of_short : ws.length < wordCount len →
    res = .error (.planeTooSmall len (wordCount len) ws.length)
  /-- 成功时逻辑长度等于声明长度。 -/
  len_eq : ∀ v, res = .ok v → v.len = len
  /-- 成功时每个有效位等于源字平面的对应位。 -/
  pointwise : ∀ v, res = .ok v → ∀ i, i < len →
    v.get i = (if bitAt ws i then .True else .False)
  /-- 成功时 `len` 之后的尾部读出恒为 `False`。 -/
  tail_zero : ∀ v, res = .ok v → ∀ i, len ≤ i → v.get i = .False

/-- `TriVec::from_bools` 的契约：长度、逐位值、二值性、尾部清零与解包往返。 -/
structure FromBoolsRefines (bits : List Bool) (v : Packed) : Prop where
  len_eq : v.len = bits.length
  pointwise : ∀ i, i < bits.length →
    v.get i = (if bits.getD i false then .True else .False)
  tail_zero : ∀ i, bits.length ≤ i → v.get i = .False
  is_binary : v.isBinary
  roundtrip : v.toBools = some bits

/-- `TriVec::from_ternary` 的契约：长度、逐位值、二值判定与解包行为。 -/
structure FromTernaryRefines (values : List Ternary) (v : Packed) : Prop where
  len_eq : v.len = values.length
  pointwise : ∀ i, i < values.length → v.get i = values.getD i .False
  tail_zero : ∀ i, values.length ≤ i → v.get i = .False
  is_binary : (∀ t ∈ values, t ≠ .Unknown) → v.isBinary
  to_bools : (∀ t ∈ values, t ≠ .Unknown) →
    v.toBools = some (values.map (fun t => t == .True))

/-- `TriVec::try_get` 的契约：越界错误精确，成功时读出模型值。 -/
structure TryGetRefines (v : Packed) (i : Nat)
    (res : Except TriVecError Ternary) : Prop where
  ok_iff : (∃ x, res = .ok x) ↔ i < v.len
  ok_value : ∀ x, res = .ok x → x = v.get i
  out_of_range : v.len ≤ i → res = .error (.indexOutOfRange i v.len)

/-- `TriVec::try_set` 的契约：越界错误精确，成功时写后读、frame 与长度保持。 -/
structure TrySetRefines (v : Packed) (i : Nat) (x : Ternary)
    (res : Except TriVecError Packed) : Prop where
  ok_iff : (∃ v', res = .ok v') ↔ i < v.len
  ok_eq : ∀ v', res = .ok v' → ∃ h : i < v.len, v' = Packed.set v i h x
  len_eq : ∀ v', res = .ok v' → v'.len = v.len
  get_self : ∀ v', res = .ok v' → v'.get i = x
  get_other : ∀ v', res = .ok v' → ∀ j, j ≠ i → v'.get j = v.get j
  out_of_range : v.len ≤ i → res = .error (.indexOutOfRange i v.len)

/-- `TriVec::try_word` 的契约：越界错误精确，成功时 lane 读出等于全局位读出。 -/
structure TryWordRefines (v : Packed) (w : Nat)
    (res : Except TriVecError WordSlice) : Prop where
  ok_iff : (∃ s, res = .ok s) ↔ w < wordCount v.len
  lane_eq : ∀ s j, res = .ok s →
    TriBit.TriBit.get (WordSlice.lane s j) = v.get (w * 64 + j.val)
  out_of_range : wordCount v.len ≤ w →
    res = .error (.wordOutOfRange w (wordCount v.len))

end BulkApiSpec
end TritFormal