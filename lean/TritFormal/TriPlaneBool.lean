/-
trit-formal / TriPlaneBool.lean

**二值解包层**：对应 `crates/trit-core/src/bulk.rs` 的
`TriVec::is_binary` / `TriVec::to_bools`。

Rust 的 `is_binary` 先看 `unknowns` 是否为 `None`，再逐字检查全零；
`to_bools` 仅在二值时按 `len` 逐位取 `get(i).is_true()`，否则返回 `None`。
Lean 的 `Packed.isBinary` 是 `∀ i, unknowns i = false`，在 `Nat → Bool`
平面上不可直接判定；本文件先用有限 `range len` 定义可计算版本 `isBinaryB`：

- `isBinaryB v = (List.range v.len).all (fun i => !v.unknowns i)`；
- `isBinaryB_iff`：`isBinaryB v = true ↔ isBinary v`（尾部 padding 补齐）；
- `boolList v`：按 `len` 逐位取 `get i == .True`；
- `toBools v`：二值返回 `some (boolList v)`，否则 `none`。

已证长度、逐位读出与 `isSome` 等价。边界：仍用 `List Bool` 抽象
`Vec<bool>`，不建模堆分配；`is_binary` 只看 `len` 个有效位，等价于 Rust
对规范化 `words` 的逐字全零检查（padding 已由 `Packed` 不变式保证）。
-/

import TritFormal.TriPlaneSet

namespace TriPlane
namespace Packed

/-- 可计算的二值判定：只扫 `len` 个有效位。 -/
def isBinaryB (v : Packed) : Bool :=
  (List.range v.len).all (fun i => !v.unknowns i)

/-- `isBinaryB` 与命题版 `isBinary` 等价；`len` 之后由 padding 补齐。 -/
theorem isBinaryB_iff (v : Packed) : isBinaryB v = true ↔ isBinary v := by
  rw [isBinaryB, List.all_eq_true]
  constructor
  · intro h i
    by_cases hi : i < v.len
    · have hb := h i (by simpa [List.mem_range] using hi)
      simpa using hb
    · exact v.unknowns_padded i (Nat.le_of_not_lt hi)
  · intro h i hi
    simpa using h i

/-- 二值解包结果：按 `len` 逐位取 `get i == .True`。 -/
def boolList (v : Packed) : List Bool :=
  List.ofFn (fun i : Fin v.len => v.get i.val == .True)

/-- 对应 `TriVec::to_bools`：二值返回 `some`，含 `Unknown` 返回 `none`。 -/
def toBools (v : Packed) : Option (List Bool) :=
  if isBinaryB v then some (boolList v) else none

/-! ## 基本分支 -/

/-- 可计算判定为假时，`toBools` 返回 `none`。 -/
theorem toBools_none (v : Packed) (h : isBinaryB v = false) :
    toBools v = none := by
  simp [toBools, h]

/-- 可计算判定为真时，`toBools` 返回 `boolList`。 -/
theorem toBools_some (v : Packed) (h : isBinaryB v = true) :
    toBools v = some (boolList v) := by
  simp [toBools, h]

/-- `to_bools` 的结果长度等于向量长度。 -/
theorem toBools_length (v : Packed) (h : isBinaryB v = true) :
    (toBools v).map List.length = some v.len := by
  simp [toBools_some v h, boolList, List.length_ofFn]

/-! ## 逐位读出 -/

/-- 第 `i` 个 bool 的 `getElem?` 形式。 -/
theorem boolList_getElem? (v : Packed) (i : Nat) (hi : i < v.len) :
    (boolList v)[i]? = some (v.get i == .True) := by
  simp [boolList, hi]

/-- 第 `i` 个 bool 的 `getD` 形式。 -/
theorem boolList_getD (v : Packed) (i : Nat) (hi : i < v.len) :
    (boolList v).getD i false = (v.get i == .True) := by
  rw [List.getD_eq_getElem?_getD]
  simp [boolList_getElem? v i hi]

/-- `to_bools` 的第 `i` 位就是 `get i == .True`。 -/
theorem toBools_getD (v : Packed) (h : isBinaryB v = true)
    (i : Nat) (hi : i < v.len) :
    (toBools v).map (fun bs => bs.getD i false) = some (v.get i == .True) := by
  rw [toBools, ite_eq_left h]
  simp [Option.map, List.getD_eq_getElem?_getD, boolList_getElem? v i hi]

/-- `toBools` 有值恰好等价于向量二值。 -/
theorem toBools_isSome_iff (v : Packed) :
    (toBools v).isSome ↔ isBinary v := by
  by_cases h : isBinaryB v = true
  · have ht := toBools_some v h
    have hb : isBinary v := (isBinaryB_iff v).mp h
    simp [ht, hb]
  · have hf : isBinaryB v = false := by simpa using h
    have hn := toBools_none v hf
    have hnb : ¬ isBinary v := by
      intro hb
      have ht : isBinaryB v = true := (isBinaryB_iff v).mpr hb
      rw [hf] at ht
      contradiction
    simp [hn, hnb]

/-! ## 示例 -/

/-- 3 位全真向量解包为长度 3。 -/
example : (toBools (Packed.constant 3 .True)).map List.length = some 3 := by
  native_decide

/-- 含 `Unknown` 的向量解包为 `none`。 -/
example : (toBools (Packed.constant 3 .Unknown)).map List.length = none := by
  native_decide

end Packed
end TriPlane
