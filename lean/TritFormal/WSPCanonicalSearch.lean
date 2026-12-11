/-
trit-formal / WSPCanonicalSearch.lean

Rust `canonicalize` 的 `search` 是一个带 incumbent 的深度优先搜索：每个节点先比较
当前前缀与 incumbent 前缀，前缀更大就整棵剪掉；有的层还会用 `min_layer_key`
算出下界，下界仍大于 incumbent 就剪掉；到叶子才用 `net_key` 更新 `best`。

这里不复刻 `Net`、规则应用和 `stats`，而是把控制骨架抽成一棵二叉搜索树：

- `SearchTree.leaf key`：叶子键；
- `SearchTree.node lower left right`：`lower` 是该子树全部叶子键的下界；
- `visit t best`：先看 incumbent 是否已经严格小于 `lower`，是就剪枝；否则先访问
  左子树，再用左子树的结果访问右子树；叶子处用 `keyLtBool` 更新 incumbent。

`Sound` 是“`lower` 确实是子树全部叶子的下界”的证书。实际搜索里它由
`WSPCanonicalKey` 的前缀单调性、`layer_lower_bound_excludes_candidate` 和
`min_layer_key` 的相关定理提供；本文件只证明剪枝与 incumbent 更新本身是可靠的：

- `visit_sound`：若 incumbent 已经不被 `seen` 中任何键击败，`visit` 返回的
  incumbent 不会被 `seen ++ t.leaves` 中任何键击败；
- `visit_some`：已经有一个 incumbent 时，`visit` 一定返回某个 incumbent，不会
  静默返回 `none`；
- `visit_none_mem` / `visit_none_no_beat`：从空 incumbent 出发，若返回 `b`，则
  `b` 是树中叶子，且树中没有任何键严格小于 `b`。

预算不在这里：`WSPBudgetPair` 已经用 `CostTree.walk` 建模节点预算与累计扫描预算，
并证明预算不足只能报错、成功返回的键表不变。本文件只补“剪枝不丢更优叶子”这一半。
主定理为 `[propext, Quot.sound]`，无 `Classical.choice`。
-/

import TritFormal.WSPGaugeChoice

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch

open CanonicalKey
open GaugeChoice

/-- 抽象搜索树：叶子带键，内部节点带该子树全部叶子的下界。左右子树按搜索顺序
    访问；任意叉节点可以编码成右倾的二叉链。 -/
inductive SearchTree where
  | leaf (key : List Int)
  | node (lower : List Int) (left right : SearchTree)

namespace SearchTree

/-- 全部叶子键，按中序拼接。 -/
def leaves : SearchTree → List (List Int)
  | .leaf k => [k]
  | .node _ l r => leaves l ++ leaves r

/-- 下界证书：`lower` 不被子树中任何叶子键严格小于。 -/
def Sound : SearchTree → Prop
  | .leaf _ => True
  | .node lower l r =>
      (∀ k ∈ leaves l ++ leaves r, ¬ KeyLt k lower) ∧ Sound l ∧ Sound r

/-- 带 incumbent 的深度优先访问。`best` 是当前最优键；剪枝条件是
    `best` 严格小于本节点下界，也就是整棵子树不可能再改进 `best`。 -/
def visit : SearchTree → Option (List Int) → Option (List Int)
  | .leaf k, best =>
      match best with
      | none => some k
      | some b => if keyLtBool k b then some k else some b
  | .node lower l r, best =>
      if (match best with | some b => keyLtBool b lower | none => false) then best
      else visit r (visit l best)

/-- incumbent 的可靠性：`best = some b` 时 `b` 是 `ks` 的成员，且 `ks` 中没有键
    严格小于 `b`；`best = none` 只允许出现在 `ks` 为空时。 -/
def BestSound (best : Option (List Int)) (ks : List (List Int)) : Prop :=
  match best with
  | none => ks = []
  | some b => b ∈ ks ∧ ∀ k ∈ ks, ¬ KeyLt k b

/-- **剪枝与 incumbent 更新的可靠性**：从 `seen` 这个已访问键表出发，访问 `t`
    之后得到的 incumbent 不会被 `seen ++ t.leaves` 中任何键严格击败。 -/
