/-
trit-formal / WSPCanonicalWritebackChecked.lean

`WSPCanonicalWritebackPath` 已把 first-min 选中的状态写成完整 `GaugeRule` 列表，
`WSPGaugeRuleCandidateCheck` 已证单层候选规则序列逐条通过 `SafeChecked`。本文件
把这两段接成整条选中路径：zipper 走到的每一步都满足 `SafeChecked` 所需的
相邻层列数对齐，于是选中规则表逐条通过加强版检查。

- `AdjacentColsFrom` / `AdjacentCols`：整栈相邻层 `l.cols = prev.rows` 的不变量
  （按前驱逐层递归，选中的第一层没有前驱）；
- `adjacentColsFrom_head_congr` / `adjacentColsFrom_pair` /
  `adjacentColsFrom_replace` / `adjacentCols_replace`：只依赖 `rows` / `cols`
  的替换与拆分引理；
- `adjacentCols_split`：任意拆分处的相邻对都满足 `L1.cols = l.rows`；
- `candidateLayer_rows/cols`、`candidateNextLayer_rows/cols`：候选层与下一层的
  行列数不变；
- `adjacentCols_step`：一步候选后整栈仍相邻对齐；
- `RowsPositive`：每层 `0 < rows`，真实网络的最小形状前提；
- `cols_eq_of_shape` / `adjacentCols_of_stackShaped`：`StackShaped` +
  `RowsPositive` 推出 `AdjacentCols`；
- `adjacentCols_start`：`normalizeNet` 起点就相邻对齐；
- `run_checked`：整条合法索引路径的规则表逐条通过 `SafeChecked`；
- `selected_writeback_rules_checked`：first-min 选中的网存在完整规则表，写回
  选中状态、逐条通过 `SafeChecked`、且前向输出逐位不变。

边界：`AdjacentCols` **不能**由 `StackShaped` 单独推出——`Shape` 只约束
`L1.w` 的行长，若 `L1.rows = 0` 则 `L1.w` 为空、`L1.cols` 完全自由；
`SafeChecked` 只要求局部 `Shape` 与行列边界，本身不推出 `L1.cols = l.rows`，
候选编号的界仍需要 `AdjacentCols` 提供的列对齐（`stackShaped_not_imp_adjacentCols`
给了两层的具体反例）。所以定理带 `RowsPositive` 前提；它不是额外假设，而是
Rust 构造器的形状不变量：`Layer::with_scales` 对 `rows == 0 || cols == 0`
直接返回 `Error::EmptyLayer`。`SafeChecked` 与 Rust `check` 在 f32 有限性、
`bias_f32` 与 `Patch` 事务上的差别仍未建模；残差层守卫由
`WSPGaugeRuleCheck.SafeCheckedPlain` 外部掩码表达（候选规则本身在无残差层上
通过普通 `SafeChecked`）。候选规则里不含 `setScale`。`AdjacentCols` 系列与
`run_checked` 无 `Classical.choice`；`selected_writeback_rules_checked` 与既有
`selected_writeback*` 一样，从搜索选中定理继承 `Classical.choice`。
-/

import TritFormal.WSPCanonicalWritebackPath
import TritFormal.WSPGaugeRuleCandidateCheck
import Init.RCases
import Init.Omega
import Init.NotationExtra
import TritFormal.WSPNetLayers

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace Writeback

open TritFormal.WSP
open TritFormal.WSP.CanonicalKey
open TritFormal.WSP.GaugeDsl
open TritFormal.WSP.GaugeCandidate
open TritFormal.WSP.GaugePrefilter
open TritFormal.WSP.GaugeRuleNet
open TritFormal.WSP.GaugeRuleSafe
open TritFormal.WSP.GaugeRuleCandidateCheck
open TritFormal.WSP.GaugeSearch.StateSearch
open TritFormal.WSP.GaugeSearch.StatePath
open TritFormal.WSP.GaugeSearch.NormalizeSearch
open TritFormal.WSP.GaugeSearch.NetZipper
open TritFormal.WSP.GaugeSearch.BestSearch

