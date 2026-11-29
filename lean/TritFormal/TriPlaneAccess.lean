/-
trit-formal / TriPlaneAccess.lean

**`TriVec` 访问错误层**：对应 `crates/trit-core/src/bulk.rs` 的
`try_get` / `try_set` / `try_word`。

`TriPlaneSet` 的 `Packed.set` 只接受已定位的 `hi : i < v.len`；
`TriPlaneBinary` 的 `tryFromBinary` 只覆盖构造时的 `PlaneTooSmall`。
本文件补上访问边界：

- `tryGet`：`i < len` 返回 `ok (get i)`，否则 `IndexOutOfRange`；
- `trySet`：`i < len` 返回 `ok (set ...)`，否则 `IndexOutOfRange`；
- `tryWord`：`w < ceil(len/64)` 返回该字的 `WordSlice`，否则 `WordOutOfRange`；
- `wordAt_get`：字的第 `j` 个 lane 与 `Packed.get (w*64 + j)` 同值。

边界：仍用 `Nat → Bool` 平面抽象 `Vec<u64>`，不建模堆布局、`u64` 移位本身；
`words` 取 `wordCount len`，对应 Rust 构造后 `ones.len() = ceil(len/64)` 的
规范化状态。
-/

import TritFormal.TriPlaneBinary

namespace TriPlane

/-- 一个 64 lane 字的逐 lane 视图；对应 `TriBit { ones, unknowns }`。 -/
structure WordSlice where
  /-- 真平面。 -/
  ones : Fin 64 → Bool
  /-- 未知平面。 -/
  unknowns : Fin 64 → Bool

/-- 取第 `w` 个字的逐 lane 视图；`h` 保证字数足够。 -/
def wordAt (v : Packed) (w : Nat) (_h : w < wordCount v.len) : WordSlice where
  ones := fun j => v.ones (w * 64 + j.val)
  unknowns := fun j => v.unknowns (w * 64 + j.val)

/-- 取第 `i` 个三值；越界返回 `IndexOutOfRange`。 -/
def tryGet (v : Packed) (i : Nat) : Except TriVecError Ternary :=
  if i < v.len then
    .ok (v.get i)
  else
    .error (.indexOutOfRange i v.len)

/-- 写第 `i` 个三值；越界返回 `IndexOutOfRange`。 -/
def trySet (v : Packed) (i : Nat) (x : Ternary) : Except TriVecError Packed :=
  if h : i < v.len then
    .ok (Packed.set v i h x)
  else
    .error (.indexOutOfRange i v.len)

/-- 取第 `w` 个字；越界返回 `WordOutOfRange`。 -/
def tryWord (v : Packed) (w : Nat) : Except TriVecError WordSlice :=
  if h : w < wordCount v.len then
    .ok (wordAt v w h)
  else
    .error (.wordOutOfRange w (wordCount v.len))

/-! ## `tryGet` -/

/-- 已定位读取成功。 -/
theorem tryGet_ok (v : Packed) (i : Nat) (hi : i < v.len) :
    tryGet v i = .ok (v.get i) := by
  simp [tryGet, hi]

/-- 越界读取返回 `IndexOutOfRange`。 -/
theorem tryGet_out_of_range (v : Packed) (i : Nat) (hi : v.len ≤ i) :
    tryGet v i = .error (.indexOutOfRange i v.len) := by
  have hnot : ¬ i < v.len := Nat.not_lt_of_ge hi
  simp [tryGet, hnot]

/-! ## `trySet` -/

/-- 已定位写入成功。 -/
theorem trySet_ok (v : Packed) (i : Nat) (x : Ternary) (hi : i < v.len) :
    trySet v i x = .ok (Packed.set v i hi x) := by
  simp [trySet, hi]

/-- 越界写入返回 `IndexOutOfRange`。 -/
theorem trySet_out_of_range (v : Packed) (i : Nat) (x : Ternary)
    (hi : v.len ≤ i) :
    trySet v i x = .error (.indexOutOfRange i v.len) := by
  have hnot : ¬ i < v.len := Nat.not_lt_of_ge hi
  simp [trySet, hnot]

/-! ## `tryWord` -/

/-- 已定位取字成功。 -/
theorem tryWord_ok (v : Packed) (w : Nat) (h : w < wordCount v.len) :
    tryWord v w = .ok (wordAt v w h) := by
  simp [tryWord, h]

/-- 越界取字返回 `WordOutOfRange`。 -/
theorem tryWord_out_of_range (v : Packed) (w : Nat)
    (h : wordCount v.len ≤ w) :
    tryWord v w = .error (.wordOutOfRange w (wordCount v.len)) := by
  have hnot : ¬ w < wordCount v.len := Nat.not_lt_of_ge h
  simp [tryWord, hnot]

/-- 字的第 `j` 个 lane 与全局第 `w*64 + j` 位的读出同值。 -/
theorem wordAt_get (v : Packed) (w : Nat) (h : w < wordCount v.len)
    (j : Fin 64) :
    TriBit.TriBit.get
        { ones := (wordAt v w h).ones j
          unknowns := (wordAt v w h).unknowns j } =
      v.get (w * 64 + j.val) := by
  simp [wordAt, TriBit.TriBit.get, Packed.get]
  rfl

/-! ## 示例 -/

/-- `get` 越界是错误，不是 panic。 -/
example : tryGet (Packed.constant 1 .True) 1 =
    .error (.indexOutOfRange 1 1) := by
  apply tryGet_out_of_range
  decide

/-- 第 1 个字在 1 位向量上越界（`wordCount 1 = 1`）。 -/
example : tryWord (Packed.constant 1 .True) 1 =
    .error (.wordOutOfRange 1 1) := by
  apply tryWord_out_of_range
  decide

end TriPlane
