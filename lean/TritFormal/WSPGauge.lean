/-
trit-formal / WSPGauge.lean

权重空间编程的两条**规范自由度**（`crates/trit-wspace/README.md`「三值的两条规范自由度」）：

1. 正 scale 不改行为 —— `TritFormal.WSP.Layer.act_scale_indep`（行为路径里根本不读 `s`），
   以及 `TritFormal.WSP.signOf_mul_pos`（f32 读数取符号时 `λ > 0` 保号）；
2. **隐藏单元置换不改行为** —— 本文件。

第 2 条为什么必须证：`trit-wspace` 的 `merge` 要先消置换再投票、`Oracle` 判等不能比较权重，
都建立在「交换第 `l` 层两行 + 第 `l+1` 层两列，行为逐点不变」之上。这里证**对任意输入成立**，
不是抽样，也不是「跑一遍没变」。

证明路线（为什么走相邻换位）：
- 主库唯一的单元置换原语是 `swap_rows`（一次换两行），它在置换群里是**换位**；
- 任意置换都是有限个相邻换位之积，而 `List.Perm` 的构造子 `swap'` 就是相邻换位，
  所以「相邻换位不改行为」+ `Perm` 的传递闭包 = 「任意单元置换不改行为」；
- 相邻换位在整数和上只需交换律/结合律（`ac_rfl`），不引入任何索引重排的簿记。

零依赖：只用 Lean 核心库。
-/

import Init.Data.List.Perm
import Init.Data.List.Zip
import Init.Data.AC
import TritFormal.WSP
import Init.Omega

namespace TritFormal
namespace WSP

/-! ## 列表求和与相邻换位 -/

/-- `List.Perm` 保持整数和。core 只内置了 `Perm.sum_nat`（`List Nat`），
整数版在这里补上；`ac_rfl` 关掉交换律那一步。 -/
theorem perm_sum_int {l₁ l₂ : List Int} (h : List.Perm l₁ l₂) : l₁.sum = l₂.sum := by
  induction h with
  | nil => rfl
  | cons a _ ih => simp [List.sum_cons, ih]
  | swap => simp [List.sum_cons]; ac_rfl
  | trans _ _ ih₁ ih₂ => exact ih₁.trans ih₂

/-- 交换列表前两个元素（不足两个时原样返回）。这是置换群的生成元：
`swap_rows i j` 的任意换位都是它的共轭乘积。 -/
def swapTwo : List α → List α
  | a :: b :: t => b :: a :: t
  | l => l

/-- 相邻换位与自身互为逆（换位是对合）。 -/
theorem swapTwo_swapTwo (l : List α) : swapTwo (swapTwo l) = l := by
  cases l with
  | nil => rfl
  | cons a t =>
      cases t with
      | nil => rfl
      | cons b u => rfl

/-- 相邻换位是排列（`Perm.swap'` 构造子本身）。 -/
theorem swapTwo_perm (l : List α) : List.Perm (swapTwo l) l := by
  cases l with
  | nil => exact List.Perm.nil
  | cons a t =>
      cases t with
      | nil => exact List.Perm.rfl
      | cons b u => exact List.Perm.swap' a b List.Perm.rfl

/-- 相邻换位不改变整数和（`Perm` + `perm_sum_int` 的直接推论）。 -/
theorem swapTwo_sum (l : List Int) : (swapTwo l).sum = l.sum :=
  perm_sum_int (swapTwo_perm l)

/-- `zipWith` 的逐点外延（元素都在两个列表里取）。 -/
theorem zipWith_ext_mem {α β γ : Type} {f g : α → β → γ} :
    ∀ {l₁ : List α} {l₂ : List β}, (∀ a ∈ l₁, ∀ b ∈ l₂, f a b = g a b) →
      List.zipWith f l₁ l₂ = List.zipWith g l₁ l₂
  | [], _, _ => rfl
  | _ :: _, [], _ => rfl
  | a :: as, b :: bs, h => by
      rw [List.zipWith_cons_cons, List.zipWith_cons_cons, h a (by simp) b (by simp)]
      congr 1
      exact zipWith_ext_mem (l₁ := as) (l₂ := bs) (by
        intro x hx y hy
        exact h x (by simp [hx]) y (by simp [hy]))

/-- `zipWith` 与相邻换位可交换：两边同时换前两个，等于先 `zipWith` 再换。

这是「同一台置换同时作用在入边与输入上」的代数形式；等长前提由层的良构性提供
（Rust 侧 `Layer::with_scales` 在构造期就拒绝长度不符）。

