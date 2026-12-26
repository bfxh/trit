/-
trit-formal / WSPCanonicalStateSearchDedup.lean

`WSPCanonicalStateSearch` 的兄弟去重、扫描成本计数与预算树续篇：按
`(分支键, 子状态键)` 去重、过滤/去重/展开单节点守恒、整棵过滤树的累计计数、
`BudgetPair.CostTree` 扫描代价、以及去重后最小键保持。通用路径枚举与 argmin 过滤
留在 `TritFormal.WSPCanonicalStateSearch`。
-/

import TritFormal.WSPCanonicalStateSearch

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace StateSearch

open CanonicalKey
open GaugeChoice
open GaugePrefilter
open GaugeCandidate
open GaugeRuleNet
open GaugeDsl
section Generic

variable {σ : Type}

/-! ## 兄弟去重：按 `(分支键, 子状态键)` 保留第一次出现 -/

/-- 从分支表里删掉全部与 `p` 相同的 `(分支键, 子状态键)`。 -/
def removePair (key : σ → List Int) (p : List Int × List Int) :
    List (List Int × σ) → List (List Int × σ)
  | [] => []
  | b :: rest =>
      if (b.1, key b.2) = p then removePair key p rest
      else b :: removePair key p rest

/-- 删除不会增加长度。 -/
theorem removePair_length_le (key : σ → List Int) (p : List Int × List Int) :
    ∀ bs : List (List Int × σ), (removePair key p bs).length ≤ bs.length
  | [] => Nat.le_refl _
  | b :: rest => by
      by_cases h : (b.1, key b.2) = p
      · simp [removePair, h]
        exact Nat.le_succ_of_le (removePair_length_le key p rest)
      · simp [removePair, h]
        exact removePair_length_le key p rest

/-- `removePair` 的成员刻画。 -/
theorem mem_removePair {key : σ → List Int} {p : List Int × List Int} :
    ∀ {bs : List (List Int × σ)} {b},
      b ∈ removePair key p bs ↔ b ∈ bs ∧ (b.1, key b.2) ≠ p
  | [], b => by simp [removePair]
  | b0 :: rest, b => by
      by_cases h : (b0.1, key b0.2) = p
      · simp only [removePair, h, ite_true]
        rw [mem_removePair (bs := rest)]
        constructor
        · intro hb
          exact ⟨List.mem_cons_of_mem _ hb.1, hb.2⟩
        · intro hb
          rcases List.mem_cons.mp hb.1 with heq | hrest
          · subst heq
            exact absurd h hb.2
          · exact ⟨hrest, hb.2⟩
      · simp only [removePair, h, ite_false]
        constructor
        · intro hb
          rcases List.mem_cons.mp hb with heq | hrest
          · exact ⟨List.mem_cons.mpr (Or.inl heq), by rw [heq]; exact h⟩
          · have hrec := mem_removePair.mp hrest
            exact ⟨List.mem_cons.mpr (Or.inr hrec.1), hrec.2⟩
        · intro hb
          rcases hb with ⟨hcons, hp⟩
          rcases List.mem_cons.mp hcons with heq | hrest
          · subst b
            exact List.mem_cons_self
          · exact List.mem_cons_of_mem _ (mem_removePair.mpr ⟨hrest, hp⟩)

/-- 同一节点内的兄弟去重：按 `(分支键, 子状态键)` 保留第一次出现的分支。
    Rust `search` 用 `net_key` 做同样的事；`net_key` 包含本层键，所以这个键比
    Rust 的更粗，丢掉的分支只会更少。 -/
def dedupBranches (key : σ → List Int) (bs : List (List Int × σ)) :
    List (List Int × σ) :=
  match bs with
  | [] => []
  | b :: rest =>
      b :: dedupBranches key (removePair key (b.1, key b.2) rest)
termination_by bs.length
decreasing_by
  simp
  have := removePair_length_le key (b.1, key b.2) rest
  omega

/-- 去重只删分支，不造新分支。 -/
theorem dedupBranches_subset {key : σ → List Int}
    (bs : List (List Int × σ)) :
    ∀ {b}, b ∈ dedupBranches key bs → b ∈ bs := by
  match bs with
  | [] => intro b hb; simp [dedupBranches] at hb
  | b0 :: rest =>
      intro b hb
      rw [dedupBranches] at hb
      simp only [List.mem_cons] at hb
      rcases hb with rfl | hb
      · exact List.mem_cons_self
      · exact List.mem_cons_of_mem _
          ((mem_removePair.mp
            (dedupBranches_subset (removePair key (b0.1, key b0.2) rest) hb)).1)
termination_by bs.length
decreasing_by
  simp
  have := removePair_length_le key (b0.1, key b0.2) rest
  omega

/-- 非空分支表去重后仍非空：去重至少留下第一条分支。 -/
theorem dedupBranches_ne_nil {key : σ → List Int} (bs : List (List Int × σ))
    (h : bs ≠ []) : dedupBranches key bs ≠ [] := by
  cases bs with
  | nil => exact absurd rfl h
  | cons b rest => simp [dedupBranches]

