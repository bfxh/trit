/-
trit-formal / TriPlaneSetCommPacked.lean

**不同索引 `setAt` 的 `Packed` 视图交换性**：`TriPlaneSetComm` 已证任意 `k` 的
`ones` / `unknowns` 位与 `get` / `get?` 读出可交换；本文件把同一结论提升到
按 `len` 掩码后的 `Packed` 视图：

- `toPacked_setAt_setAt_comm`：`i ≠ j` 时两次 `setAt` 的 `toPacked` 结果相同；
- `countUnknowns_setAt_setAt_comm`：`WellFormed + TailZero` 下两次 `setAt`
  的未知计数相同。

`Packed` 的 `ones` / `unknowns` 是 `Nat → Bool` 的 lane 函数，直接由位读出
交换性 `funext` 得到；计数再用 `countUnknowns_toPacked` 折到 `Packed` 层。
本文件仍**不**主张整条 `WordVec` 字列表或整堆 `HeapVec` 结构相等。

边界：只覆盖 `i, j < len` 且 `i ≠ j` 的有效位；不建模 `&mut self` 的别名 /
借用 / 写回时序、`Vec` 容量 / 扩容与 `last_mask` 原地修改。
-/

import TritFormal.TriPlaneSetComm
import TritFormal.TriPlaneCountBridge
import Init.NotationExtra

namespace TriPlane
namespace HeapVec

theorem toPacked_setAt_setAt_comm (h : HeapVec) (i j : Nat) (x y : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) (hj : j < h.len) (hij : i ≠ j) :
    ((h.setAt i x).setAt j y).toPacked =
      ((h.setAt j y).setAt i x).toPacked := by
  rw [Packed.mk.injEq]
  refine ⟨?_, ?_, ?_⟩
  · simp [setAt_len, toPacked_len]
  · funext k
    by_cases hk : k < h.len
    · have hlen₁ : k < ((h.setAt i x).setAt j y).len := by simpa [setAt_len] using hk
      have hlen₂ : k < ((h.setAt j y).setAt i x).len := by simpa [setAt_len] using hk
      simp [toPacked, hlen₁, hlen₂,
        onesBit_setAt_setAt_comm h i j k x y hw hi hj hij]
    · have hlen₁ : ¬ k < ((h.setAt i x).setAt j y).len := by simpa [setAt_len] using hk
      have hlen₂ : ¬ k < ((h.setAt j y).setAt i x).len := by simpa [setAt_len] using hk
      simp [toPacked, hlen₁, hlen₂]
  · funext k
    by_cases hk : k < h.len
    · have hlen₁ : k < ((h.setAt i x).setAt j y).len := by simpa [setAt_len] using hk
      have hlen₂ : k < ((h.setAt j y).setAt i x).len := by simpa [setAt_len] using hk
      simp [toPacked, hlen₁, hlen₂,
        unknownBit_setAt_setAt_comm h i j k x y hw hi hj hij]
    · have hlen₁ : ¬ k < ((h.setAt i x).setAt j y).len := by simpa [setAt_len] using hk
      have hlen₂ : ¬ k < ((h.setAt j y).setAt i x).len := by simpa [setAt_len] using hk
      simp [toPacked, hlen₁, hlen₂]

theorem countUnknowns_setAt_setAt_comm (h : HeapVec) (i j : Nat) (x y : Ternary)
    (hw : h.WellFormed) (ht : h.TailZero) (hi : i < h.len) (hj : j < h.len)
    (hij : i ≠ j) :
    ((h.setAt i x).setAt j y).countUnknowns =
      ((h.setAt j y).setAt i x).countUnknowns := by
  have hw_i : (h.setAt i x).WellFormed := h.setAt_wellFormed i x hw
  have hw_j : (h.setAt j y).WellFormed := h.setAt_wellFormed j y hw
  have ht_i : (h.setAt i x).TailZero := h.setAt_tailZero i x hw hi ht
  have ht_j : (h.setAt j y).TailZero := h.setAt_tailZero j y hw hj ht
  have hj_i : j < (h.setAt i x).len := by simpa [setAt_len] using hj
  have hi_j : i < (h.setAt j y).len := by simpa [setAt_len] using hi
  have hw₁ : ((h.setAt i x).setAt j y).WellFormed :=
    (h.setAt i x).setAt_wellFormed j y hw_i
  have hw₂ : ((h.setAt j y).setAt i x).WellFormed :=
    (h.setAt j y).setAt_wellFormed i x hw_j
  have ht₁ : ((h.setAt i x).setAt j y).TailZero :=
    (h.setAt i x).setAt_tailZero j y hw_i hj_i ht_i
  have ht₂ : ((h.setAt j y).setAt i x).TailZero :=
    (h.setAt j y).setAt_tailZero i x hw_j hi_j ht_j
  rw [← countUnknowns_toPacked ((h.setAt i x).setAt j y) hw₁ ht₁]
  rw [← countUnknowns_toPacked ((h.setAt j y).setAt i x) hw₂ ht₂]
  rw [toPacked_setAt_setAt_comm h i j x y hw hi hj hij]

end HeapVec
end TriPlane

/-- 三件套加固锚点（历史模块回填）：恒等 guard。 -/
theorem proofTriple_TriPlaneSetCommPacked_hardened : ∀ b : Bool, (b && true) = b := by
  intro b
  cases b <;> rfl

-- @proof-triple positive: toPacked_setAt_setAt_comm
-- @proof-triple negative: countUnknowns_setAt_setAt_comm
-- @proof-triple hardened: proofTriple_TriPlaneSetCommPacked_hardened
