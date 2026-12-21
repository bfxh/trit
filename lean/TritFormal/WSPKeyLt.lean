/-
trit-formal / WSPKeyLt.lean

`WSPCanonicalKey` 中与 `Layer` 无关的字典序与抽象搜索最小元理论；拆出后
搜索骨架模块无需加载 `Rat` 闭包。
-/
import Init.Data.Nat.Lemmas
import Init.Data.List.Lemmas
import Init.BinderPredicates
import Init.RCases
import Init.Omega
import Init.NotationExtra

namespace TritFormal
namespace WSP
namespace CanonicalKey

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

-- @proof-triple positive: layer_lower_bound_excludes_full_key
-- @proof-triple negative: dedupBySub_lower_bound
-- @proof-triple hardened: exists_global_minimum
