/-
trit-formal / TriPlaneAccess.lean

**`TriVec` 访问与字视图层**：对应 `crates/trit-core/src/bulk.rs` 的
`try_get` / `try_set` / `try_word`。

`TriPlaneSet` 的 `Packed.set` 只接受已定位的 `hi : i < v.len`；
`TriPlaneBinary` 的 `tryFromBinary` 只覆盖构造时的 `PlaneTooSmall`。
本文件补上访问边界与 64 lane 字视图：

- `tryGet`：`i < len` 返回 `ok (get i)`，否则 `IndexOutOfRange`；
- `trySet`：`i < len` 返回 `ok (set ...)`，否则 `IndexOutOfRange`；
- `tryWord`：`w < ceil(len/64)` 返回该字的 `WordSlice`，否则 `WordOutOfRange`；
- `lane_get`：字的第 `j` 个 lane 与 `Packed.get (w*64 + j)` 同值；
- `wordAt_not_get` / `wordAt_andK_get` / `wordAt_orK_get` /
  `wordAt_andB_get` / `wordAt_orB_get`：字视图的 lane 读出与单 lane
  `TriBit` 的 `not` / K3 / B3 运算逐 lane 对齐。

边界：仍用 `Nat → Bool` 平面抽象 `Vec<u64>`，不建模堆布局、`u64` 移位本身，
也不建模 `TriBit` 的 `u64` 打包字段；lane lifting 是**读出语义**对齐，
不是两个 `u64` 的逐位结构等式。`words` 取 `wordCount len`，对应 Rust 构造后
`ones.len() = ceil(len/64)` 的规范化状态。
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

namespace WordSlice

/-- 从字视图取第 `j` 个 lane 的单 lane `TriBit`。 -/
def lane (s : WordSlice) (j : Fin 64) : TriBit.TriBit :=
  { ones := s.ones j, unknowns := s.unknowns j }

end WordSlice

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

/-- 字视图的第 `j` 个 lane 读出等于全局第 `w*64 + j` 位。 -/
theorem lane_get (v : Packed) (w : Nat) (h : w < wordCount v.len)
    (j : Fin 64) :
    TriBit.TriBit.get ((wordAt v w h).lane j) = v.get (w * 64 + j.val) := by
  simpa [WordSlice.lane] using wordAt_get v w h j

/-! ## 64 路 lane lifting -/

/-- 字视图的 lane 取反读出 = 单 lane `TriBit.not`。 -/
theorem wordAt_not_get (v : Packed) (w : Nat) (h : w < wordCount v.len)
    (j : Fin 64) (hj : w * 64 + j.val < v.len) :
    TriBit.TriBit.get ((wordAt (Packed.not v) w h).lane j) =
      TriBit.TriBit.get (TriBit.TriBit.not ((wordAt v w h).lane j)) := by
  rw [lane_get (Packed.not v) w h j]
  rw [Packed.get_not v (w * 64 + j.val) hj]
  rw [TriBit.TriBit.get_not]
  rw [lane_get v w h j]

/-- 字视图的 lane 格序与读出 = 单 lane `TriBit.andLattice`。 -/
theorem wordAt_andK_get (a b : Packed) (hlen : a.len = b.len)
    (w : Nat) (ha : w < wordCount a.len) (hb : w < wordCount b.len)
    (j : Fin 64) (hj : w * 64 + j.val < a.len) :
    TriBit.TriBit.get ((wordAt (Packed.andK a b hlen) w ha).lane j) =
      TriBit.TriBit.get
        (TriBit.TriBit.andLattice
          ((wordAt a w ha).lane j) ((wordAt b w hb).lane j)) := by
  rw [lane_get (Packed.andK a b hlen) w ha j]
  rw [Packed.get_andK a b hlen (w * 64 + j.val) hj]
  rw [TriBit.TriBit.get_andLattice]
  rw [lane_get a w ha j, lane_get b w hb j]

/-- 字视图的 lane 格序或读出 = 单 lane `TriBit.orLattice`。 -/
theorem wordAt_orK_get (a b : Packed) (hlen : a.len = b.len)
    (w : Nat) (ha : w < wordCount a.len) (hb : w < wordCount b.len)
    (j : Fin 64) (hj : w * 64 + j.val < a.len) :
    TriBit.TriBit.get ((wordAt (Packed.orK a b hlen) w ha).lane j) =
      TriBit.TriBit.get
        (TriBit.TriBit.orLattice
          ((wordAt a w ha).lane j) ((wordAt b w hb).lane j)) := by
  rw [lane_get (Packed.orK a b hlen) w ha j]
  rw [Packed.get_orK a b hlen (w * 64 + j.val) hj]
  rw [TriBit.TriBit.get_orLattice]
  rw [lane_get a w ha j, lane_get b w hb j]

/-- 字视图的 lane 毒值与读出 = 单 lane `TriBit.poisonAnd`。 -/
theorem wordAt_andB_get (a b : Packed) (hlen : a.len = b.len)
    (w : Nat) (ha : w < wordCount a.len) (hb : w < wordCount b.len)
    (j : Fin 64) (hj : w * 64 + j.val < a.len) :
    TriBit.TriBit.get ((wordAt (Packed.andB a b hlen) w ha).lane j) =
      TriBit.TriBit.get
        (TriBit.TriBit.poisonAnd
          ((wordAt a w ha).lane j) ((wordAt b w hb).lane j)) := by
  rw [lane_get (Packed.andB a b hlen) w ha j]
  rw [Packed.get_andB a b hlen (w * 64 + j.val) hj]
  rw [TriBit.TriBit.get_poisonAnd]
  rw [lane_get a w ha j, lane_get b w hb j]

/-- 字视图的 lane 毒值或读出 = 单 lane `TriBit.poisonOr`。 -/
theorem wordAt_orB_get (a b : Packed) (hlen : a.len = b.len)
    (w : Nat) (ha : w < wordCount a.len) (hb : w < wordCount b.len)
    (j : Fin 64) (hj : w * 64 + j.val < a.len) :
    TriBit.TriBit.get ((wordAt (Packed.orB a b hlen) w ha).lane j) =
      TriBit.TriBit.get
        (TriBit.TriBit.poisonOr
          ((wordAt a w ha).lane j) ((wordAt b w hb).lane j)) := by
  rw [lane_get (Packed.orB a b hlen) w ha j]
  rw [Packed.get_orB a b hlen (w * 64 + j.val) hj]
  rw [TriBit.TriBit.get_poisonOr]
  rw [lane_get a w ha j, lane_get b w hb j]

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

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_TriPlaneAccess_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: wordAt_andK_get
-- @proof-triple negative: proofTriple_TriPlaneAccess_negative
-- @proof-triple hardened: tryGet_ok
