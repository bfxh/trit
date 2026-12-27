/-
trit-formal / WSPRepairDedup.lean

`crates/trit-wspace/src/repair.rs` 的逐层去重模型：用无损 `state_key` 去重后，
每一层「是否已有解」不变，因此首次命中深度与不去重搜索完全一致。

这里形式化的是修复后的实际实现路径：`visited` 用 `Net::state_key()`（单射键），
而不是 64 位 `state_hash`。若键不单射（例如常量键），反例
`noninjective_key_dedup_loses_goal` 说明去重会把解误删。

三件套：
- positive: `searchDedup_eq`（精确键去重搜索与不去重搜索返回同一首次命中深度）；
- negative: `noninjective_key_dedup_loses_goal`（非单射键去重会丢掉解）；
- hardened: `anyGoal_dedupLayer`（加固后在每一层保持解存在性不变）。
-/
import TritFormal.WSPRepair
import TritFormal.WSPNetStateKey
import Init.RCases
import Init.NotationExtra

namespace TritFormal
namespace WSP
namespace RepairDedup
open TritFormal.WSP
open TritFormal.WSP.Repair
open TritFormal.WSP.Tx

section Generic

variable {K : Type} [DecidableEq K]

/-- 按 key 保序去重：保留每个 key 第一次出现的那一项。 -/
def dedupAux (key : State → K) : List (State × Patch) → List K → List (State × Patch)
  | [], _ => []
  | sp :: rest, seen =>
      if key sp.1 ∈ seen then dedupAux key rest seen
      else sp :: dedupAux key rest (key sp.1 :: seen)

def dedupBy (key : State → K) (xs : List (State × Patch)) : List (State × Patch) :=
  dedupAux key xs []

theorem mem_dedupAux_subset (key : State → K) :
    ∀ {xs : List (State × Patch)} {seen : List K} {sp : State × Patch},
      sp ∈ dedupAux key xs seen → sp ∈ xs
  | [], _, _, h => by simp [dedupAux] at h
  | hd :: tl, seen, sp, h => by
      unfold dedupAux at h
      split at h
      · exact List.mem_cons_of_mem _ (mem_dedupAux_subset key h)
      · rcases List.mem_cons.mp h with h1 | h2
        · rw [h1]
          exact List.mem_cons_self
        · exact List.mem_cons_of_mem _ (mem_dedupAux_subset key h2)

/-- 被去重丢弃的项，要么其 key 在 `seen` 里，要么保留列表里存在同 key 的代表。 -/
theorem dedupAux_mem_key (key : State → K) :
    ∀ (xs : List (State × Patch)) (seen : List K) (sp : State × Patch),
      sp ∈ xs →
        (∃ y ∈ dedupAux key xs seen, key y.1 = key sp.1) ∨ key sp.1 ∈ seen
  | [], _, _, h => by simp at h
  | hd :: tl, seen, sp, h => by
      by_cases hk : key hd.1 ∈ seen
      · unfold dedupAux
        rw [if_pos hk]
        rcases List.mem_cons.mp h with hsp | htl
        · rw [hsp]
          exact Or.inr hk
        · exact dedupAux_mem_key key tl seen sp htl
      · unfold dedupAux
        rw [if_neg hk]
        rcases List.mem_cons.mp h with hsp | htl
        · rw [hsp]
          exact Or.inl ⟨hd, List.mem_cons_self, rfl⟩
        · rcases dedupAux_mem_key key tl (key hd.1 :: seen) sp htl with ⟨y, hy, hky⟩ | hseen
          · exact Or.inl ⟨y, List.mem_cons_of_mem _ hy, hky⟩
          · rcases List.mem_cons.mp hseen with h1 | h2
            · exact Or.inl ⟨hd, List.mem_cons_self, h1.symm⟩
            · exact Or.inr h2

