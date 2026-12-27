import TritFormal.WSP
import Init.RCases
import Init.Omega
import Init.Data.Nat.Lemmas
import Init.Data.List.Lemmas
import Init.Data.List.Attach
import Init.NotationExtra

/-!
# 两条运行预算的联合模型

`gauge::canonicalize` 生产路径上有两条独立预算：`MAX_SEARCH_NODES` 限制访问节点数，
`MAX_SCAN_WORK` 限制各层候选过滤的累计扫描量（每个内部节点扫一遍本层全部候选，叶子
不扫）。两者计量不同，任一条超限都必须报错，不能返回别的网。

这里把 `WSPBudget.SearchTree` 加权的版本独立建模：内部节点带自己的扫描代价，叶子
代价为零。`walk nodes scans stack` 每访问一个节点扣一格节点预算、再扣该节点的扫描
代价；任一不足都返回 `none`。

主定理 `walk_contract`：`walk nodes scans [t]` 成功返回 ⇔ 两条预算都不低于树的总量，
且返回的键表恰好是 `t.keys`。`walk_bounds` 说明成功自带两条预算的证书，
`walk_short_fails` 说明任一预算不足只能报错，`walk_complete` 说明预算够不会假报错，
`walk_mono` 说明多给预算不改结果。
-/

namespace TritFormal.WSP.BudgetPair

/-- 带扫描代价的抽象搜索树：内部节点带本层候选数，叶子不扫描。 -/
inductive CostTree where
  | leaf (key : List Int)
  | node (scan : Nat) (children : List CostTree)

namespace CostTree

/-- 全部叶子键（无界枚举的结果）。 -/
def keys : CostTree → List (List Int)
  | .leaf k => [k]
  | .node _ cs => cs.flatMap keys

/-- 访问这棵树需要展开的节点数。 -/
def visitCount : CostTree → Nat
  | .leaf _ => 1
  | .node _ cs => 1 + (cs.map visitCount).sum

/-- 访问这棵树累计的扫描量：每个内部节点扫一遍本层候选。 -/
def scanWork : CostTree → Nat
  | .leaf _ => 0
  | .node w cs => w + (cs.map scanWork).sum

end CostTree

/-- 栈上待访问部分的总节点数。 -/
def stackNodes : List CostTree → Nat
  | [] => 0
  | t :: rest => t.visitCount + stackNodes rest

/-- 栈上待访问部分的累计扫描量。 -/
def stackScan : List CostTree → Nat
  | [] => 0
  | t :: rest => t.scanWork + stackScan rest

/-- 显式栈 DFS：每节点扣一格节点预算与该节点的扫描代价，任一不足返回 `none`。 -/
def walk : Nat → Nat → List CostTree → Option (List (List Int))
  | 0, _, [] => some []
  | 0, _, _ :: _ => none
  | _ + 1, _, [] => some []
  | nodes + 1, scans, CostTree.leaf k :: rest =>
      match walk nodes scans rest with
      | none => none
      | some ks => some (k :: ks)
  | nodes + 1, scans, CostTree.node w cs :: rest =>
      if w ≤ scans then walk nodes (scans - w) (cs ++ rest) else none

theorem stackNodes_append (l₁ l₂ : List CostTree) :
    stackNodes (l₁ ++ l₂) = (l₁.map CostTree.visitCount).sum + stackNodes l₂ := by
  induction l₁ with
  | nil => simp
  | cons t ts ih =>
      simp only [List.cons_append, stackNodes, List.map_cons, List.sum_cons, ih]
      omega

theorem stackScan_append (l₁ l₂ : List CostTree) :
    stackScan (l₁ ++ l₂) = (l₁.map CostTree.scanWork).sum + stackScan l₂ := by
  induction l₁ with
  | nil => simp
  | cons t ts ih =>
      simp only [List.cons_append, stackScan, List.map_cons, List.sum_cons, ih]
      omega

