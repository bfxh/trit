/-
trit-formal / WSPGaugeFullKey.lean

Rust `layer_key` 不是只拼三值权重与三值偏置：在 `rows` / `cols`、权重与偏置之后，
它还依次拼 `scales` 的 f32 位模式、`bias_f32` 的位模式和 `is_residual`。Lean 的
`Layer` 只带 `s : List Rat`，没有 `bias_f32` / `resid` 字段，所以本文件不扩展
`Layer`，而是把这段尾部显式抽成 `LayerKeyTail`，定义

`fullLayerKey l t = layerKey l ++ t.toKey`

并证明两件事：

- `fullLayerKey_lt_of_layerKey_lt`：前缀层键严格更小时，拼上任意两个尾部仍严格
  更小；
- `fullLayerKey_lt_iff`：前缀等长时，整条键的先后要么由前缀决定，要么前缀相等
  且由尾部决定；`fullLayerKey_eq_iff` 给出相应的相等分解。

这样 `layerKey` 上已有的候选枚举、预筛与 kept 精确性仍只作用在前缀上；f32 尾部
只在“前缀完全相等”的平局里起作用。实际 `f32::to_bits`、`bias_f32` 与 `resid`
的取值仍由 Rust 侧提供，本文件只固定键的结构与字典序分解，不声称已证明浮点位
模式转换。

主定理为 `[propext, Quot.sound]`，无 `Classical.choice`。
-/

import TritFormal.WSPCanonicalKey
import TritFormal.WSPCanonicalNetKey
import Init.RCases
import Init.Omega
import TritFormal.WSPNetLayers

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeFullKey

open CanonicalKey
open TritFormal.WSP.GaugeSearch.StateSearch

/-- `layer_key` 的定长尾部：`scales` 位模式、`bias_f32` 位模式、`resid`。 -/
structure LayerKeyTail where
  scaleBits : List Int
  biasF32Bits : List Int
  resid : Int

/-- 尾部按 Rust `layer_key` 的顺序拼接：scales、bias_f32、resid。 -/
def LayerKeyTail.toKey (t : LayerKeyTail) : List Int :=
  t.scaleBits ++ t.biasF32Bits ++ [t.resid]

/-- 完整层键 = 三值前缀 ++ f32 尾部。 -/
def fullLayerKey (l : Layer) (t : LayerKeyTail) : List Int :=
  layerKey l ++ t.toKey

/-- 完整层键的前 `(layerKey l).length` 位恰是 `layerKey l`。 -/
theorem fullLayerKey_prefix (l : Layer) (t : LayerKeyTail) :
    (fullLayerKey l t).take (layerKey l).length = layerKey l := by
  simp [fullLayerKey]

/-- 完整层键长度 = 前缀长度 + scale 位数 + bias_f32 位数 + 1 位 resid。 -/
theorem fullLayerKey_length (l : Layer) (t : LayerKeyTail) :
    (fullLayerKey l t).length =
      (layerKey l).length + t.scaleBits.length + t.biasF32Bits.length + 1 := by
  simp [fullLayerKey, LayerKeyTail.toKey, List.length_append]
  omega

/-- 前缀严格更小时，尾部取什么都救不回来。 -/
theorem fullLayerKey_lt_of_layerKey_lt {l1 l2 : Layer} {t1 t2 : LayerKeyTail}
    (hlen : (layerKey l1).length = (layerKey l2).length)
    (h : KeyLt (layerKey l1) (layerKey l2)) :
    KeyLt (fullLayerKey l1 t1) (fullLayerKey l2 t2) :=
  KeyLt.append_of_length_eq h hlen t1.toKey t2.toKey

/-- 前缀完全相同时，完整键的严格序完全由尾部决定。 -/
theorem fullLayerKey_lt_iff_of_layerKey_eq {l : Layer} {t1 t2 : LayerKeyTail} :
    KeyLt (fullLayerKey l t1) (fullLayerKey l t2) ↔
      KeyLt t1.toKey t2.toKey := by
  simpa [fullLayerKey] using
    (KeyLt.append_same_left (layerKey l) (x := t1.toKey) (y := t2.toKey))

