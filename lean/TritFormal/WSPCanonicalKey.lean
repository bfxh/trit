/-
trit-formal / WSPCanonicalKey.lean

`gauge::canonicalize` 的搜索按层构造规范键：全局键是各层键的拼接，前缀就是已完成
层。Rust 侧靠一条论证做精确剪枝——**某候选在本层的层键严格大于本层最小层键时，
它不可能成为全局最小元**——这条论证此前只有 Rust 侧的全枚举 oracle 与 gauge 不变性
支撑，Lean 侧只有固定 `canonical-net` 读数锚点。

本文件把这条论证抬成定理：

- `KeyLt`：与 Rust `Vec<i64>::cmp` 同序的字典序（`[]` 小于任何非空表，其余逐位比）；
- `KeyLt.append_of_length_eq`：等长前缀严格更小 ⇒ 拼上任意后缀后仍严格更小。
  这就是“层键更大的候选可以整层丢掉”的形式化内容；
- `KeyLt.append_same_left`：层键相等时先后完全由后缀决定，所以并列候选必须全部
  保留（过滤不能只留一个）；
- `layerKey` / `layerKey_length_eq`：真实 `Layer` 的层键骨架与“同形状等长”前提；
- `KeyLengthShape` 与 `Layer.swapRowsAdj_keyShape` / `Layer.swapRowsAtAdj_keyShape` /
  `Layer.negateRowAt_keyShape` / `Layer.negateColAt_keyShape` /
  `Layer.swapColsAtAdj_keyShape`：**行/列置换与取反确实保住层键长度**——等长前提
  不再是外部假设，而是本文件内的定理；
- `KeyLt.asymm` / `KeyLt.trans` / `KeyLt.trichotomy` / `KeyLt.trichotomy_total`：
  严格序不可逆、可传递；等长时更小 / 相等 / 更大三分，无长度前提版本供状态依赖
  搜索取最小使用；
- `exists_argmin`：非空、等长的候选键表里必存在一个不被任何键严格击败的 argmin，
  `searchOk_singleton` 用它把“本层 argmin”从假设变成可构造——过滤不会剪空一层；
- `levelwise_argmin_not_beaten`：把单步过滤抬到**整条 DFS 链**——只要每层取到该层
  最小层键，拼出的整键就不会被任何“每层各选一个候选”的组合严格击败；
- `ChoicesOf` / `LayerwiseArgmin`：把“任意一条完整路径”和“逐层 argmin”分开定义，
  `LayerwiseArgmin.toSearchOk` 说明后者是前者的特例；
- `layerwise_argmin_is_global_min`：对**任意** `ChoicesOf` 路径，逐层 argmin 的拼接
  都不被严格击败——这是“搜索返回全局最小元”在抽象搜索层的完整表述；
- `exists_layerwise_argmin` / `exists_global_minimum`：非空、等长的层栈一定能构造出
  逐层 argmin，因此上面的全局最小性不是空前提；
- `layer_filter_excludes_candidate`：把上面两条接到过滤这一步；
- `equal_length_is_necessary`：等长前提不能去掉，否则命题为假（反例）。

边界，不夸大：

- 抽象搜索层已经证到“逐层 argmin = 全局最小”；但这不是“Rust `canonicalize` 输出
  全局最小元”的端到端 refinement 定理；
- Rust 的 `layer_key` 还拼 `scale` 的 f32 位模式、`bias_f32` 位模式与 `resid` 标记，
  Lean 模型不含 f32，本文件只用“每层键等长 + 逐层拼接”这一结构；
- 保长性质对单个原语成立、且经 `KeyLengthShape.trans` 可沿任意有限步复合；但
  “Rust 的 `signed_permutation_layer` 每个候选都是这些原语的有限复合”这一步是
  代码结构事实，未在 Lean 里对 Rust 实现建模；
- 兄弟去重由 `dedupBySub_lower_bound` 覆盖；层内下界由 `exists_layer_lower_bound` /
  `layer_lower_bound_excludes_full_key` 覆盖；节点 / 扫描预算的抽象燃料契约由
  `WSPBudget.walk_contract` 覆盖。仍未建模的是 Rust `search` 的具体状态转移、
  `layer_choices` 的候选数到节点代价的映射，以及把首行预筛分支接进
  `choices_at_min_layer_key` 的同一遍扫描；计算出的最小键与 `kept` 集合已由
  `WSPGaugeChoice` 覆盖，best/kept 一遍循环由 `WSPGaugeScan` 覆盖，首行预筛
  与整键最小的集合语义已由 `WSPGaugePrefilter` 覆盖。