/-- 去重保持「这一层有没有解」：核心归纳，`seen` 记录已保留项的 key 与目标值。 -/
theorem anyGoal_dedupAux_imp (key : State → K)
    (hkey : ∀ a b : State, key a = key b → a = b) (goal : State → Bool) :
    ∀ (xs : List (State × Patch)) (seen : List (K × Bool)),
      (∀ k b, (k, b) ∈ seen → ∀ sp : State × Patch,
        key sp.1 = k → goal sp.1 = b) →
      anyGoal goal xs = true →
        anyGoal goal (dedupAux key xs (seen.map Prod.fst)) = true ∨
          seen.any (fun p => p.2) = true
  | [], _, _, h => by simp [anyGoal] at h
  | hd :: tl, seen, hseen, h => by
      have hx : goal hd.1 = true ∨ anyGoal goal tl = true := by
        simpa [anyGoal, Bool.or_eq_true] using h
      by_cases hk : key hd.1 ∈ seen.map Prod.fst
      · unfold dedupAux
        rw [if_pos hk]
        rcases hx with hg | ht
        · right
          rcases List.mem_map.mp hk with ⟨p, hp, hpkey⟩
          have hb : goal hd.1 = p.2 := hseen p.1 p.2 hp hd (by
            rw [← hpkey])
          rw [hb] at hg
          rw [List.any_eq_true]
          exact ⟨p, hp, hg⟩
        · exact anyGoal_dedupAux_imp key hkey goal tl seen hseen ht
      · unfold dedupAux
        rw [if_neg hk]
        rcases hx with hg | ht
        · left
          simp [anyGoal, hg]
        · have hseen' : ∀ k b, (k, b) ∈ ((key hd.1, goal hd.1) :: seen) →
              ∀ sp : State × Patch, key sp.1 = k → goal sp.1 = b := by
            intro k b hmem sp hk'
            rcases List.mem_cons.mp hmem with h1 | h2
            · rcases Prod.mk.inj h1 with ⟨rfl, rfl⟩
              have hs : sp.1 = hd.1 := hkey sp.1 hd.1 hk'
              rw [hs]
            · exact hseen k b h2 sp hk'
          have hrec := anyGoal_dedupAux_imp key hkey goal tl
            ((key hd.1, goal hd.1) :: seen) hseen' ht
          simp only [List.map_cons] at hrec
          rcases hrec with hleft | hright
          · left
            simp [anyGoal, hleft]
          · rcases List.any_eq_true.mp hright with ⟨p, hp, hpg⟩
            rcases List.mem_cons.mp hp with h1 | h2
            · left
              have hg : goal hd.1 = true := by
                rw [h1] at hpg
                exact hpg
              simp [anyGoal, hg]
            · right
              rw [List.any_eq_true]
              exact ⟨p, h2, hpg⟩

theorem anyGoal_dedupBy_iff (key : State → K)
    (hkey : ∀ a b : State, key a = key b → a = b) (goal : State → Bool)
    (xs : List (State × Patch)) :
    anyGoal goal (dedupBy key xs) = true ↔ anyGoal goal xs = true := by
  constructor
  · intro h
    rcases anyGoal_true goal _ h with ⟨sp, hsp, hg⟩
    exact anyGoal_of_mem goal xs (mem_dedupAux_subset key hsp) hg
  · intro h
    have hrec := anyGoal_dedupAux_imp key hkey goal xs []
      (by intro k b hk; simp at hk) h
    simpa [dedupBy] using hrec

/-- 从某一层任一项扩展一步后，扩展结果一定落在 `expand` 里。 -/
theorem mem_expand_of_extendOne (cands : List Cand) {frontier : List (State × Patch)}
    {st : State} {p : Patch} {c : Cand} (hs : (st, p) ∈ frontier) (hc : c ∈ cands) :
    (step st c, p ++ [c]) ∈ expand cands frontier := by
  induction frontier with
  | nil => simp at hs
  | cons hd tl ih =>
      rcases List.mem_cons.mp hs with h1 | h2
      · subst h1
        exact List.mem_append_left _ (extendOne_mem st p cands hc)
      · exact List.mem_append_right _ (ih h2)