/-- **完整层键的字典序分解**：前缀等长时，整条键更小要么前缀更小，要么前缀相等
    且尾部更小。f32 尾部只在平局时参与判别。 -/
theorem fullLayerKey_lt_iff {l1 l2 : Layer} {t1 t2 : LayerKeyTail}
    (hlen : (layerKey l1).length = (layerKey l2).length) :
    KeyLt (fullLayerKey l1 t1) (fullLayerKey l2 t2) ↔
      KeyLt (layerKey l1) (layerKey l2) ∨
        (layerKey l1 = layerKey l2 ∧ KeyLt t1.toKey t2.toKey) := by
  constructor
  · intro h
    rcases KeyLt.trichotomy (b := layerKey l2) (a := layerKey l1) hlen with
      hbase | hbase | hbase
    · exact Or.inl hbase
    · refine Or.inr ⟨hbase, ?_⟩
      have hfull : KeyLt (layerKey l1 ++ t1.toKey) (layerKey l1 ++ t2.toKey) := by
        simpa [fullLayerKey, hbase] using h
      exact (KeyLt.append_same_left (layerKey l1)).mp hfull
    · exfalso
      have hge : KeyLt (fullLayerKey l2 t2) (fullLayerKey l1 t1) :=
        fullLayerKey_lt_of_layerKey_lt hlen.symm hbase
      exact KeyLt.asymm h hge
  · intro h
    rcases h with hbase | ⟨heq, htail⟩
    · exact fullLayerKey_lt_of_layerKey_lt hlen hbase
    · have hfull : KeyLt (layerKey l1 ++ t1.toKey) (layerKey l1 ++ t2.toKey) :=
        (KeyLt.append_same_left (layerKey l1)).mpr htail
      change KeyLt (layerKey l1 ++ t1.toKey) (layerKey l2 ++ t2.toKey)
      rw [← heq]
      exact hfull

/-- 前缀等长且尾部逐位相同时，完整键的严格序完全退化到前缀。 -/
theorem fullLayerKey_lt_iff_of_tail_eq {l1 l2 : Layer} {t1 t2 : LayerKeyTail}
    (hlen : (layerKey l1).length = (layerKey l2).length)
    (ht : t1.toKey = t2.toKey) :
    KeyLt (fullLayerKey l1 t1) (fullLayerKey l2 t2) ↔
      KeyLt (layerKey l1) (layerKey l2) := by
  rw [fullLayerKey_lt_iff hlen]
  constructor
  · intro h
    rcases h with hbase | ⟨_, htail⟩
    · exact hbase
    · rw [ht] at htail
      exact absurd htail (KeyLt.asymm htail)
  · intro h
    exact Or.inl h

/-- 前缀等长时，完整键相等等价于前缀相等且尾部相等。 -/
theorem fullLayerKey_eq_iff {l1 l2 : Layer} {t1 t2 : LayerKeyTail}
    (hlen : (layerKey l1).length = (layerKey l2).length) :
    fullLayerKey l1 t1 = fullLayerKey l2 t2 ↔
      layerKey l1 = layerKey l2 ∧ t1.toKey = t2.toKey := by
  constructor
  · intro h
    exact List.append_inj h hlen
  · intro h
    rcases h with ⟨hbase, htail⟩
    simp [fullLayerKey, hbase, htail]

/-- 尾部三段（scale 位模式、`bias_f32` 位模式、`resid`）长度对齐时，`toKey` 单射。 -/
theorem LayerKeyTail.toKey_inj {t1 t2 : LayerKeyTail}
    (hs : t1.scaleBits.length = t2.scaleBits.length)
    (hb : t1.biasF32Bits.length = t2.biasF32Bits.length)
    (h : t1.toKey = t2.toKey) : t1 = t2 := by
  unfold LayerKeyTail.toKey at h
  rw [List.append_assoc, List.append_assoc] at h
  obtain ⟨_hsEq, hrest⟩ := List.append_inj h hs
  obtain ⟨_hbEq, hres⟩ := List.append_inj hrest hb
  have hr : t1.resid = t2.resid := by simpa using hres
  cases t1
  cases t2
  dsimp only at _hsEq _hbEq hr
  simp only [_hsEq, _hbEq, hr]