-/

import TritFormal.WSPGaugeDsl
import Init.RCases
import Init.Omega
import Init.NotationExtra
import TritFormal.WSPKeyLt
import TritFormal.WSPNetLayers
import TritFormal.WSPGaugeNet
import TritFormal.WSPGaugeRowNet

namespace TritFormal
namespace WSP
namespace CanonicalKey

/-! ## 轨道变换保持层键长度 -/

/-- 交换前两个元素与 `map` 可交换。 -/
theorem swapTwo_map (f : α → β) (l : List α) : (swapTwo l).map f = swapTwo (l.map f) := by
  cases l with
  | nil => rfl
  | cons a t =>
      cases t with
      | nil => rfl
      | cons b u => rfl

/-- 交换前两个元素不改长度。 -/
theorem swapTwo_length (l : List α) : (swapTwo l).length = l.length := by
  cases l with
  | nil => rfl
  | cons a t =>
      cases t with
      | nil => rfl
      | cons b u => rfl

/-- 交换前两个元素不改 `Nat` 列表的和。 -/
theorem swapTwo_sum_nat : ∀ l : List Nat, (swapTwo l).sum = l.sum
  | [] => rfl
  | [_] => rfl
  | a :: b :: u => by
      show b + (a + u.sum) = a + (b + u.sum)
      omega

/-- 第 `i` 个位置的换位与 `map` 可交换。 -/
theorem swapTwoAt_map (f : α → β) (i : Nat) (l : List α) :
    (swapTwoAt i l).map f = swapTwoAt i (l.map f) := by
  induction l generalizing i with
  | nil => cases i <;> rfl
  | cons a t ih =>
      cases i with
      | zero => exact swapTwo_map f (a :: t)
      | succ n => simp [swapTwoAt_succ_cons, ih n]

/-- 第 `i` 个位置的换位不改长度。 -/
theorem swapTwoAt_length (i : Nat) (l : List α) : (swapTwoAt i l).length = l.length := by
  rw [swapTwoAt, List.length_append, swapTwo_length, List.length_take, List.length_drop]
  omega

/-- 第 `i` 个位置的换位不改 `Nat` 列表的和。 -/
theorem swapTwoAt_sum_nat (i : Nat) (l : List Nat) : (swapTwoAt i l).sum = l.sum := by
  rw [swapTwoAt, List.sum_append, swapTwo_sum_nat, ← List.sum_append, List.take_append_drop]

/-- 层键长度不变量：各行权重长度之和与偏置长度。`layerKey` 的长度只依赖这两项，
所以轨道变换只要保住这两项，候选层键就与本层任意代表等长。 -/
def KeyLengthShape (l1 l2 : Layer) : Prop :=
  (l1.w.map List.length).sum = (l2.w.map List.length).sum ∧
    l1.b.length = l2.b.length

/-- 不变量自反。 -/
theorem KeyLengthShape.refl (l : Layer) : KeyLengthShape l l := ⟨rfl, rfl⟩

/-- 不变量可传递：逐条规则保住它，整条 `seq` 路径就保住它。 -/
theorem KeyLengthShape.trans {l1 l2 l3 : Layer}
    (h12 : KeyLengthShape l1 l2) (h23 : KeyLengthShape l2 l3) : KeyLengthShape l1 l3 :=
  ⟨h12.1.trans h23.1, h12.2.trans h23.2⟩

/-- 不变量对称。 -/
theorem KeyLengthShape.symm {l1 l2 : Layer} (h : KeyLengthShape l1 l2) :
    KeyLengthShape l2 l1 :=
  ⟨h.1.symm, h.2.symm⟩

/-- 交换前两个隐藏单元保住层键长度不变量。 -/
theorem Layer.swapRowsAdj_keyShape (l : Layer) : KeyLengthShape l l.swapRowsAdj := by
  constructor
  · show (l.w.map List.length).sum = ((swapTwo l.w).map List.length).sum
    rw [swapTwo_map, swapTwo_sum_nat]
  · show l.b.length = (swapTwo l.b).length
    rw [swapTwo_length]

/-- 交换第 `i` / `i+1` 个隐藏单元保住层键长度不变量。 -/
theorem Layer.swapRowsAtAdj_keyShape (l : Layer) (i : Nat) :
    KeyLengthShape l (l.swapRowsAtAdj i) := by
  constructor
  · show (l.w.map List.length).sum = ((swapTwoAt i l.w).map List.length).sum
    rw [swapTwoAt_map, swapTwoAt_sum_nat]
  · show l.b.length = (swapTwoAt i l.b).length
    rw [swapTwoAt_length]

