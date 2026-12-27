import TritFormal.WSP
import Init.RCases
import Init.Omega
import Init.Data.Nat.Lemmas
import Init.Data.List.Lemmas
import Init.Data.List.Attach
import Init.NotationExtra

/-!
# 有界搜索的预算模型

`gauge::canonicalize` 的两条预算（`MAX_SEARCH_NODES` / `MAX_SCAN_WORK`）不是数学
命题，而是行为契约：预算不够就报错，够就返回与无界搜索完全相同的结果。这里用一棵
抽象的有限树 + 显式栈的 DFS 建模：每访问一个节点消耗一格 `fuel`，耗尽返回 `none`。

主定理 `walk_contract`：`walk fuel [t]` 成功返回的键表**恰好**是全部叶子键，且成功
等价于 `fuel ≥ t.visitCount`。`walk_short_fails` 说明失败只可能是燃料不足——不存在
"悄悄返回一半"的路径；`walk_complete` 说明燃料够就一定成功、不会假报错。
-/

namespace TritFormal.WSP.Budget

/-- 抽象搜索树：叶子带一个候选键，内部节点带子节点表。 -/
inductive SearchTree where
  | leaf (key : List Int)
  | node (children : List SearchTree)

namespace SearchTree

/-- 全部叶子键（无界枚举的结果）。 -/
def keys : SearchTree → List (List Int)
  | .leaf k => [k]
  | .node cs => cs.flatMap keys

/-- 访问这棵树需要展开的节点数。 -/
def visitCount : SearchTree → Nat
  | .leaf _ => 1
  | .node cs => 1 + (cs.map visitCount).sum

end SearchTree

/-- 栈上待访问部分的总节点数。 -/
def stackWork : List SearchTree → Nat
  | [] => 0
  | t :: rest => t.visitCount + stackWork rest

/-- 显式栈 DFS：每个节点消耗一格燃料，耗尽返回 `none`。 -/
def walk : Nat → List SearchTree → Option (List (List Int))
  | 0, [] => some []
  | 0, _ :: _ => none
  | _ + 1, [] => some []
  | fuel + 1, SearchTree.leaf k :: rest =>
      match walk fuel rest with
      | none => none
      | some ks => some (k :: ks)
  | fuel + 1, SearchTree.node cs :: rest => walk fuel (cs ++ rest)

theorem stackWork_append (l₁ l₂ : List SearchTree) :
    stackWork (l₁ ++ l₂) = (l₁.map SearchTree.visitCount).sum + stackWork l₂ := by
  induction l₁ with
  | nil => simp
  | cons t ts ih => simp only [List.cons_append, stackWork, List.map_cons, List.sum_cons, ih]; omega

/-- 成功返回的键表恰好是栈上全部叶子键——预算够不够都不改变内容。 -/
theorem walk_keys {fuel : Nat} :
    ∀ {stack : List SearchTree} {ks : List (List Int)},
      walk fuel stack = some ks → ks = stack.flatMap SearchTree.keys := by
  induction fuel with
  | zero =>
      intro stack ks h
      cases stack with
      | nil =>
          simp only [walk, Option.some.injEq] at h
          subst h
          rfl
      | cons t rest => simp [walk] at h
  | succ fuel ih =>
      intro stack ks h
      cases stack with
      | nil =>
          simp only [walk, Option.some.injEq] at h
          subst h
          rfl
      | cons t rest =>
          cases t with
          | leaf k =>
              cases hw : walk fuel rest with
              | none => simp [walk, hw] at h
              | some ks' =>
                  simp only [walk, hw, Option.some.injEq] at h
                  subst h
                  rw [ih hw]
                  simp [SearchTree.keys, List.flatMap_cons]
          | node cs =>
              simp only [walk] at h
              rw [ih h]
              simp [SearchTree.keys, List.flatMap_append]

/-- 燃料不足一定报错：不存在"悄悄返回一半"的路径。 -/
theorem walk_short_fails {fuel : Nat} :
    ∀ {stack : List SearchTree}, fuel < stackWork stack → walk fuel stack = none := by
  induction fuel with
  | zero =>
      intro stack h
      cases stack with
      | nil => simp [stackWork] at h
      | cons t rest =>
          cases t with
          | leaf k => simp [walk]
          | node cs => simp [walk]
  | succ fuel ih =>
      intro stack h
      cases stack with
      | nil => simp [stackWork] at h
      | cons t rest =>
          cases t with
          | leaf k =>
              have hfuel : fuel < stackWork rest := by
                simp only [stackWork, SearchTree.visitCount] at h
                omega
              simp only [walk, ih hfuel]
          | node cs =>
              simp only [walk]
              apply ih
              simp only [stackWork, SearchTree.visitCount] at h ⊢
              rw [stackWork_append]
              omega