/-- 成功返回的键表恰好是栈上全部叶子键——两条预算都不改变内容。 -/
theorem walk_keys {nodes : Nat} :
    ∀ {scans : Nat} {stack : List CostTree} {ks : List (List Int)},
      walk nodes scans stack = some ks → ks = stack.flatMap CostTree.keys := by
  induction nodes with
  | zero =>
      intro scans stack ks h
      cases stack with
      | nil =>
          simp only [walk, Option.some.injEq] at h
          subst h
          rfl
      | cons t rest =>
          cases t with
          | leaf k => simp [walk] at h
          | node w cs => simp [walk] at h
  | succ nodes ih =>
      intro scans stack ks h
      cases stack with
      | nil =>
          simp only [walk, Option.some.injEq] at h
          subst h
          rfl
      | cons t rest =>
          cases t with
          | leaf k =>
              cases hw : walk nodes scans rest with
              | none => simp [walk, hw] at h
              | some ks' =>
                  simp only [walk, hw, Option.some.injEq] at h
                  subst h
                  rw [ih hw]
                  simp [CostTree.keys, List.flatMap_cons]
          | node w cs =>
              simp only [walk] at h
              split at h
              · rw [ih h]
                simp [CostTree.keys, List.flatMap_append]
              · simp at h

/-- 成功自带两条预算的证书：节点数不超、扫描量不超。 -/
theorem walk_bounds {nodes : Nat} :
    ∀ {scans : Nat} {stack : List CostTree} {ks : List (List Int)},
      walk nodes scans stack = some ks → stackNodes stack ≤ nodes ∧ stackScan stack ≤ scans := by
  induction nodes with
  | zero =>
      intro scans stack ks h
      cases stack with
      | nil => simp [stackNodes, stackScan]
      | cons t rest =>
          cases t with
          | leaf k => simp [walk] at h
          | node w cs => simp [walk] at h
  | succ nodes ih =>
      intro scans stack ks h
      cases stack with
      | nil => simp [stackNodes, stackScan]
      | cons t rest =>
          cases t with
          | leaf k =>
              cases hw : walk nodes scans rest with
              | none => simp [walk, hw] at h
              | some ks' =>
                  simp only [walk, hw, Option.some.injEq] at h
                  subst h
                  obtain ⟨hb1, hb2⟩ := ih hw
                  simp only [stackNodes, stackScan, CostTree.visitCount, CostTree.scanWork] at hb1 hb2 ⊢
                  constructor <;> omega
          | node w cs =>
              simp only [walk] at h
              split at h
              · rename_i hwle
                have hle : w ≤ scans := by omega
                obtain ⟨hb1, hb2⟩ := ih h
                rw [stackNodes_append] at hb1
                rw [stackScan_append] at hb2
                simp only [stackNodes, stackScan, CostTree.visitCount, CostTree.scanWork]
                  at hb1 hb2 ⊢
                constructor <;> omega
              · simp at h

/-- 任一预算不足只能报错，不存在"悄悄返回一半"或换成别的网。 -/
theorem walk_short_fails {nodes scans : Nat} {stack : List CostTree} :
    (nodes < stackNodes stack ∨ scans < stackScan stack) → walk nodes scans stack = none := by
  intro h
  cases hw : walk nodes scans stack with
  | none => rfl
  | some ks =>
      obtain ⟨hb1, hb2⟩ := walk_bounds hw
      exact absurd h (by omega)

/-- 多给预算不改变返回值。 -/
theorem walk_mono {nodes : Nat} :
    ∀ {scans : Nat} {stack : List CostTree} {ks : List (List Int)},
      walk nodes scans stack = some ks →
      ∀ e f : Nat, walk (nodes + e) (scans + f) stack = some ks := by
  induction nodes with
  | zero =>
      intro scans stack ks h e f
      cases stack with
      | nil =>
          simp only [walk, Option.some.injEq] at h
          subst h
          cases e with
          | zero => simp [walk]
          | succ m => simp [walk]
      | cons t rest =>
          cases t with
          | leaf k => simp [walk] at h
          | node w cs => simp [walk] at h
  | succ nodes ih =>
      intro scans stack ks h e f
      have hshift : nodes + 1 + e = nodes + e + 1 := by omega
      rw [hshift]
      cases stack with
      | nil =>
          simp only [walk, Option.some.injEq] at h
          subst h
          simp [walk]
      | cons t rest =>
          cases t with
          | leaf k =>
              cases hw : walk nodes scans rest with
              | none => simp [walk, hw] at h
              | some ks' =>
                  simp only [walk, hw, Option.some.injEq] at h
                  subst h
                  simp only [walk]
                  rw [ih hw e f]
          | node w cs =>
              simp only [walk] at h ⊢
              split at h
              · rename_i hwle
                have hle : w ≤ scans + f := by omega
                rw [ite_eq_left hle]
                have hsub : scans + f - w = (scans - w) + f := by omega
                rw [hsub]
                exact ih h e f
              · simp at h

