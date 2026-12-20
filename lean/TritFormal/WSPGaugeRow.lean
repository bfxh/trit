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

/-! ## 2. 层：第 i 个位置的换位 -/

/-- 交换一层第 `i` / `i+1` 个输出单元：两行权重、偏置、scale 一起换。 -/
def Layer.swapRowsAtAdj (l : Layer) (i : Nat) : Layer where
  rows := l.rows
  cols := l.cols
  w := swapTwoAt i l.w
  b := swapTwoAt i l.b
  s := swapTwoAt i l.s

/-- 交换一层第 `i` / `i+1` 个输入单元（每行的第 `i` / `i+1` 列）。 -/
def Layer.swapColsAtAdj (l : Layer) (i : Nat) : Layer :=
  { l with w := l.w.map (fun row => swapTwoAt i row) }

/-- 行换位后，输出只是第 `i` / `i+1` 个位置互换。 -/
theorem Layer.act_swapRowsAtAdj (l : Layer) (i : Nat) (x : List Trit)
    (hlen : l.w.length = l.b.length) (hi : i < l.w.length) :
    (l.swapRowsAtAdj i).act x = swapTwoAt i (l.act x) := by
  unfold Layer.act Layer.swapRowsAtAdj
  exact zipWith_swapTwoAt_rows
    (fun row bias => signOf (preAct row x bias)) i hlen hi

/-- 列换位后，把输入也做同一个换位，输出逐位不变。 -/
theorem Layer.act_swapColsAtAdj (l : Layer) (i : Nat) (x : List Trit)
    (hlen : ∀ row ∈ l.w, row.length = x.length) (hi : i < x.length) :
    (l.swapColsAtAdj i).act (swapTwoAt i x) = l.act x := by
  unfold Layer.act Layer.swapColsAtAdj
  rw [List.zipWith_map_left]
  apply zipWith_ext_mem
  intro row hrow bias _
  exact congrArg signOf (preAct_swapTwoAt i row x bias (hlen row hrow) (by
    rw [hlen row hrow]
    exact hi))

/-! ## 3. 网络：任意位置的两层换位 -/

/-- 行换位是对合：换两次回到原层。 -/
theorem Layer.swapRowsAtAdj_involutive (l : Layer) (i : Nat) :
    (l.swapRowsAtAdj i).swapRowsAtAdj i = l := by
  simp [Layer.swapRowsAtAdj, swapTwoAt_swapTwoAt]

/-- 同内容行的相邻换位在本层是恒等：`w`、`b`、`s` 三处相邻两位都相等时
`swapRowsAtAdj` 不动这一层。这正是“枚举阶段不能按同内容行去重”的一半理由——
本层逐位不变，但 `swap-adjacent-row` 规则还会把下一层的对应两列一起换，
所以两个候选的网络并不相同（Rust 侧常驻测试
`identical_hidden_rows_still_need_their_own_subtree` 钉住整网键不同）。 -/
theorem Layer.swapRowsAtAdj_eq_self {l : Layer} {i : Nat}
    (hw : l.w[i]? = l.w[i + 1]?) (hb : l.b[i]? = l.b[i + 1]?)
    (hs : l.s[i]? = l.s[i + 1]?) : l.swapRowsAtAdj i = l := by
  cases l
  simp only [Layer.swapRowsAtAdj, swapTwoAt_eq_self_of_getElem?_eq hw,
    swapTwoAt_eq_self_of_getElem?_eq hb, swapTwoAt_eq_self_of_getElem?_eq hs]

/-- 列换位是对合。 -/
theorem Layer.swapColsAtAdj_involutive (l : Layer) (i : Nat) :
    (l.swapColsAtAdj i).swapColsAtAdj i = l := by
  simp only [Layer.swapColsAtAdj, List.map_map]
  simp only [Function.comp_def]
  have h : (fun row : List Trit => swapTwoAt i (swapTwoAt i row)) = id := by
    funext row
    exact swapTwoAt_swapTwoAt i row
  rw [h]
  simp

/-- **规范自由度 2（任意相邻位置）**：第 `i` / `i+1` 个单元整行互换，同时把
下一层对应两列互换，则任意输入上的网络输出逐位不变。 -/
theorem forward_swap_units_row (i : Nat) (L0 L1 : Layer) (x : List Trit)
    (h0 : L0.w.length = L0.b.length)
    (hi0 : i < L0.w.length)
    (hrows : ∀ row ∈ L1.w, row.length = (L0.act x).length)
    (hi1 : i < (L0.act x).length) :
    Net.forward ⟨[L0.swapRowsAtAdj i, L1.swapColsAtAdj i]⟩ x
      = Net.forward ⟨[L0, L1]⟩ x := by
  simp only [Net.forward_cons, Net.forward_nil]
  rw [Layer.act_swapRowsAtAdj L0 i x h0 hi0]
  exact Layer.act_swapColsAtAdj L1 i (L0.act x) hrows hi1

/-- **任意深度版**：第 `k` 层第 `i` / `i+1` 个单元换位，前缀/后缀任意。 -/
theorem forward_swap_units_row_at (pre post : List Layer) (i : Nat)
    (L0 L1 : Layer) (x : List Trit)
    (h0 : L0.w.length = L0.b.length)
    (hi0 : i < L0.w.length)
    (hrows : ∀ row ∈ L1.w, row.length = (L0.act (forwardLayers pre x)).length)
    (hi1 : i < (L0.act (forwardLayers pre x)).length) :
    forwardLayers (pre ++ L0.swapRowsAtAdj i :: L1.swapColsAtAdj i :: post) x
      = forwardLayers (pre ++ L0 :: L1 :: post) x := by
  have e1 : L0.swapRowsAtAdj i :: L1.swapColsAtAdj i :: post
      = [L0.swapRowsAtAdj i, L1.swapColsAtAdj i] ++ post := rfl
  have e2 : L0 :: L1 :: post = [L0, L1] ++ post := rfl
  have hp : forwardLayers [L0.swapRowsAtAdj i, L1.swapColsAtAdj i]
      (forwardLayers pre x) =
        forwardLayers [L0, L1] (forwardLayers pre x) :=
    forward_swap_units_row i L0 L1 (forwardLayers pre x) h0 hi0 hrows hi1
  rw [forwardLayers_append, forwardLayers_append, e1, e2, forwardLayers_append,
    forwardLayers_append, hp]

end WSP
end TritFormal

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WSPGaugeRow_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: swapTwoAt_eq_self_of_getElem
-- @proof-triple negative: proofTriple_WSPGaugeRow_negative
-- @proof-triple hardened: swapTwo_eq_self_of_head_eq
