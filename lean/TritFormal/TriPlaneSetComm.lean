/-
trit-formal / TriPlaneSetComm.lean

**不同索引写入的读出交换性**：同一索引 `i` 的重复写入已由 `TriPlaneSetStruct`
覆盖；本文件补 `i ≠ j` 时两次 `setAt` 的交换性在读出层的表现：

- `onesBit_setAt_setAt_comm`：任意 `k` 上，先写 `i` 再写 `j` 与反序的
  `ones` 位读出相同；
- `unknownBit_setAt_setAt_comm`：`unknowns` 位读出同样相同（覆盖全零折回
  `None` 与惰性分配两条分支）；
- `get_setAt_setAt_comm`：任意 `k` 上两次写入的 `get` 结果相同；
- `get?_setAt_setAt_comm`：`k < len` 时两次写入的 `get?` 结果相同。

证明按 `k = i`、`k = j`、`k ∉ {i, j}` 三支：命中写入点时用
`onesBit_setAt_false` / `_true` / `_unknown` 与 `unknownBit_setAt_known` /
`_unknown`；其余点用 `onesBit_setAt_ne` / `unknownBit_setAt_ne` 把两次写入
依次消去。注意本文件只证**读出层**交换性，不主张整条 `ones` / `unknowns`
字列表或整堆结构相等。

边界：只覆盖 `i, j < len` 且 `i ≠ j` 的有效位；不建模 `&mut self` 的别名 /
借用 / 写回时序、`Vec` 容量 / 扩容与 `last_mask` 原地修改。
-/

import TritFormal.TriPlaneSetFrame

namespace TriPlane
namespace HeapVec

theorem onesBit_setAt_setAt_comm (h : HeapVec) (i j k : Nat) (x y : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) (hj : j < h.len) (hij : i ≠ j) :
    ((h.setAt i x).setAt j y).onesBit k =
      ((h.setAt j y).setAt i x).onesBit k := by
  have hw_i : (h.setAt i x).WellFormed := h.setAt_wellFormed i x hw
  have hw_j : (h.setAt j y).WellFormed := h.setAt_wellFormed j y hw
  have hj_i : j < (h.setAt i x).len := by simpa [setAt_len] using hj
  have hi_j : i < (h.setAt j y).len := by simpa [setAt_len] using hi
  by_cases hki : k = i
  · subst k
    rw [onesBit_setAt_ne (h.setAt i x) j i y hw_i hj_i hij]
    cases x with
    | False =>
        rw [onesBit_setAt_false h i hw hi,
          onesBit_setAt_false (h.setAt j y) i hw_j hi_j]
    | True =>
        rw [onesBit_setAt_true h i hw hi,
          onesBit_setAt_true (h.setAt j y) i hw_j hi_j]
    | Unknown =>
        rw [onesBit_setAt_unknown h i hw hi,
          onesBit_setAt_unknown (h.setAt j y) i hw_j hi_j]
  · by_cases hkj : k = j
    · subst k
      rw [onesBit_setAt_ne (h.setAt j y) i j x hw_j hi_j (Ne.symm hij)]
      cases y with
      | False =>
          rw [onesBit_setAt_false (h.setAt i x) j hw_i hj_i,
            onesBit_setAt_false h j hw hj]
      | True =>
          rw [onesBit_setAt_true (h.setAt i x) j hw_i hj_i,
            onesBit_setAt_true h j hw hj]
      | Unknown =>
          rw [onesBit_setAt_unknown (h.setAt i x) j hw_i hj_i,
            onesBit_setAt_unknown h j hw hj]
    · rw [onesBit_setAt_ne (h.setAt i x) j k y hw_i hj_i hkj]
      rw [onesBit_setAt_ne h i k x hw hi hki]
      rw [onesBit_setAt_ne (h.setAt j y) i k x hw_j hi_j hki]
      rw [onesBit_setAt_ne h j k y hw hj hkj]

theorem unknownBit_setAt_setAt_comm (h : HeapVec) (i j k : Nat) (x y : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) (hj : j < h.len) (hij : i ≠ j) :
    ((h.setAt i x).setAt j y).unknownBit k =
      ((h.setAt j y).setAt i x).unknownBit k := by
  have hw_i : (h.setAt i x).WellFormed := h.setAt_wellFormed i x hw
  have hw_j : (h.setAt j y).WellFormed := h.setAt_wellFormed j y hw
  have hj_i : j < (h.setAt i x).len := by simpa [setAt_len] using hj
  have hi_j : i < (h.setAt j y).len := by simpa [setAt_len] using hi
  by_cases hki : k = i
  · subst k
    rw [unknownBit_setAt_ne (h.setAt i x) j i y hw_i hj_i hij]
    cases x with
    | False =>
        rw [unknownBit_setAt_known h i .False hw hi (by decide),
          unknownBit_setAt_known (h.setAt j y) i .False hw_j hi_j (by decide)]
    | True =>
        rw [unknownBit_setAt_known h i .True hw hi (by decide),
          unknownBit_setAt_known (h.setAt j y) i .True hw_j hi_j (by decide)]
    | Unknown =>
        rw [unknownBit_setAt_unknown h i hw hi,
          unknownBit_setAt_unknown (h.setAt j y) i hw_j hi_j]
  · by_cases hkj : k = j
    · subst k
      rw [unknownBit_setAt_ne (h.setAt j y) i j x hw_j hi_j (Ne.symm hij)]
      cases y with
      | False =>
          rw [unknownBit_setAt_known (h.setAt i x) j .False hw_i hj_i (by decide),
            unknownBit_setAt_known h j .False hw hj (by decide)]
      | True =>
          rw [unknownBit_setAt_known (h.setAt i x) j .True hw_i hj_i (by decide),
            unknownBit_setAt_known h j .True hw hj (by decide)]
      | Unknown =>
          rw [unknownBit_setAt_unknown (h.setAt i x) j hw_i hj_i,
            unknownBit_setAt_unknown h j hw hj]
    · rw [unknownBit_setAt_ne (h.setAt i x) j k y hw_i hj_i hkj]
      rw [unknownBit_setAt_ne h i k x hw hi hki]
      rw [unknownBit_setAt_ne (h.setAt j y) i k x hw_j hi_j hki]
      rw [unknownBit_setAt_ne h j k y hw hj hkj]

theorem get_setAt_setAt_comm (h : HeapVec) (i j k : Nat) (x y : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) (hj : j < h.len) (hij : i ≠ j) :
    ((h.setAt i x).setAt j y).get k = ((h.setAt j y).setAt i x).get k := by
  exact get_eq_of_bits_eq _ _ k
    (unknownBit_setAt_setAt_comm h i j k x y hw hi hj hij)
    (onesBit_setAt_setAt_comm h i j k x y hw hi hj hij)

theorem get?_setAt_setAt_comm (h : HeapVec) (i j k : Nat) (x y : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) (hj : j < h.len) (hij : i ≠ j)
    (hk : k < h.len) :
    ((h.setAt i x).setAt j y).get? k = ((h.setAt j y).setAt i x).get? k := by
  have hlen₁ : ((h.setAt i x).setAt j y).len = h.len := by simp [setAt_len]
  have hlen₂ : ((h.setAt j y).setAt i x).len = h.len := by simp [setAt_len]
  simp [HeapVec.get?, hlen₁, hlen₂, hk,
    get_setAt_setAt_comm h i j k x y hw hi hj hij]

end HeapVec
end TriPlane

-- @proof-triple positive: get_setAt_setAt_comm
-- @proof-triple negative: onesBit_setAt_setAt_comm
-- @proof-triple hardened: unknownBit_setAt_setAt_comm
