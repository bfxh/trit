/-
trit-formal / TriPlaneWordCount.lean

**`u64` 字级 popcount**：对应 `crates/trit-core/src/bits.rs` 的
`BitPlane::count_ones`，以及 `bulk.rs::TriVec::count_unknowns` 的单字分支。

`TriPlaneWord` 已把 `u64` 建模为 `BitVec 64`；本文件补：

- `countOnes w = (List.range 64).countP (fun j => w.getLsbD j)`：字内 1 的个数；
- `countOnes_le_64` / `countOnes_zero` / `countOnes_allOnes` / `countOnes_eq_zero_iff`：
  上界、零字、全 1 字与零计数判定；
- `countUnknowns_of_len_64`：当 `Packed.len = 64` 时，
  `TriVec::count_unknowns` 的有效位计数等于未知平面打包字的 `countOnes`。

边界：`countOnes` 是 `List.countP` 的可计算模型，不建模 `u64::count_ones`
的硬件 intrinsic 与跨字求和；`leading_zeros` 在 `trit-core` 中无调用，
本文件不涉及。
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

end WordBits
end TriPlane
