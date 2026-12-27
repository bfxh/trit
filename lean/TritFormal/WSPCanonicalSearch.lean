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
  `b` 是树中叶子，且树中没有任何键严格小于 `b`；
- `ofKeys` / `sound_ofKeys`：把同一层候选键表铺成右倾搜索树；若 `lb` 是该表的
  `IsLayerLowerBound`，每个节点下界都可靠；
- `visit_ofKeys_no_beat`：在 `ofKeys` 上从空 incumbent 出发，返回的 `b` 是候选
  之一，且该层没有候选严格小于 `b`；
- `nodes` / `stackNodes`：单棵树与待访问栈的节点总数；
- `visitBounded fuel stack best`：累计节点预算版显式栈 DFS。每访问一个节点（包括
  被剪掉的节点）扣一格，空栈返回当前 incumbent，预算为 0 且栈非空返回 `none`；
- `visitBounded_eq_visitStack`：成功返回的 incumbent 与显式栈语义 `visitStack`
  完全一致；
- `visitBounded_result_eq_visit`：任何成功返回的有界 DFS，其结果都等于无界
  `visit`；预算只决定是否继续，不会返回另一个键；
- `visitBounded_some_of_stackNodes_le` / `visitBounded_exists_of_stackNodes_le`：
  `stackNodes stack ≤ fuel` 时一定成功，不会假报错；
- `visitBounded_exists_of_nodes_le`：`nodes t ≤ fuel` 时存在成功返回，且返回的
  结果恰好是无界 `visit` 的结果。

节点预算在这里按 `nodes` 计，完整契约“够则成功、成功则同值、不足才失败”已经闭合；
累计扫描预算仍由 `WSPBudgetPair` 的 `CostTree.walk` 单独建模，尚未与这里的节点
预算合成同一个状态机。主定理为 `[propext, Quot.sound]`，无 `Classical.choice`。
-/

import TritFormal.WSPGaugeChoice
import Init.RCases
import Init.Omega
import Init.NotationExtra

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

/-- 用同一层下界 `lb` 把候选键表 `k :: ks` 铺成一条右倾搜索树。 -/
def ofKeys (lb : List Int) : List Int → List (List Int) → SearchTree
  | k, [] => .leaf k
  | k, k' :: ks => .node lb (.leaf k) (ofKeys lb k' ks)

/-- `ofKeys` 的叶子键恰是输入表。 -/
theorem leaves_ofKeys (lb : List Int) (k : List Int) (ks : List (List Int)) :
    leaves (ofKeys lb k ks) = k :: ks := by
  induction ks generalizing k with
  | nil => simp [ofKeys, leaves]
  | cons k' ks ih => simp [ofKeys, leaves, ih]

/-- **`Sound` 可由层下界直接构造**：若 `lb` 是该层候选键表的下界（没有候选严格
    小于 `lb`），则 `ofKeys lb k ks` 的每个节点下界都是可靠的。 -/
