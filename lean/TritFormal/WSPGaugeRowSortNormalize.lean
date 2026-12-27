/-
trit-formal / WSPGaugeRowSortNormalize.lean

`WSPGaugeRowSort` 的规范化续篇：把行序规范形接到逐层 scale、取反与结构换位规则，
构造 `layerNormalize*` / `normalizeLayers*` / `normalizeRules*` / `normalizeNet`，
并证明层次、前向求值、行序目标与规则安全性。
-/

import TritFormal.WSPGaugeRowSort

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace StateSearch

open GaugeDsl

/-- **整层规范化块的精确目标**：先把该层所有 scale 置 1，再取反、按
`sortSwaps` 换位，目标层正好是 `sortLayer (unitScaleLayer l).applyNegs ...`，
且满足行序规范形与均匀 scale。 -/
theorem normalizeLayer_target_sorted (pre post : List Layer) (l L1 : Layer)
    (h : LayerShaped l) :
    (applyRules
      ([scaleRulesUpTo pre.length l.rows] ++
        structuralRulesFor (unitScaleLayer l) pre.length
          (sortSwaps ((unitScaleLayer l).applyNegs
            (negateRows (unitScaleLayer l)))))
      (⟨pre ++ l :: L1 :: post⟩ : Net)).layers[pre.length]? =
        some (sortLayer ((unitScaleLayer l).applyNegs
          (negateRows (unitScaleLayer l)))) ∧
      SortedRowKeys (sortLayer ((unitScaleLayer l).applyNegs
        (negateRows (unitScaleLayer l)))) ∧
      LayerUniformScale 1 (sortLayer ((unitScaleLayer l).applyNegs
        (negateRows (unitScaleLayer l)))) := by
  have hs : l.s.length = l.rows := h.2.2.2
  have hshape0 : LayerShaped (unitScaleLayer l) := by
    rw [← setScalesOneLayer_eq_unitScale l hs]
    exact GaugeRuleSafe.setScalesOneLayer_shaped l l.rows h
  have hscale : (applyRules [scaleRulesUpTo pre.length l.rows]
      (⟨pre ++ l :: L1 :: post⟩ : Net)).layers =
      pre ++ unitScaleLayer l :: L1 :: post := by
    simpa [applyRules] using congrArg (fun n : Net => n.layers)
      (scaleRulesUpTo_eq_unitScale pre (L1 :: post) l hs)
  have hscaleNet : applyRules [scaleRulesUpTo pre.length l.rows]
      (⟨pre ++ l :: L1 :: post⟩ : Net) =
      (⟨pre ++ unitScaleLayer l :: L1 :: post⟩ : Net) := by
    rw [TritFormal.WSP.Net.mk.injEq]
    exact hscale
  have hstruct := structuralRulesFor_target_sorted pre post (unitScaleLayer l) L1
    pre.length rfl hshape0
  refine ⟨?_, hstruct.2, ?_⟩
  · rw [applyRules_append, hscaleNet]
    exact hstruct.1
  · apply sortLayer_uniform
    apply applyNegs_uniform
    exact unitScaleLayer_uniform l

/-- 先置 1 再生成结构规则表，与直接按原层生成相同（行键不看 `s`）。 -/
theorem structuralRulesFor_unitScale (l : Layer) (h : l.s.length = l.rows)
    (k : Nat) (swaps : List Nat) :
    structuralRulesFor (unitScaleLayer l) k swaps = structuralRulesFor l k swaps := by
  rw [← setScalesOneLayer_eq_unitScale l h]
  exact GaugeRuleSafe.structuralRulesFor_setScalesOneLayer l l.rows k swaps

