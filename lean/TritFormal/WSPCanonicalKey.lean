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

namespace TritFormal
namespace WSP
namespace CanonicalKey

/-! ## 1. 键的字典序 -/

/-- 与 Rust `Vec<i64>::cmp` 同序的字典序：`[]` 小于任何非空表，其余逐位比较。 -/
inductive KeyLt : List Int → List Int → Prop
  /-- 首元素严格更小。 -/
  | head {a b : Int} {as bs : List Int} : a < b → KeyLt (a :: as) (b :: bs)
  /-- 首元素相同，尾部严格更小。 -/
  | tail {a : Int} {as bs : List Int} : KeyLt as bs → KeyLt (a :: as) (a :: bs)
  /-- 短表是长表的前缀。 -/
  | nil {b : Int} {bs : List Int} : KeyLt [] (b :: bs)

/-- **等长前缀的拼接单调性**：`a` 严格小于等长的 `b`，则拼上任意后缀仍严格更小。
这就是“层键更大的候选整层丢掉”的根据。 -/
theorem KeyLt.append_of_length_eq {a b : List Int} (h : KeyLt a b) :
    a.length = b.length → ∀ x y : List Int, KeyLt (a ++ x) (b ++ y) := by
  induction h with
  | head hab =>
      intro _ x y
      exact KeyLt.head hab
  | tail _ ih =>
      intro hlen x y
      exact KeyLt.tail (ih (Nat.add_right_cancel hlen) x y)
  | @nil b bs =>
      intro hlen
      exact absurd hlen.symm (Nat.succ_ne_zero bs.length)

/-- 层键相等时，先后完全由后缀决定：并列候选不能只留一个。 -/
theorem KeyLt.append_same_left (k : List Int) {x y : List Int} :
    KeyLt (k ++ x) (k ++ y) ↔ KeyLt x y := by
  induction k with
  | nil => exact Iff.rfl
  | cons a as ih =>
      constructor
      · intro h
        cases h with
        | head hab => exact absurd hab (Int.lt_irrefl a)
        | tail htail => exact ih.mp htail
      · intro h
        exact KeyLt.tail (ih.mpr h)

/-- `KeyLt` 传递：字典序的严格部分。取层内最小元要用它把“更小”串起来。 -/
theorem KeyLt.trans {a b c : List Int} (h1 : KeyLt a b) (h2 : KeyLt b c) : KeyLt a c := by
  induction h1 generalizing c with
  | head hab =>
      cases h2 with
      | head hbc => exact KeyLt.head (by omega)
      | tail _ => exact KeyLt.head hab
  | tail _ ih =>
      cases h2 with
      | head hbc => exact KeyLt.head hbc
      | tail h2' => exact KeyLt.tail (ih h2')
  | nil =>
      cases h2 with
      | head _ => exact KeyLt.nil
      | tail _ => exact KeyLt.nil

/-- `KeyLt` 是反对称的（严格序不可逆）。 -/
theorem KeyLt.asymm {a b : List Int} (h : KeyLt a b) : ¬ KeyLt b a := by
  induction h with
  | head hab =>
      intro hba
      cases hba with
      | head hba' => omega
      | tail _ => omega
  | tail _ ih =>
      intro hba
      cases hba with
      | head hab => omega
      | tail hba' => exact ih hba'
  | nil =>
      intro hba
      cases hba