/-! ## 1. 相邻层列数对齐 -/

/-- 从 `prev` 之后开始逐层检查：每层 `cols` 等于前一层 `rows`。 -/
def AdjacentColsFrom (prev : Layer) : List Layer → Prop
  | [] => True
  | l :: rest => l.cols = prev.rows ∧ AdjacentColsFrom l rest

/-- 整栈相邻对齐：第一层没有前驱，其余层逐层对齐。 -/
def AdjacentCols : List Layer → Prop
  | [] => True
  | l :: rest => AdjacentColsFrom l rest

/-- 只换前驱的 `rows`，逐层对齐不变。 -/
theorem adjacentColsFrom_head_congr {prev prev' : Layer} :
    ∀ {rest : List Layer}, prev'.rows = prev.rows →
      AdjacentColsFrom prev rest → AdjacentColsFrom prev' rest
  | [], _, _ => trivial
  | _ :: _, hrows, h => ⟨by rw [h.1, hrows], adjacentColsFrom_head_congr rfl h.2⟩

/-- 把相邻两层换成行列数相同的两层，逐层对齐不变。 -/
theorem adjacentColsFrom_pair (post : List Layer) (l l' L1 L1' : Layer)
    (hr : l'.rows = l.rows) (hr1 : L1'.rows = L1.rows) (hc1 : L1'.cols = L1.cols)
    (h : AdjacentColsFrom l (L1 :: post)) :
    AdjacentColsFrom l' (L1' :: post) := by
  rcases h with ⟨h1, h2⟩
  refine ⟨by rw [hc1, h1, hr], ?_⟩
  exact adjacentColsFrom_head_congr hr1 h2

/-- 前缀不动，只把当前相邻两层换成行列数相同的两层。 -/
theorem adjacentColsFrom_replace (prev : Layer) (pre post : List Layer)
    (l l' L1 L1' : Layer)
    (hr : l'.rows = l.rows) (hc : l'.cols = l.cols)
    (hr1 : L1'.rows = L1.rows) (hc1 : L1'.cols = L1.cols) :
    AdjacentColsFrom prev (pre ++ l :: L1 :: post) →
      AdjacentColsFrom prev (pre ++ l' :: L1' :: post) := by
  induction pre generalizing prev with
  | nil =>
      exact fun h => ⟨by rw [hc, h.1],
        adjacentColsFrom_pair post l l' L1 L1' hr hr1 hc1 h.2⟩
  | cons p ps ih => exact fun h => ⟨h.1, ih (prev := p) h.2⟩

/-- 同上，去掉前驱：整栈相邻对齐的版本。 -/
theorem adjacentCols_replace (pre post : List Layer) (l l' L1 L1' : Layer)
    (hr : l'.rows = l.rows) (hc : l'.cols = l.cols)
    (hr1 : L1'.rows = L1.rows) (hc1 : L1'.cols = L1.cols)
    (h : AdjacentCols (pre ++ l :: L1 :: post)) :
    AdjacentCols (pre ++ l' :: L1' :: post) := by
  cases pre with
  | nil => exact adjacentColsFrom_pair post l l' L1 L1' hr hr1 hc1 h
  | cons p ps => exact adjacentColsFrom_replace p ps post l l' L1 L1' hr hc hr1 hc1 h

/-- 逐层对齐在任意拆分处给出 `L1.cols = l.rows`。 -/
theorem adjacentColsFrom_split (prev : Layer) :
    ∀ (pre : List Layer) (l L1 : Layer) (post : List Layer),
      AdjacentColsFrom prev (pre ++ l :: L1 :: post) → L1.cols = l.rows
  | [], _, _, _, h => h.2.1
  | _ :: ps, l, L1, post, h => adjacentColsFrom_split _ ps l L1 post h.2

/-- 整栈相邻对齐在任意拆分处给出 `L1.cols = l.rows`。 -/
theorem adjacentCols_split (pre : List Layer) (l L1 : Layer) (post : List Layer)
    (h : AdjacentCols (pre ++ l :: L1 :: post)) : L1.cols = l.rows := by
  cases pre with
  | nil => exact h.1
  | cons p ps => exact adjacentColsFrom_split p ps l L1 post h

/-! ## 2. 一步候选保持相邻对齐 -/

/-- 候选层行数不变。 -/
theorem candidateLayer_rows (l : Layer) (i : Nat) : (candidateLayer l i).rows = l.rows :=
  rfl

/-- 候选层列数不变。 -/
theorem candidateLayer_cols (l : Layer) (i : Nat) : (candidateLayer l i).cols = l.cols :=
  rfl

/-- 候选作用后的下一层行数不变。 -/
theorem candidateNextLayer_rows (l L1 : Layer) (i : Nat) :
    (candidateNextLayer L1 l i).rows = L1.rows := by
  unfold candidateNextLayer
  rw [Layer.applyColNegs_rows, Layer.applyColSwaps_rows]

/-- 候选作用后的下一层列数不变。 -/
theorem candidateNextLayer_cols (l L1 : Layer) (i : Nat) :
    (candidateNextLayer L1 l i).cols = L1.cols := by
  unfold candidateNextLayer
  rw [Layer.applyColNegs_cols, Layer.applyColSwaps_cols]

/-- 走一步候选后整栈仍相邻对齐。 -/
theorem adjacentCols_step (pre post : List Layer) (l L1 : Layer) (i : Nat)
    (h : AdjacentCols (pre ++ l :: L1 :: post)) :
    AdjacentCols ((step (pre, l :: L1 :: post) i).1 ++
      (step (pre, l :: L1 :: post) i).2) := by
  have h' := adjacentCols_replace pre post l (candidateLayer l i) L1
    (candidateNextLayer L1 l i) (candidateLayer_rows l i) (candidateLayer_cols l i)
    (candidateNextLayer_rows l L1 i) (candidateNextLayer_cols l L1 i) h
  simpa [step, List.append_assoc] using h'

/-! ## 3. 从真实层栈推出相邻对齐 -/

/-- 每层至少一行。对应 Rust `Layer::with_scales` 的形状不变量：`rows == 0 ||
    cols == 0` 直接返回 `Error::EmptyLayer`，因此真实网一定满足它。 -/
def RowsPositive (L : List Layer) : Prop := ∀ l ∈ L, 0 < l.rows

/-- `Shape` + 后层形状 + 后层非空行，推出后层列数等于前层行数。 -/
theorem cols_eq_of_shape (l L1 : Layer) (h : Shape l L1) (hl1 : LayerShaped L1)
    (hpos : 0 < L1.rows) : L1.cols = l.rows := by
  have hlen : 0 < L1.w.length := by rw [hl1.1]; exact hpos
  have h1 : (L1.w[0]).length = l.rows := h.2.2 _ (List.getElem_mem hlen)
  have h2 : (L1.w[0]).length = L1.cols := hl1.2.2.1 _ (List.getElem_mem hlen)
  omega

/-- 逐层对齐的前驱版本：`StackShaped` 加 `RowsPositive` 给出每一对相邻层对齐。 -/
theorem adjacentColsFrom_of_stackShaped (prev x : Layer) (xs : List Layer)
    (hshape : Shape prev x) (hstack : StackShaped (x :: xs))
    (hpos : RowsPositive (x :: xs)) :
    AdjacentColsFrom prev (x :: xs) := by
  have hx : LayerShaped x := stackShaped_stateShaped (x :: xs) hstack x (by simp)
  refine ⟨cols_eq_of_shape prev x hshape hx (hpos x (by simp)), ?_⟩
  cases xs with
  | nil => trivial
  | cons y ys =>
      exact adjacentColsFrom_of_stackShaped x y ys hstack.2.1 hstack.2.2
        (fun z hz => hpos z (by simp [hz]))

/-- 整栈：`StackShaped` 加 `RowsPositive` 推出相邻对齐。 -/
theorem adjacentCols_of_stackShaped :
    ∀ (L : List Layer), StackShaped L → RowsPositive L → AdjacentCols L
  | [], _, _ => trivial
  | [_], _, _ => trivial
  | _ :: _ :: _, h, hpos =>
      adjacentColsFrom_of_stackShaped _ _ _ h.2.1 h.2.2
        (fun z hz => hpos z (by simp [hz]))

/-- `RowsPositive` 不能省：只有后层 `rows = 0` 时 `cols` 完全自由，`StackShaped`
    仍然成立。 -/
theorem stackShaped_not_imp_adjacentCols :
    ∃ L : List Layer, StackShaped L ∧ ¬ AdjacentCols L := by
  refine ⟨[{ rows := 1, cols := 3, w := [[.False, .False, .False]], b := [.False], s := [1] },
    { rows := 0, cols := 7, w := [], b := [], s := [] }], ?_, ?_⟩
  · simp [StackShaped, LayerShaped, Shape]
  · simp [AdjacentCols, AdjacentColsFrom]

/-- 一层 normalize 的列动作不改下一层行数。 -/
theorem layerNormalizeNext_rows (l L1 : Layer) :
    (layerNormalizeNext l L1).rows = L1.rows := by
  unfold layerNormalizeNext
  rw [Layer.applyColSwaps_rows, Layer.applyColNegs_rows]

/-- 层数不变：`normalizeLayers` 保住每层行数。 -/
theorem rowsPositive_normalizeLayersStateful (l : Layer) :
    ∀ (rest : List Layer), 0 < l.rows → RowsPositive rest →
      RowsPositive (normalizeLayersStateful l rest)
  | [], hl, _ => by
      intro x hx
      simp only [normalizeLayersStateful, List.mem_singleton] at hx
      subst hx
      simpa [unitScaleLayer] using hl
  | L1 :: rest, hl, hrest => by
      intro x hx
      simp only [normalizeLayersStateful, List.mem_cons] at hx
      rcases hx with rfl | hx
      · simpa [layerNormalizeTarget_rows] using hl
      · refine rowsPositive_normalizeLayersStateful (layerNormalizeNext l L1) rest ?_ ?_ x hx
        · rw [layerNormalizeNext_rows]
          exact hrest L1 (by simp)
        · intro y hy
          exact hrest y (by simp [hy])

/-- `normalizeLayers` 保住每层行数为正。 -/
theorem rowsPositive_normalizeLayers :
    ∀ (L : List Layer), RowsPositive L → RowsPositive (normalizeLayers L)
  | [], _ => by intro x hx; cases hx
  | l :: rest, h => by
      intro x hx
      exact rowsPositive_normalizeLayersStateful l rest (h l (by simp))
        (fun y hy => h y (by simp [hy])) x hx

/-- `normalizeNet` 的层表每层行数为正。 -/
theorem rowsPositive_normalizeNet (L : List Layer) (hstack : StackShaped L)
    (h : RowsPositive L) : RowsPositive (normalizeNet L).layers := by
  rw [normalizeNet_layers L hstack]
  exact rowsPositive_normalizeLayers L h

/-- `normalizeNet` 起点就相邻对齐。 -/
theorem adjacentCols_start (L : List Layer) (hstack : StackShaped L)
    (hpos : RowsPositive L) : AdjacentCols ((start L).1 ++ (start L).2) := by
  have h : (start L).1 ++ (start L).2 = (normalizeNet L).layers := by simp [start]
  rw [h]
  exact adjacentCols_of_stackShaped (normalizeNet L).layers
    (normalizeNet_layers_stackShaped L hstack) (rowsPositive_normalizeNet L hstack hpos)

/-! ## 4. 整条路径逐条通过 `SafeChecked` -/

/-- 整条合法索引路径的规则表逐条通过 `SafeChecked`。 -/
theorem run_checked (ixs : List Nat) (s : ZState) (x : List Trit)
    (hvalid : PathValid ixs s)
    (hstack : StackShaped (s.1 ++ s.2))
    (hadj : AdjacentCols (s.1 ++ s.2)) :
    RulesCheckedL (run ixs s).1 (s.1 ++ s.2) x := by
  induction ixs generalizing s with
  | nil => simp [run, RulesCheckedL]
  | cons i is ih =>
      rcases s with ⟨pre, cur⟩
      cases cur with
      | nil => simp [PathValid] at hvalid
      | cons l rest =>
          cases rest with
          | nil => simp [PathValid] at hvalid
          | cons L1 post =>
              simp only [PathValid, step, ruleAt, run] at hvalid ⊢
              rcases hvalid with ⟨hi, hvalid'⟩
              have hshape : Shape l L1 := stackShaped_shape pre hstack
              have hl : LayerShaped l :=
                stackShaped_stateShaped (pre ++ l :: L1 :: post) hstack l (by simp)
              obtain ⟨_, _, _, hs⟩ := hl
              have hcols : L1.cols = l.rows := adjacentCols_split pre l L1 post hadj
              have hindex : i < fact l.rows * 2 ^ l.rows := by
                simpa [candidateCount] using hi
              have hblock : RulesCheckedL (candidateRules pre.length l.rows i)
                  (pre ++ l :: L1 :: post) x :=
                candidateRules_checkedL pre post l L1 i x hstack hcols hindex
              have hstack' : StackShaped
                  ((step (pre, l :: L1 :: post) i).1 ++
                    (step (pre, l :: L1 :: post) i).2) :=
                step_stackShaped pre post l L1 i hi hstack
              have hadj' : AdjacentCols
                  ((step (pre, l :: L1 :: post) i).1 ++
                    (step (pre, l :: L1 :: post) i).2) :=
                adjacentCols_step pre post l L1 i hadj
              have hblockApply : ApplyRules (candidateRules pre.length l.rows i)
                  (pre ++ l :: L1 :: post) =
                  (step (pre, l :: L1 :: post) i).1 ++
                    (step (pre, l :: L1 :: post) i).2 := by
                change (applyRules (candidateRules pre.length l.rows i)
                  (⟨pre ++ l :: L1 :: post⟩ : Net)).layers = _
                simp only [applyRules]
                rw [candidateRules_apply_next (⟨pre ++ l :: L1 :: post⟩ : Net)
                  pre post l L1 i hindex hshape.1 hshape.2.1 hs rfl]
                simp [step, List.append_assoc]
              have hrec := ih (s := step (pre, l :: L1 :: post) i)
                hvalid' hstack' hadj'
              exact rulesCheckedL_append_intro (candidateRules pre.length l.rows i)
                (run is (step (pre, l :: L1 :: post) i)).1
                (pre ++ l :: L1 :: post) x hblock
                (by simpa [hblockApply] using hrec)

/-- **选中规则表逐条通过 `SafeChecked`**：first-min 选中的状态存在完整
`GaugeRule` 列表，作用在 `normalizeNet L` 上得到选中网，整条规则表在起点层栈上
逐条通过加强版 `SafeChecked`，且执行后整网前向输出逐位不变。 -/
theorem selected_writeback_rules_checked (L : List Layer) (hL : 1 ≤ L.length)
    (hstack : StackShaped L) (hpos : RowsPositive L) (x : List Trit) :
    ∃ q : List (List Int) × ZState,
      chooseFirstMinState? (stateLayerPathsFrom layerZipperStep layerZipperFinish
        ((normalizeNet L).layers.length - 1) (start L)) = some q ∧
      ∃ rules : List GaugeRule,
        applyRules rules (normalizeNet L) = ⟨q.2.1 ++ q.2.2⟩ ∧
        RulesCheckedL rules ((start L).1 ++ (start L).2) x ∧
        (applyRules rules (normalizeNet L)).forward x =
          (normalizeNet L).forward x := by
  obtain ⟨q, hsel, _hsearch⟩ := searchBest_normalizeNet_state_eq_selected L hL hstack
  have hqmem : q ∈ stateLayerPathsFrom layerZipperStep layerZipperFinish
      ((normalizeNet L).layers.length - 1) (start L) := by
    simpa [start] using chooseFirstMinState?_mem hsel
  have hqfull : q ∈ statePathsFrom layerZipperStep layerZipperFinish
      ((normalizeNet L).layers.length - 1) (start L) :=
    mem_statePaths_of_mem_stateLayerPaths hqmem
  obtain ⟨qx, hqx, _hk, hs⟩ := exists_ix_of_mem_statePaths hqfull
  have hvalid : PathValid qx.1 (start L) := ixPaths_valid hqx
  have hstartStack : StackShaped ((start L).1 ++ (start L).2) := by
    simpa [start] using normalizeNet_layers_stackShaped L hstack
  have hstartAdj : AdjacentCols ((start L).1 ++ (start L).2) :=
    adjacentCols_start L hstack hpos
  have hstate : (run qx.1 (start L)).2 = q.2 := by
    rw [run_snd, ← mem_ixPaths_state hqx]
    exact hs
  have hrule : (applyRules (run qx.1 (start L)).1 (normalizeNet L)).layers =
      (run qx.1 (start L)).2.1 ++ (run qx.1 (start L)).2.2 := by
    simpa [start] using run_spec (normalizeNet L) qx.1 (start L) []
      hvalid (stackShaped_stateShaped _ hstartStack) rfl
  have hnet : applyRules (run qx.1 (start L)).1 (normalizeNet L) =
      ⟨q.2.1 ++ q.2.2⟩ := by
    have hnet' : applyRules (run qx.1 (start L)).1 (normalizeNet L) =
        ⟨(run qx.1 (start L)).2.1 ++ (run qx.1 (start L)).2.2⟩ :=
      congrArg (fun ls => (⟨ls⟩ : Net)) hrule
    simpa [hstate] using hnet'
  have hchecked : RulesCheckedL (run qx.1 (start L)).1
      ((start L).1 ++ (start L).2) x :=
    run_checked qx.1 (start L) x hvalid hstartStack hstartAdj
  have hfwd : (applyRules (run qx.1 (start L)).1 (normalizeNet L)).forward x =
      (normalizeNet L).forward x := by
    simpa [start] using run_forward_eq qx.1 (start L) x hvalid hstartStack
  exact ⟨q, hsel, (run qx.1 (start L)).1, hnet, hchecked, hfwd⟩

/-- 上一条的 `RulesSafeL` 版本：加强版逐条通过蕴含普通 `Safe` 序列，因此新定理
    覆盖既有的 `selected_writeback_rules_safe`。 -/
theorem selected_writeback_rules_checked_safe (L : List Layer) (hL : 1 ≤ L.length)
    (hstack : StackShaped L) (hpos : RowsPositive L) (x : List Trit) :
    ∃ q : List (List Int) × ZState,
      chooseFirstMinState? (stateLayerPathsFrom layerZipperStep layerZipperFinish
        ((normalizeNet L).layers.length - 1) (start L)) = some q ∧
      ∃ rules : List GaugeRule,
        applyRules rules (normalizeNet L) = ⟨q.2.1 ++ q.2.2⟩ ∧
        RulesSafeL rules ((start L).1 ++ (start L).2) x ∧
        (applyRules rules (normalizeNet L)).forward x =
          (normalizeNet L).forward x := by
  obtain ⟨q, hsel, rules, hnet, hchecked, hfwd⟩ :=
    selected_writeback_rules_checked L hL hstack hpos x
  exact ⟨q, hsel, rules, hnet, rulesCheckedL_safeL rules _ x hchecked, hfwd⟩

end Writeback
end GaugeSearch
end WSP
end TritFormal

-- @proof-triple positive: cols_eq_of_shape
-- @proof-triple negative: stackShaped_not_imp_adjacentCols
-- @proof-triple hardened: run_checked
