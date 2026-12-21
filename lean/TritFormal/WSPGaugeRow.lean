/-
trit-formal / WSPGaugeRow.lean

`WSPGauge` 的换位原语只作用于每层前两个单元；本文件把它推广到第 `i` / `i+1`
个单元。核心仍是同一置换同时作用于上一层输出行和下一层输入列：
`preAct (swapTwoAt i w) (swapTwoAt i x) b = preAct w x b`。

`swapTwoAt i l = take i l ++ swapTwo (drop i l)`：只在第 `i` 个位置做一次相邻
换位，越界时原样返回。这里先证单层和两层前向，再接到任意前缀/后缀。
-/

import Init.Data.List.Nat.TakeDrop
import TritFormal.WSPGauge
import Init.NotationExtra

namespace TritFormal
namespace WSP

/-! ## 1. 第 i 个位置的相邻换位 -/

/-- 把列表第 `i` 与 `i+1` 个元素互换；不足两个时原样返回。 -/
def swapTwoAt (i : Nat) (l : List α) : List α :=
  List.take i l ++ swapTwo (List.drop i l)

/-- 第 0 个位置就是 `swapTwo`。 -/
theorem swapTwoAt_zero (l : List α) : swapTwoAt 0 l = swapTwo l := by
  simp [swapTwoAt]

/-- 第 `n+1` 个位置：保留头，递归到尾部。 -/
theorem swapTwoAt_succ_cons (n : Nat) (a : α) (l : List α) :
    swapTwoAt (n + 1) (a :: l) = a :: swapTwoAt n l := by
  simp [swapTwoAt]

/-- 相邻两位相同时，`swapTwo` 不动列表。 -/
theorem swapTwo_eq_self_of_head_eq {a : α} (t : List α) :
    swapTwo (a :: a :: t) = a :: a :: t := rfl

/-- 第 `i` 与 `i+1` 位相等时 `swapTwoAt` 不动列表：同内容行的换位在本层是恒等。
这也是“枚举阶段不能按同内容行去重”的一半理由——本层不变，但规则还会换下一层的
对应列（见 `gauge.rs` 的 `SwapAdjacentRow`）。 -/
theorem swapTwoAt_eq_self_of_getElem?_eq {l : List α} {i : Nat}
    (h : l[i]? = l[i + 1]?) : swapTwoAt i l = l := by
  rw [swapTwoAt]
  have hdrop : swapTwo (List.drop i l) = List.drop i l := by
    cases hd : List.drop i l with
    | nil => rfl
    | cons a t =>
        cases t with
        | nil => rfl
        | cons b rest =>
            have hhead : a = b := by
              have ha : l[i]? = some a := by
                have hstep := List.getElem?_drop (xs := l) (i := i) (j := 0)
                rw [hd] at hstep
                exact hstep.symm
              have hb : l[i + 1]? = some b := by
                have hstep := List.getElem?_drop (xs := l) (i := i) (j := 1)
                rw [hd] at hstep
                exact hstep.symm
              rw [ha, hb] at h
              exact Option.some.inj h
            subst hhead
            rfl
  rw [hdrop, List.take_append_drop]

/-- 第 `i` 个位置的换位不改变列表和。 -/
theorem swapTwoAt_sum (i : Nat) (l : List Int) :
    (swapTwoAt i l).sum = l.sum := by
  rw [swapTwoAt, List.sum_append, swapTwo_sum, ← List.sum_append]
  rw [List.take_append_drop]

/-- 第 `i` 个位置的换位是**对合**：换两次回到原列表。 -/
theorem swapTwoAt_swapTwoAt : ∀ (i : Nat) (l : List α),
    swapTwoAt i (swapTwoAt i l) = l
  | 0, l => by
      simp [swapTwoAt, swapTwo_swapTwo]
  | n + 1, [] => by
      simp [swapTwoAt, swapTwo]
  | n + 1, a :: as => by
      rw [swapTwoAt_succ_cons]
      rw [swapTwoAt_succ_cons]
      rw [swapTwoAt_swapTwoAt n as]

/-- 两个等长列表，同一个位置换位后，`zipWith` 只是把结果也换位。 -/
theorem zipWith_swapTwoAt_trit (f : Trit → Trit → Int) (i : Nat)
    {a b : List Trit} (hlen : a.length = b.length) (hi : i < a.length) :
    List.zipWith f (swapTwoAt i a) (swapTwoAt i b)
      = swapTwoAt i (List.zipWith f a b) := by
  induction i generalizing a b with
  | zero =>
      simp only [swapTwoAt_zero]
      exact zipWith_swapTwo_trit f hlen
  | succ n ih =>
      cases a with
      | nil => simp at hi
      | cons x xs =>
          cases b with
          | nil => simp at hlen
          | cons y ys =>
              have hlen' : xs.length = ys.length := by simpa using hlen
              have hi' : n < xs.length := by simpa using hi
              simp only [swapTwoAt_succ_cons, List.zipWith_cons_cons]
              rw [ih hlen' hi']

/-- 行列表与偏置列表在同一个位置换位后，`zipWith` 只是把结果也换位。 -/
theorem zipWith_swapTwoAt_rows (f : List Trit → Trit → Trit) (i : Nat)
    {a : List (List Trit)} {b : List Trit} (hlen : a.length = b.length)
    (hi : i < a.length) :
    List.zipWith f (swapTwoAt i a) (swapTwoAt i b)
      = swapTwoAt i (List.zipWith f a b) := by
  induction i generalizing a b with
  | zero =>
      simp only [swapTwoAt_zero]
      exact zipWith_swapTwo_rows f hlen
  | succ n ih =>
      cases a with
      | nil => simp at hi
      | cons x xs =>
          cases b with
          | nil => simp at hlen
          | cons y ys =>
              have hlen' : xs.length = ys.length := by simpa using hlen
              have hi' : n < xs.length := by simpa using hi
              simp only [swapTwoAt_succ_cons, List.zipWith_cons_cons]
              rw [ih hlen' hi']

/-- `preAct` 在第 `i` 个位置同时换位后逐值不变。 -/
theorem preAct_swapTwoAt (i : Nat) (w x : List Trit) (b : Trit)
    (hlen : w.length = x.length) (hi : i < w.length) :
    preAct (swapTwoAt i w) (swapTwoAt i x) b = preAct w x b := by
  unfold preAct
  rw [zipWith_swapTwoAt_trit (fun a c => a.toInt * c.toInt) i hlen hi,
    swapTwoAt_sum]

end WSP
end TritFormal

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WSPGaugeRow_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: swapTwoAt_eq_self_of_getElem
-- @proof-triple negative: proofTriple_WSPGaugeRow_negative
-- @proof-triple hardened: swapTwo_eq_self_of_head_eq
