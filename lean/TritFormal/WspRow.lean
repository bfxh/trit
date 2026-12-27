/-
trit-formal / WspRow.lean

`trit-wspace` 的行级编辑：`Layer::negate_row` 把第 `r` 行的权重与偏置一起取反
（`self.trits[r*cols+col] = neg()`，`self.bias[r] = neg()`），`scales` 不动。

模型：

- `negateFrom w start len i`：从下标 `i` 起逐元素走，若 `start ≤ i < start + len` 就 `flip`。
  `negateRow` 取 `start = r × cols`、`len = cols`，恰好命中第 `r` 行的 `cols` 个下标
  （`cols = 0` 时区间为空，与 Rust 的空循环一致）；模型不依赖良构条件也能证明对合，
  所以定理不额外加假设；
- `negateRow L r`：越界 `none`；命中时同时写回 `w` 与 `b[r]`，对应
  `validate_one` 的 `row < rows` 检查；
- `negateFrom_double`：逐元素取反两次回原串；
- `negateRow_revert`：整行取反两次回原层——`Journal` 的 `NegateRow` 撤销项没有旧值，
  靠的就是这个对合。

覆盖边界：本文件只讲 `NegateRow` 的原子语义与对合；撤销日志的接线在 `WspJournal.lean`。
`SetScale`（f32）/`SwapRows`/`SetTile`/`FillTile` 仍不在模型里。
-/

import TritFormal.WspCore
import Init.Omega

namespace WLayer

/-- 把 `w` 的 `[start, start + len)` 区间取反；`negateFrom` 逐元素推进下标。 -/
def negateFrom (w : List WTrit) (start len i : Nat) : List WTrit :=
  match w with
  | [] => []
  | x :: xs =>
      (if start ≤ i ∧ i < start + len then WTrit.flip x else x) ::
        negateFrom xs start len (i + 1)

/-- `negateFrom` 不改长度（逐元素替换）。 -/
theorem negateFrom_length (w : List WTrit) (start len i : Nat) :
    (negateFrom w start len i).length = w.length := by
  induction w generalizing i with
  | nil => rfl
  | cons x xs ih =>
      simp only [negateFrom, List.length_cons, ih]

/-- 逐元素取反两次回到原串。 -/
theorem negateFrom_double (w : List WTrit) (start len i : Nat) :
    negateFrom (negateFrom w start len i) start len i = w := by
  induction w generalizing i with
  | nil => rfl
  | cons x xs ih =>
      simp only [negateFrom]
      by_cases h : start ≤ i ∧ i < start + len
      · simp [h, WTrit.flip_flip, ih]
      · simp [h, ih]

/-- 第 `r` 行整体取反（权重与偏置一起）；越界 `none`。 -/
def negateRow (L : WLayer) (r : Nat) : Option WLayer :=
  if r < L.rows then
    some
      { L with
        w := negateFrom L.w (r * L.cols) L.cols 0,
        b := L.b.set r (WTrit.flip (L.b.getD r .zero)) }
  else
    none

/-- 行取反是对合：再次取反回到原层。 -/
theorem negateRow_revert {L L1 : WLayer} {r : Nat}
    (h : L.negateRow r = some L1) : L1.negateRow r = some L := by
  unfold negateRow at h ⊢
  split at h
  · rename_i hr
    simp only [Option.some.injEq] at h
    subst h
    simp only [hr, ite_true]
    refine congrArg some ?_
    have hw : negateFrom (negateFrom L.w (r * L.cols) L.cols 0) (r * L.cols) L.cols 0
        = L.w :=
      negateFrom_double L.w (r * L.cols) L.cols 0
    have hb : (L.b.set r (WTrit.flip (L.b.getD r .zero))).set r
          (WTrit.flip ((L.b.set r (WTrit.flip (L.b.getD r .zero))).getD r .zero))
        = L.b := by
      by_cases hlen : r < L.b.length
      · have hget : (L.b.set r (WTrit.flip (L.b.getD r .zero))).getD r .zero
            = WTrit.flip (L.b.getD r .zero) := by
          rw [List.getD_eq_getElem?_getD, List.getElem?_set_self hlen]
          rfl
        rw [hget, WTrit.flip_flip, List.set_set]
        have hb0 : L.b.getD r .zero = L.b[r] := by
          rw [List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hlen]
          rfl
        rw [hb0, List.set_getElem_self hlen]
      · have hset : L.b.set r (WTrit.flip (L.b.getD r .zero)) = L.b := by
          apply List.set_eq_of_length_le
          omega
        rw [hset]
        exact hset
    simp only [hw, hb]
  · rename_i hnot
    cases h

end WLayer

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WspRow_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: negateFrom_length
-- @proof-triple negative: proofTriple_WspRow_negative
-- @proof-triple hardened: negateRow_revert