/-- **等长键拼上相同后缀不改变序**：`scale` / `bias_f32` / `resid` 这些定长尾部
在所有候选上逐位相同时，比较完全由前缀（三值权重 + 三值偏置）决定。
等长前提不能去：`[0] < [0, 5]`，但拼上 `[9]` 后 `[0, 9] > [0, 5, 9]`。 -/
theorem KeyLt.append_same_right {a b : List Int} (hlen : a.length = b.length) (s : List Int) :
    KeyLt a b ↔ KeyLt (a ++ s) (b ++ s) := by
  constructor
  · intro h
    induction h with
    | head hab => exact KeyLt.head hab
    | tail _ ih => exact KeyLt.tail (ih (by simpa using hlen))
    | nil => exact absurd hlen.symm (Nat.succ_ne_zero _)
  · intro h
    induction a generalizing b with
    | nil =>
        cases b with
        | nil =>
            have h' : KeyLt s s := h
            exact absurd h' (KeyLt.asymm h')
        | cons y ys => exact Nat.noConfusion hlen
    | cons x xs ih =>
        cases b with
        | nil => exact Nat.noConfusion hlen
        | cons y ys =>
            have hlen' : xs.length = ys.length := by simpa using hlen
            simp only [List.cons_append] at h
            cases h with
            | head hab => exact KeyLt.head hab
            | tail htail => exact KeyLt.tail (ih hlen' htail)

/-- 等长时 `KeyLt` 满足三分：更小、相等、更大必居其一。搜索取 min 需要它。
不可达分支写 `Nat.noConfusion h` 而不是 `simp at h`——实测后者会把
`Classical.choice` 带进公理面。 -/
theorem KeyLt.trichotomy {b : List Int} :
    ∀ {a : List Int}, a.length = b.length → KeyLt a b ∨ a = b ∨ KeyLt b a
  | [], h => by
      cases b with
      | nil => exact Or.inr (Or.inl rfl)
      | cons y ys => exact Nat.noConfusion h
  | x :: as, h => by
      cases b with
      | nil => exact Nat.noConfusion h
      | cons y bs =>
          have hlen : as.length = bs.length := by simpa using h
          by_cases hlt : x < y
          · exact Or.inl (KeyLt.head hlt)
          · by_cases heq : x = y
            · rw [heq]
              rcases KeyLt.trichotomy (b := bs) (a := as) hlen with h' | h' | h'
              · exact Or.inl (KeyLt.tail h')
              · exact Or.inr (Or.inl (by rw [h']))
              · exact Or.inr (Or.inr (KeyLt.tail h'))
            · have hgt : y < x := by omega
              exact Or.inr (Or.inr (KeyLt.head hgt))

/-- **无长度前提的三分**：任意两条键必居“更小 / 相等 / 更大”之一。`trichotomy`
    要求等长；状态依赖搜索里不同路径的整键长度未必相同，取最小需要这个版本。 -/
theorem KeyLt.trichotomy_total : ∀ a b : List Int, KeyLt a b ∨ a = b ∨ KeyLt b a
  | [], [] => Or.inr (Or.inl rfl)
  | [], _ :: _ => Or.inl KeyLt.nil
  | _ :: _, [] => Or.inr (Or.inr KeyLt.nil)
  | x :: as, y :: bs => by
      by_cases hlt : x < y
      · exact Or.inl (KeyLt.head hlt)
      · by_cases heq : x = y
        · rw [heq]
          rcases KeyLt.trichotomy_total as bs with h | h | h
          · exact Or.inl (KeyLt.tail h)
          · exact Or.inr (Or.inl (by rw [h]))
          · exact Or.inr (Or.inr (KeyLt.tail h))
        · have hgt : y < x := by omega
          exact Or.inr (Or.inr (KeyLt.head hgt))

/-- 等长前提不能去掉：`[0]` 是 `[0, -1]` 的前缀（严格更小），但拼上 `[5]` 与 `[]`
之后反而更大。层键长度随形状变化时，“更大的层键可以丢掉”就不成立。 -/
theorem equal_length_is_necessary :
    KeyLt [0] [0, -1] ∧ ¬ KeyLt [0, 5] [0, -1] := by
  constructor
  · exact KeyLt.tail KeyLt.nil
  · intro h
    cases h with
    | head hab => omega
    | tail htail =>
        cases htail with
        | head hab => omega

/-! ## 2. 轨道变换保持层键长度 -/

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

/-- `lb` 是候选键集合 `S` 的下界：没有候选键严格小于它。 -/
def IsLayerLowerBound (S : List (List Int)) (lb : List Int) : Prop :=
  ∀ k ∈ S, ¬ KeyLt k lb

/-- **层内下界剪枝**：`best` 严格小于下界 `lb` 时，本层没有任何候选能打败 `best`。
这就是 Rust `layer_lower_bound > best_layer` 那条 `stats.bounded` 剪枝的数学内容。 -/
theorem layer_lower_bound_excludes_candidate {S : List (List Int)} {lb best : List Int}
    (hbound : IsLayerLowerBound S lb)
    (hlen : ∀ k ∈ S, k.length = lb.length)
    (hlt : KeyLt best lb) :
    ∀ k ∈ S, KeyLt best k := by
  intro k hk
  rcases KeyLt.trichotomy (b := lb) (hlen k hk) with h | h | h
  · exact absurd h (hbound k hk)
  · rw [h]
    exact hlt
  · exact KeyLt.trans hlt h

/-- 拼上等长前缀与任意后缀后结论不变：整棵子树都不含更小的整键。 -/
theorem layer_lower_bound_excludes_full_key {S : List (List Int)} {lb best pre : List Int}
    (hbound : IsLayerLowerBound S lb)
    (hlen : ∀ k ∈ S, k.length = lb.length)
    (hbestlen : best.length = lb.length)
    (hlt : KeyLt best lb) :
    ∀ k ∈ S, ∀ bestSuffix candSuffix : List Int,
      KeyLt (pre ++ best ++ bestSuffix) (pre ++ k ++ candSuffix) := by
  intro k hk bestSuffix candSuffix
  have hklt : KeyLt best k := layer_lower_bound_excludes_candidate hbound hlen hlt k hk
  have hlenEq : best.length = k.length := by rw [hbestlen, hlen k hk]
  have hpre : KeyLt (pre ++ best) (pre ++ k) :=
    (KeyLt.append_same_left pre).mpr hklt
  exact KeyLt.append_of_length_eq hpre (by simp [hlenEq]) bestSuffix candSuffix

/-! ## 5. 整棵搜索树：逐层 argmin 的叶子不会被严格击败 -/

/-- 若干层的键按顺序拼接。 -/
def concatKeys : List (List Int) → List Int
  | [] => []
  | k :: ks => k ++ concatKeys ks

/-- 搜索树的一层描述：`level` 内候选键彼此等长，`c` 是该层 argmin，`a` 是任意替代。
`chosen` / `alt` 与 `levels` 等长。 -/
inductive SearchOk : List (List (List Int)) → List (List Int) → List (List Int) → Prop
  /-- 空树。 -/
  | nil : SearchOk [] [] []
  /-- 逐层推进：本层候选等长、`c` 是 argmin、`a` 是任意替代，其余交给递归。 -/
  | cons (level : List (List Int)) (levels : List (List (List Int)))
      (c : List Int) (cs : List (List Int)) (a : List Int) (as : List (List Int)) :
      (∀ k ∈ level, ∀ k' ∈ level, k.length = k'.length) →
      c ∈ level → a ∈ level →
      (∀ k ∈ level, ¬ KeyLt k c) →
      SearchOk levels cs as →
      SearchOk (level :: levels) (c :: cs) (a :: as)

/-- 每一层各选一个候选键，长度与层数一致。这是“任意一条完整搜索路径”的抽象。 -/
inductive ChoicesOf : List (List (List Int)) → List (List Int) → Prop
  /-- 空树。 -/
  | nil : ChoicesOf [] []
  /-- 本层任取一个候选，其余层递归。 -/
  | cons (level : List (List Int)) (levels : List (List (List Int)))
      (k : List Int) (ks : List (List Int)) :
      k ∈ level → ChoicesOf levels ks → ChoicesOf (level :: levels) (k :: ks)

/-- 逐层 argmin：每层候选等长，`c` 是本层最小键，其余层递归。
与 `SearchOk` 的区别是这里不预置“替代路径”，而是让全局最小性对**任意**
`ChoicesOf` 路径成立。 -/
inductive LayerwiseArgmin : List (List (List Int)) → List (List Int) → Prop
  /-- 空树。 -/
  | nil : LayerwiseArgmin [] []
  /-- 逐层推进：本层候选等长、`c` 是 argmin，其余层递归。 -/
  | cons (level : List (List Int)) (levels : List (List (List Int)))
      (c : List Int) (cs : List (List Int)) :
      (∀ k ∈ level, ∀ k' ∈ level, k.length = k'.length) →
      c ∈ level →
      (∀ k ∈ level, ¬ KeyLt k c) →
      LayerwiseArgmin levels cs →
      LayerwiseArgmin (level :: levels) (c :: cs)

/-- **整条 DFS 链**：只要每层都取到该层的最小层键，拼出的整键就不会被任何“每层
各选一个候选”的组合严格击败。单步版是 `layer_filter_excludes_candidate`，这里沿
层数归纳：首层更小直接违背 argmin；首层相等则先后完全由后缀决定，交给归纳假设；
首层更大则由 `append_of_length_eq` 得到“整键更大”，与假设冲突。 -/
theorem levelwise_argmin_not_beaten {levels : List (List (List Int))}
    {chosen alt : List (List Int)} (h : SearchOk levels chosen alt) :
    ¬ KeyLt (concatKeys alt) (concatKeys chosen) := by
  induction h with
  | nil =>
      intro hlt
      cases hlt
  | cons level levels c cs a as hlen hc ha hmin _ ih =>
      intro hlt
      change KeyLt (a ++ concatKeys as) (c ++ concatKeys cs) at hlt
      rcases KeyLt.trichotomy (hlen a ha c hc) with hca | heq | hac
      · exact hmin a ha hca
      · rw [heq] at hlt
        exact ih ((KeyLt.append_same_left c).mp hlt)
      · exact KeyLt.asymm (KeyLt.append_of_length_eq hac (hlen c hc a ha) _ _) hlt

/-- 逐层 argmin 是 `SearchOk` 的特例（把“替代路径”取成同一条链）。 -/
theorem LayerwiseArgmin.toSearchOk {levels : List (List (List Int))}
    {chosen : List (List Int)} (h : LayerwiseArgmin levels chosen) :
    SearchOk levels chosen chosen := by
  induction h with
  | nil => exact SearchOk.nil
  | cons level levels c cs hlen hc hmin _ ih =>
      exact SearchOk.cons level levels c cs c cs hlen hc hc hmin ih

/-- **抽象搜索的全局最小性**：若每层都取本层 argmin，则拼出的整键不会被
**任意**一条完整路径（每层各选一个候选）严格击败。`levelwise_argmin_not_beaten`
只对一条预先给定的替代链成立；这里把替代链量化掉，才对应“搜索返回全局最小元”
这句话。 -/
theorem layerwise_argmin_is_global_min {levels : List (List (List Int))}
    {chosen : List (List Int)} (h : LayerwiseArgmin levels chosen) :
    ∀ alt, ChoicesOf levels alt → ¬ KeyLt (concatKeys alt) (concatKeys chosen) := by
  induction h with
  | nil =>
      intro alt halt
      cases halt with
      | nil =>
          intro hlt
          cases hlt
  | cons level levels c cs hlen hc hmin _ ih =>
      intro alt halt
      cases halt with
      | cons level' levels' a as ha htail =>
          intro hlt
          change KeyLt (a ++ concatKeys as) (c ++ concatKeys cs) at hlt
          rcases KeyLt.trichotomy (hlen a ha c hc) with hca | heq | hac
          · exact hmin a ha hca
          · rw [heq] at hlt
            exact ih as htail ((KeyLt.append_same_left c).mp hlt)
          · exact KeyLt.asymm (KeyLt.append_of_length_eq hac (hlen c hc a ha) _ _) hlt

/-! ## 6. 层内过滤不会把整层剪空 -/

/-- **argmin 存在**：非空、等长的候选键表里必有一个键，不被表里任何键严格击败。
这条让 `SearchOk` 的“本层 argmin”从假设变成可构造：过滤最多丢掉非最小元，永远
至少留下一个。 -/
theorem exists_argmin : ∀ (keys : List (List Int)), keys ≠ [] →
    (∀ k ∈ keys, ∀ k' ∈ keys, k.length = k'.length) →
    ∃ m ∈ keys, ∀ k ∈ keys, ¬ KeyLt k m
  | [], hne, _ => absurd rfl hne
  | [k], _, _ => ⟨k, List.mem_cons_self, by
      intro x hx hlt
      rcases List.mem_cons.mp hx with rfl | hnil
      · exact KeyLt.asymm hlt hlt
      · cases hnil⟩
  | k :: k' :: ks, _, hlen => by
      obtain ⟨m, hm, hmin⟩ :=
        exists_argmin (k' :: ks) (List.cons_ne_nil k' ks) (by
          intro a ha b hb
          exact hlen a (List.mem_cons_of_mem k ha) b (List.mem_cons_of_mem k hb))
      have hklen : k.length = m.length :=
        hlen k (List.mem_cons_self) m (List.mem_cons_of_mem k hm)
      rcases KeyLt.trichotomy hklen with hkm | heq | hmk
      · refine ⟨k, List.mem_cons_self, ?_⟩
        intro x hx hlt
        rcases List.mem_cons.mp hx with rfl | hx'
        · exact KeyLt.asymm hlt hlt
        · exact hmin x hx' (KeyLt.trans hlt hkm)
      · refine ⟨k, List.mem_cons_self, ?_⟩
        intro x hx hlt
        rcases List.mem_cons.mp hx with rfl | hx'
        · exact KeyLt.asymm hlt hlt
        · exact hmin x hx' (by rwa [heq] at hlt)
      · refine ⟨m, List.mem_cons_of_mem k hm, ?_⟩
        intro x hx hlt
        rcases List.mem_cons.mp hx with rfl | hx'
        · exact KeyLt.asymm hmk hlt
        · exact hmin x hx' hlt

/-- 单层版的落地：非空且等长的候选层，存在一个 argmin 使 `SearchOk` 可构造——
“逐层 argmin 的叶子”不是凭空假设。 -/
theorem searchOk_singleton {keys : List (List Int)} (hne : keys ≠ [])
    (hlen : ∀ k ∈ keys, ∀ k' ∈ keys, k.length = k'.length) :
    ∃ c, c ∈ keys ∧ SearchOk [keys] [c] [c] := by
  obtain ⟨m, hm, hmin⟩ := exists_argmin keys hne hlen
  exact ⟨m, hm, SearchOk.cons keys [] m [] m [] hlen hm hm hmin SearchOk.nil⟩

/-- **任意深度都能构造逐层 argmin**：每层非空且层内候选等长时，逐层取
`exists_argmin` 就得到一条 `LayerwiseArgmin` 链。 -/
theorem exists_layerwise_argmin (levels : List (List (List Int)))
    (hne : ∀ level ∈ levels, level ≠ [])
    (hlen : ∀ level ∈ levels, ∀ k ∈ level, ∀ k' ∈ level,
      k.length = k'.length) :
    ∃ chosen, LayerwiseArgmin levels chosen := by
  induction levels with
  | nil => exact ⟨[], LayerwiseArgmin.nil⟩
  | cons level levels ih =>
      have hlevel : level ≠ [] := hne level (by simp)
      obtain ⟨c, hc, hmin⟩ := exists_argmin level hlevel (by
        intro k hk k' hk'
        exact hlen level (by simp) k hk k' hk')
      obtain ⟨cs, hcs⟩ := ih
        (by intro l hl; exact hne l (List.mem_cons_of_mem level hl))
        (by
          intro l hl k hk k' hk'
          exact hlen l (List.mem_cons_of_mem level hl) k hk k' hk')
      exact ⟨c :: cs, LayerwiseArgmin.cons level levels c cs
        (by intro k hk k' hk'; exact hlen level (by simp) k hk k' hk')
        hc hmin hcs⟩

/-- **抽象搜索层的最小元存在且全局最小**：非空、等长的层栈必有一条逐层
argmin 链，且它不被任何完整路径严格击败。这是 `canonicalize` 逐层过滤的
抽象正确性；具体 `Net`、f32 尾部与预算截断仍在模型外。 -/
theorem exists_global_minimum (levels : List (List (List Int)))
    (hne : ∀ level ∈ levels, level ≠ [])
    (hlen : ∀ level ∈ levels, ∀ k ∈ level, ∀ k' ∈ level,
      k.length = k'.length) :
    ∃ chosen, LayerwiseArgmin levels chosen ∧
      ∀ alt, ChoicesOf levels alt →
        ¬ KeyLt (concatKeys alt) (concatKeys chosen) := by
  obtain ⟨chosen, hchosen⟩ := exists_layerwise_argmin levels hne hlen
  exact ⟨chosen, hchosen, layerwise_argmin_is_global_min hchosen⟩

/-- 枚举出的 argmin 就是层内下界：`min_layer_key` 的前提是候选非空、等长，
所以 Rust 侧那个"下界"确实是 `IsLayerLowerBound`。 -/
theorem exists_layer_lower_bound {S : List (List Int)} (hne : S ≠ [])
    (hlen : ∀ k ∈ S, ∀ k' ∈ S, k.length = k'.length) :
    ∃ lb ∈ S, IsLayerLowerBound S lb :=
  exists_argmin S hne hlen

/-! ### §7 兄弟状态去重不改变最小键

Rust `canonical` 在兄弟分支较多时按 `net_key` 去重：变换后的网络逐位相同时只展开
第一条路径（`Canonicalization::deduped`）。这一节把“子树键”抽象成
`sub : σ → List (List Int)`，证明按 `sub` 值保留首次出现不会丢掉任何可达键，
因此不改变任何下界与最小元。唯一的前提是 `sub` 是状态的函数——同一状态给出同一
子树键，这正是 `net_key` 的用法。 -/

variable {σ : Type}

/-- 兄弟去重：按 `sub` 值的首次出现保留一个代表。 -/
def dedupBySub (sub : σ → List (List Int)) : List σ → List σ
  | [] => []
  | x :: xs =>
      if xs.any (fun y => decide (sub y = sub x)) then dedupBySub sub xs
      else x :: dedupBySub sub xs

/-- 去重结果只可能变少，不会凭空造出兄弟。 -/
theorem mem_dedupBySub {sub : σ → List (List Int)} {x : σ} {l : List σ}
    (h : x ∈ dedupBySub sub l) : x ∈ l := by
  induction l with
  | nil => simp [dedupBySub] at h
  | cons y ys ih =>
      simp only [dedupBySub] at h
      split at h
      · exact List.mem_cons_of_mem y (ih h)
      · rcases List.mem_cons.mp h with rfl | h'
        · exact List.mem_cons_self
        · exact List.mem_cons_of_mem y (ih h')

/-- 每个兄弟都能在去重结果里找到一个同子树键的代表。 -/
theorem exists_mem_dedupBySub_of_mem {sub : σ → List (List Int)} {x : σ} {l : List σ}
    (h : x ∈ l) : ∃ y, y ∈ dedupBySub sub l ∧ sub y = sub x := by
  induction l generalizing x with
  | nil => simp at h
  | cons z zs ih =>
      simp only [dedupBySub]
      split
      · rename_i hany
        rcases List.mem_cons.mp h with hxz | h'
        · obtain ⟨w, hw, hwz⟩ := List.any_eq_true.mp hany
          obtain ⟨v, hv, hvz⟩ := ih hw
          have hwz' : sub w = sub z := of_decide_eq_true hwz
          exact ⟨v, hv, by rw [hxz, ← hwz']; exact hvz⟩
        · exact ih h'
      · rcases List.mem_cons.mp h with hxz | h'
        · exact ⟨z, List.mem_cons_self, by rw [hxz]⟩
        · obtain ⟨v, hv, hvz⟩ := ih h'
          exact ⟨v, List.mem_cons_of_mem z hv, hvz⟩

/-- 去重不改变可达键集合。 -/
theorem mem_flatMap_dedupBySub {sub : σ → List (List Int)} {k : List Int} {l : List σ} :
    k ∈ (dedupBySub sub l).flatMap sub ↔ k ∈ l.flatMap sub := by
  constructor
  · intro h
    obtain ⟨x, hx, hkx⟩ := List.mem_flatMap.mp h
    exact List.mem_flatMap.mpr ⟨x, mem_dedupBySub hx, hkx⟩
  · intro h
    obtain ⟨x, hx, hkx⟩ := List.mem_flatMap.mp h
    obtain ⟨y, hy, hky⟩ := exists_mem_dedupBySub_of_mem hx
    exact List.mem_flatMap.mpr ⟨y, hy, by rw [hky]; exact hkx⟩

/-- 只展开每个子树键的第一条路径，下界不变，因此最小元不变。 -/
theorem dedupBySub_lower_bound {sub : σ → List (List Int)} {m : List Int} {l : List σ}
    (h : ∀ k ∈ (dedupBySub sub l).flatMap sub, ¬ KeyLt k m) :
    ∀ k ∈ l.flatMap sub, ¬ KeyLt k m := by
  intro k hk
  exact h k ((mem_flatMap_dedupBySub (sub := sub) (l := l)).mpr hk)

/-- 反方向：全集的任何下界也是去重集的下界（去重集只取子集）。 -/
theorem dedupBySub_lower_bound_of_full {sub : σ → List (List Int)} {m : List Int}
    {l : List σ} (h : ∀ k ∈ l.flatMap sub, ¬ KeyLt k m) :
    ∀ k ∈ (dedupBySub sub l).flatMap sub, ¬ KeyLt k m := by
  intro k hk
  exact h k ((mem_flatMap_dedupBySub (sub := sub) (l := l)).mp hk)

end CanonicalKey
end WSP
end TritFormal


-- @proof-triple positive: layerKey_length_eq
-- @proof-triple negative: levelwise_argmin_not_beaten
-- @proof-triple hardened: KeyLt
