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
- `layer_filter_excludes_candidate`：把上面两条接到过滤这一步；
- `equal_length_is_necessary`：等长前提不能去掉，否则命题为假（反例）。

边界，不夸大：

- 这是**键拼接的序**这一层的定理，不是“`canonicalize` 输出全局最小元”的定理；
- Rust 的 `layer_key` 还拼 `scale` 的 f32 位模式、`bias_f32` 位模式与 `resid` 标记，
  Lean 模型不含 f32，本文件只用“每层键等长 + 逐层拼接”这一结构；
- 行置换保持 `w` 的逐行长度与 `b` 的长度（即 `layerKey_length_eq` 的前提）本文件
  没有证，`swapRowsAdj` 的这一性质仍是假设；
- 搜索的其余部分——兄弟去重、层内下界、`MAX_SEARCH_NODES` / `MAX_SCAN_WORK` 预算
  ——在 Lean 侧仍无证明。
-/

import TritFormal.WSPGaugeDsl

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

/-! ## 2. 层键骨架与等长前提 -/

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

/-- 权重逐行长度与偏置长度相同的两层层键等长。行置换只重排 `w` 与 `b`，因此保持
这两个前提（该性质本文件未证，见文件头边界）。 -/
theorem layerKey_length_eq {l1 l2 : Layer}
    (hw : l1.w.map List.length = l2.w.map List.length)
    (hb : l1.b.length = l2.b.length) :
    (layerKey l1).length = (layerKey l2).length := by
  rw [layerKey_length, layerKey_length, hw, hb]

/-! ## 3. 逐层过滤的可靠性 -/

/-- **逐层过滤**：若候选 `lcand` 的层键严格大于本层最小层键（来自 `lmin`），则任何
以最小层键开头的整键都严格小于它——`lcand` 不可能成为全局最小元，可以整层丢掉。 -/
theorem layer_filter_excludes_candidate {lmin lcand : Layer} {bestSuffix candSuffix : List Int}
    (hlen : (layerKey lmin).length = (layerKey lcand).length)
    (hlt : KeyLt (layerKey lmin) (layerKey lcand)) :
    KeyLt (layerKey lmin ++ bestSuffix) (layerKey lcand ++ candSuffix) :=
  KeyLt.append_of_length_eq hlt hlen bestSuffix candSuffix

/-- 同一实例的并列版：层键相等时，两个候选谁更小要看后缀，所以两者都要进入下一层。 -/
theorem layer_ties_must_both_survive {l : Layer} {x y : List Int}
    (hlt : KeyLt x y) :
    KeyLt (layerKey l ++ x) (layerKey l ++ y) :=
  KeyLt.append_same_left (layerKey l) |>.mpr hlt

end CanonicalKey
end WSP
end TritFormal
