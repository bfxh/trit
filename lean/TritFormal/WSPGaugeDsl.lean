/-
trit-formal / WSPGaugeDsl.lean

`WSPPatchDsl` 的规则是坐标级的：`write i t` 的语义是“一个点变成 `t`”，可预测但
不携带结构含义。本文件抬到结构级：规则直接作用于网络层表。

换位规则有两条：

- `swapAdjacent k`：第 `k` 层前两个输出单元整行互换 + 第 `k+1` 层前两列互换；
- `swapAdjacentRow k i`：第 `k` 层第 `i`/`i+1` 个单元整行互换 + 第 `k+1` 层对应
  两列互换。

`WSPGauge.forward_swap_units_at` / `WSPGaugeRow.forward_swap_units_row_at` 已证
这在任意前缀/后缀、任意输入上逐位不变。另有 `setScale`：只改 f32 读数的 scale，
三值前向恒等；`negateRow`：第 `k` 层第 `i` 行权重/偏置取反 + 下一层第 `i` 列取反，
由 `WSPGaugeNeg.forward_negate_units_at` 给任意前缀/后缀的前向不变。本文件把它们
包成可组合的 `GaugeRule`：`nop` / `swapAdjacent` / `swapAdjacentRow` / `negateRow`
/ `setScale` / `seq`，并给 `forward_eq`（规则执行后前向不变）与组合律。

这不是 Rust 侧解析器，也没有覆盖 `SetBias` / `SetTile`；它只证明结构级换位、
整行取反与 scale 规则的语义和组合，作为结构 DSL 的第一块。
-/

import TritFormal.WSPGaugeNeg
import Init.RCases
import Init.NotationExtra
import TritFormal.WSPNetLayers
import TritFormal.WSPGaugeNet
import TritFormal.WSPGaugeRowNet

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

/-- 在第 `layer` 层把第 `row` / `row+1` 个单元换位。 -/
def swapAdjacentRowAt : Nat → Nat → List Layer → List Layer
  | 0, _, [] => []
  | 0, _, [l] => [l]
  | 0, row, l0 :: l1 :: rest =>
      l0.swapRowsAtAdj row :: l1.swapColsAtAdj row :: rest
  | Nat.succ _, _, [] => []
  | n + 1, row, l :: ls => l :: swapAdjacentRowAt n row ls

/-- `k+1` 的展开式。 -/
theorem swapAdjacentRowAt_succ_cons (n row : Nat) (l : Layer) (ls : List Layer) :
    swapAdjacentRowAt (n + 1) row (l :: ls)
      = l :: swapAdjacentRowAt n row ls := rfl

/-- 在任意前后缀中，第 `pre.length` 层的第 `row` 个位置换位只动两层。 -/
theorem swapAdjacentRowAt_prefix (pre post : List Layer) (L0 L1 : Layer) (row : Nat) :
    swapAdjacentRowAt pre.length row (pre ++ L0 :: L1 :: post)
      = pre ++ L0.swapRowsAtAdj row :: L1.swapColsAtAdj row :: post := by
  induction pre with
  | nil => rfl
  | cons l pre ih =>
      simp only [List.length_cons, List.cons_append]
      rw [swapAdjacentRowAt_succ_cons]
      rw [ih]

/-- 第 `row` 个位置换位两次回到原层表。 -/
theorem swapAdjacentRowAt_prefix_involutive (pre post : List Layer) (L0 L1 : Layer)
    (row : Nat) :
    swapAdjacentRowAt pre.length row
      (swapAdjacentRowAt pre.length row (pre ++ L0 :: L1 :: post))
      = pre ++ L0 :: L1 :: post := by
  rw [swapAdjacentRowAt_prefix pre post L0 L1 row]
  rw [swapAdjacentRowAt_prefix pre post (L0.swapRowsAtAdj row) (L1.swapColsAtAdj row) row]
  rw [Layer.swapRowsAtAdj_involutive, Layer.swapColsAtAdj_involutive]

/-- 在第 `layer` 层把第 `row` 个单元整行取反，并取反下一层第 `row` 列。 -/
def negateRowAt : Nat → Nat → List Layer → List Layer
  | 0, _, [] => []
  | 0, _, [l] => [l]
  | 0, row, l0 :: l1 :: rest =>
      l0.negateRowAt row :: l1.negateColAt row :: rest
  | Nat.succ _, _, [] => []
  | n + 1, row, l :: ls => l :: negateRowAt n row ls

/-- `k+1` 的展开式。 -/
theorem negateRowAt_succ_cons (n row : Nat) (l : Layer) (ls : List Layer) :
    negateRowAt (n + 1) row (l :: ls) = l :: negateRowAt n row ls := rfl