/-- 每个被去掉的分支都有一个保留下来的分支，分支键与子状态键都相同。 -/
theorem exists_mem_dedupBranches {key : σ → List Int}
    (bs : List (List Int × σ)) :
    ∀ {b}, b ∈ bs →
      ∃ b' ∈ dedupBranches key bs, b'.1 = b.1 ∧ key b'.2 = key b.2 := by
  match bs with
  | [] => intro b hb; simp at hb
  | b0 :: rest =>
      intro b hb
      by_cases hsame : (b.1, key b.2) = (b0.1, key b0.2)
      · refine ⟨b0, ?_, (congrArg Prod.fst hsame).symm,
          (congrArg Prod.snd hsame).symm⟩
        rw [dedupBranches]
        exact List.mem_cons_self
      · have hb' : b ∈ removePair key (b0.1, key b0.2) rest := by
          have hmem : b ∈ rest := by
            rcases List.mem_cons.mp hb with rfl | hmem
            · exact absurd rfl hsame
            · exact hmem
          exact mem_removePair.mpr ⟨hmem, hsame⟩
        obtain ⟨b', hb'mem, hbr, hkey⟩ :=
          exists_mem_dedupBranches (removePair key (b0.1, key b0.2) rest) hb'
        refine ⟨b', ?_, hbr, hkey⟩
        rw [dedupBranches]
        exact List.mem_cons_of_mem _ hb'mem
termination_by bs.length
decreasing_by
  simp
  have := removePair_length_le key (b0.1, key b0.2) rest
  omega

/-- 去重不增加长度：`bs.length - dedupBranches.length` 就是 Rust `stats.deduped`
    在这一层跳过的分支数。 -/
theorem dedupBranches_length_le (key : σ → List Int) (bs : List (List Int × σ)) :
    (dedupBranches key bs).length ≤ bs.length := by
  match bs with
  | [] => simp [dedupBranches]
  | b0 :: rest =>
      rw [dedupBranches]
      simp only [List.length_cons]
      have h1 := dedupBranches_length_le key (removePair key (b0.1, key b0.2) rest)
      have h2 := removePair_length_le key (b0.1, key b0.2) rest
      omega
termination_by bs.length
decreasing_by
  simp
  have := removePair_length_le key (b0.1, key b0.2) rest
  omega

/-- 跳过的分支数恰好是长度差。 -/
theorem dedupBranches_length_add_dropped (key : σ → List Int)
    (bs : List (List Int × σ)) :
    (dedupBranches key bs).length
        + (bs.length - (dedupBranches key bs).length) = bs.length :=
  Nat.add_sub_of_le (dedupBranches_length_le key bs)

/-- 单节点被层内 argmin 过滤掉的分支数（Rust `stats.filtered`）。 -/
def filteredAt (step : σ → List (List Int × σ)) (s : σ) : Nat :=
  (step s).length - (minBranches step s).length

/-- 单节点兄弟去重跳过的分支数（Rust `stats.deduped`）。 -/
def dedupedAt (step : σ → List (List Int × σ)) (key : σ → List Int) (s : σ) : Nat :=
  (minBranches step s).length - (dedupBranches key (minBranches step s)).length

/-- 单节点实际递归展开的分支数。 -/
def keptAt (step : σ → List (List Int × σ)) (key : σ → List Int) (s : σ) : Nat :=
  (dedupBranches key (minBranches step s)).length

/-- **单节点计数守恒**：扫描数 = 过滤数 + 去重数 + 实际展开数，对应 Rust
    `stats.scanned` 与 `stats.filtered` / `stats.deduped` / 递归子节点数。 -/
theorem filtered_add_deduped_add_kept (step : σ → List (List Int × σ))
    (key : σ → List Int) (s : σ) :
    filteredAt step s + dedupedAt step key s + keptAt step key s
      = (step s).length := by
  unfold filteredAt dedupedAt keptAt
  have h1 := minBranches_length_le (step := step) (s := s)
  have h2 := dedupBranches_length_le key (minBranches step s)
  omega

/-- 三个逐点相等的计数在 `foldr` 求和下仍相等。 -/
theorem foldr_add_eq_add_of_pointwise {α : Type} (l : List α)
    (f g h k : α → Nat)
    (hpt : ∀ a ∈ l, f a = g a + h a + k a) :
    l.foldr (fun a acc => f a + acc) 0
      = l.foldr (fun a acc => g a + acc) 0
        + l.foldr (fun a acc => h a + acc) 0
        + l.foldr (fun a acc => k a + acc) 0 := by
  induction l with
  | nil => simp
  | cons a rest ih =>
      simp only [List.foldr_cons]
      have ha := hpt a (by simp)
      have hrest : ∀ b ∈ rest, f b = g b + h b + k b :=
        fun b hb => hpt b (by simp [hb])
      have hih := ih hrest
      omega

/-- 过滤搜索树上的累计扫描数（Rust `stats.scanned`）。 -/
def scannedTotal (step : σ → List (List Int × σ)) (key : σ → List Int) :
    Nat → σ → Nat
  | 0, _ => 0
  | n + 1, s =>
      (step s).length
        + (dedupBranches key (minBranches step s)).foldr
            (fun c acc => scannedTotal step key n c.2 + acc) 0

/-- 累计过滤数（Rust `stats.filtered`）。 -/
def filteredTotal (step : σ → List (List Int × σ)) (key : σ → List Int) :
    Nat → σ → Nat
  | 0, _ => 0
  | n + 1, s =>
      filteredAt step s
        + (dedupBranches key (minBranches step s)).foldr
            (fun c acc => filteredTotal step key n c.2 + acc) 0