theorem visit_sound (t : SearchTree) (best : Option (List Int)) (seen : List (List Int))
    (hbest : BestSound best seen) (hs : Sound t) :
    BestSound (visit t best) (seen ++ leaves t) := by
  induction t generalizing best seen with
  | leaf k =>
      cases best with
      | none =>
          have hseen : seen = [] := hbest
          subst seen
          simp [visit, BestSound, leaves]
          intro h
          exact KeyLt.asymm h h
      | some b =>
          rcases hbest with ⟨hb, hnb⟩
          by_cases hlt : keyLtBool k b = true
          · have hklt : KeyLt k b := (keyLtBool_eq_true_iff k b).mp hlt
            simp [visit, hlt, BestSound, leaves]
            intro x hx hxlt
            rcases hx with hx | hx
            · exact hnb x hx (KeyLt.trans hxlt hklt)
            · subst x
              exact KeyLt.asymm hxlt hxlt
          · have hnk : ¬ KeyLt k b := by
              intro hk
              exact hlt ((keyLtBool_eq_true_iff k b).mpr hk)
            simp [visit, hlt, BestSound, leaves]
            constructor
            · exact Or.inl hb
            · intro x hx
              rcases hx with hx | hx
              · exact hnb x hx
              · subst x
                exact hnk
  | node lower l r ihl ihr =>
      rcases hs with ⟨hlower, hsl, hsr⟩
      by_cases hprune : (match best with
        | some b => keyLtBool b lower
        | none => false) = true
      · have hsome : ∃ b, best = some b := by
          cases best with
          | none => simp at hprune
          | some b => exact ⟨b, rfl⟩
        rcases hsome with ⟨b, rfl⟩
        have hblt : KeyLt b lower := (keyLtBool_eq_true_iff b lower).mp hprune
        rcases hbest with ⟨hb, hnb⟩
        simp [visit, hprune, BestSound, leaves]
        constructor
        · exact Or.inl hb
        · intro x hx hxlt
          rcases hx with hx | hx | hx
          · exact hnb x hx hxlt
          · exact hlower x (List.mem_append.mpr (Or.inl hx))
              (KeyLt.trans hxlt hblt)
          · exact hlower x (List.mem_append.mpr (Or.inr hx))
              (KeyLt.trans hxlt hblt)
      · have hl := ihl best seen hbest hsl
        have hr := ihr (visit l best) (seen ++ leaves l) hl hsr
        have hstep : visit (node lower l r) best = visit r (visit l best) := by
          cases best with
          | none => simp [visit]
          | some b =>
              have hb : keyLtBool b lower = false := by
                by_cases h : keyLtBool b lower = true
                · exact absurd h hprune
                · simpa using h
              simp [visit, hb]
        rw [hstep]
        simpa [leaves, List.append_assoc] using hr

/-- 已经有一个 incumbent 时，访问任何树都返回某个 incumbent；`none` 只可能来自
    空树或预算失败，不会在非空搜索中静默丢失结果。 -/
theorem visit_some (t : SearchTree) (b : List Int) :
    ∃ c, visit t (some b) = some c := by
  induction t generalizing b with
  | leaf k =>
      dsimp [visit]
      split <;> exact ⟨_, rfl⟩
  | node lower l r ihl ihr =>
      dsimp [visit]
      split
      · exact ⟨b, rfl⟩
      · obtain ⟨c, hc⟩ := ihl b
        rw [hc]
        exact ihr c

/-- 从空 incumbent 出发，返回的 `b` 一定是叶子。 -/
theorem visit_none_mem {t : SearchTree} {b : List Int} (hs : Sound t)
    (h : visit t none = some b) : b ∈ leaves t := by
  have hb := visit_sound t none [] (by simp [BestSound]) hs
  have hb' : b ∈ leaves t ∧ ∀ k ∈ leaves t, ¬ KeyLt k b := by
    simpa [BestSound, h] using hb
  exact hb'.1

/-- 从空 incumbent 出发，树中没有任何叶子键严格小于返回的 `b`。 -/
theorem visit_none_no_beat {t : SearchTree} {b : List Int} (hs : Sound t)
    (h : visit t none = some b) :
    ∀ k ∈ leaves t, ¬ KeyLt k b := by
  have hb := visit_sound t none [] (by simp [BestSound]) hs
  have hb' : b ∈ leaves t ∧ ∀ k ∈ leaves t, ¬ KeyLt k b := by
    simpa [BestSound, h] using hb
  exact hb'.2

end SearchTree
end GaugeSearch
end WSP
end TritFormal
