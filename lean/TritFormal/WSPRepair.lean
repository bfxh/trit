/-
trit-formal / WSPRepair.lean

`crates/trit-wspace/src/repair.rs` 里 BFS 分支的最小性主张：

> 小网络（`3^权重数 ≤ exhaustive_states`）：**按编辑数逐层 BFS**。第一次找到解的层数
> 就是最小编辑数，结果是完备且确定性的。

本文件把这个"层数 = 最小编辑数"证成定理：

- `layerAt_sound`：第 `d` 层的每个成员都真的由 `d` 条候选编辑到达；
- `layerAt_complete` ★：任何由 `d` 条候选编辑到达的状态，必出现在第 `d` 层；
- `search_sound`：搜索返回的层号 `d'` 上确实有解；
- `search_minimal` ★：搜索返回 `d'`，则**任何**解的长度都 ≥ `d'`——只要搜索预算够到
  那一层。这就是"第一次命中的层数最小"。

模型与实现的三处差异（如实登记在 lean/README §8）：

1. 本模型**不剪同坐标**（`repair.rs` 的 `patch.same_coord` 跳过）。结论因此更强
   （对所有补丁成立），而 `WSPPatchTx.exists_dedup_patch` 说明那条剪枝不损失最短解；
2. 本模型**不去重**（`repair.rs` 的 `visited`）。实现侧用无损键 `Net::state_key()`
   （`net/state.rs`：等键 ⟺ 状态逐位相同），去重只删真正相同的状态；"精确键逐层去重
   不改变首次命中深度"与"非单射键会丢解"由 `WSPRepairDedup` 形式化。
   本模型仍选择不去重（结论更强、更保守）；
3. 候选集是外部给定的 `cands`（对应 `scope::candidates` / `scoped_candidates` 的输出），
   最小性是"相对候选集"的。

零依赖：只用 Lean 核心库。
-/

import Init.Data.List.Nat.Range
import TritFormal.WSPPatchTx
import Init.RCases
import Init.Omega
import Init.NotationExtra

namespace TritFormal
namespace WSP
namespace Repair

open TritFormal.WSP.Tx

/-! ## 1. 候选、一步、解 -/

/-- 一条候选编辑（`scope::candidates` 的元素）。 -/
abbrev Cand := Edit

/-- 施加一条候选。 -/
def step (s : State) (c : Cand) : State := set s c.1 c.2

/-- "补丁 `p` 在 `s` 上让 `goal` 成立"。 -/
def Solves (s : State) (goal : State → Bool) (p : Patch) : Prop :=
  goal (applyAux s p).1 = true

/-! ## 2. 层的构造 -/

/-- 从一个状态出发，按候选集穷举所有"再加一条编辑"的扩展（不剪同坐标）。 -/
def extendOne (st : State) (p : Patch) : List Cand → List (State × Patch)
  | [] => []
  | c :: cs => (step st c, p ++ [c]) :: extendOne st p cs

/-- 整层的扩展。 -/
def expand (cands : List Cand) : List (State × Patch) → List (State × Patch)
  | [] => []
  | (st, p) :: rest => extendOne st p cands ++ expand cands rest

/-- 第 `d` 层：从 `s` 出发、恰好 `d` 条编辑能到达的（状态, 补丁）对。 -/
def layerAt (cands : List Cand) : Nat → State → List (State × Patch)
  | 0, s => [(s, [])]
  | d + 1, s => expand cands (layerAt cands d s)

/-- 某条候选出现在扩展里（`extendOne` 的成员判定）。 -/
theorem extendOne_mem (st : State) (p : Patch) :
    ∀ (cs : List Cand) {c : Cand}, c ∈ cs → (step st c, p ++ [c]) ∈ extendOne st p cs
  | [], c, h => by simp at h
  | c' :: cs, c, h => by
      rcases List.mem_cons.mp h with h1 | h2
      · subst h1
        simp [extendOne]
      · exact List.mem_cons_of_mem _ (extendOne_mem st p cs h2)

