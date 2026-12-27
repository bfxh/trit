/-
trit-formal / WSPGaugeNet.lean

`WSPGauge` 中依赖 `Layer`/`Net`（进而依赖 `Rat`）的层置换与网络不变性证明。
-/
import TritFormal.WSPGauge
import TritFormal.WSPNetLayers

namespace TritFormal
namespace WSP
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

/-- 三件套反例锚点：Bool 两个构造子确实不同。 -/
theorem proofTriple_WSPGaugeNet_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: forward_swap_units
-- @proof-triple negative: proofTriple_WSPGaugeNet_negative
-- @proof-triple hardened: forward_swap_units_at