/-- 在任意前后缀中，第 `pre.length` 层的第 `row` 个位置取反只动两层。 -/
theorem negateRowAt_prefix (pre post : List Layer) (L0 L1 : Layer) (row : Nat) :
    negateRowAt pre.length row (pre ++ L0 :: L1 :: post)
      = pre ++ L0.negateRowAt row :: L1.negateColAt row :: post := by
  induction pre with
  | nil => rfl
  | cons l pre ih =>
      simp only [List.length_cons, List.cons_append]
      rw [negateRowAt_succ_cons]
      rw [ih]

/-- 任意位置整行取反两次，层表回到原样。 -/
theorem negateRowAt_prefix_involutive (pre post : List Layer) (L0 L1 : Layer) (row : Nat) :
    negateRowAt pre.length row
      (negateRowAt pre.length row (pre ++ L0 :: L1 :: post))
      = pre ++ L0 :: L1 :: post := by
  rw [negateRowAt_prefix pre post L0 L1 row]
  rw [negateRowAt_prefix pre post (L0.negateRowAt row) (L1.negateColAt row) row]
  rw [Layer.negateRowAt_involutive, Layer.negateColAt_involutive]

/-! ## 2. scale 规则与规则组合 -/

/-- 把第 `layer` 层第 `row` 个 scale 改成 `value`；越界时原样返回。 -/
def setScaleAt : List Layer → Nat → Nat → Rat → List Layer
  | [], _, _, _ => []
  | l :: ls, 0, row, value => { l with s := l.s.set row value } :: ls
  | l :: ls, n + 1, row, value => l :: setScaleAt ls n row value

/-- scale 不出现在 `Layer.act` 里，所以改 scale 不改任意输入上的前向。 -/
theorem forwardLayers_setScaleAt (ls : List Layer) (layer row : Nat) (value : Rat)
    (x : List Trit) :
    forwardLayers (setScaleAt ls layer row value) x = forwardLayers ls x := by
  induction ls generalizing layer x with
  | nil => rfl
  | cons l ls ih =>
      cases layer with
      | zero =>
          simp only [setScaleAt, forwardLayers]
          rw [Layer.act_scale_indep]
      | succ n =>
          simp only [setScaleAt, forwardLayers]
          rw [ih n (l.act x)]

/-- 同一层同一行连续改两次 scale：最后一次覆盖前一次。 -/
theorem setScaleAt_setScaleAt (ls : List Layer) (layer row : Nat) (v w : Rat) :
    setScaleAt (setScaleAt ls layer row v) layer row w
      = setScaleAt ls layer row w := by
  induction ls generalizing layer with
  | nil => rfl
  | cons l ls ih =>
      cases layer with
      | zero => simp [setScaleAt, List.set_set]
      | succ n => simp [setScaleAt, ih]

/-- 结构级编辑规则。 -/
inductive GaugeRule where
  /-- 空规则。 -/
  | nop
  /-- 在第 `layer` 层交换相邻两个隐藏单元。 -/
  | swapAdjacent (layer : Nat)
  /-- 在第 `layer` 层交换第 `row` / `row+1` 个隐藏单元。 -/
  | swapAdjacentRow (layer row : Nat)
  /-- 在第 `layer` 层把第 `row` 个单元整行取反，并取反下一层第 `row` 列。 -/
  | negateRow (layer row : Nat)
  /-- 把第 `layer` 层第 `row` 个 scale 改成 `value`（只改 f32 读数）。 -/
  | setScale (layer row : Nat) (value : Rat)
  /-- 先 `first`，再 `second`。 -/
  | seq (first second : GaugeRule)

namespace GaugeRule

/-- 规则对网络的作用。 -/
def apply : GaugeRule → Net → Net
  | .nop, n => n
  | .swapAdjacent k, n => { n with layers := swapAdjacentAt k n.layers }
  | .swapAdjacentRow k row, n =>
      { n with layers := swapAdjacentRowAt k row n.layers }
  | .negateRow k row, n =>
      { n with layers := negateRowAt k row n.layers }
  | .setScale k row value, n =>
      { n with layers := setScaleAt n.layers k row value }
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
  | .swapAdjacentRow k row, n, x =>
      ∃ (pre post : List Layer) (L0 L1 : Layer),
        n.layers = pre ++ L0 :: L1 :: post ∧
        pre.length = k ∧
        L0.w.length = L0.b.length ∧
        row < L0.w.length ∧
        (∀ r ∈ L1.w, r.length = (L0.act (forwardLayers pre x)).length) ∧
        row < (L0.act (forwardLayers pre x)).length
  | .negateRow k row, n, x =>
      ∃ (pre post : List Layer) (L0 L1 : Layer),
        n.layers = pre ++ L0 :: L1 :: post ∧
        pre.length = k ∧
        L0.w.length = L0.b.length ∧
        row < L0.w.length ∧
        (∀ r ∈ L1.w, r.length = (L0.act (forwardLayers pre x)).length) ∧
        row < (L0.act (forwardLayers pre x)).length
  | .setScale _ _ value, _, _ => 0 < value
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
  | swapAdjacentRow k row =>
      rcases h with ⟨pre, post, L0, L1, hlayers, hlen, h0, hi0, hrows, hi1⟩
      rw [apply]
      simp only [Net.forward]
      rw [hlayers, ← hlen]
      simp only [swapAdjacentRowAt_prefix]
      exact forward_swap_units_row_at pre post row L0 L1 x h0 hi0 hrows hi1
  | negateRow k row =>
      rcases h with ⟨pre, post, L0, L1, hlayers, hlen, h0, hi0, hrows, hi1⟩
      rw [apply]
      simp only [Net.forward]
      rw [hlayers, ← hlen]
      simp only [negateRowAt_prefix]
      exact forward_negate_units_at pre post row L0 L1 x h0 hi0 hrows hi1
  | setScale layer row value =>
      simp only [apply, Net.forward, forwardLayers_setScaleAt]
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