/-- 累计去重数（Rust `stats.deduped`）。 -/
def dedupedTotal (step : σ → List (List Int × σ)) (key : σ → List Int) :
    Nat → σ → Nat
  | 0, _ => 0
  | n + 1, s =>
      dedupedAt step key s
        + (dedupBranches key (minBranches step s)).foldr
            (fun c acc => dedupedTotal step key n c.2 + acc) 0

/-- 累计实际展开数（Rust `stats.expanded` 的递归边计数）。 -/
def keptTotal (step : σ → List (List Int × σ)) (key : σ → List Int) :
    Nat → σ → Nat
  | 0, _ => 0
  | n + 1, s =>
      keptAt step key s
        + (dedupBranches key (minBranches step s)).foldr
            (fun c acc => keptTotal step key n c.2 + acc) 0

/-- **累计计数守恒**：整棵过滤搜索树的 `扫描 = 过滤 + 去重 + 展开`。 -/
theorem scannedTotal_eq_sum (step : σ → List (List Int × σ)) (key : σ → List Int) :
    ∀ (n : Nat) (s : σ),
      scannedTotal step key n s
        = filteredTotal step key n s + dedupedTotal step key n s
          + keptTotal step key n s
  | 0, s => by simp [scannedTotal, filteredTotal, dedupedTotal, keptTotal]
  | n + 1, s => by
      simp only [scannedTotal, filteredTotal, dedupedTotal, keptTotal]
      have hnode := filtered_add_deduped_add_kept step key s
      have hfold := foldr_add_eq_add_of_pointwise
        (dedupBranches key (minBranches step s))
        (fun c : List Int × σ => scannedTotal step key n c.2)
        (fun c => filteredTotal step key n c.2)
        (fun c => dedupedTotal step key n c.2)
        (fun c => keptTotal step key n c.2)
        (fun c _ => scannedTotal_eq_sum step key n c.2)
      omega

/-- 过滤数与去重数之和不超过扫描数：Rust `stats.filtered + stats.deduped`
    只是 `stats.scanned` 中未进入递归的两部分。 -/
theorem filtered_add_deduped_le_scannedTotal
    (step : σ → List (List Int × σ)) (key : σ → List Int)
    (n : Nat) (s : σ) :
    filteredTotal step key n s + dedupedTotal step key n s
      ≤ scannedTotal step key n s := by
  rw [scannedTotal_eq_sum]
  omega

/-- 把去重过滤搜索树铺成带扫描代价的 `CostTree`：内部节点的扫描代价是本层候选
    总数，子节点是去重后的保留分支。`pre` 是已拼接的前缀键。 -/
def keyCostTree (pre : List Int) (step : σ → List (List Int × σ))
    (key : σ → List Int) (finish : σ → List Int) :
    Nat → σ → BudgetPair.CostTree
  | 0, s => .leaf (pre ++ finish s)
  | n + 1, s =>
      .node (step s).length
        ((dedupBranches key (minBranches step s)).map
          (fun c => keyCostTree (pre ++ c.1) step key finish n c.2))

/-- `CostTree` 的累计扫描量恰好等于 `scannedTotal`。 -/
theorem scanWork_keyCostTree (step : σ → List (List Int × σ))
    (key : σ → List Int) (finish : σ → List Int) :
    ∀ (n : Nat) (pre : List Int) (s : σ),
      (keyCostTree pre step key finish n s).scanWork
        = scannedTotal step key n s := by
  intro n
  induction n with
  | zero =>
      intro pre s
      simp [keyCostTree, scannedTotal, BudgetPair.CostTree.scanWork]
  | succ n ihn =>
      intro pre s
      simp only [keyCostTree, BudgetPair.CostTree.scanWork, scannedTotal]
      congr 1
      induction (dedupBranches key (minBranches step s)) with
      | nil => simp
      | cons c cs ihcs =>
          simp only [List.map_cons, List.sum_cons, List.foldr_cons]
          rw [ihn (pre ++ c.1) c.2, ihcs]

/-- **扫描预算契约**：`BudgetPair.walk` 在这棵树上的成功条件恰好是
    `扫描预算 ≥ scannedTotal`（外加上界与节点预算），返回值就是全部叶子键。 -/
theorem walk_keyCostTree_contract (pre : List Int)
    (step : σ → List (List Int × σ)) (key : σ → List Int)
    (finish : σ → List Int) (nodes scans : Nat) (n : Nat) (s : σ)
    (ks : List (List Int)) :
    BudgetPair.walk nodes scans [keyCostTree pre step key finish n s] = some ks ↔
      ks = (keyCostTree pre step key finish n s).keys
        ∧ (keyCostTree pre step key finish n s).visitCount ≤ nodes
        ∧ scannedTotal step key n s ≤ scans := by
  rw [BudgetPair.walk_contract, scanWork_keyCostTree step key finish n pre s]