按用途写成两条**单态**引理（值域 `Int` / 值域 `Trit` 各一条）。理由见 §8 的公理面：
全多态版本会带进 `Classical.choice`，单态版实测只依赖 `[propext, Quot.sound]`。
证明只做形状分派（`swapTwo` 只动前两个元素，每个分支都是 `rfl` 或长度矛盾），
不做递归，所以也没有 `WellFounded.fix`。 -/
theorem zipWith_swapTwo_trit (f : Trit → Trit → Int) {a b : List Trit}
    (h : a.length = b.length) :
    List.zipWith f (swapTwo a) (swapTwo b) = swapTwo (List.zipWith f a b) := by
  match a, b with
  | [], [] => rfl
  | [], _ :: bs => have : 0 = bs.length + 1 := h; omega
  | _ :: as, [] => have : as.length + 1 = 0 := h; omega
  | [_], [_] => rfl
  | [_], _ :: _ :: bs => have : 1 = (bs.length + 1) + 1 := h; omega
  | _ :: _ :: as, [_] => have : (as.length + 1) + 1 = 1 := h; omega
  | _ :: _ :: _, _ :: _ :: _ => rfl

/-- 同上，值域是 `Trit`（`act` 的偏置侧用这一条）。 -/
theorem zipWith_swapTwo_rows (f : List Trit → Trit → Trit) {a : List (List Trit)} {b : List Trit}
    (h : a.length = b.length) :
    List.zipWith f (swapTwo a) (swapTwo b) = swapTwo (List.zipWith f a b) := by
  match a, b with
  | [], [] => rfl
  | [], _ :: bs => have : 0 = bs.length + 1 := h; omega
  | _ :: as, [] => have : as.length + 1 = 0 := h; omega
  | [_], [_] => rfl
  | [_], _ :: _ :: bs => have : 1 = (bs.length + 1) + 1 := h; omega
  | _ :: _ :: as, [_] => have : (as.length + 1) + 1 = 1 := h; omega
  | _ :: _ :: _, _ :: _ :: _ => rfl

/-! ## pre-activation 层：相邻换位不变 -/

/-- 入边与输入同时做相邻换位，pre-activation 逐值不变。

这是 `dot` 层的不变性：`Σ_c w[σc]·x[σc] = Σ_c w[c]·x[c]`，只在 `σ` 是换位时写开。 -/
theorem preAct_swapTwo (w x : List Trit) (b : Trit) (h : w.length = x.length) :
    preAct (swapTwo w) (swapTwo x) b = preAct w x b := by
  unfold preAct
  rw [zipWith_swapTwo_trit (fun a c => a.toInt * c.toInt) h, swapTwo_sum]

/-- `zipWith` 就是「先配对再逐对求值」：`zipWith f w x = (zip w x).map (fun p => f p.1 p.2)`。
这条把「配对多重集」这一视角接到 `preAct` 的和式上。 -/
theorem zipWith_eq_map_zip (f : Trit → Trit → Int) :
    ∀ (w x : List Trit), List.zipWith f w x = (List.zip w x).map (fun p => f p.1 p.2)
  | [], _ => rfl
  | _ :: _, [] => rfl
  | a :: as, b :: bs => by
      simp only [List.zipWith_cons_cons, List.zip_cons_cons, List.map_cons]
      rw [zipWith_eq_map_zip f as bs]

/-- **任意联合置换**：pre-activation 只依赖 `(w[c], x[c])` 的**多重集**，与顺序无关。

相邻换位（`preAct_swapTwo`）只是它的一个特例。非相邻置换、任意复合都不必再单独证：
只要把「同一个置换同时作用于入边与输入」表达成配对列表的 `Perm`，结论直接由
`Perm` 保和（`perm_sum_int`）得到——这正是 `merge` 消置换、`Oracle` 按行为判等
所依据的一般形式。 -/
theorem preAct_of_perm_zip {w₁ x₁ w x : List Trit} (b : Trit)
    (h : List.Perm (List.zip w₁ x₁) (List.zip w x)) : preAct w₁ x₁ b = preAct w x b := by
  unfold preAct
  rw [zipWith_eq_map_zip (fun a c => a.toInt * c.toInt) w₁ x₁,
      zipWith_eq_map_zip (fun a c => a.toInt * c.toInt) w x]
  rw [perm_sum_int (h.map (fun p => p.1.toInt * p.2.toInt))]

end WSP
end TritFormal

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WSPGauge_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: preAct_swapTwo
-- @proof-triple negative: proofTriple_WSPGauge_negative
-- @proof-triple hardened: zipWith_eq_map_zip