/-- 多给的燃料不改变返回值。 -/
theorem walk_mono {fuel : Nat} :
    ∀ {stack : List SearchTree} {ks : List (List Int)},
      walk fuel stack = some ks → ∀ e : Nat, walk (fuel + e) stack = some ks := by
  induction fuel with
  | zero =>
      intro stack ks h e
      cases stack with
      | nil =>
          simp only [walk, Option.some.injEq] at h
          subst h
          cases e with
          | zero => simp [walk]
          | succ m => simp [walk]
      | cons t rest => simp [walk] at h
  | succ fuel ih =>
      intro stack ks h e
      have hshift : fuel + 1 + e = fuel + e + 1 := by omega
      rw [hshift]
      cases stack with
      | nil =>
          simp only [walk, Option.some.injEq] at h
          subst h
          simp [walk]
      | cons t rest =>
          cases t with
          | leaf k =>
              cases hw : walk fuel rest with
              | none => simp [walk, hw] at h
              | some ks' =>
                  simp only [walk, hw, Option.some.injEq] at h
                  subst h
                  simp only [walk]
                  rw [ih hw e]
          | node cs =>
              simp only [walk] at h ⊢
              exact ih h e

/-- 燃料够就一定成功：预算不会假报错。 -/
theorem walk_complete (n : Nat) :
    ∀ stack : List SearchTree, stackWork stack = n → ∃ ks, walk n stack = some ks := by
  induction n using Nat.strongRecOn with
  | _ n ih =>
      intro stack hn
      cases stack with
      | nil =>
          cases n with
          | zero => exact ⟨[], by simp [walk]⟩
          | succ m => exact ⟨[], by simp [walk]⟩
      | cons t rest =>
          have hpos : 0 < n := by
            have ht : 0 < t.visitCount := by
              cases t with
              | leaf k => simp [SearchTree.visitCount]
              | node cs =>
                  simp only [SearchTree.visitCount]
                  omega
            have : 0 < stackWork (t :: rest) := by simp only [stackWork]; omega
            omega
          obtain ⟨m, hm⟩ := Nat.exists_eq_succ_of_ne_zero (by omega : n ≠ 0)
          subst hm
          cases t with
          | leaf k =>
              have hrest : stackWork rest = m := by
                simp only [stackWork, SearchTree.visitCount] at hn
                omega
              obtain ⟨ks, hwalk⟩ := ih m (by omega) rest hrest
              exact ⟨k :: ks, by simp only [walk, hwalk]⟩
          | node cs =>
              have hstack : stackWork (cs ++ rest) = m := by
                simp only [stackWork, SearchTree.visitCount] at hn
                rw [stackWork_append]
                omega
              obtain ⟨ks, hwalk⟩ := ih m (by omega) (cs ++ rest) hstack
              exact ⟨ks, by simp only [walk, hwalk]⟩

/-- **行为契约**：`walk fuel [t]` 成功返回 ⇔ 燃料够，且返回值恰好是 `t.keys`。
预算只决定"报错还是返回"，从不改变结果，也从不半途而废。 -/
theorem walk_contract {fuel : Nat} {t : SearchTree} {ks : List (List Int)} :
    walk fuel [t] = some ks ↔ ks = t.keys ∧ t.visitCount ≤ fuel := by
  constructor
  · intro h
    refine ⟨?_, ?_⟩
    · have := walk_keys h
      simpa [SearchTree.keys, List.flatMap_cons] using this
    · by_cases hle : t.visitCount ≤ fuel
      · exact hle
      · have hlt : fuel < t.visitCount := Nat.lt_of_not_le hle
        have hnone : walk fuel [t] = none := walk_short_fails (by simpa [stackWork] using hlt)
        rw [hnone] at h
        simp at h
  · rintro ⟨hks, hle⟩
    subst hks
    have hwork : stackWork [t] = t.visitCount := by simp [stackWork]
    obtain ⟨ks, hwalk⟩ := walk_complete t.visitCount [t] hwork
    have hksEq : ks = t.keys := by
      have := walk_keys hwalk
      simpa [SearchTree.keys, List.flatMap_cons] using this
    have hext : walk (t.visitCount + (fuel - t.visitCount)) [t] = some ks :=
      walk_mono hwalk (fuel - t.visitCount)
    rw [hksEq] at hext
    have hsum : t.visitCount + (fuel - t.visitCount) = fuel := by omega
    rwa [hsum] at hext

end TritFormal.WSP.Budget

-- @proof-triple positive: stackWork_append
-- @proof-triple negative: walk_complete
-- @proof-triple hardened: walk_keys
