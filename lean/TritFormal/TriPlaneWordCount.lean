/-
trit-formal / TriPlaneWordCount.lean

**`u64` 字级 popcount**：对应 `crates/trit-core/src/bits.rs` 的
`BitPlane::count_ones`，以及 `bulk.rs::TriVec::count_unknowns` 的单字分支。

`TriPlaneWord` 已把 `u64` 建模为 `BitVec 64`；本文件补：

- `countOnes w = (List.range 64).countP (fun j => w.getLsbD j)`：字内 1 的个数；
- `countOnes_le_64` / `countOnes_zero` / `countOnes_allOnes` / `countOnes_eq_zero_iff`：
  上界、零字、全 1 字与零计数判定；
- `countUnknowns_of_len_64`：当 `Packed.len = 64` 时，
  `TriVec::count_unknowns` 的有效位计数等于未知平面打包字的 `countOnes`；
- `sumCountOnes`：`Vec<u64>` 的跨字求和模型，对每个字的 `countOnes` 求和；
- `countUnknowns_of_words`：当 `Packed.len = 64 * words.length` 且逐字 lane
  与未知平面一致时，`Packed.countUnknowns` 等于 `sumCountOnes`。

边界：`countOnes` 是 `List.countP` 的可计算模型，不建模 `u64::count_ones`
的硬件 intrinsic；跨字求和只覆盖整字（`len` 为 64 的倍数），最后一个不满
64 位的字、尾部 mask 与 `Vec` 容量 / 扩容仍未建模。`leading_zeros` 在
`trit-core` 中无调用，本文件不涉及。
-/

import TritFormal.TriPlaneWord
import TritFormal.TriPlaneBool

namespace TriPlane
namespace WordBits

/-- 平面内 1 的个数（popcount），对应 `BitPlane::count_ones`。 -/
def countOnes (w : Word64) : Nat :=
  (List.range 64).countP (fun j => w.getLsbD j)

theorem countOnes_le_64 (w : Word64) : countOnes w ≤ 64 := by
  simpa [countOnes, List.length_range] using
    (List.countP_le_length (p := fun j => w.getLsbD j) (l := List.range 64))

