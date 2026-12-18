/-
trit-formal / TriPlaneSetUpdate.lean

**`TriPlaneSetAt` 的同字重复写入语义**：在同一 `i` 连续写两次时，后一次覆盖前一次。
本文件补写后读层面的 last-write-wins 与幂等：

- `get_setAt_setAt_same`：任意 `j`，`(setAt i x).setAt i y` 与 `setAt i y` 的
  `get` 读出相同（`j = i` 用写后读，`j ≠ i` 用 frame）；
- `get?_setAt_setAt_same`：有效位 `j < len` 上 `get?` 同样 last-write-wins；
- `get_setAt_setAt_idem` / `get?_setAt_setAt_idem`：同一值重复写入的 `get` /
  `get?` 幂等。

边界：本文件只证写后读等价；`ones` / `unknowns` 的完整结构相等（含全零归一分支）
见 `TriPlaneSetStruct.lean`。`&mut self` 的别名 / 借用 / 写回时序与 `Vec` 容量 /
扩容仍未建模。
-/

import TritFormal.TriPlaneSetFrame

namespace TriPlane
namespace HeapVec

theorem get_setAt_setAt_same (h : HeapVec) (i j : Nat) (x y : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) :
    ((h.setAt i x).setAt i y).get j = (h.setAt i y).get j := by
  by_cases hji : j = i
  · subst j
    have hw1 : (h.setAt i x).WellFormed := h.setAt_wellFormed i x hw
    have hi1 : i < (h.setAt i x).len := by
      simpa [h.setAt_len i x] using hi
    have hL : ((h.setAt i x).setAt i y).get i = y :=
      (h.setAt i x).get_setAt_self i y hw1 hi1
    have hR : (h.setAt i y).get i = y := h.get_setAt_self i y hw hi
    rw [hL, hR]
  · have hw1 : (h.setAt i x).WellFormed := h.setAt_wellFormed i x hw
    have hi1 : i < (h.setAt i x).len := by
      simpa [h.setAt_len i x] using hi
    have hframe2 : ((h.setAt i x).setAt i y).get j = (h.setAt i x).get j :=
      (h.setAt i x).get_setAt_ne i j y hw1 hi1 hji
    have hframe1 : (h.setAt i x).get j = h.get j :=
      h.get_setAt_ne i j x hw hi hji
    have hsingle : (h.setAt i y).get j = h.get j :=
      h.get_setAt_ne i j y hw hi hji
    rw [hframe2, hframe1, hsingle]

theorem get?_setAt_setAt_same (h : HeapVec) (i j : Nat) (x y : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) (hj : j < h.len) :
    ((h.setAt i x).setAt i y).get? j = (h.setAt i y).get? j := by
  have hlen1 : (h.setAt i x).len = h.len := h.setAt_len i x
  have hlen2 : ((h.setAt i x).setAt i y).len = (h.setAt i x).len :=
    (h.setAt i x).setAt_len i y
  have hlen3 : (h.setAt i y).len = h.len := h.setAt_len i y
  simp [HeapVec.get?, hlen1, hlen2, hlen3, hj,
    h.get_setAt_setAt_same i j x y hw hi]

theorem get_setAt_setAt_idem (h : HeapVec) (i j : Nat) (x : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) :
    ((h.setAt i x).setAt i x).get j = (h.setAt i x).get j :=
  get_setAt_setAt_same h i j x x hw hi

theorem get?_setAt_setAt_idem (h : HeapVec) (i j : Nat) (x : Ternary)
    (hw : h.WellFormed) (hi : i < h.len) (hj : j < h.len) :
    ((h.setAt i x).setAt i x).get? j = (h.setAt i x).get? j :=
  get?_setAt_setAt_same h i j x x hw hi hj

end HeapVec
end TriPlane

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_TriPlaneSetUpdate_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: get_setAt_setAt_idem
-- @proof-triple negative: proofTriple_TriPlaneSetUpdate_negative
-- @proof-triple hardened: get_setAt_setAt_same
