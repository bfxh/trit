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

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeFullKey

open CanonicalKey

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

end GaugeFullKey
end WSP
end TritFormal