theorem countOnes_zero : countOnes (0#64) = 0 := by
  rw [countOnes]
  exact (List.countP_eq_zero).mpr (by
    intro j _hj
    simp [BitVec.getLsbD_zero])

theorem countOnes_allOnes : countOnes allOnes = 64 := by
  rw [countOnes]
  have h : (List.range 64).countP (fun j => allOnes.getLsbD j) =
      (List.range 64).length := by
    apply List.countP_eq_length.mpr
    intro j hj
    have hjlt : j < 64 := List.mem_range.mp hj
    rw [allOnes, BitVec.getLsbD_not, BitVec.getLsbD_zero]
    simp [hjlt]
  simpa [List.length_range] using h

theorem countOnes_eq_zero_iff (w : Word64) :
    countOnes w = 0 ↔ ∀ j, j < 64 → w.getLsbD j = false := by
  rw [countOnes, List.countP_eq_zero]
  constructor
  · intro h j hj
    exact (Bool.eq_false_iff).mpr (h j (by simpa [List.mem_range] using hj))
  · intro h j hm
    exact (Bool.eq_false_iff).mp (h j (List.mem_range.mp hm))

/-- 单个 64 位字的 `count_ones` 等于该字未知平面的有效位计数；
对应 `TriVec::count_unknowns` 在 `len = 64` 时的单字分支。 -/
theorem countUnknowns_of_len_64 (v : Packed) (h : v.len = 64) :
    TriPlane.Packed.countUnknowns v =
      countOnes (pack (fun j : Fin 64 => v.unknowns j.val)) := by
  rw [TriPlane.Packed.countUnknowns, countOnes, h]
  apply List.countP_congr
  intro j hj
  rw [pack_getLsbD (fun j : Fin 64 => v.unknowns j.val) j
    (by simpa [List.mem_range] using hj)]

/-! ## 跨字求和 -/

/-- 把每字的 64 个 lane 依次展开成布尔列表；越界字用 `0`。 -/
def flattenWords (ws : List Word64) : List Bool :=
  (List.range ws.length).flatMap
    (fun w => (List.range 64).map (fun j => (ws.getD w 0).getLsbD j))

/-- `Vec<u64>` 的跨字求和：对每个字的 `countOnes` 求和。 -/
def sumCountOnes (ws : List Word64) : Nat :=
  ((List.range ws.length).map (fun w => countOnes (ws.getD w 0))).sum

/-- 单字的展开列表 `countP id` 等于该字的 `countOnes`。 -/
theorem countP_map_range64 (w : Word64) :
    ((List.range 64).map (fun j => w.getLsbD j)).countP id = countOnes w := by
  rw [countOnes, List.countP_map]
  rfl

/-- 展开列表的 `countP` 等于逐字 `countOnes` 的和。 -/
theorem countP_flattenWords (ws : List Word64) :
    (flattenWords ws).countP id = sumCountOnes ws := by
  rw [flattenWords, sumCountOnes, List.countP_flatMap]
  apply congrArg List.sum
  apply List.map_congr_left
  intro w _hw
  change ((List.range 64).map (fun j => (ws.getD w 0).getLsbD j)).countP id =
    countOnes (ws.getD w 0)
  exact countP_map_range64 (ws.getD w 0)

/-- `range (n * 64)` 可分解为 `n` 个 64 位块，块内偏移为 `w * 64 + j`。 -/
theorem range_mul_64 (n : Nat) :
    List.range (n * 64) =
      (List.range n).flatMap (fun w => (List.range 64).map (fun j => w * 64 + j)) := by
  induction n with
  | zero => simp
  | succ n ih =>
      rw [Nat.succ_mul, List.range_add, ih]
      simp [List.range_succ, List.flatMap_append, Nat.add_comm]

/-- 逐位映射后的 `range (n * 64)` 等于逐字 64 位块的 `flatMap`。 -/
theorem map_range_mul_64 (n : Nat) (f : Nat → Bool) :
    (List.range (n * 64)).map f =
      (List.range n).flatMap
        (fun w => (List.range 64).map (fun j => f (w * 64 + j))) := by
  rw [range_mul_64, List.map_flatMap]
  rfl

/-- `range (n * 64)` 上的 `countP` 等于逐字块 `countP id` 之后的和。 -/
theorem countP_range_mul_64 (n : Nat) (f : Nat → Bool) :
    (List.range (n * 64)).countP f =
      ((List.range n).flatMap
        (fun w => (List.range 64).map (fun j => f (w * 64 + j)))).countP id := by
  have h : List.countP f (List.range (n * 64)) =
      List.countP id ((List.range (n * 64)).map f) := by
    rw [List.countP_map]
    rfl
  rw [h, map_range_mul_64]

/-- 当 `len = 64 * words.length` 且逐字 lane 与未知平面一致时，
`TriVec::count_unknowns` 等于逐字 `countOnes` 之和。 -/
theorem countUnknowns_of_words (v : Packed) (ws : List Word64)
    (hlen : v.len = ws.length * 64)
    (hlane : ∀ (w : Nat), w < ws.length → ∀ j : Nat, j < 64 →
      v.unknowns (w * 64 + j) = (ws.getD w 0).getLsbD j) :
    Packed.countUnknowns v = sumCountOnes ws := by
  rw [Packed.countUnknowns, hlen, countP_range_mul_64, List.countP_flatMap]
  rw [sumCountOnes]
  apply congrArg List.sum
  apply List.map_congr_left
  intro w hwmem
  have hw : w < ws.length := List.mem_range.mp hwmem
  change ((List.range 64).map (fun j => v.unknowns (w * 64 + j))).countP id =
    countOnes (ws.getD w 0)
  rw [List.countP_map, countOnes]
  apply List.countP_congr
  intro j hj
  have hjlt : j < 64 := List.mem_range.mp hj
  simp [hlane w hw j hjlt]

end WordBits
end TriPlane