/-- **一层 normalize 步骤**：整层规则表（scale 到 1 + 取反 + `sortSwaps`）
既 `RulesSafeL`，又保持整网前向输出。 -/
theorem normalizeLayerStep_safe_forward (pre post : List Layer) (l L1 : Layer)
    (x : List Trit) (hstack : GaugeRuleSafe.StackShaped (pre ++ l :: L1 :: post)) :
    GaugeRuleSafe.RulesSafeL
      ([scaleRulesUpTo pre.length l.rows] ++
        structuralRulesFor (unitScaleLayer l) pre.length
          (sortSwaps ((unitScaleLayer l).applyNegs
            (negateRows (unitScaleLayer l)))))
      (pre ++ l :: L1 :: post) x ∧
      (applyRules
        ([scaleRulesUpTo pre.length l.rows] ++
          structuralRulesFor (unitScaleLayer l) pre.length
            (sortSwaps ((unitScaleLayer l).applyNegs
              (negateRows (unitScaleLayer l)))))
        (⟨pre ++ l :: L1 :: post⟩ : Net)).forward x =
        (⟨pre ++ l :: L1 :: post⟩ : Net).forward x := by
  have hstate := GaugeRuleSafe.stackShaped_stateShaped _ hstack
  have hl : LayerShaped l := hstate l (by simp)
  have hs : l.s.length = l.rows := hl.2.2.2
  have hbound : ∀ i ∈ sortSwaps ((unitScaleLayer l).applyNegs
      (negateRows (unitScaleLayer l))), i < l.rows := by
    intro i hi
    simpa [unitScaleLayer, applyNegs_rows] using
      sortSwaps_lt ((unitScaleLayer l).applyNegs
        (negateRows (unitScaleLayer l))) i hi
  have hsafe := (GaugeRuleSafe.normalizeLayer_safeL_stackShaped pre post l L1
    pre.length (sortSwaps ((unitScaleLayer l).applyNegs
      (negateRows (unitScaleLayer l)))) x rfl hstack hbound).1
  have hEq : structuralRulesFor (unitScaleLayer l) pre.length
      (sortSwaps ((unitScaleLayer l).applyNegs
        (negateRows (unitScaleLayer l)))) =
      structuralRulesFor l pre.length
        (sortSwaps ((unitScaleLayer l).applyNegs
          (negateRows (unitScaleLayer l)))) :=
    structuralRulesFor_unitScale l hs pre.length _
  rw [hEq]
  refine ⟨hsafe, ?_⟩
  simpa [applyRules] using
    (GaugeRuleSafe.rulesSafeL_forward_eq
      ([scaleRulesUpTo pre.length l.rows] ++
        structuralRulesFor l pre.length
          (sortSwaps ((unitScaleLayer l).applyNegs
            (negateRows (unitScaleLayer l)))))
      (⟨pre ++ l :: L1 :: post⟩ : Net) x hsafe)

/-- 整层规范化块执行后的**整张层表**。 -/
theorem normalizeLayerBlock_layers (pre post : List Layer) (l L1 : Layer)
    (h : LayerShaped l) :
    (applyRules
      ([scaleRulesUpTo pre.length l.rows] ++
        structuralRulesFor (unitScaleLayer l) pre.length
          (sortSwaps ((unitScaleLayer l).applyNegs
            (negateRows (unitScaleLayer l)))))
      (⟨pre ++ l :: L1 :: post⟩ : Net)).layers =
      pre ++ sortLayer ((unitScaleLayer l).applyNegs
        (negateRows (unitScaleLayer l))) ::
        (L1.applyColNegs (negateRows (unitScaleLayer l))).applyColSwaps
          (sortSwaps ((unitScaleLayer l).applyNegs
            (negateRows (unitScaleLayer l)))) :: post := by
  have hs : l.s.length = l.rows := h.2.2.2
  have hshape0 : LayerShaped (unitScaleLayer l) := by
    rw [← setScalesOneLayer_eq_unitScale l hs]
    exact GaugeRuleSafe.setScalesOneLayer_shaped l l.rows h
  have hscaleNet : applyRules [scaleRulesUpTo pre.length l.rows]
      (⟨pre ++ l :: L1 :: post⟩ : Net) =
      (⟨pre ++ unitScaleLayer l :: L1 :: post⟩ : Net) := by
    rw [TritFormal.WSP.Net.mk.injEq]
    simpa [applyRules] using congrArg (fun n : Net => n.layers)
      (scaleRulesUpTo_eq_unitScale pre (L1 :: post) l hs)
  rw [applyRules_append, hscaleNet]
  rw [applyRules_structuralRulesFor_layers pre post (unitScaleLayer l) L1
    pre.length _ rfl]
  rw [← sortLayer_eq_applySwaps ((unitScaleLayer l).applyNegs
    (negateRows (unitScaleLayer l)))
    (applyNegs_shaped (negateRows (unitScaleLayer l)) (unitScaleLayer l) hshape0)]