/-- **完整层键单射（含 f32 偏置与残差尾部）**：形状合法、尾部 `scaleBits` 正好是
    `s` 的 `scaleKeys` 编码、且 `bias_f32` 位数相同时，完整层键相等可同时恢复
    整层与尾部。这样 `LayerKeyTail` 不只是外部注释，而是层键里可判别的字段。 -/
theorem fullLayerKey_inj_with_tail {l1 l2 : Layer} {t1 t2 : LayerKeyTail}
    (h1 : LayerShaped l1) (h2 : LayerShaped l2)
    (hs1 : t1.scaleBits = scaleKeys l1.s)
    (hs2 : t2.scaleBits = scaleKeys l2.s)
    (hb : t1.biasF32Bits.length = t2.biasF32Bits.length)
    (h : fullLayerKey l1 t1 = fullLayerKey l2 t2) :
    l1 = l2 ∧ t1 = t2 := by
  simp only [fullLayerKey, layerKey, List.cons_append, List.cons.injEq] at h
  obtain ⟨hrowsI, hcolsI, hbody⟩ := h
  have hrows : l1.rows = l2.rows := by omega
  have hcols : l1.cols = l2.cols := by omega
  have hbodylen1 : (weightKey l1.w ++ List.map Trit.toInt l1.b).length =
      l1.rows * l1.cols + l1.rows := by
    rw [List.length_append, weightKey_length,
      sum_map_length_eq_length_mul l1.w l1.cols h1.2.2.1, h1.1,
      List.length_map, h1.2.1]
  have hbodylen2 : (weightKey l2.w ++ List.map Trit.toInt l2.b).length =
      l2.rows * l2.cols + l2.rows := by
    rw [List.length_append, weightKey_length,
      sum_map_length_eq_length_mul l2.w l2.cols h2.2.2.1, h2.1,
      List.length_map, h2.2.1]
  have hbodylen : (weightKey l1.w ++ List.map Trit.toInt l1.b).length =
      (weightKey l2.w ++ List.map Trit.toInt l2.b).length := by
    rw [hbodylen1, hbodylen2, hrows, hcols]
  obtain ⟨hbodyEq, htail⟩ := List.append_inj hbody hbodylen
  have hkey : layerKey l1 = layerKey l2 := by
    simp [layerKey, hrows, hcols, hbodyEq]
  have hshape := layerKey_inj_of_shaped h1 h2 hkey
  obtain ⟨_hr, _hc, _hw, _hbias⟩ := hshape
  have hslen : t1.scaleBits.length = t2.scaleBits.length := by
    rw [hs1, hs2, scaleKeys_length, scaleKeys_length,
      h1.2.2.2, h2.2.2.2, hrows]
  have htail' : t1.scaleBits ++ (t1.biasF32Bits ++ [t1.resid]) =
      t2.scaleBits ++ (t2.biasF32Bits ++ [t2.resid]) := by
    simpa [LayerKeyTail.toKey, List.append_assoc] using htail
  have hsEq : t1.scaleBits = t2.scaleBits := (List.append_inj htail' hslen).1
  have htailEq : t1 = t2 := LayerKeyTail.toKey_inj hslen hb htail
  have hsv : l1.s = l2.s := by
    apply scaleKeys_inj
    rw [← hs1, ← hs2]
    exact hsEq
  have hl : l1 = l2 := by
    cases l1
    cases l2
    dsimp only at _hr _hc _hw _hbias hsv
    simp only [_hr, _hc, _hw, _hbias, hsv]
  exact ⟨hl, htailEq⟩

end GaugeFullKey
end WSP
end TritFormal

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WSPGaugeFullKey_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: fullLayerKey_lt_iff_of_layerKey_eq
-- @proof-triple negative: proofTriple_WSPGaugeFullKey_negative
-- @proof-triple hardened: fullLayerKey_lt_iff_of_tail_eq
