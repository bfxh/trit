/-
trit-formal / WSPGaugeDsl.lean

`WSPPatchDsl` 的规则是坐标级的：`write i t` 的语义是“一个点变成 `t`”，可预测但
不携带结构含义。本文件抬到结构级：规则直接作用于网络层表，第一条规则是
**隐藏单元换位**——

- 第 `k` 层两个相邻输出单元整行互换（权重、偏置、scale 一起换）；
- 第 `k+1` 层对应两列互换。

`WSPGauge.forward_swap_units_at` 已证这在任意前缀/后缀、任意输入上逐位不变。
本文件把它包成可组合的 `GaugeRule`：`nop` / `swapAdjacent k` / `seq`，并给
`forward_eq`（规则执行后前向不变）与 `apply_swap_swap`（同一层连换两次回到原网）。

这不是 Rust 侧解析器，也没有覆盖 scale / 行取反 / tile；它只证明“结构级
换位规则”的语义与组合，作为结构 DSL 的第一块。
-/

import TritFormal.WSPGauge

namespace TritFormal
namespace WSP
namespace GaugeDsl

/-! ## 1. 在第 k 层交换相邻单元 -/

/-- 在第 `k` 层把相邻两行/两列互换；不足两层时原样返回。 -/
def swapAdjacentAt : Nat → List Layer → List Layer
  | 0, [] => []
  | 0, [l] => [l]
  | 0, l0 :: l1 :: rest => l0.swapRowsAdj :: l1.swapColsAdj :: rest
  | Nat.succ _, [] => []
  | n + 1, l :: ls => l :: swapAdjacentAt n ls

/-- `k+1` 的展开式（结构递归的接口）。 -/
theorem swapAdjacentAt_succ_cons (n : Nat) (l : Layer) (ls : List Layer) :
    swapAdjacentAt (n + 1) (l :: ls) = l :: swapAdjacentAt n ls := rfl

/-- 在任意前后缀中，第 `pre.length` 层的换位恰好改写 `L0` / `L1` 两层。 -/
theorem swapAdjacentAt_prefix (pre post : List Layer) (L0 L1 : Layer) :
    swapAdjacentAt pre.length (pre ++ L0 :: L1 :: post)
      = pre ++ L0.swapRowsAdj :: L1.swapColsAdj :: post := by
  induction pre with
  | nil => rfl
  | cons l pre ih =>
      simp only [List.length_cons, List.cons_append]
      rw [swapAdjacentAt_succ_cons]
      rw [ih]

/-- 同一层换位两次回到原层表（换位是对合）。 -/
theorem swapAdjacentAt_prefix_involutive (pre post : List Layer) (L0 L1 : Layer) :
    swapAdjacentAt pre.length
      (swapAdjacentAt pre.length (pre ++ L0 :: L1 :: post))
      = pre ++ L0 :: L1 :: post := by
  rw [swapAdjacentAt_prefix pre post L0 L1]
  rw [swapAdjacentAt_prefix pre post L0.swapRowsAdj L1.swapColsAdj]
  rw [Layer.swapRowsAdj_involutive, Layer.swapColsAdj_involutive]

/-! ## 2. 规则与语义 -/

/-- 结构级编辑规则。 -/
inductive GaugeRule where
  /-- 空规则。 -/
  | nop
  /-- 在第 `layer` 层交换相邻两个隐藏单元。 -/
  | swapAdjacent (layer : Nat)
  /-- 先 `first`，再 `second`。 -/
  | seq (first second : GaugeRule)

namespace GaugeRule

/-- 规则对网络的作用。 -/
def apply : GaugeRule → Net → Net
  | .nop, n => n
  | .swapAdjacent k, n => { n with layers := swapAdjacentAt k n.layers }
  | .seq first second, n => second.apply (first.apply n)

/-- 规则可执行的结构前提（按输入 `x` 参数化，因为列数检查要看前缀的实际输出）。 -/
def Safe : GaugeRule → Net → List Trit → Prop
  | .nop, _, _ => True
  | .swapAdjacent k, n, x =>
      ∃ (pre post : List Layer) (L0 L1 : Layer),
        n.layers = pre ++ L0 :: L1 :: post ∧
        pre.length = k ∧
        L0.w.length = L0.b.length ∧
        (∀ row ∈ L1.w, row.length = (L0.act (forwardLayers pre x)).length)
  | .seq first second, n, x => first.Safe n x ∧ second.Safe (first.apply n) x

/-- `nop` 是恒等。 -/
theorem apply_nop (n : Net) : (GaugeRule.nop).apply n = n := rfl

/-- `seq` 的组合语义。 -/
theorem apply_seq (first second : GaugeRule) (n : Net) :
    (GaugeRule.seq first second).apply n = second.apply (first.apply n) := rfl

/-- **结构规则的前向不变性**：在 `Safe` 前提下，规则执行后任意输入上的输出逐位不变。 -/
theorem forward_eq (r : GaugeRule) (n : Net) (x : List Trit) (h : r.Safe n x) :
    (r.apply n).forward x = n.forward x := by
  induction r generalizing n x with
  | nop => rfl
  | swapAdjacent k =>
      rcases h with ⟨pre, post, L0, L1, hlayers, hlen, h0, hrows⟩
      rw [apply]
      simp only [Net.forward]
      rw [hlayers, ← hlen]
      simp only [swapAdjacentAt_prefix]
      exact forward_swap_units_at pre post L0 L1 x h0 hrows
  | seq first second ihFirst ihSecond =>
      rcases h with ⟨hFirst, hSecond⟩
      rw [apply]
      rw [ihSecond (first.apply n) x hSecond]
      rw [ihFirst n x hFirst]

/-- 同一层连续换位两次，网络逐位回到原样。 -/
theorem apply_swap_swap (pre post : List Layer) (L0 L1 : Layer) :
    (GaugeRule.seq (GaugeRule.swapAdjacent pre.length)
      (GaugeRule.swapAdjacent pre.length)).apply
      ⟨pre ++ L0 :: L1 :: post⟩ = ⟨pre ++ L0 :: L1 :: post⟩ := by
  simp only [apply, swapAdjacentAt_prefix_involutive]

end GaugeRule

/-! ## 3. 固定夹具锚点 -/

/-- XOR 网第 0 层交换相邻单元后的层表。 -/
def xorSwapped : Net where
  layers := [xorLayer0.swapRowsAdj, xorLayer1.swapColsAdj]

/-- 规则在 XOR 网上展开成具体的两层换位。 -/
theorem xorSwap_apply :
    (GaugeRule.swapAdjacent 0).apply xorNet = xorSwapped := by
  rfl

end GaugeDsl
end WSP
end TritFormal