/-- **排序幂等**：行序规范形是排序的不动点。 -/
theorem sortLayer_idem (l : Layer) :
    sortLayer (sortLayer l) = sortLayer l := by
  have hord := rowOrder_sortLayer l
  rcases l with ⟨rows, cols, w, b, s⟩
  simp only [sortLayer] at hord
  have hwlen : (List.map (fun i => w.getD i [])
      (rowOrder { rows := rows, cols := cols, w := w, b := b, s := s })).length = rows := by
    simp [rowOrder_length]
  have hblen : (List.map (fun i => b.getD i Ternary.Unknown)
      (rowOrder { rows := rows, cols := cols, w := w, b := b, s := s })).length = rows := by
    simp [rowOrder_length]
  have hslen' : (List.map (fun i => s.getD i 1)
      (rowOrder { rows := rows, cols := cols, w := w, b := b, s := s })).length = rows := by
    simp [rowOrder_length]
  rw [TritFormal.WSP.Layer.mk.injEq]
  refine ⟨rfl, rfl, ?_, ?_, ?_⟩
  · simp only [sortLayer]
    rw [hord, map_getD_range_of_length hwlen]
  · simp only [sortLayer]
    rw [hord, map_getD_range_of_length hblen]
  · simp only [sortLayer]
    rw [hord, map_getD_range_of_length hslen']

/-- 一层 normalize 的冒泡换位序列（基于置 1 后、取反后的当前层）。 -/
def layerNormalizeSwaps (l : Layer) : List Nat :=
  sortSwaps ((unitScaleLayer l).applyNegs (negateRows (unitScaleLayer l)))

/-- 一层 normalize 后的目标层。 -/
def layerNormalizeTarget (l : Layer) : Layer :=
  sortLayer ((unitScaleLayer l).applyNegs (negateRows (unitScaleLayer l)))

/-- 把排序唯一性接到真实单层 normalize：置 1 + 取反后的层，任意把它排成
`SortedRowKeys` 的整行换位序列，结果都等于 `layerNormalizeTarget`。这覆盖
Rust `normalize_rules` 的冒泡换位结果。 -/
theorem layerNormalize_swaps_eq_target (l : Layer) (sw : List Nat)
    (h : LayerShaped l)
    (hsorted : SortedRowKeys
      (((unitScaleLayer l).applyNegs (negateRows (unitScaleLayer l))).applySwaps sw)) :
    (((unitScaleLayer l).applyNegs (negateRows (unitScaleLayer l))).applySwaps sw) =
      layerNormalizeTarget l := by
  unfold layerNormalizeTarget
  apply applySwaps_eq_sortLayer_of_sorted
  · exact applyNegs_shaped (negateRows (unitScaleLayer l)) (unitScaleLayer l)
      (unitScaleLayer_shaped l h)
  · exact applyNegs_uniform (unitScaleLayer l)
      (negateRows (unitScaleLayer l)) (unitScaleLayer_uniform l)
  · exact hsorted

/-- 一层 normalize 对下一层的列动作。 -/
def layerNormalizeNext (l L1 : Layer) : Layer :=
  (L1.applyColNegs (negateRows (unitScaleLayer l))).applyColSwaps
    (layerNormalizeSwaps l)

/-- 语义上的逐层 normalize 结果：隐藏层做 scale→取反→排序，输出层只做
scale；下一层同步做列取反与列换位。用“当前层 + 剩余层”递归，剩余列表严格变小。 -/
def normalizeLayersStateful : Layer → List Layer → List Layer
  | l, [] => [unitScaleLayer l]
  | l, L1 :: rest =>
      layerNormalizeTarget l :: normalizeLayersStateful (layerNormalizeNext l L1) rest

/-- 整条层表的语义 normalize。 -/
def normalizeLayers : List Layer → List Layer
  | [] => []
  | l :: rest => normalizeLayersStateful l rest

/-- 状态依赖的规则表：每层的 swaps 由**当前**层（前一层列动作之后）算出，
不再像 `normalizeRuleListRows` 那样使用固定 `struct`。`pre` 是已经处理完的
前缀，规则下标始终是 `pre.length`。 -/
def normalizeRuleListStateful :
    List Layer → Layer → List Layer → List GaugeRule
  | _pre, l, [] => [scaleRulesUpTo _pre.length l.rows]
  | pre, l, L1 :: rest =>
      [scaleRulesUpTo pre.length l.rows] ++
        structuralRulesFor (unitScaleLayer l) pre.length (layerNormalizeSwaps l) ++
        normalizeRuleListStateful (pre ++ [layerNormalizeTarget l])
          (layerNormalizeNext l L1) rest

/-- 从空前缀开始的状态依赖规则表。 -/
def normalizeRulesStateful (pre : List Layer) : List Layer → List GaugeRule
  | [] => []
  | l :: rest => normalizeRuleListStateful pre l rest

/-- 一层规范化目标层满足行序规范形（无形状前提）。 -/
theorem layerNormalizeTarget_sorted (l : Layer) :
    SortedRowKeys (layerNormalizeTarget l) := by
  unfold layerNormalizeTarget
  exact sortLayer_sorted _

/-- 一层规范化目标层的 scale 全为 1（无形状前提）。 -/
theorem layerNormalizeTarget_uniform (l : Layer) :
    LayerUniformScale 1 (layerNormalizeTarget l) := by
  unfold layerNormalizeTarget
  exact sortLayer_uniform _ (applyNegs_uniform _ _ (unitScaleLayer_uniform l))

/-- “除最后一层外都满足行序规范形”。 -/
def SortedExceptLast : List Layer → Prop
  | [] => True
  | [_] => True
  | x :: rest => SortedRowKeys x ∧ SortedExceptLast rest

/-- 语义逐层 normalize 的所有隐藏层都满足行序规范形。 -/
theorem normalizeLayersStateful_sortedExceptLast (l : Layer) (rest : List Layer) :
    SortedExceptLast (normalizeLayersStateful l rest) := by
  induction rest generalizing l with
  | nil => trivial
  | cons L1 rest ih =>
      cases rest with
      | nil =>
          simp only [normalizeLayersStateful, SortedExceptLast]
          exact ⟨layerNormalizeTarget_sorted l, trivial⟩
      | cons L2 rest2 =>
          simp only [normalizeLayersStateful, SortedExceptLast]
          exact ⟨layerNormalizeTarget_sorted l, ih (layerNormalizeNext l L1)⟩

/-- 语义逐层 normalize 的所有层 scale 全为 1（输出层只做 scale）。 -/
theorem normalizeLayersStateful_uniform (l : Layer) (rest : List Layer) :
    ∀ y ∈ normalizeLayersStateful l rest, LayerUniformScale 1 y := by
  induction rest generalizing l with
  | nil =>
      intro y hy
      simp only [normalizeLayersStateful, List.mem_singleton] at hy
      subst y
      exact unitScaleLayer_uniform l
  | cons L1 rest ih =>
      intro y hy
      simp only [normalizeLayersStateful, List.mem_cons] at hy
      rcases hy with rfl | hy
      · exact layerNormalizeTarget_uniform l
      · exact ih (layerNormalizeNext l L1) y hy

/-- 整条层表的语义 normalize：隐藏层有序，所有层 scale 全为 1。 -/
theorem normalizeLayers_sortedExceptLast (L : List Layer) :
    SortedExceptLast (normalizeLayers L) := by
  cases L with
  | nil => trivial
  | cons l rest => exact normalizeLayersStateful_sortedExceptLast l rest

theorem normalizeLayers_uniform (L : List Layer) :
    ∀ y ∈ normalizeLayers L, LayerUniformScale 1 y := by
  cases L with
  | nil => intro y hy; simp [normalizeLayers] at hy
  | cons l rest => exact normalizeLayersStateful_uniform l rest

/-- 整层规范化块执行后仍保持层栈形状（状态依赖规则表递归需要）。 -/
theorem normalizeLayerBlock_stackShaped (pre post : List Layer) (l L1 : Layer)
    (h : GaugeRuleSafe.StackShaped (pre ++ l :: L1 :: post)) :
    GaugeRuleSafe.StackShaped
      (applyRules
        ([scaleRulesUpTo pre.length l.rows] ++
          structuralRulesFor (unitScaleLayer l) pre.length (layerNormalizeSwaps l))
        (⟨pre ++ l :: L1 :: post⟩ : Net)).layers := by
  have hstate := GaugeRuleSafe.stackShaped_stateShaped _ h
  have hl : LayerShaped l := hstate l (by simp)
  have hs : l.s.length = l.rows := hl.2.2.2
  have hbound : ∀ i ∈ layerNormalizeSwaps l, i < l.rows := by
    intro i hi
    simp only [layerNormalizeSwaps] at hi
    simpa [unitScaleLayer, applyNegs_rows] using
      sortSwaps_lt ((unitScaleLayer l).applyNegs
        (negateRows (unitScaleLayer l))) i hi
  have hsafe := (GaugeRuleSafe.normalizeLayer_safeL_stackShaped pre post l L1
    pre.length (layerNormalizeSwaps l) [] rfl h hbound).2
  have hEq : structuralRulesFor (unitScaleLayer l) pre.length
      (layerNormalizeSwaps l) =
      structuralRulesFor l pre.length (layerNormalizeSwaps l) :=
    structuralRulesFor_unitScale l hs pre.length _
  simpa [hEq] using hsafe

/-- **状态依赖规则表的精确层结果**：逐层块执行后，层表正好是语义
`normalizeLayersStateful`。 -/
theorem normalizeRuleListStateful_layers (pre : List Layer) (l : Layer)
    (rest : List Layer)
    (h : GaugeRuleSafe.StackShaped (pre ++ l :: rest)) :
    (applyRules (normalizeRuleListStateful pre l rest)
      (⟨pre ++ l :: rest⟩ : Net)).layers =
      pre ++ normalizeLayersStateful l rest := by
  induction rest generalizing pre l with
  | nil =>
      have hstate := GaugeRuleSafe.stackShaped_stateShaped _ h
      have hl : LayerShaped l := hstate l (by simp)
      have hs : l.s.length = l.rows := hl.2.2.2
      simpa [normalizeRuleListStateful, normalizeLayersStateful, applyRules]
        using congrArg (fun n : Net => n.layers)
          (scaleRulesUpTo_eq_unitScale pre [] l hs)
  | cons L1 rest ih =>
      have hstate := GaugeRuleSafe.stackShaped_stateShaped _ h
      have hl : LayerShaped l := hstate l (by simp)
      have hblock := normalizeLayerBlock_layers pre rest l L1 hl
      have hblockNet :
          applyRules
            ([scaleRulesUpTo pre.length l.rows] ++
              structuralRulesFor (unitScaleLayer l) pre.length
                (layerNormalizeSwaps l))
            (⟨pre ++ l :: L1 :: rest⟩ : Net) =
          (⟨pre ++ layerNormalizeTarget l :: layerNormalizeNext l L1 :: rest⟩ : Net) := by
        rw [TritFormal.WSP.Net.mk.injEq]
        simpa [layerNormalizeTarget, layerNormalizeNext, layerNormalizeSwaps] using hblock
      have hblock' : (applyRules
            ([scaleRulesUpTo pre.length l.rows] ++
              structuralRulesFor (unitScaleLayer l) pre.length
                (layerNormalizeSwaps l))
            (⟨pre ++ l :: L1 :: rest⟩ : Net)).layers =
          pre ++ layerNormalizeTarget l :: layerNormalizeNext l L1 :: rest := by
        simpa [layerNormalizeTarget, layerNormalizeNext, layerNormalizeSwaps] using hblock
      have hstackBlock : GaugeRuleSafe.StackShaped
          (pre ++ layerNormalizeTarget l :: layerNormalizeNext l L1 :: rest) := by
        rw [← hblock']
        exact normalizeLayerBlock_stackShaped pre rest l L1 h
      have hassoc : pre ++ layerNormalizeTarget l :: layerNormalizeNext l L1 :: rest =
          (pre ++ [layerNormalizeTarget l]) ++ layerNormalizeNext l L1 :: rest := by
        simp [List.append_assoc]
      rw [show normalizeRuleListStateful pre l (L1 :: rest) =
          ([scaleRulesUpTo pre.length l.rows] ++
            structuralRulesFor (unitScaleLayer l) pre.length (layerNormalizeSwaps l)) ++
            normalizeRuleListStateful (pre ++ [layerNormalizeTarget l])
              (layerNormalizeNext l L1) rest by rfl]
      rw [applyRules_append, hblockNet, hassoc]
      have hstackBlock' : GaugeRuleSafe.StackShaped
          ((pre ++ [layerNormalizeTarget l]) ++
            layerNormalizeNext l L1 :: rest) := by
        simpa [List.append_assoc] using hstackBlock
      rw [ih (pre ++ [layerNormalizeTarget l]) (layerNormalizeNext l L1) hstackBlock']
      simp [normalizeLayersStateful]

/-- **状态依赖规则表整体安全**：每层块安全，且块后层栈仍形状良好，因此
可以递归接下去。 -/
theorem normalizeRuleListStateful_safeL (pre : List Layer) (l : Layer)
    (rest : List Layer) (x : List Trit)
    (h : GaugeRuleSafe.StackShaped (pre ++ l :: rest)) :
    GaugeRuleSafe.RulesSafeL (normalizeRuleListStateful pre l rest)
      (pre ++ l :: rest) x := by
  induction rest generalizing pre l with
  | nil =>
      have hstate := GaugeRuleSafe.stackShaped_stateShaped _ h
      have hl : LayerShaped l := hstate l (by simp)
      have hs : l.s.length = l.rows := hl.2.2.2
      simp only [normalizeRuleListStateful]
      refine GaugeRuleSafe.rulesSafeL_singleton _ _ x ?_
      simpa using GaugeRuleSafe.scaleRulesUpTo_safe
        (⟨pre ++ [l]⟩ : Net) x pre.length l.rows
  | cons L1 rest ih =>
      have hstate := GaugeRuleSafe.stackShaped_stateShaped _ h
      have hl : LayerShaped l := hstate l (by simp)
      have hblock := normalizeLayerBlock_layers pre rest l L1 hl
      have hblock' : (applyRules
            ([scaleRulesUpTo pre.length l.rows] ++
              structuralRulesFor (unitScaleLayer l) pre.length
                (layerNormalizeSwaps l))
            (⟨pre ++ l :: L1 :: rest⟩ : Net)).layers =
          pre ++ layerNormalizeTarget l :: layerNormalizeNext l L1 :: rest := by
        simpa [layerNormalizeTarget, layerNormalizeNext, layerNormalizeSwaps] using hblock
      have hstackBlock : GaugeRuleSafe.StackShaped
          (pre ++ layerNormalizeTarget l :: layerNormalizeNext l L1 :: rest) := by
        rw [← hblock']
        exact normalizeLayerBlock_stackShaped pre rest l L1 h
      have hstackBlock' : GaugeRuleSafe.StackShaped
          ((pre ++ [layerNormalizeTarget l]) ++
            layerNormalizeNext l L1 :: rest) := by
        simpa [List.append_assoc] using hstackBlock
      have hblockSafe : GaugeRuleSafe.RulesSafeL
          ([scaleRulesUpTo pre.length l.rows] ++
            structuralRulesFor (unitScaleLayer l) pre.length
              (layerNormalizeSwaps l))
          (pre ++ l :: L1 :: rest) x := by
        simpa [layerNormalizeSwaps] using
          (normalizeLayerStep_safe_forward pre rest l L1 x h).1
      have htail : GaugeRuleSafe.RulesSafeL
          (normalizeRuleListStateful (pre ++ [layerNormalizeTarget l])
            (layerNormalizeNext l L1) rest)
          (GaugeRuleSafe.ApplyRules
            ([scaleRulesUpTo pre.length l.rows] ++
              structuralRulesFor (unitScaleLayer l) pre.length
                (layerNormalizeSwaps l))
            (pre ++ l :: L1 :: rest)) x := by
        rw [show GaugeRuleSafe.ApplyRules
              ([scaleRulesUpTo pre.length l.rows] ++
                structuralRulesFor (unitScaleLayer l) pre.length
                  (layerNormalizeSwaps l))
              (pre ++ l :: L1 :: rest) =
            pre ++ layerNormalizeTarget l ::
              layerNormalizeNext l L1 :: rest from hblock']
        simpa [List.append_assoc] using
          ih (pre ++ [layerNormalizeTarget l]) (layerNormalizeNext l L1) hstackBlock'
      rw [show normalizeRuleListStateful pre l (L1 :: rest) =
          ([scaleRulesUpTo pre.length l.rows] ++
            structuralRulesFor (unitScaleLayer l) pre.length
              (layerNormalizeSwaps l)) ++
            normalizeRuleListStateful (pre ++ [layerNormalizeTarget l])
              (layerNormalizeNext l L1) rest by rfl]
      exact GaugeRuleSafe.rulesSafeL_append_intro _ _ _ _ hblockSafe htail

/-- 从空前缀开始的整表精确结果。 -/
theorem normalizeRulesStateful_layers (pre : List Layer) (L : List Layer)
    (h : GaugeRuleSafe.StackShaped (pre ++ L)) :
    (applyRules (normalizeRulesStateful pre L)
      (⟨pre ++ L⟩ : Net)).layers = pre ++ normalizeLayers L := by
  cases L with
  | nil => rfl
  | cons l rest =>
      simpa [normalizeRulesStateful, normalizeLayers] using
        normalizeRuleListStateful_layers pre l rest h

/-- 从空前缀开始的整表安全。 -/
theorem normalizeRulesStateful_safeL (pre : List Layer) (L : List Layer)
    (x : List Trit) (h : GaugeRuleSafe.StackShaped (pre ++ L)) :
    GaugeRuleSafe.RulesSafeL (normalizeRulesStateful pre L) (pre ++ L) x := by
  cases L with
  | nil => trivial
  | cons l rest =>
      simpa [normalizeRulesStateful] using
        normalizeRuleListStateful_safeL pre l rest x h

/-- 从空前缀开始的整表保持前向输出。 -/
theorem normalizeRulesStateful_forward_eq (pre : List Layer) (L : List Layer)
    (x : List Trit) (h : GaugeRuleSafe.StackShaped (pre ++ L)) :
    (applyRules (normalizeRulesStateful pre L)
      (⟨pre ++ L⟩ : Net)).forward x = (⟨pre ++ L⟩ : Net).forward x := by
  simpa [applyRules] using
    GaugeRuleSafe.rulesSafeL_forward_eq (normalizeRulesStateful pre L)
      (⟨pre ++ L⟩ : Net) x (normalizeRulesStateful_safeL pre L x h)

/-- Rust `normalize` 的模型：生成状态依赖规则表，按 `normalize_rule` 的左嵌套
`seq` 折成一条规则，再作用到原网。 -/
def normalizeNet (L : List Layer) : Net :=
  (foldSeqRules (normalizeRulesStateful [] L)).apply (⟨L⟩ : Net)

/-- 模型 `normalize` 的层表精确等于语义逐层规范化结果。 -/
theorem normalizeNet_layers (L : List Layer)
    (h : GaugeRuleSafe.StackShaped L) :
    (normalizeNet L).layers = normalizeLayers L := by
  unfold normalizeNet
  rw [foldSeqRules_apply]
  exact normalizeRulesStateful_layers [] L (by simpa using h)

/-- 模型 `normalize` 保持整网前向输出逐位不变。 -/
theorem normalizeNet_forward (L : List Layer) (x : List Trit)
    (h : GaugeRuleSafe.StackShaped L) :
    (normalizeNet L).forward x = (⟨L⟩ : Net).forward x := by
  unfold normalizeNet
  rw [foldSeqRules_apply]
  exact normalizeRulesStateful_forward_eq [] L x (by simpa using h)

/-- 模型 `normalize` 的隐藏层行序规范形与全层 scale 均匀性。 -/
theorem normalizeNet_target_sorted (L : List Layer)
    (h : GaugeRuleSafe.StackShaped L) :
    SortedExceptLast (normalizeNet L).layers ∧
      (∀ y ∈ (normalizeNet L).layers, LayerUniformScale 1 y) := by
  rw [normalizeNet_layers L h]
  exact ⟨normalizeLayers_sortedExceptLast L, normalizeLayers_uniform L⟩

/-- 规则表逐条 `Safe` 时，左嵌套 `seq` 折叠成的单条规则也 `Safe`。这是
`RulesSafeL` 与 Rust `GaugeRule::check` 作用对象之间的桥。 -/
theorem foldl_seq_safe {rs : List GaugeRule} {r : GaugeRule} {L : List Layer}
    {x : List Trit}
    (hr : r.Safe (⟨L⟩ : Net) x)
    (hs : GaugeRuleSafe.RulesSafeL rs (GaugeRuleSafe.ApplyRules [r] L) x) :
    (rs.foldl (fun acc next => GaugeRule.seq acc next) r).Safe
      (⟨L⟩ : Net) x := by
  induction rs generalizing r L with
  | nil => exact hr
  | cons s ss ih =>
      rw [List.foldl_cons]
      rcases hs with ⟨hsSafe, hsTail⟩
      have hseq : (GaugeRule.seq r s).Safe (⟨L⟩ : Net) x := by
        refine ⟨hr, ?_⟩
        simpa [GaugeRuleSafe.ApplyRules, applyRules] using hsSafe
      have htail' : GaugeRuleSafe.RulesSafeL ss
          (GaugeRuleSafe.ApplyRules [GaugeRule.seq r s] L) x := by
        simpa [GaugeRuleSafe.ApplyRules, applyRules, GaugeRule.apply_seq] using hsTail
      exact ih hseq htail'

/-- 整段 `RulesSafeL` ⇒ 折叠后的单条规则 `Safe`。 -/
theorem rulesSafeL_foldSeqRules_safe (rules : List GaugeRule) (L : List Layer)
    (x : List Trit) (h : GaugeRuleSafe.RulesSafeL rules L x) :
    (foldSeqRules rules).Safe (⟨L⟩ : Net) x := by
  cases rules with
  | nil => trivial
  | cons r rs =>
      simp only [foldSeqRules]
      rcases h with ⟨hr, hrs⟩
      exact foldl_seq_safe hr hrs

/-- 模型 `normalize` 折出的单条规则在初始层栈上 `Safe`；对应 Rust
`normalize_rule` 返回规则的 `check`。 -/
theorem normalizeNet_rule_safe (L : List Layer) (x : List Trit)
    (h : GaugeRuleSafe.StackShaped L) :
    (foldSeqRules (normalizeRulesStateful [] L)).Safe (⟨L⟩ : Net) x :=
  rulesSafeL_foldSeqRules_safe _ _ _
    (normalizeRulesStateful_safeL [] L x (by simpa using h))

/-- 状态依赖规则表执行后，输出层表正好是语义 normalize 的结果；因此隐藏层
有序、所有层 scale 全为 1 都可直接继承。 -/
theorem normalizeRulesStateful_target_sorted (L : List Layer)
    (h : GaugeRuleSafe.StackShaped L) :
    SortedExceptLast
        (applyRules (normalizeRulesStateful [] L) (⟨L⟩ : Net)).layers ∧
      (∀ y ∈ (applyRules (normalizeRulesStateful [] L)
        (⟨L⟩ : Net)).layers, LayerUniformScale 1 y) := by
  have hlay : (applyRules (normalizeRulesStateful [] L)
      (⟨L⟩ : Net)).layers = normalizeLayers L := by
    simpa using normalizeRulesStateful_layers [] L (by simpa using h)
  constructor
  · rw [hlay]
    exact normalizeLayers_sortedExceptLast L
  · intro y hy
    rw [hlay] at hy
    exact normalizeLayers_uniform L y hy


/-- 反例锚点：空层表 normalize 后仍为空，不等于任何非空层表。 -/
theorem normalizeLayers_nil_ne_cons (l : Layer) (rest : List Layer) :
    normalizeLayers [] ≠ l :: rest := by
  simp [normalizeLayers]

-- @proof-triple positive: normalizeLayer_target_sorted
-- @proof-triple negative: normalizeLayers_nil_ne_cons
-- @proof-triple hardened: normalizeLayerStep_safe_forward

end StateSearch
end GaugeSearch
end WSP
end TritFormal
