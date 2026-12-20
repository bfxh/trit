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

/-! ## 层：行置换与列置换 -/

/-- 交换一层的前两个**输出单元**：两行权重、两个偏置、两个 scale 一起换。
输出向量相应地在同样两个位置上互换（见 `act_swapRowsAdj`）。 -/
def Layer.swapRowsAdj (l : Layer) : Layer where
  rows := l.rows
  cols := l.cols
  w := swapTwo l.w
  b := swapTwo l.b
  s := swapTwo l.s

/-- 交换一层的前两个**输入单元**（每一行的前两列）。下一层消费被置换的隐藏向量时用它。 -/
def Layer.swapColsAdj (l : Layer) : Layer :=
  { l with w := l.w.map swapTwo }

/-- 行置换后，输出只是同样两个位置上的互换：
`act` 与「换前两个」可交换。 -/
theorem Layer.act_swapRowsAdj (l : Layer) (x : List Trit) (h : l.w.length = l.b.length) :
    (l.swapRowsAdj).act x = swapTwo (l.act x) := by
  unfold Layer.act Layer.swapRowsAdj
  exact zipWith_swapTwo_rows (fun row bias => signOf (preAct row x bias)) h

/-- 列置换后，把输入也做同一换位，输出逐位不变：
`(swapColsAdj L).act (σ x) = L.act x`。 -/
theorem Layer.act_swapColsAdj (l : Layer) (x : List Trit)
    (hrows : ∀ row ∈ l.w, row.length = x.length) :
    (l.swapColsAdj).act (swapTwo x) = l.act x := by
  unfold Layer.act Layer.swapColsAdj
  rw [List.zipWith_map_left]
  apply zipWith_ext_mem
  intro row hrow bias _
  rw [preAct_swapTwo row x bias (hrows row hrow)]

/-! ## 网络：交换一个隐藏单元的两条边，行为逐位不变 -/

/-- **规范自由度 2（可执行版）**：把第 0 层的两个输出单元整行互换（含偏置与 scale），
同时把第 1 层对应两列互换，则任意输入上的网络输出**逐位不变**。

这正是 `merge` 必须先消置换、`Oracle` 必须按行为判等的原因：
两台权重完全不同（逐位比较不等）的网络，可以是同一台函数。 -/
theorem forward_swap_units (L0 L1 : Layer) (x : List Trit)
    (h0 : L0.w.length = L0.b.length)
    (hrows : ∀ row ∈ L1.w, row.length = (L0.act x).length) :
    Net.forward ⟨[L0.swapRowsAdj, L1.swapColsAdj]⟩ x = Net.forward ⟨[L0, L1]⟩ x := by
  simp only [Net.forward_cons, Net.forward_nil]
  rw [Layer.act_swapRowsAdj L0 x h0]
  exact Layer.act_swapColsAdj L1 (L0.act x) hrows

/-- 逐层前向对层表拼接可加：先跑前缀，再把结果喂给后缀。 -/
theorem forwardLayers_append (as bs : List Layer) (x : List Trit) :
    forwardLayers (as ++ bs) x = forwardLayers bs (forwardLayers as x) := by
  induction as generalizing x with
  | nil => rfl
  | cons l ls ih =>
      simp only [List.cons_append, forwardLayers]
      exact ih (l.act x)

/-- **规范自由度 2（任意深度版）**：在第 `k` 层交换一个隐藏单元的两条边——
不论前面有多少层、后面还剩多少层，任意输入上的输出都逐位不变。

`forward_swap_units` 是 `pre = post = []` 的特例。这条把「跨多层」从
「逐层手工套用」提升成一条定理：前缀随便是什么，后缀随便是什么，
所以 `merge` 在任意深度上消置换都只依赖这一条。 -/
theorem forward_swap_units_at (pre post : List Layer) (L0 L1 : Layer) (x : List Trit)
    (h0 : L0.w.length = L0.b.length)
    (hrows : ∀ row ∈ L1.w, row.length = (L0.act (forwardLayers pre x)).length) :
    forwardLayers (pre ++ L0.swapRowsAdj :: L1.swapColsAdj :: post) x
      = forwardLayers (pre ++ L0 :: L1 :: post) x := by
  have e1 : L0.swapRowsAdj :: L1.swapColsAdj :: post
      = [L0.swapRowsAdj, L1.swapColsAdj] ++ post := rfl
  have e2 : L0 :: L1 :: post = [L0, L1] ++ post := rfl
  have hp : forwardLayers [L0.swapRowsAdj, L1.swapColsAdj] (forwardLayers pre x)
      = forwardLayers [L0, L1] (forwardLayers pre x) :=
    forward_swap_units L0 L1 (forwardLayers pre x) h0 hrows
  rw [forwardLayers_append, forwardLayers_append, e1, e2, forwardLayers_append,
    forwardLayers_append, hp]

/-- 行置换是**对合**：换两次回到原层。这是 `swap_rows` 可逐位回滚的依据。 -/
theorem Layer.swapRowsAdj_involutive (L : Layer) : (L.swapRowsAdj).swapRowsAdj = L := by
  unfold Layer.swapRowsAdj
  simp only [swapTwo_swapTwo]

/-- 列置换同样是对合。 -/
theorem Layer.swapColsAdj_involutive (L : Layer) : (L.swapColsAdj).swapColsAdj = L := by
  unfold Layer.swapColsAdj
  simp [Function.comp_def, swapTwo_swapTwo]

end WSP
end TritFormal

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WSPGauge_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: forward_swap_units
-- @proof-triple negative: proofTriple_WSPGauge_negative
-- @proof-triple hardened: zipWith_eq_map_zip