/-- 去重后的 `(分支键, 子状态键)` 表不含重复项。 -/
theorem dedupBranches_pairs_nodup (key : σ → List Int) (bs : List (List Int × σ)) :
    ((dedupBranches key bs).map (fun b => (b.1, key b.2))).Nodup := by
  match bs with
  | [] => simp [dedupBranches]
  | b0 :: rest =>
      rw [dedupBranches]
      simp only [List.map_cons, List.nodup_cons]
      constructor
      · intro hmem
        obtain ⟨b', hb', hpair⟩ := List.mem_map.mp hmem
        have hb'bs :=
          dedupBranches_subset (removePair key (b0.1, key b0.2) rest) hb'
        exact (mem_removePair.mp hb'bs).2 hpair
      · exact dedupBranches_pairs_nodup key (removePair key (b0.1, key b0.2) rest)
termination_by bs.length
decreasing_by
  simp
  have := removePair_length_le key (b0.1, key b0.2) rest
  omega

/-- 去重恰好保留 `bs` 中出现的 `(分支键, 子状态键)` 集合：成员关系双向保持。 -/
theorem mem_pair_dedupBranches {key : σ → List Int}
    {bs : List (List Int × σ)} {b : List Int × σ} :
    (b.1, key b.2) ∈ (dedupBranches key bs).map (fun x => (x.1, key x.2)) ↔
      (b.1, key b.2) ∈ bs.map (fun x => (x.1, key x.2)) := by
  constructor
  · intro hmem
    obtain ⟨b', hb', hpair⟩ := List.mem_map.mp hmem
    exact List.mem_map.mpr
      ⟨b', dedupBranches_subset bs hb', hpair⟩
  · intro hmem
    obtain ⟨b', hb', hpair⟩ := List.mem_map.mp hmem
    obtain ⟨b'', hb'', hfst, hsnd⟩ := exists_mem_dedupBranches bs hb'
    refine List.mem_map.mpr ⟨b'', hb'', ?_⟩
    rw [← hpair, hfst, hsnd]

/-- 若 `p` 不在分支的 pair 表里，`removePair` 是恒等。 -/
theorem removePair_eq_self_of_not_mem_pair {key : σ → List Int}
    {p : List Int × List Int} :
    ∀ (bs : List (List Int × σ)),
      p ∉ bs.map (fun b => (b.1, key b.2)) → removePair key p bs = bs
  | [], _ => rfl
  | b :: rest, h => by
      have hb : (b.1, key b.2) ≠ p := by
        intro heq
        exact h (List.mem_map.mpr ⟨b, List.mem_cons_self, heq⟩)
      have hrest : p ∉ rest.map (fun x => (x.1, key x.2)) := by
        intro hmem
        obtain ⟨x, hx, hpx⟩ := List.mem_map.mp hmem
        exact h (List.mem_map.mpr ⟨x, List.mem_cons_of_mem _ hx, hpx⟩)
      simp [removePair, hb, removePair_eq_self_of_not_mem_pair rest hrest]

/-- pair 表无重复时，兄弟去重是恒等。 -/
theorem dedupBranches_eq_self_of_pairs_nodup (key : σ → List Int) :
    ∀ (bs : List (List Int × σ)),
      (bs.map (fun b => (b.1, key b.2))).Nodup → dedupBranches key bs = bs
  | [], _ => by simp [dedupBranches]
  | b :: rest, h => by
      rw [dedupBranches]
      simp only [List.map_cons, List.nodup_cons] at h
      rw [removePair_eq_self_of_not_mem_pair rest h.1,
        dedupBranches_eq_self_of_pairs_nodup key rest h.2]

/-- 兄弟去重幂等：重复调用不会继续删分支。 -/
theorem dedupBranches_idem (key : σ → List Int) (bs : List (List Int × σ)) :
    dedupBranches key (dedupBranches key bs) = dedupBranches key bs :=
  dedupBranches_eq_self_of_pairs_nodup key (dedupBranches key bs)
    (dedupBranches_pairs_nodup key bs)

/-- 每步只走去重后的 `minBranches` 的路径。 -/
def dedupPathsFrom (step : σ → List (List Int × σ)) (key : σ → List Int)
    (finish : σ → List Int) : Nat → σ → List (List (List Int))
  | 0, s => [[finish s]]
  | n + 1, s =>
      (dedupBranches key (minBranches step s)).flatMap (fun c =>
        (dedupPathsFrom step key finish n c.2).map (fun p => c.1 :: p))

/-- `keyCostTree` 的叶子键表恰是去重路径表的拼接键（带前缀 `pre`）。 -/
theorem keys_keyCostTree (step : σ → List (List Int × σ))
    (key : σ → List Int) (finish : σ → List Int) :
    ∀ (n : Nat) (pre : List Int) (s : σ),
      (keyCostTree pre step key finish n s).keys
        = (dedupPathsFrom step key finish n s).map
            (fun p => pre ++ concatKeys p) := by
  intro n
  induction n with
  | zero =>
      intro pre s
      simp [keyCostTree, dedupPathsFrom, BudgetPair.CostTree.keys, concatKeys]
  | succ n ihn =>
      intro pre s
      simp only [keyCostTree, dedupPathsFrom, BudgetPair.CostTree.keys]
      rw [List.flatMap_map, List.map_flatMap]
      induction (dedupBranches key (minBranches step s)) with
      | nil => simp
      | cons c cs ihcs =>
          simp only [List.flatMap_cons]
          have hchild := ihn (pre ++ c.1) c.2
          have hcons : ∀ p : List (List Int),
              (pre ++ c.1) ++ concatKeys p = pre ++ concatKeys (c.1 :: p) := by
            intro p
            rw [show concatKeys (c.1 :: p) = c.1 ++ concatKeys p from rfl,
              List.append_assoc]
          rw [hchild, List.map_congr_left (fun p _ => hcons p), ihcs, List.map_map]
          rfl

/-- 空前缀版：`keyCostTree` 的叶子键表恰是去重路径的拼接键表。 -/
theorem keys_keyCostTree_nil (step : σ → List (List Int × σ))
    (key : σ → List Int) (finish : σ → List Int) (n : Nat) (s : σ) :
    (keyCostTree [] step key finish n s).keys
      = (dedupPathsFrom step key finish n s).map concatKeys := by
  rw [keys_keyCostTree]
  simp

/-- 有界 `walk` 成功返回的键表就是去重路径的拼接键表。 -/
theorem walk_keyCostTree_keys (step : σ → List (List Int × σ))
    (key : σ → List Int) (finish : σ → List Int)
    {nodes scans : Nat} {n : Nat} {s : σ} {ks : List (List Int)}
    (hwalk : BudgetPair.walk nodes scans [keyCostTree [] step key finish n s] = some ks) :
    ks = (dedupPathsFrom step key finish n s).map concatKeys := by
  have hks := (BudgetPair.walk_contract.mp hwalk).1
  rw [hks, keys_keyCostTree_nil]

/-- `dedupPathsFrom` 在 `n+1` 步的成员分解。 -/
theorem mem_dedupPathsFrom_succ {step : σ → List (List Int × σ)}
    {key : σ → List Int} {finish : σ → List Int} {n : Nat} {s : σ}
    {p : List (List Int)} :
    p ∈ dedupPathsFrom step key finish (n + 1) s ↔
      ∃ c ∈ dedupBranches key (minBranches step s),
        ∃ q ∈ dedupPathsFrom step key finish n c.2, p = c.1 :: q := by
  simp only [dedupPathsFrom, List.mem_flatMap, List.mem_map]
  constructor
  · rintro ⟨c, hc, q, hq, rfl⟩
    exact ⟨c, hc, q, hq, rfl⟩
  · rintro ⟨c, hc, q, hq, rfl⟩
    exact ⟨c, hc, q, hq, rfl⟩

/-- 去重路径仍是“只走 argmin 分支”的路径。 -/
theorem dedupPathsFrom_subset_layerPaths {step : σ → List (List Int × σ)}
    {key : σ → List Int} {finish : σ → List Int} :
    ∀ {n : Nat} {s : σ} {p : List (List Int)},
      p ∈ dedupPathsFrom step key finish n s →
        p ∈ layerPathsFrom step finish n s := by
  intro n
  induction n with
  | zero =>
      intro s p hp
      simpa [dedupPathsFrom, layerPathsFrom] using hp
  | succ n ih =>
      intro s p hp
      rw [mem_dedupPathsFrom_succ] at hp
      obtain ⟨c, hc, q, hq, rfl⟩ := hp
      exact mem_layerPathsFrom_succ.mpr
        ⟨c, dedupBranches_subset (minBranches step s) hc, q, ih hq, rfl⟩

/-- 活状态上 `dedupPathsFrom` 非空：兄弟去重不会把路径表剪空。 -/
theorem live_dedupPathsFrom {step : σ → List (List Int × σ)}
    {key : σ → List Int} {finish : σ → List Int} :
    ∀ {n : Nat} {s : σ}, Live step n s → dedupPathsFrom step key finish n s ≠ [] := by
  intro n
  induction n with
  | zero =>
      intro s _
      simp [dedupPathsFrom]
  | succ n ih =>
      intro s hlive
      obtain ⟨hne, hrec⟩ := hlive
      obtain ⟨b, hb, _⟩ := minBranches_best (step := step) hne
      have hbne : minBranches step s ≠ [] := by
        intro hnil
        rw [hnil] at hb
        simp at hb
      have hdne : dedupBranches key (minBranches step s) ≠ [] :=
        dedupBranches_ne_nil (minBranches step s) hbne
      obtain ⟨c, hc⟩ := List.exists_mem_of_ne_nil _ hdne
      have hqne : dedupPathsFrom step key finish n c.2 ≠ [] :=
        ih (hrec c (minBranches_subset (dedupBranches_subset (minBranches step s) hc)))
      obtain ⟨q, hq⟩ := List.exists_mem_of_ne_nil _ hqne
      have hmem : c.1 :: q ∈ dedupPathsFrom step key finish (n + 1) s :=
        mem_dedupPathsFrom_succ.mpr ⟨c, hc, q, hq, rfl⟩
      intro hnil
      rw [hnil] at hmem
      simp at hmem

/-- **去重覆盖每条保留路径的值**：若子状态键相等蕴含子树路径集合相同，则每条
    `layerPathsFrom` 路径都有一条 `dedupPathsFrom` 路径与它整键相同。 -/
theorem exists_dedupPath_value_eq {step : σ → List (List Int × σ)}
    {key : σ → List Int} {finish : σ → List Int}
    (hcong : ∀ t t', key t = key t' →
      ∀ {m : Nat} {p : List (List Int)},
        p ∈ layerPathsFrom step finish m t ↔
          p ∈ layerPathsFrom step finish m t') :
    ∀ {n : Nat} {s : σ} {p : List (List Int)},
      p ∈ layerPathsFrom step finish n s →
        ∃ q ∈ dedupPathsFrom step key finish n s,
          concatKeys q = concatKeys p := by
  intro n
  induction n with
  | zero =>
      intro s p hp
      simp [layerPathsFrom] at hp
      subst hp
      exact ⟨[finish s], by simp [dedupPathsFrom], rfl⟩
  | succ n ih =>
      intro s p hp
      rw [mem_layerPathsFrom_succ] at hp
      obtain ⟨c, hc, q, hq, rfl⟩ := hp
      obtain ⟨c', hc', hbr, hkey⟩ := exists_mem_dedupBranches (minBranches step s) hc
      have hq' : q ∈ layerPathsFrom step finish n c'.2 :=
        (hcong c'.2 c.2 hkey).mpr hq
      obtain ⟨q', hq'mem, hq'val⟩ := ih hq'
      refine ⟨c'.1 :: q',
        mem_dedupPathsFrom_succ.mpr ⟨c', hc', q', hq'mem, rfl⟩, ?_⟩
      simp only [concatKeys, hbr, hq'val]

/-- **兄弟去重不改变最小键**：在子状态键相等蕴含子树相同的同余前提下，
    `dedupPathsFrom` 的 `keyMin?` 等于 `layerPathsFrom` 的 `keyMin?`。 -/
theorem keyMin?_dedupPaths_eq_layerPaths {step : σ → List (List Int × σ)}
    {key : σ → List Int} {finish : σ → List Int}
    (hcong : ∀ t t', key t = key t' →
      ∀ {m : Nat} {p : List (List Int)},
        p ∈ layerPathsFrom step finish m t ↔
          p ∈ layerPathsFrom step finish m t')
    {n : Nat} {s : σ} (hlive : Live step n s) :
    keyMin? ((dedupPathsFrom step key finish n s).map concatKeys)
      = keyMin? ((layerPathsFrom step finish n s).map concatKeys) := by
  have hLne : layerPathsFrom step finish n s ≠ [] := live_layerPathsFrom hlive
  obtain ⟨pL0, hpL0⟩ := List.exists_mem_of_ne_nil _ hLne
  obtain ⟨q0, hq0, _⟩ := exists_dedupPath_value_eq hcong hpL0
  have hDne : dedupPathsFrom step key finish n s ≠ [] := by
    intro hnil
    rw [hnil] at hq0
    simp at hq0
  have hDmap : (dedupPathsFrom step key finish n s).map concatKeys ≠ [] := by
    cases h : dedupPathsFrom step key finish n s with
    | nil => exact absurd h hDne
    | cons p ps => simp
  have hLmap : (layerPathsFrom step finish n s).map concatKeys ≠ [] := by
    cases h : layerPathsFrom step finish n s with
    | nil => exact absurd h hLne
    | cons p ps => simp
  obtain ⟨mD, hmD⟩ := keyMin?_some_of_ne_nil hDmap
  obtain ⟨mL, hmL⟩ := keyMin?_some_of_ne_nil hLmap
  obtain ⟨pD, hpD, hpDm⟩ := List.mem_map.mp (keyMin?_mem hmD)
  have hanti1 : ¬ KeyLt mD mL := by
    have hlow := keyMin?_isLowerBound hmL (concatKeys pD)
      (List.mem_map.mpr
        ⟨pD, dedupPathsFrom_subset_layerPaths hpD, rfl⟩)
    simpa [hpDm] using hlow
  obtain ⟨pL, hpL, hpLm⟩ := List.mem_map.mp (keyMin?_mem hmL)
  obtain ⟨qD, hqD, hqDval⟩ := exists_dedupPath_value_eq hcong hpL
  have hanti2 : ¬ KeyLt mL mD := by
    have hlow := keyMin?_isLowerBound hmD (concatKeys qD)
      (List.mem_map.mpr ⟨qD, hqD, rfl⟩)
    simpa [hqDval, hpLm] using hlow
  have heq : mD = mL := by
    rcases KeyLt.trichotomy_total mD mL with h | h | h
    · exact absurd h hanti1
    · exact h
    · exact absurd h hanti2
  rw [hmD, hmL, heq]

/-- **键单射时同余前提自动成立**：若 `key` 在状态上单射，则兄弟去重不改变最小
    键，`hcong` 不再是额外假设。Rust `net_key` 的全字段序列化就是这条单射性的
    预期见证。 -/
theorem keyMin?_dedupPaths_eq_layerPaths_of_injective
    {step : σ → List (List Int × σ)} {key : σ → List Int} {finish : σ → List Int}
    (hinj : ∀ t t', key t = key t' → t = t')
    {n : Nat} {s : σ} (hlive : Live step n s) :
    keyMin? ((dedupPathsFrom step key finish n s).map concatKeys)
      = keyMin? ((layerPathsFrom step finish n s).map concatKeys) := by
  refine keyMin?_dedupPaths_eq_layerPaths (fun t t' h => ?_) hlive
  rw [hinj t t' h]

/-- 带可达不变量的去重覆盖：只需在 `Inv` 状态上假设键相等蕴含子树相同。 -/
theorem exists_dedupPath_value_eq_inv {Inv : σ → Prop}
    {step : σ → List (List Int × σ)} {key : σ → List Int} {finish : σ → List Int}
    (hpres : ∀ t, Inv t → ∀ c ∈ step t, Inv c.2)
    (hcong : ∀ t, Inv t → ∀ t', Inv t' → key t = key t' →
      ∀ {m : Nat} {p : List (List Int)},
        p ∈ layerPathsFrom step finish m t ↔
          p ∈ layerPathsFrom step finish m t') :
    ∀ {n : Nat} {s : σ} {p : List (List Int)},
      Inv s → p ∈ layerPathsFrom step finish n s →
        ∃ q ∈ dedupPathsFrom step key finish n s,
          concatKeys q = concatKeys p := by
  intro n
  induction n with
  | zero =>
      intro s p hinv hp
      simp [layerPathsFrom] at hp
      subst hp
      exact ⟨[finish s], by simp [dedupPathsFrom], rfl⟩
  | succ n ih =>
      intro s p hinv hp
      rw [mem_layerPathsFrom_succ] at hp
      obtain ⟨c, hc, q, hq, rfl⟩ := hp
      obtain ⟨c', hc', hbr, hkey⟩ := exists_mem_dedupBranches (minBranches step s) hc
      have hc'inv : Inv c'.2 := hpres s hinv c'
        (minBranches_subset (dedupBranches_subset (minBranches step s) hc'))
      have hcinv : Inv c.2 := hpres s hinv c (minBranches_subset hc)
      have hq' : q ∈ layerPathsFrom step finish n c'.2 :=
        (hcong c'.2 hc'inv c.2 hcinv hkey).mpr hq
      obtain ⟨q', hq'mem, hq'val⟩ := ih hc'inv hq'
      refine ⟨c'.1 :: q',
        mem_dedupPathsFrom_succ.mpr ⟨c', hc', q', hq'mem, rfl⟩, ?_⟩
      simp only [concatKeys, hbr, hq'val]

/-- 带可达不变量的“兄弟去重不改变最小键”。 -/
theorem keyMin?_dedupPaths_eq_layerPaths_inv {Inv : σ → Prop}
    {step : σ → List (List Int × σ)} {key : σ → List Int} {finish : σ → List Int}
    (hpres : ∀ t, Inv t → ∀ c ∈ step t, Inv c.2)
    (hcong : ∀ t, Inv t → ∀ t', Inv t' → key t = key t' →
      ∀ {m : Nat} {p : List (List Int)},
        p ∈ layerPathsFrom step finish m t ↔
          p ∈ layerPathsFrom step finish m t')
    {n : Nat} {s : σ} (hinv : Inv s) (hlive : Live step n s) :
    keyMin? ((dedupPathsFrom step key finish n s).map concatKeys)
      = keyMin? ((layerPathsFrom step finish n s).map concatKeys) := by
  have hLne : layerPathsFrom step finish n s ≠ [] := live_layerPathsFrom hlive
  obtain ⟨pL0, hpL0⟩ := List.exists_mem_of_ne_nil _ hLne
  obtain ⟨q0, hq0, _⟩ := exists_dedupPath_value_eq_inv hpres hcong hinv hpL0
  have hDne : dedupPathsFrom step key finish n s ≠ [] := by
    intro hnil
    rw [hnil] at hq0
    simp at hq0
  have hDmap : (dedupPathsFrom step key finish n s).map concatKeys ≠ [] := by
    cases h : dedupPathsFrom step key finish n s with
    | nil => exact absurd h hDne
    | cons p ps => simp
  have hLmap : (layerPathsFrom step finish n s).map concatKeys ≠ [] := by
    cases h : layerPathsFrom step finish n s with
    | nil => exact absurd h hLne
    | cons p ps => simp
  obtain ⟨mD, hmD⟩ := keyMin?_some_of_ne_nil hDmap
  obtain ⟨mL, hmL⟩ := keyMin?_some_of_ne_nil hLmap
  obtain ⟨pD, hpD, hpDm⟩ := List.mem_map.mp (keyMin?_mem hmD)
  have hanti1 : ¬ KeyLt mD mL := by
    have hlow := keyMin?_isLowerBound hmL (concatKeys pD)
      (List.mem_map.mpr
        ⟨pD, dedupPathsFrom_subset_layerPaths hpD, rfl⟩)
    simpa [hpDm] using hlow
  obtain ⟨pL, hpL, hpLm⟩ := List.mem_map.mp (keyMin?_mem hmL)
  obtain ⟨qD, hqD, hqDval⟩ := exists_dedupPath_value_eq_inv hpres hcong hinv hpL
  have hanti2 : ¬ KeyLt mL mD := by
    have hlow := keyMin?_isLowerBound hmD (concatKeys qD)
      (List.mem_map.mpr ⟨qD, hqD, rfl⟩)
    simpa [hqDval, hpLm] using hlow
  have heq : mD = mL := by
    rcases KeyLt.trichotomy_total mD mL with h | h | h
    · exact absurd h hanti1
    · exact h
    · exact absurd h hanti2
  rw [hmD, hmL, heq]

/-- 带不变量的单射版本：`key` 只需在 `Inv` 状态之间单射。 -/
theorem keyMin?_dedupPaths_eq_layerPaths_of_injective_inv {Inv : σ → Prop}
    {step : σ → List (List Int × σ)} {key : σ → List Int} {finish : σ → List Int}
    (hpres : ∀ t, Inv t → ∀ c ∈ step t, Inv c.2)
    (hinj : ∀ t, Inv t → ∀ t', Inv t' → key t = key t' → t = t')
    {n : Nat} {s : σ} (hinv : Inv s) (hlive : Live step n s) :
    keyMin? ((dedupPathsFrom step key finish n s).map concatKeys)
      = keyMin? ((layerPathsFrom step finish n s).map concatKeys) := by
  refine keyMin?_dedupPaths_eq_layerPaths_inv hpres (fun t ht t' ht' h => ?_) hinv hlive
  rw [hinj t ht t' ht' h]

/-- **预算不足即报错**：`walk` 返回 `none` 当且仅当至少一条预算没覆盖树的总量。 -/
theorem walk_none_iff {nodes scans : Nat} {t : BudgetPair.CostTree} :
    BudgetPair.walk nodes scans [t] = none ↔
      ¬ (t.visitCount ≤ nodes ∧ t.scanWork ≤ scans) := by
  constructor
  · intro hnone hb
    obtain ⟨ks, hsome⟩ := BudgetPair.walk_complete nodes [t] scans
      (by simpa [BudgetPair.stackNodes] using hb.1)
      (by simpa [BudgetPair.stackScan] using hb.2)
    rw [hnone] at hsome
    simp at hsome
  · intro hbad
    cases hw : BudgetPair.walk nodes scans [t] with
    | none => rfl
    | some ks =>
        have hb := BudgetPair.walk_contract.mp hw
        exact absurd ⟨hb.2.1, hb.2.2⟩ hbad

/-- **扫描树预算不足即报错**：`walk` 在 `keyCostTree` 上返回 `none` 当且仅当
    节点预算没覆盖 `visitCount`，或扫描预算没覆盖 `scannedTotal`。 -/
theorem walk_keyCostTree_none_iff (step : σ → List (List Int × σ))
    (key : σ → List Int) (finish : σ → List Int)
    {nodes scans : Nat} {n : Nat} {s : σ} :
    BudgetPair.walk nodes scans [keyCostTree [] step key finish n s] = none ↔
      ¬ ((keyCostTree [] step key finish n s).visitCount ≤ nodes ∧
          scannedTotal step key n s ≤ scans) := by
  rw [walk_none_iff]
  constructor
  · rintro h ⟨hn, hs⟩
    exact h ⟨hn, by rwa [scanWork_keyCostTree]⟩
  · rintro h ⟨hn, hs⟩
    exact h ⟨hn, by rwa [← scanWork_keyCostTree]⟩

/-- **有界搜索的最小键**：扫描/节点预算足够时，`BudgetPair.walk` 返回的键表
    与去重过滤搜索的最小键相同（在同余前提 `hcong` 下）。 -/
theorem walk_keyCostTree_min (step : σ → List (List Int × σ))
    (key : σ → List Int) (finish : σ → List Int)
    (hcong : ∀ t t', key t = key t' →
      ∀ {m : Nat} {p : List (List Int)},
        p ∈ layerPathsFrom step finish m t ↔
          p ∈ layerPathsFrom step finish m t')
    {nodes scans : Nat} {n : Nat} {s : σ} {ks : List (List Int)}
    (hwalk : BudgetPair.walk nodes scans [keyCostTree [] step key finish n s] = some ks)
    (hlive : Live step n s) :
    keyMin? ks = keyMin? ((layerPathsFrom step finish n s).map concatKeys) := by
  rw [walk_keyCostTree_keys step key finish hwalk,
    keyMin?_dedupPaths_eq_layerPaths hcong hlive]

/-- **预算足够时最小键仍是过滤搜索的最小键**：若节点预算覆盖 `visitCount`、
    扫描预算覆盖 `scannedTotal`，则存在成功返回的 `ks`，且它的 `keyMin?` 等于
    `layerPathsFrom` 的最小键。 -/
theorem exists_walk_keyCostTree_min (step : σ → List (List Int × σ))
    (key : σ → List Int) (finish : σ → List Int)
    (hcong : ∀ t t', key t = key t' →
      ∀ {m : Nat} {p : List (List Int)},
        p ∈ layerPathsFrom step finish m t ↔
          p ∈ layerPathsFrom step finish m t')
    {nodes scans : Nat} {n : Nat} {s : σ}
    (hn : (keyCostTree [] step key finish n s).visitCount ≤ nodes)
    (hs : scannedTotal step key n s ≤ scans)
    (hlive : Live step n s) :
    ∃ ks, BudgetPair.walk nodes scans [keyCostTree [] step key finish n s] = some ks
      ∧ keyMin? ks = keyMin? ((layerPathsFrom step finish n s).map concatKeys) := by
  refine ⟨(keyCostTree [] step key finish n s).keys, ?_, ?_⟩
  · refine BudgetPair.walk_contract.mpr ⟨rfl, hn, ?_⟩
    rwa [scanWork_keyCostTree step key finish n [] s]
  · rw [keys_keyCostTree_nil, keyMin?_dedupPaths_eq_layerPaths hcong hlive]



-- @proof-triple positive: walk_keyCostTree_contract
-- @proof-triple negative: walk_none_iff
-- @proof-triple hardened: dedupBranches_idem

end Generic

end StateSearch
end GaugeSearch
end WSP
end TritFormal