/-- 扩展出来的每一对，都能追到一条候选。 -/
theorem extendOne_spec (st : State) (p : Patch) :
    ∀ (cs : List Cand) {st' : State} {p' : Patch},
      (st', p') ∈ extendOne st p cs → ∃ c ∈ cs, st' = step st c ∧ p' = p ++ [c]
  | [], st', p', h => by simp [extendOne] at h
  | c :: cs, st', p', h => by
      have h' : (st', p') = (step st c, p ++ [c]) ∨ (st', p') ∈ extendOne st p cs := by
        simpa [extendOne] using h
      rcases h' with h1 | h2
      · have hinj := (Prod.mk.injEq ..).mp h1
        exact ⟨c, List.mem_cons_self, hinj.1, hinj.2⟩
      · rcases extendOne_spec st p cs h2 with ⟨c', hc', hst', hp'⟩
        exact ⟨c', List.mem_cons_of_mem _ hc', hst', hp'⟩

/-- 层里每一对，都能追到"上一层的一对 + 一条候选"。 -/
theorem expand_spec (cands : List Cand) :
    ∀ {frontier : List (State × Patch)} {st' : State} {p' : Patch},
      (st', p') ∈ expand cands frontier →
        ∃ sp ∈ frontier, ∃ c ∈ cands, st' = step sp.1 c ∧ p' = sp.2 ++ [c]
  | [], st', p', h => by simp [expand] at h
  | sp :: rest, st', p', h => by
      have h' : (st', p') ∈ extendOne sp.1 sp.2 cands ∨ (st', p') ∈ expand cands rest := by
        simpa [expand] using h
      rcases h' with h1 | h2
      · rcases extendOne_spec sp.1 sp.2 cands h1 with ⟨c, hc, hst, hp⟩
        exact ⟨sp, List.mem_cons_self, c, hc, hst, hp⟩
      · rcases expand_spec cands h2 with ⟨sp', hsp', c, hc, hst, hp⟩
        exact ⟨sp', List.mem_cons_of_mem _ hsp', c, hc, hst, hp⟩

/-! ## 3. 层的不变式 -/

/-- **层的可靠性**：第 `d` 层里每一对，都满足"状态 = 施加该补丁的结果"、
"补丁长度 = d"、"编辑全部来自候选集"。 -/
theorem layerAt_sound (cands : List Cand) (s : State) :
    ∀ (d : Nat) {st : State} {p : Patch}, (st, p) ∈ layerAt cands d s →
      (applyAux s p).1 = st ∧ p.length = d ∧ ∀ e ∈ p, e ∈ cands
  | 0, st, p, h => by
      have h1 : (st, p) = (s, []) := by simpa [layerAt] using h
      have hinj := (Prod.mk.injEq ..).mp h1
      rw [hinj.1, hinj.2]
      exact ⟨rfl, rfl, by intro e he; simp at he⟩
  | d + 1, st, p, h => by
      rw [layerAt] at h
      rcases expand_spec cands h with ⟨sp, hsp, c, hc, hst, hp⟩
      rcases layerAt_sound cands s d hsp with ⟨happly, hlen, hsub⟩
      subst hst
      subst hp
      refine ⟨?_, ?_, ?_⟩
      · rw [applyAux_append, happly]
        simp [step, applyAux]
      · simp [hlen]
      · intro e he
        rcases List.mem_append.mp he with h1 | h2
        · exact hsub e h1
        · rw [List.mem_singleton] at h2
          subst h2
          exact hc

/-- 按"末尾追加"做的归纳法（层是往右接一条编辑长出来的）。 -/
theorem list_append_singleton_ind {α : Type} {motive : List α → Prop} (l : List α)
    (h0 : motive []) (hstep : ∀ (l : List α) (a : α), motive l → motive (l ++ [a])) :
    motive l := by
  have h : ∀ (m : List α), motive m.reverse := by
    intro m
    induction m with
    | nil => simpa using h0
    | cons a m ih => rw [List.reverse_cons]; exact hstep m.reverse a ih
  simpa using h l.reverse