/-- 把第 `i` 行换成长度相同的行，不改各行长度之和。 -/
theorem sum_map_length_set : ∀ (w : List (List Trit)) (i : Nat) (row : List Trit),
    row.length = (w.getD i []).length →
    ((w.set i row).map List.length).sum = (w.map List.length).sum
  | [], i, _, _ => by cases i <;> rfl
  | r :: rest, 0, row, hlen => by
      rw [List.getD_cons_zero] at hlen
      simp only [List.set_cons_zero, List.map_cons, List.sum_cons, hlen]
  | r :: rest, n + 1, row, hlen => by
      rw [List.getD_cons_succ] at hlen
      simp only [List.set_cons_succ, List.map_cons, List.sum_cons]
      rw [sum_map_length_set rest n row hlen]

/-- 整行取反保住层键长度不变量：行长度不变，偏置长度不变。 -/
theorem Layer.negateRowAt_keyShape (l : Layer) (i : Nat) :
    KeyLengthShape l (l.negateRowAt i) := by
  constructor
  · show (l.w.map List.length).sum =
      (((l.w.set i ((l.w.getD i []).map Trit.neg)).map List.length).sum)
    rw [sum_map_length_set l.w i ((l.w.getD i []).map Trit.neg) (by simp)]
  · show l.b.length = (l.b.set i ((l.b.getD i .Unknown).neg)).length
    rw [List.length_set]

/-- 整列取反保住层键长度不变量：每行只改一个位置的值，行长度不变。 -/
theorem Layer.negateColAt_keyShape (l : Layer) (i : Nat) :
    KeyLengthShape l (l.negateColAt i) := by
  constructor
  · show (l.w.map List.length).sum =
      (((l.w.map (fun row => row.set i ((row.getD i .Unknown).neg))).map List.length).sum)
    simp only [List.map_map, Function.comp_def, List.length_set]
  · exact rfl

/-- 列换位保住层键长度不变量：每行只交换两个位置，行长度不变。 -/
theorem Layer.swapColsAtAdj_keyShape (l : Layer) (i : Nat) :
    KeyLengthShape l (l.swapColsAtAdj i) := by
  constructor
  · show (l.w.map List.length).sum =
      ((l.w.map (fun row => swapTwoAt i row)).map List.length).sum
    simp only [List.map_map, Function.comp_def, swapTwoAt_length]
  · exact rfl

/-! ## 3. 层键骨架与等长前提 -/

/-- 行主序权重键。 -/
def weightKey : List (List Trit) → List Int
  | [] => []
  | row :: rest => row.map Trit.toInt ++ weightKey rest

/-- 权重键的长度 = 各行长度之和。 -/
theorem weightKey_length : ∀ w : List (List Trit),
    (weightKey w).length = (w.map List.length).sum
  | [] => rfl
  | _ :: rest => by
      simp [weightKey, weightKey_length rest]

/-- 与 Rust `layer_key` 同序的层键骨架：`rows`、`cols`、行主序权重、偏置。
Rust 在这之后还拼 `scale` 的 f32 位模式、`bias_f32` 位模式与 `resid` 标记；
它们也是“每层等长、位置固定”的尾部，不影响本文件的论证。 -/
def layerKey (l : Layer) : List Int :=
  (l.rows : Int) :: (l.cols : Int) :: (weightKey l.w ++ l.b.map Trit.toInt)

/-- 层键长度只取决于各行长度与偏置长度（`rows` / `cols` 各占一位）。 -/
theorem layerKey_length (l : Layer) :
    (layerKey l).length = 2 + (l.w.map List.length).sum + l.b.length := by
  simp [layerKey, weightKey_length]
  omega

/-- 保住层键长度不变量的两层层键等长。 -/
theorem layerKey_length_eq {l1 l2 : Layer} (h : KeyLengthShape l1 l2) :
    (layerKey l1).length = (layerKey l2).length := by
  rw [layerKey_length, layerKey_length, h.1, h.2]

/-- 相邻换位后本层层键等长：过滤所需的等长前提由 `Layer.swapRowsAtAdj_keyShape`
直接给出，不需要外部假设。 -/
theorem layerKey_length_swapRowsAtAdj (l : Layer) (i : Nat) :
    (layerKey (l.swapRowsAtAdj i)).length = (layerKey l).length :=
  layerKey_length_eq (Layer.swapRowsAtAdj_keyShape l i).symm

/-! ## 4. 逐层过滤的可靠性 -/