theorem sound_ofKeys {lb : List Int} {k : List Int} {ks : List (List Int)}
    (h : IsLayerLowerBound (k :: ks) lb) : Sound (ofKeys lb k ks) := by
  induction ks generalizing k with
  | nil => simp [ofKeys, Sound]
  | cons k' ks ih =>
      have hright : Sound (ofKeys lb k' ks) := by
        apply ih
        intro x hx
        exact h x (List.mem_cons_of_mem k hx)
      simp [ofKeys, Sound, leaves, leaves_ofKeys]
      constructor
      · constructor
        · exact h k List.mem_cons_self
        constructor
        · exact h k' (List.mem_cons_of_mem k List.mem_cons_self)
        · intro x hx
          exact h x (List.mem_cons_of_mem k (List.mem_cons_of_mem k' hx))
      · exact hright

/-- 在 `ofKeys` 上从空 incumbent 出发，返回的 `b` 是候选之一，且该层没有候选
    严格小于 `b`。 -/
theorem visit_ofKeys_no_beat {lb k b : List Int} {ks : List (List Int)}
    (h : IsLayerLowerBound (k :: ks) lb)
    (hb : visit (ofKeys lb k ks) none = some b) :
    b ∈ k :: ks ∧ ∀ x ∈ k :: ks, ¬ KeyLt x b := by
  have hs := sound_ofKeys h
  have hmem : b ∈ k :: ks := by
    simpa [leaves_ofKeys] using visit_none_mem hs hb
  have hnb : ∀ x ∈ k :: ks, ¬ KeyLt x b := by
    intro x hx
    exact visit_none_no_beat hs hb x (by simpa [leaves_ofKeys] using hx)
  exact ⟨hmem, hnb⟩

/-- 显式栈上的访问结果：按栈序依次调用 `visit`；空栈返回当前 incumbent。 -/
def visitStack : List SearchTree → Option (List Int) → Option (List Int)
  | [], best => best
  | t :: rest, best => visitStack rest (visit t best)

/-- 树的节点数：每个 `leaf` / `node` 都算一个被访问节点。 -/
def nodes : SearchTree → Nat
  | .leaf _ => 1
  | .node _ l r => 1 + nodes l + nodes r

/-- 栈上待访问树的节点总数。 -/
def stackNodes : List SearchTree → Nat
  | [] => 0
  | t :: rest => nodes t + stackNodes rest

/-- 带累计节点预算的显式栈 DFS：每访问一个节点（包括因 incumbent 下界而剪掉的
    节点）消耗一格预算；空栈直接返回当前 incumbent；预算为 0 且栈非空时返回
    `none`。返回值同时给出剩余预算，便于逐节点对账。 -/
def visitBounded : Nat → List SearchTree → Option (List Int) →
    Option (Nat × Option (List Int))
  | fuel, [], best => some (fuel, best)
  | 0, _ :: _, _ => none
  | n + 1, t :: rest, best =>
      match t with
      | .leaf k =>
          match best with
          | none => visitBounded n rest (some k)
          | some b =>
              if keyLtBool k b then visitBounded n rest (some k)
              else visitBounded n rest (some b)
      | .node lower l r =>
          if (match best with | some b => keyLtBool b lower | none => false) then
            visitBounded n rest best
          else
            visitBounded n (l :: r :: rest) best

/-- 有界 DFS 的成功结果与显式栈语义 `visitStack` 完全一致；预算只决定是否继续，
    不改变已走路径上的 incumbent。 -/
theorem visitBounded_eq_visitStack :
    ∀ (fuel : Nat) (stack : List SearchTree) (best : Option (List Int))
      (n : Nat) (b : Option (List Int)),
      visitBounded fuel stack best = some (n, b) → b = visitStack stack best := by
  intro fuel
  induction fuel with
  | zero =>
      intro stack best n b h
      cases stack with
      | nil =>
          rw [visitBounded.eq_1] at h
          simp only [Option.some.injEq, Prod.mk.injEq] at h
          rcases h with ⟨_, rfl⟩
          rfl
      | cons t rest => rw [visitBounded.eq_2] at h; simp at h
  | succ fuel ih =>
      intro stack best n b h
      cases stack with
      | nil =>
          rw [visitBounded.eq_1] at h
          simp only [Option.some.injEq, Prod.mk.injEq] at h
          rcases h with ⟨_, rfl⟩
          rfl
      | cons t rest =>
          cases t with
          | leaf k =>
              cases best with
              | none =>
                  rw [visitBounded.eq_3] at h
                  exact ih rest (some k) n b h
              | some b0 =>
                  by_cases hlt : keyLtBool k b0 = true
                  · rw [visitBounded.eq_4, ite_eq_left hlt] at h
                    have hstep : visitStack (leaf k :: rest) (some b0) =
                        visitStack rest (some k) := by
                      simp [visitStack, visit, hlt]
                    rw [hstep]
                    exact ih rest (some k) n b h
                  · rw [visitBounded.eq_4, ite_eq_right hlt] at h
                    have hstep : visitStack (leaf k :: rest) (some b0) =
                        visitStack rest (some b0) := by
                      simp [visitStack, visit, hlt]
                    rw [hstep]
                    exact ih rest (some b0) n b h
          | node lower l r =>
              cases best with
              | none =>
                  rw [visitBounded.eq_6] at h
                  simp only [ite_eq_right (by decide : ¬ (false = true))] at h
                  have hstep : visitStack (node lower l r :: rest) none =
                      visitStack (l :: r :: rest) none := by
                    simp [visitStack, visit]
                  rw [hstep]
                  exact ih (l :: r :: rest) none n b h
              | some b0 =>
                  by_cases hprune : keyLtBool b0 lower = true
                  · rw [visitBounded.eq_5, ite_eq_left hprune] at h
                    have hstep : visitStack (node lower l r :: rest) (some b0) =
                        visitStack rest (some b0) := by
                      simp [visitStack, visit, hprune]
                    rw [hstep]
                    exact ih rest (some b0) n b h
                  · rw [visitBounded.eq_5, ite_eq_right hprune] at h
                    have hfalse : keyLtBool b0 lower = false := by
                      by_cases hh : keyLtBool b0 lower = true
                      · exact absurd hh hprune
                      · simpa using hh
                    have hstep : visitStack (node lower l r :: rest) (some b0) =
                        visitStack (l :: r :: rest) (some b0) := by
                      simp [visitStack, visit, hfalse]
                    rw [hstep]
                    exact ih (l :: r :: rest) (some b0) n b h

/-- **节点预算不改变结果**：任何成功返回的有界 DFS，其结果都等于无界 `visit`。
    预算不足时只会返回 `none`，不会返回“另一个更好的网”或部分结果。 -/
theorem visitBounded_result_eq_visit {fuel : Nat} {t : SearchTree}
    {best : Option (List Int)} {n : Nat} {b : Option (List Int)}
    (h : visitBounded fuel [t] best = some (n, b)) : b = visit t best := by
  have h' := visitBounded_eq_visitStack fuel [t] best n b h
  simpa [visitStack] using h'

/-- **预算足够就不会假报错**：若节点预算不低于栈上待访问节点总数，`visitBounded`
    一定返回 `some`。 -/
theorem visitBounded_some_of_stackNodes_le :
    ∀ (fuel : Nat) (stack : List SearchTree) (best : Option (List Int)),
      stackNodes stack ≤ fuel → (visitBounded fuel stack best).isSome := by
  intro fuel
  induction fuel with
  | zero =>
      intro stack best h
      cases stack with
      | nil => simp [visitBounded]
      | cons t rest =>
          have hp : 0 < nodes t := by
            cases t <;> simp [nodes] <;> omega
          simp [stackNodes] at h
          omega
  | succ fuel ih =>
      intro stack best h
      cases stack with
      | nil => simp [visitBounded]
      | cons t rest =>
          cases t with
          | leaf k =>
              have hrest : stackNodes rest ≤ fuel := by
                simp only [stackNodes] at h
                change 1 + stackNodes rest ≤ fuel + 1 at h
                omega
              cases best with
              | none =>
                  rw [visitBounded.eq_3]
                  exact ih rest (some k) hrest
              | some b0 =>
                  by_cases hlt : keyLtBool k b0 = true
                  · rw [visitBounded.eq_4, ite_eq_left hlt]
                    exact ih rest (some k) hrest
                  · rw [visitBounded.eq_4, ite_eq_right hlt]
                    exact ih rest (some b0) hrest
          | node lower l r =>
              cases best with
              | none =>
                  have hstack : stackNodes (l :: r :: rest) ≤ fuel := by
                    simp only [stackNodes] at h ⊢
                    change 1 + nodes l + nodes r + stackNodes rest ≤ fuel + 1 at h
                    omega
                  rw [visitBounded.eq_6]
                  simp only [ite_eq_right (by decide : ¬ (false = true))]
                  exact ih (l :: r :: rest) none hstack
              | some b0 =>
                  by_cases hprune : keyLtBool b0 lower = true
                  · have hrest : stackNodes rest ≤ fuel := by
                      simp only [stackNodes] at h
                      change 1 + nodes l + nodes r + stackNodes rest ≤ fuel + 1 at h
                      omega
                    rw [visitBounded.eq_5, ite_eq_left hprune]
                    exact ih rest (some b0) hrest
                  · have hstack : stackNodes (l :: r :: rest) ≤ fuel := by
                      simp only [stackNodes] at h ⊢
                      change 1 + nodes l + nodes r + stackNodes rest ≤ fuel + 1 at h
                      omega
                    rw [visitBounded.eq_5, ite_eq_right hprune]
                    exact ih (l :: r :: rest) (some b0) hstack

/-- 节点预算足够时存在成功返回；返回的剩余预算不必显式给出。 -/
theorem visitBounded_exists_of_stackNodes_le (fuel : Nat) (stack : List SearchTree)
    (best : Option (List Int)) (h : stackNodes stack ≤ fuel) :
    ∃ n b, visitBounded fuel stack best = some (n, b) := by
  have hs := visitBounded_some_of_stackNodes_le fuel stack best h
  cases hb : visitBounded fuel stack best with
  | none => simp [hb] at hs
  | some p => exact ⟨p.1, p.2, by simp⟩

/-- **节点预算完整契约**：`nodes t ≤ fuel` 时，有界 DFS 一定成功，且返回的结果
    恰好等于无界 `visit`。 -/
theorem visitBounded_exists_of_nodes_le {fuel : Nat} {t : SearchTree}
    {best : Option (List Int)} (h : nodes t ≤ fuel) :
    ∃ n b, visitBounded fuel [t] best = some (n, b) ∧ b = visit t best := by
  have hstack : stackNodes [t] ≤ fuel := by simpa [stackNodes] using h
  obtain ⟨n, b, hb⟩ := visitBounded_exists_of_stackNodes_le fuel [t] best hstack
  exact ⟨n, b, hb, visitBounded_result_eq_visit hb⟩

end SearchTree
end GaugeSearch
end WSP
end TritFormal


-- @proof-triple positive: visit_sound
-- @proof-triple negative: visit_none_no_beat
-- @proof-triple hardened: visitBounded_eq_visitStack