/-- 去重后再扩展一步，不会让「下一层有没有解」发生变化（键单射时）。 -/
theorem anyGoal_expand_dedup_iff (key : State → K)
    (hkey : ∀ a b : State, key a = key b → a = b) (cands : List Cand)
    (goal : State → Bool) (frontier : List (State × Patch)) :
    anyGoal goal (expand cands (dedupBy key frontier)) = true ↔
      anyGoal goal (expand cands frontier) = true := by
  constructor
  · intro h
    rcases anyGoal_true goal _ h with ⟨sp, hsp, hg⟩
    rcases expand_spec cands hsp with ⟨s, hs, c, hc, hst, hp⟩
    have hs' : s ∈ frontier := mem_dedupAux_subset key hs
    have hmem := mem_expand_of_extendOne cands hs' hc
    have hpair : sp = (step s.1 c, s.2 ++ [c]) := by
      rcases sp with ⟨st', p'⟩
      simp only at hst hp
      rw [hst, hp]
    exact anyGoal_of_mem goal _ (by simpa [hpair] using hmem) (by simpa [hpair] using hg)
  · intro h
    rcases anyGoal_true goal _ h with ⟨sp, hsp, hg⟩
    rcases expand_spec cands hsp with ⟨s, hs, c, hc, hst, hp⟩
    by_cases hsd : s ∈ dedupBy key frontier
    · have hmem := mem_expand_of_extendOne cands hsd hc
      have hpair : sp = (step s.1 c, s.2 ++ [c]) := by
        rcases sp with ⟨st', p'⟩
        simp only at hst hp
        rw [hst, hp]
      exact anyGoal_of_mem goal _ (by simpa [hpair] using hmem) (by simpa [hpair] using hg)
    · have hkeymem := dedupAux_mem_key key frontier [] s hs
      rcases hkeymem with ⟨y, hy, hky⟩ | hnil
      · have hsy : y.1 = s.1 := hkey y.1 s.1 hky
        have hmem := mem_expand_of_extendOne cands hy hc
        have hstate : step y.1 c = sp.1 := by
          rw [hsy, ← hst]
        exact anyGoal_of_mem goal _ hmem (by rw [hstate]; exact hg)
      · simp at hnil

/-- 按精确 key 对第 d 层去重（保留 layerAt 的每个状态键的首次出现）。 -/
def dedupLayer (key : State → K) (cands : List Cand) (d : Nat) (s : State) :
    List (State × Patch) :=
  dedupBy key (layerAt cands d s)

/-- 加固后每一层的解存在性与原始 `layerAt` 完全一致。 -/
theorem anyGoal_dedupLayer (key : State → K)
    (hkey : ∀ a b : State, key a = key b → a = b) (cands : List Cand)
    (goal : State → Bool) (d : Nat) (s : State) :
    anyGoal goal (dedupLayer key cands d s) = anyGoal goal (layerAt cands d s) := by
  unfold dedupLayer
  exact Bool.eq_iff_iff.mpr (anyGoal_dedupBy_iff key hkey goal (layerAt cands d s))

/-- 使用逐层去重的搜索：返回第一次命中的层号。 -/
def searchDedup (key : State → K) (cands : List Cand) (goal : State → Bool) :
    Nat → Nat → State → Option Nat
  | 0, _, _ => none
  | fuel + 1, d, s =>
      if anyGoal goal (dedupLayer key cands d s) then some d
      else searchDedup key cands goal fuel (d + 1) s

/-- 精确 key 去重搜索与不去重搜索首次命中深度相同。 -/
theorem searchDedup_eq (key : State → K)
    (hkey : ∀ a b : State, key a = key b → a = b) (cands : List Cand)
    (goal : State → Bool) :
    ∀ (fuel d : Nat) (s : State),
      searchDedup key cands goal fuel d s =
        search cands goal fuel d (layerAt cands d s) := by
  intro fuel
  induction fuel with
  | zero => intro d s; rfl
  | succ n ih =>
      intro d s
      simp only [searchDedup, search]
      rw [anyGoal_dedupLayer key hkey cands goal d s]
      split
      · rfl
      · exact ih (d + 1) s

/-- 反例：非单射 key（常量 0）去重会把第二项的真解丢掉。 -/
theorem noninjective_key_dedup_loses_goal :
    ∃ (key : State → Nat) (xs : List (State × Patch)),
      anyGoal (fun s : State => decide (s = [.True])) xs = true ∧
        anyGoal (fun s : State => decide (s = [.True])) (dedupBy key xs) = false := by
  refine ⟨fun _ => 0, [([.False], []), ([.True], [])], ?_, ?_⟩ <;> decide

-- @proof-triple positive: searchDedup_eq
-- @proof-triple negative: noninjective_key_dedup_loses_goal
-- @proof-triple hardened: anyGoal_dedupLayer

end Generic
end RepairDedup
end WSP
end TritFormal