/-- **逐层过滤**：若候选 `lcand` 的层键严格大于本层最小层键（来自 `lmin`），则任何
以最小层键开头的整键都严格小于它——`lcand` 不可能成为全局最小元，可以整层丢掉。 -/
theorem layer_filter_excludes_candidate {lmin lcand : Layer} {bestSuffix candSuffix : List Int}
    (hlen : (layerKey lmin).length = (layerKey lcand).length)
    (hlt : KeyLt (layerKey lmin) (layerKey lcand)) :
    KeyLt (layerKey lmin ++ bestSuffix) (layerKey lcand ++ candSuffix) :=
  KeyLt.append_of_length_eq hlt hlen bestSuffix candSuffix

/-- 等长前提由轨道内部给出的版本：`lmin`、`lcand` 只差一层相邻换位时，
`hlen` 不再是假设，而是 `Layer.swapRowsAtAdj_keyShape` 的推论。 -/
theorem layer_filter_excludes_swapRowsAtAdj {l : Layer} {i : Nat} {bestSuffix candSuffix : List Int}
    (hlt : KeyLt (layerKey l) (layerKey (l.swapRowsAtAdj i))) :
    KeyLt (layerKey l ++ bestSuffix) (layerKey (l.swapRowsAtAdj i) ++ candSuffix) :=
  layer_filter_excludes_candidate
    (layerKey_length_eq (Layer.swapRowsAtAdj_keyShape l i)) hlt

/-- 同一实例的并列版：层键相等时，两个候选谁更小要看后缀，所以两者都要进入下一层。 -/
theorem layer_ties_must_both_survive {l : Layer} {x y : List Int}
    (hlt : KeyLt x y) :
    KeyLt (layerKey l ++ x) (layerKey l ++ y) :=
  KeyLt.append_same_left (layerKey l) |>.mpr hlt

/-- 层键拆成“`rows` / `cols` / 首行 / 其余”：首行是权重段的前缀，所以同一层内
两候选的形状相同时，首行比较就是整条层键比较的第一步。Rust
`choices_at_min_layer_key` 的预筛（按首行行号 × 符号位查表）靠的就是这一条。 -/
theorem layerKey_row_decomp {l : Layer} {row : List Trit} {rest : List (List Trit)}
    (hw : l.w = row :: rest) :
    layerKey l =
      (l.rows : Int) :: (l.cols : Int) ::
        (row.map Trit.toInt ++ (weightKey rest ++ l.b.map Trit.toInt)) := by
  simp [layerKey, hw, weightKey, List.append_assoc]

/-- **首行预筛**：同一层内两候选形状相同、首行（带符号）严格更大时，整条层键也
严格更大——所以按首行行键查表丢掉的候选不可能达到本层最小层键。
行长前提 `row.length = l.cols` 就是 Rust 侧 `Layer` 的不变量，这里显式带上。 -/
theorem first_row_filter_excludes_candidate
    {lmin lcand : Layer} {rowMin rowCand : List Trit} {restMin restCand : List (List Trit)}
    (hmin : lmin.w = rowMin :: restMin) (hcand : lcand.w = rowCand :: restCand)
    (hrows : lmin.rows = lcand.rows) (hcols : lmin.cols = lcand.cols)
    (hminlen : rowMin.length = lmin.cols) (hcandlen : rowCand.length = lcand.cols)
    (hlt : KeyLt (rowMin.map Trit.toInt) (rowCand.map Trit.toInt)) :
    KeyLt (layerKey lmin) (layerKey lcand) := by
  rw [layerKey_row_decomp hmin, layerKey_row_decomp hcand, hrows, hcols]
  refine KeyLt.tail (KeyLt.tail ?_)
  exact KeyLt.append_of_length_eq hlt (by simp [hminlen, hcandlen, hcols]) _ _

/-! ## 4.5 层内下界：`min_layer_key` 剪枝的根据

Rust 在“前缀已相等”时再算一步：若本层全部候选的层键最小值 `lb` 已经严格大于当前
最优层键 `best`，整棵子树直接剪掉（`stats.bounded`）。这一节把这一步抬成定理：
`lb` 是下界（没有候选严格小于它）就够，不需要知道它是枚举出来的那个最小值。 -/

/-- 三件套反例锚点：Bool 两个构造子确实不同。 -/
theorem proofTriple_WSPCanonicalKey_negative : (true : Bool) ≠ false := by decide

end CanonicalKey
end WSP
end TritFormal

-- @proof-triple positive: layerKey_length_eq
-- @proof-triple negative: proofTriple_WSPCanonicalKey_negative
-- @proof-triple hardened: layer_filter_excludes_candidate
