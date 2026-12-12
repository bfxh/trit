/-
trit-formal / WSPCanonicalNormalizeSearch.lean

把 `WSPGaugeRowSort` 的 `normalizeLayers` / `normalizeNet` 与
`WSPCanonicalStateSearch` 的 `layerBranches` 搜索接起来：

- `layerNormalizeTarget_shaped` / `layerNormalizeNext_shaped`：归一化单步保 `LayerShaped`；
- `normalizeLayers_stateShaped`：归一化整栈保 `StateShaped`；
- `normalizeLayers_length`：归一化不改变层数；
- `normalizeLayers_layerBranches_min_eq`：在 `normalizeLayers L` 上，
  `layerPathsFrom` 的整键最小值等于 `pathsFrom` 的整键最小值；
- `normalizeNet_layerBranches_min_eq`：把同一结论落到 `(normalizeNet L).layers`。

边界：这里证的是“归一化后的栈仍满足搜索所需形状，且搜索最小键等价”。
“归一化后的搜索最小键 = 原始栈的搜索最小键”以及“选中网 = 最小网”仍需要
状态路径模型或 argmin 选择模型，不在本文件覆盖范围内。
-/

import TritFormal.WSPGaugeRowSort
import TritFormal.WSPCanonicalStateSearch

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace NormalizeSearch

open TritFormal.WSP
open TritFormal.WSP.GaugeSearch.StateSearch
open TritFormal.WSP.GaugeChoice
open TritFormal.WSP.GaugeRuleSafe
open TritFormal.WSP.CanonicalKey

/-! ## 1. 归一化单步保形状 -/

theorem layerNormalizeTarget_shaped (l : Layer) (h : LayerShaped l) :
    LayerShaped (layerNormalizeTarget l) := by
  unfold layerNormalizeTarget
  exact sortLayer_shaped _
    (applyNegs_shaped _ _ (unitScaleLayer_shaped l h))

theorem layerNormalizeNext_shaped (l L1 : Layer) (h : LayerShaped L1) :
    LayerShaped (layerNormalizeNext l L1) := by
  unfold layerNormalizeNext
  exact Layer.applyColSwaps_shaped _ _
    (Layer.applyColNegs_shaped _ _ h)

/-! ## 2. 归一化整栈保形状与层数 -/

theorem normalizeLayersStateful_stateShaped (l : Layer) (rest : List Layer)
    (h : StateShaped (l :: rest)) :
    StateShaped (normalizeLayersStateful l rest) := by
  induction rest generalizing l with
  | nil =>
      intro x hx
      simp only [normalizeLayersStateful, List.mem_singleton] at hx
      subst x
      exact unitScaleLayer_shaped l (h l (by simp))
  | cons L1 rest ih =>
      intro x hx
      simp only [normalizeLayersStateful, List.mem_cons] at hx
      rcases hx with rfl | hx
      · exact layerNormalizeTarget_shaped l (h l (by simp))
      · exact ih (l := layerNormalizeNext l L1)
          (fun y hy => by
            simp only [List.mem_cons] at hy
            rcases hy with rfl | hy
            · exact layerNormalizeNext_shaped l L1 (h L1 (by simp))
            · exact h y (by simp [hy]))
          x hx

theorem normalizeLayers_stateShaped (L : List Layer) (h : StateShaped L) :
    StateShaped (normalizeLayers L) := by
  cases L with
  | nil => intro x hx; cases hx
  | cons l rest => exact normalizeLayersStateful_stateShaped l rest h

theorem normalizeLayersStateful_length (l : Layer) (rest : List Layer) :
    (normalizeLayersStateful l rest).length = rest.length + 1 := by
  induction rest generalizing l with
  | nil => rfl
  | cons L1 rest ih =>
      simp [normalizeLayersStateful, ih]

theorem normalizeLayers_length (L : List Layer) :
    (normalizeLayers L).length = L.length := by
  cases L with
  | nil => rfl
  | cons l rest => simp [normalizeLayers, normalizeLayersStateful_length]

/-! ## 3. 归一化后的搜索最小键 -/

theorem normalizeLayers_layerBranches_min_eq {n : Nat} {L : List Layer}
    (hlen : n + 1 ≤ L.length) (hshape : StateShaped L) :
    keyMin? ((layerPathsFrom layerBranches layerFinish n (normalizeLayers L)).map concatKeys)
      = keyMin? ((pathsFrom layerBranches layerFinish n (normalizeLayers L)).map concatKeys) := by
  have hlen' : n + 1 ≤ (normalizeLayers L).length := by
    rwa [normalizeLayers_length]
  exact layerBranches_min_eq hlen' (normalizeLayers_stateShaped L hshape)

theorem normalizeNet_layerBranches_min_eq {n : Nat} {L : List Layer}
    (hlen : n + 1 ≤ L.length) (hstack : StackShaped L) :
    keyMin? ((layerPathsFrom layerBranches layerFinish n (normalizeNet L).layers).map concatKeys)
      = keyMin? ((pathsFrom layerBranches layerFinish n (normalizeNet L).layers).map concatKeys) := by
  rw [normalizeNet_layers L hstack]
  exact normalizeLayers_layerBranches_min_eq hlen (stackShaped_stateShaped L hstack)

end NormalizeSearch
end GaugeSearch
end WSP
end TritFormal