/-- 层里已有的一对，加一条候选就在扩展后的层里。 -/
theorem expand_step_mem (cands : List Cand) :
    ∀ {frontier : List (State × Patch)} {sp : State × Patch}, sp ∈ frontier →
      ∀ {c : Cand}, c ∈ cands → (step sp.1 c, sp.2 ++ [c]) ∈ expand cands frontier
  | [], sp, h, c, _ => by simp at h
  | sp0 :: rest, sp, hmem, c, hc => by
      rcases List.mem_cons.mp hmem with h1 | h2
      · subst h1
        exact List.mem_append_left _ (extendOne_mem sp.1 sp.2 cands hc)
      · exact List.mem_append_right _ (expand_step_mem cands h2 hc)

/-- **层的完备性**：任何由 `d` 条候选编辑到达的状态，一定出现在第 `d` 层。 -/
theorem layerAt_complete (cands : List Cand) (s : State) (p : Patch)
    (hsub : ∀ e ∈ p, e ∈ cands) :
    ((applyAux s p).1, p) ∈ layerAt cands p.length s := by
  induction p using list_append_singleton_ind with
  | h0 => simp [layerAt, applyAux]
  | hstep p' c ih =>
      have hsub' : ∀ e ∈ p', e ∈ cands := by
        intro e he
        exact hsub e (by simp [he])
      have hc : c ∈ cands := hsub c (by simp)
      have hih := ih hsub'
      have hlen : (p' ++ [c]).length = p'.length + 1 := by simp
      rw [hlen, layerAt]
      have hstep_mem : (step (applyAux s p').1 c, p' ++ [c])
          ∈ expand cands (layerAt cands p'.length s) :=
        expand_step_mem cands hih hc
      have hstate : (applyAux s (p' ++ [c])).1 = step (applyAux s p').1 c := by
        rw [applyAux_append]
        simp [step, applyAux]
      rw [hstate]
      exact hstep_mem

/-! ## 4. 逐层搜索 -/

/-- 这一层有没有解（`repair.rs` 里 `oracle.loss(&trial)? == 0` 的逐层版）。 -/
def anyGoal (goal : State → Bool) : List (State × Patch) → Bool
  | [] => false
  | (st, _) :: rest => goal st || anyGoal goal rest

/-- 搜索：返回**第一次命中解的层号**；预算耗尽返回 `none`。 -/
def search (cands : List Cand) (goal : State → Bool) :
    Nat → Nat → List (State × Patch) → Option Nat
  | 0, _, _ => none
  | fuel + 1, d, frontier =>
      if anyGoal goal frontier then some d
      else search cands goal fuel (d + 1) (expand cands frontier)

theorem anyGoal_false (goal : State → Bool) :
    ∀ (l : List (State × Patch)), anyGoal goal l = false → ∀ sp ∈ l, goal sp.1 = false
  | [], _, sp, h => by simp at h
  | (st, p) :: rest, h, sp, hmem => by
      have h' : goal st = false ∧ anyGoal goal rest = false := by
        simpa [anyGoal, Bool.or_eq_false_iff] using h
      rcases List.mem_cons.mp hmem with h1 | h2
      · rw [h1]; exact h'.1
      · exact anyGoal_false goal rest h'.2 sp h2

theorem anyGoal_true (goal : State → Bool) :
    ∀ (l : List (State × Patch)), anyGoal goal l = true → ∃ sp ∈ l, goal sp.1 = true
  | [], h => by simp [anyGoal] at h
  | (st, p) :: rest, h => by
      have h' : goal st = true ∨ anyGoal goal rest = true := by
        simpa [anyGoal, Bool.or_eq_true] using h
      rcases h' with h1 | h2
      · exact ⟨(st, p), List.mem_cons_self, h1⟩
      · rcases anyGoal_true goal rest h2 with ⟨sp, hsp, hg⟩
        exact ⟨sp, List.mem_cons_of_mem _ hsp, hg⟩

theorem anyGoal_of_mem (goal : State → Bool) :
    ∀ (l : List (State × Patch)) {sp : State × Patch}, sp ∈ l → goal sp.1 = true →
      anyGoal goal l = true
  | [], sp, h, _ => by simp at h
  | (st, p) :: rest, sp, hmem, hg => by
      rcases List.mem_cons.mp hmem with h1 | h2
      · rw [h1] at hg
        simp [anyGoal, hg]
      · have hrec := anyGoal_of_mem goal rest h2 hg
        simp [anyGoal, hrec]

/-- **可靠性**：搜索报出的层号上确实有解。 -/
theorem search_sound (cands : List Cand) (goal : State → Bool) (s : State) :
    ∀ (fuel d d' : Nat), search cands goal fuel d (layerAt cands d s) = some d' →
      ∃ p, p.length = d' ∧ goal ((applyAux s p).1) = true := by
  intro fuel
  induction fuel with
  | zero => intro d d' h; simp [search] at h
  | succ n ih =>
      intro d d' h
      rw [search] at h
      split at h
      · rename_i hg
        cases h
        rcases anyGoal_true goal (layerAt cands d s) hg with ⟨sp, hsp, hgoal⟩
        rcases layerAt_sound cands s d hsp with ⟨happly, hlen, _⟩
        exact ⟨sp.2, hlen, by rw [happly]; exact hgoal⟩
      · rename_i hg
        exact ih (d + 1) d' h

/-- **最小性**：搜索第一次命中的层号 `d'` 不大于**任何**解的长度。

条件是搜索预算 `fuel` 够走到那一层（`q.length + 1 ≤ fuel`：从第 0 层起算，
要走 `q.length + 1` 层才检查得到深度 `q.length` 的解）。 -/
theorem search_min (cands : List Cand) (goal : State → Bool) (s : State) (q : Patch)
    (hq : goal ((applyAux s q).1) = true) (hsub : ∀ e ∈ q, e ∈ cands) :
    ∀ (fuel d d' : Nat), d ≤ q.length → q.length - d + 1 ≤ fuel →
      search cands goal fuel d (layerAt cands d s) = some d' → d' ≤ q.length := by
  intro fuel
  induction fuel with
  | zero =>
      intro d d' hd hf h
      omega
  | succ n ih =>
      intro d d' hd hf h
      rw [search] at h
      split at h
      · rename_i hg
        cases h
        exact hd
      · rename_i hg
        by_cases hlt : d = q.length
        · exfalso
          have hmem := layerAt_complete cands s q hsub
          rw [← hlt] at hmem
          have htrue : anyGoal goal (layerAt cands d s) = true := anyGoal_of_mem goal _ hmem hq
          exact hg htrue
        · have hd' : d + 1 ≤ q.length := by omega
          have hf' : q.length - (d + 1) + 1 ≤ n := by omega
          exact ih (d + 1) d' hd' hf' h

/-- **`repair` BFS 分支的最小性主张**（模型层）：若搜索在第 `d'` 层第一次命中，
则 `d'` 层有解，且任何长度 `< d'` 的补丁都不是解。 -/
theorem search_minimal (cands : List Cand) (goal : State → Bool) (s : State)
    (fuel d' : Nat) (h : search cands goal fuel 0 (layerAt cands 0 s) = some d') :
    (∃ p, p.length = d' ∧ goal ((applyAux s p).1) = true) ∧
      ∀ q, goal ((applyAux s q).1) = true → (∀ e ∈ q, e ∈ cands) →
        q.length + 1 ≤ fuel → d' ≤ q.length := by
  refine ⟨search_sound cands goal s fuel 0 d' h, ?_⟩
  intro q hq hsub hfuel
  exact search_min cands goal s q hq hsub fuel 0 d' (Nat.zero_le _) (by omega) h

/-! ## 5. 非平凡性锚点（`decide` 实测，不是空定理） -/

/-- 目标：坐标 0 变成 `True`。 -/
def demoGoal : State → Bool := fun s => decide (s[0]? = some .True)

/-- 候选集：只有"把坐标 0 改成 `True`"这一条。 -/
def demoCands : List Cand := [(0, .True)]

/-- 初始状态：坐标 0 是 `False`。 -/
def demoState : State := [.False]

/-- 空补丁不解（所以最小解不可能是 0）。 -/
theorem demo_zero_fails : demoGoal ((applyAux demoState []).1) = false := by decide

/-- 搜索确实在第 1 层命中（且不是第 0 层）。 -/
theorem demo_search_hits : search demoCands demoGoal 3 0 (layerAt demoCands 0 demoState) = some 1 := by
  decide

/-- 在这一例上，最小性结论给出 `1 ≤ 任何解的长度`。 -/
theorem demo_minimal :
    ∀ q, demoGoal ((applyAux demoState q).1) = true → (∀ e ∈ q, e ∈ demoCands) →
      q.length + 1 ≤ 3 → 1 ≤ q.length :=
  (search_minimal demoCands demoGoal demoState 3 1 demo_search_hits).2

/-! ## 6. 把「相对候选集的最小」抬成「全域最小」 -/

/-- 全部三个 trit。 -/
def allTrits : List Trit := [.False, .True, .Unknown]

theorem mem_allTrits (b : Trit) : b ∈ allTrits := by
  cases b <;> simp [allTrits]

/-- 长度 `n` 的状态上**所有**单点编辑：`(i, b)`，`i < n`、`b` 取遍三个 trit。

`repair.rs` 的 `scope::candidates` 就是这一族的现场生成版，所以「相对候选集的
最小」在这份候选集上等于「相对所有单点编辑的最小」。 -/
def allCands (n : Nat) : List Cand :=
  (List.range n).flatMap (fun i => allTrits.map (fun b => (i, b)))

/-- 坐标在界内的编辑都在 `allCands` 里。 -/
theorem mem_allCands {n : Nat} {e : Cand} (h : e.1 < n) : e ∈ allCands n := by
  obtain ⟨i, b⟩ := e
  simp [allCands, List.mem_range, mem_allTrits, h]

/-- **全域最小性**：候选集取 `allCands n`（即所有坐标在界内的单点编辑）时，
首次命中的层号不大于**任何**能把 `goal` 做成的补丁长度——不再只是「相对某个给定
候选集」。行级编辑不在这个模型里（见 `lean/README.md` §8）。 -/
theorem search_minimal_all (n : Nat) (goal : State → Bool) (s : State)
    (fuel d' : Nat)
    (h : search (allCands n) goal fuel 0 (layerAt (allCands n) 0 s) = some d') :
    (∃ p, p.length = d' ∧ goal ((applyAux s p).1) = true) ∧
      ∀ q, goal ((applyAux s q).1) = true → (∀ e ∈ q, e.1 < n) →
        q.length + 1 ≤ fuel → d' ≤ q.length := by
  refine ⟨search_sound (allCands n) goal s fuel 0 d' h, ?_⟩
  intro q hq hb hfuel
  exact (search_minimal (allCands n) goal s fuel d' h).2 q hq
    (fun e he => mem_allCands (hb e he)) hfuel

/-- 全域版本在 `demoState` 上确实命中第 1 层。 -/
theorem demo_search_all :
    search (allCands 1) demoGoal 3 0 (layerAt (allCands 1) 0 demoState) = some 1 := by
  decide

/-- 全域版本给出的结论：任何「坐标 < 1、长度 ≤ 2」的补丁都不可能比 1 更短。 -/
theorem demo_minimal_all :
    ∀ q, demoGoal ((applyAux demoState q).1) = true → (∀ e ∈ q, e.1 < 1) →
      q.length + 1 ≤ 3 → 1 ≤ q.length :=
  (search_minimal_all 1 demoGoal demoState 3 1 demo_search_all).2

end Repair
end WSP
end TritFormal

-- @proof-triple positive: expand_step_mem
-- @proof-triple negative: extendOne_spec
-- @proof-triple hardened: layerAt_complete