/-- 任意第 `row` 个位置连换两次，网络逐位回到原样。 -/
theorem apply_swap_swap_row (pre post : List Layer) (L0 L1 : Layer) (row : Nat) :
    (GaugeRule.seq (GaugeRule.swapAdjacentRow pre.length row)
      (GaugeRule.swapAdjacentRow pre.length row)).apply
      ⟨pre ++ L0 :: L1 :: post⟩ = ⟨pre ++ L0 :: L1 :: post⟩ := by
  simp only [apply, swapAdjacentRowAt_prefix_involutive]

/-- 任意第 `row` 个位置整行取反两次，网络逐位回到原样。 -/
theorem apply_negate_negate (pre post : List Layer) (L0 L1 : Layer) (row : Nat) :
    (GaugeRule.seq (GaugeRule.negateRow pre.length row)
      (GaugeRule.negateRow pre.length row)).apply
      ⟨pre ++ L0 :: L1 :: post⟩ = ⟨pre ++ L0 :: L1 :: post⟩ := by
  simp only [apply, negateRowAt_prefix_involutive]

/-- 同一层同一行改两次 scale：最后一次覆盖前一次。 -/
theorem apply_setScale_setScale (n : Net) (layer row : Nat) (v w : Rat) :
    (GaugeRule.seq (GaugeRule.setScale layer row v)
      (GaugeRule.setScale layer row w)).apply n =
        (GaugeRule.setScale layer row w).apply n := by
  simp only [apply, setScaleAt_setScaleAt]

/-- `setScale` 的结构前提只剩正数约束；它与 Rust `SetScale` 的正 scale guard 对齐。 -/
theorem setScale_safe_iff (n : Net) (x : List Trit) (layer row : Nat) (value : Rat) :
    (GaugeRule.setScale layer row value).Safe n x ↔ 0 < value := Iff.rfl

/-- 零 scale 不满足 `Safe`。 -/
theorem setScale_zero_not_safe (n : Net) (x : List Trit) (layer row : Nat) :
    ¬ (GaugeRule.setScale layer row 0).Safe n x := by
  rw [setScale_safe_iff]
  decide

/-- `seq` 的结合律（定义上就是函数复合的结合）。 -/
theorem apply_seq_assoc (a b c : GaugeRule) (n : Net) :
    (GaugeRule.seq (GaugeRule.seq a b) c).apply n =
      (GaugeRule.seq a (GaugeRule.seq b c)).apply n := rfl

end GaugeRule

/-! ## 3. 固定夹具锚点 -/

/-- XOR 网第 0 层交换相邻单元后的层表。 -/
def xorSwapped : Net where
  layers := [xorLayer0.swapRowsAdj, xorLayer1.swapColsAdj]

/-- 规则在 XOR 网上展开成具体的两层换位。 -/
theorem xorSwap_apply :
    (GaugeRule.swapAdjacent 0).apply xorNet = xorSwapped := by
  rfl

/-- XOR 网第 0 层第 0 个单元整行取反后的层表。 -/
def xorNegated : Net where
  layers := [xorLayer0.negateRowAt 0, xorLayer1.negateColAt 0]

/-- 取反规则在 XOR 网上展开成具体的两层改写。 -/
theorem xorNegate_apply :
    (GaugeRule.negateRow 0 0).apply xorNet = xorNegated := by
  rfl

/-- 取反后的 XOR 网在四个布尔输入上与原网逐点相同（最小语义锚点）。 -/
theorem xorNegate_forward (a b : Bool) :
    Net.forward xorNegated [bit a, bit b] =
      Net.forward xorNet [bit a, bit b] := by
  cases a <;> cases b <;> decide

/-- XOR 网第 0 层第 0 个 scale 改成 1 后的网络。 -/
def xorScaled : Net where
  layers := setScaleAt xorNet.layers 0 0 1

/-- scale 规则在 XOR 网上展开成具体的单点改写。 -/
theorem xorSetScale_apply :
    (GaugeRule.setScale 0 0 1).apply xorNet = xorScaled := by
  rfl

end GaugeDsl
end WSP
end TritFormal

-- @proof-triple positive: forward_eq
-- @proof-triple negative: setScale_zero_not_safe
-- @proof-triple hardened: setScale_safe_iff