/-- 两条预算都够就一定成功：不会假报错。 -/
theorem walk_complete (nodes : Nat) :
    ∀ (stack : List CostTree) (scans : Nat),
      stackNodes stack ≤ nodes → stackScan stack ≤ scans → ∃ ks, walk nodes scans stack = some ks := by
  induction nodes with
  | zero =>
      intro stack scans hn _hs
      cases stack with
      | nil => exact ⟨[], by simp [walk]⟩
      | cons t rest =>
          cases t with
          | leaf k =>
              simp only [stackNodes, CostTree.visitCount] at hn
              exact False.elim (by omega)
          | node w cs =>
              simp only [stackNodes, CostTree.visitCount] at hn
              exact False.elim (by omega)
  | succ nodes ih =>
      intro stack scans hn hs
      cases stack with
      | nil => exact ⟨[], by simp [walk]⟩
      | cons t rest =>
          cases t with
          | leaf k =>
              have hnodes : stackNodes rest ≤ nodes := by
                simp only [stackNodes, CostTree.visitCount] at hn
                omega
              have hscan : stackScan rest ≤ scans := by
                simpa [stackScan, CostTree.scanWork] using hs
              obtain ⟨ks, hwalk⟩ := ih rest scans hnodes hscan
              exact ⟨k :: ks, by simp only [walk, hwalk]⟩
          | node w cs =>
              have hw : w ≤ scans := by
                simp only [stackScan, CostTree.scanWork] at hs
                omega
              have hnodes : stackNodes (cs ++ rest) ≤ nodes := by
                rw [stackNodes_append]
                simp only [stackNodes, CostTree.visitCount] at hn
                omega
              have hscan : stackScan (cs ++ rest) ≤ scans - w := by
                rw [stackScan_append]
                simp only [stackScan, CostTree.scanWork] at hs
                omega
              obtain ⟨ks, hwalk⟩ := ih (cs ++ rest) (scans - w) hnodes hscan
              exact ⟨ks, by simp only [walk, ite_eq_left hw, hwalk]⟩

/-- **行为契约**：`walk nodes scans [t]` 成功返回 ⇔ 两条预算都不低于树的总量，且
返回值恰好是 `t.keys`。预算只决定"报错还是返回"，从不改变结果。 -/
theorem walk_contract {nodes scans : Nat} {t : CostTree} {ks : List (List Int)} :
    walk nodes scans [t] = some ks ↔
      ks = t.keys ∧ t.visitCount ≤ nodes ∧ t.scanWork ≤ scans := by
  constructor
  · intro h
    have hb := walk_bounds h
    refine ⟨?_, ?_, ?_⟩
    · have := walk_keys h
      simpa [CostTree.keys, List.flatMap_cons] using this
    · simpa [stackNodes] using hb.1
    · simpa [stackScan] using hb.2
  · rintro ⟨hks, hn, hs⟩
    subst hks
    obtain ⟨ks, hwalk⟩ :=
      walk_complete t.visitCount [t] t.scanWork (by simp [stackNodes]) (by simp [stackScan])
    have hksEq : ks = t.keys := by
      have := walk_keys hwalk
      simpa [CostTree.keys, List.flatMap_cons] using this
    have hext : walk (t.visitCount + (nodes - t.visitCount))
        (t.scanWork + (scans - t.scanWork)) [t] = some ks :=
      walk_mono hwalk (nodes - t.visitCount) (scans - t.scanWork)
    rw [hksEq] at hext
    have hsumN : t.visitCount + (nodes - t.visitCount) = nodes := by omega
    have hsumS : t.scanWork + (scans - t.scanWork) = scans := by omega
    rwa [hsumN, hsumS] at hext

end TritFormal.WSP.BudgetPair



-- @proof-triple positive: walk_short_fails
-- @proof-triple negative: walk_complete
-- @proof-triple hardened: stackNodes_append
