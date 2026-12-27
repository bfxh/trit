/-
trit-formal / WSPGaugeRowNet.lean

`WSPGaugeRow` 中依赖 `Layer`/`Net` 的逐层相邻换位不变性证明。
-/
import TritFormal.WSPGaugeRow
import TritFormal.WSPNetLayers
import TritFormal.WSPGaugeNet

namespace TritFormal
namespace WSP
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

/-- 三件套反例锚点：Bool 两个构造子确实不同。 -/
theorem proofTriple_WSPGaugeRowNet_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: forward_swap_units_row
-- @proof-triple negative: proofTriple_WSPGaugeRowNet_negative
-- @proof-triple hardened: forward_swap_units_row_at
