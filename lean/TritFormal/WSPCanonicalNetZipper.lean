/-
trit-formal / WSPCanonicalNetZipper.lean

`WSPCanonicalStatePath` 把搜索状态带到叶子，但叶子状态仍是 `layerBranches` 的剩余
后缀：已完成的层被丢掉，无法直接还原“选中的整张网”。本文件补一个携带前缀的
zipper 模型，逐字对应 Rust `search` 的递归状态：

- 状态是 `(pre, cur)`：`pre` 是已经落定的层，`cur` 是尚未处理的层；
- 每步在当前层选一个候选，把候选层追加到 `pre`，并用 `candidateNextLayer`
  改写下一层，然后丢掉当前层；
- 叶子的整网是 `pre ++ cur`，键是 `netKey (pre ++ cur)`；
- 证明路径键恰好等于最终整网键，且选中状态的整网长度等于输入层数。

这样“选中的网”不再需要从键路径反推，而是状态本身直接给出。

边界：`chooseFirstMinState?` 在整键相等时保留第一个，对应 Rust `search` 的严格
`<`；因此本文件证明的是“选中状态是 Rust 同序下会保留的那张最小网”。
-/

import TritFormal.WSPCanonicalStatePath
import TritFormal.WSPGaugeScan
import TritFormal.WSPCanonicalNetKey

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace NetZipper

open TritFormal.WSP
open TritFormal.WSP.GaugeSearch.StateSearch
open TritFormal.WSP.GaugeSearch.StatePath
open TritFormal.WSP.GaugeCandidate
open TritFormal.WSP.GaugePrefilter
open TritFormal.WSP.GaugeRuleNet
open TritFormal.WSP.GaugeScan
open TritFormal.WSP.GaugeChoice
open TritFormal.WSP.CanonicalKey

/-- `concatKeys` 对列表拼接可分配。 -/
theorem concatKeys_append (xs ys : List (List Int)) :
    concatKeys (xs ++ ys) = concatKeys xs ++ concatKeys ys := by
  induction xs with
  | nil => simp [concatKeys]
  | cons x xs ih => simp [concatKeys, ih, List.append_assoc]

/-- `netKey` 对层栈拼接可分配。 -/
theorem netKey_append (A B : List Layer) :
    netKey (A ++ B) = netKey A ++ netKey B := by
  simp [netKey, List.map_append, concatKeys_append]

/-- Rust `search` 的一步：当前层选第 `i` 个候选，追加到 `pre`；
`cur` 的下一层由 `candidateNextLayer` 改写，当前层从 `cur` 中丢掉。 -/
def layerZipperStep :
    List Layer × List Layer → List (List Int × (List Layer × List Layer))
  | (pre, l :: L1 :: post) =>
      (List.range (candidateCount l)).map (fun i =>
        (fullLayerKey (candidateLayer l i),
         (pre ++ [candidateLayer l i], candidateNextLayer L1 l i :: post)))
  | _ => []

/-- 叶子键：只取尚未处理的 `cur`；`pre` 的键已经由路径前缀携带。 -/
def layerZipperFinish (s : List Layer × List Layer) : List Int :=
  netKey s.2

/-- `statePathsFrom` 在 `n+1` 步的成员分解。 -/
theorem mem_statePathsFrom_succ {σ : Type}
    {step : σ → List (List Int × σ)} {finish : σ → List Int}
    {n : Nat} {s : σ} {p : List (List Int) × σ} :
    p ∈ statePathsFrom step finish (n + 1) s ↔
      ∃ c ∈ step s, ∃ r ∈ statePathsFrom step finish n c.2,
        p = (c.1 :: r.1, r.2) := by
  simp only [statePathsFrom, List.mem_flatMap, List.mem_map]
  constructor
  · rintro ⟨c, hc, r, hr, rfl⟩
    exact ⟨c, hc, r, hr, rfl⟩
  · rintro ⟨c, hc, r, hr, rfl⟩
    exact ⟨c, hc, r, hr, rfl⟩

/-- 每个子状态的 `cur` 恰好比父状态少一层。 -/
theorem zipper_child_cur_length {s : List Layer × List Layer}
    {c : List Int × (List Layer × List Layer)}
    (hc : c ∈ layerZipperStep s) : c.snd.snd.length + 1 = s.snd.length := by
  cases s with
  | mk pre L =>
      cases L with
      | nil => simp [layerZipperStep] at hc
      | cons l rest =>
          cases rest with
          | nil => simp [layerZipperStep] at hc
          | cons L1 post =>
              simp only [layerZipperStep, List.mem_map] at hc
              obtain ⟨i, _hi, rfl⟩ := hc
              simp

/-- 走 `n` 步后，剩余 `cur` 的长度 = 输入层数 `- n`。 -/
theorem zipper_statePaths_cur_length {n : Nat} {pre L : List Layer}
    {q : List (List Int) × (List Layer × List Layer)}
    (hq : q ∈ statePathsFrom layerZipperStep layerZipperFinish n (pre, L)) :
    q.snd.snd.length + n = L.length := by
  induction n generalizing pre L q with
  | zero =>
      simp only [statePathsFrom, List.mem_singleton] at hq
      cases hq
      simp
  | succ n ih =>
      rw [mem_statePathsFrom_succ] at hq
      obtain ⟨c, hc, r, hr, rfl⟩ := hq
      have hcur := zipper_child_cur_length hc
      have hrec := ih hr
      dsimp only at hcur hrec
      change r.snd.snd.length + n = c.snd.snd.length at hrec
      change r.snd.snd.length + (n + 1) = L.length
      omega

/-- `pre` 恰好累积了 `n` 层。 -/
theorem zipper_statePaths_pre_length {n : Nat} {pre L : List Layer}
    {q : List (List Int) × (List Layer × List Layer)}
    (hq : q ∈ statePathsFrom layerZipperStep layerZipperFinish n (pre, L)) :
    q.2.1.length = pre.length + n := by
  induction n generalizing pre L q with
  | zero =>
      simp only [statePathsFrom, List.mem_singleton] at hq
      cases hq
      simp
  | succ n ih =>
      rw [mem_statePathsFrom_succ] at hq
      obtain ⟨c, hc, r, hr, rfl⟩ := hq
      have hrec := ih hr
      cases c with
      | mk k s =>
          cases s with
          | mk cpre ccur =>
              cases L with
              | nil => simp [layerZipperStep] at hc
              | cons l rest =>
                  cases rest with
                  | nil => simp [layerZipperStep] at hc
                  | cons L1 post =>
                      simp only [layerZipperStep, List.mem_map] at hc
                      obtain ⟨i, _hi, hceq⟩ := hc
                      cases hceq
                      simp only [List.length_cons, List.length_append,
                        List.length_nil] at hrec ⊢
                      omega

/-- **zipper 路径键 = 最终整网键**：
`netKey pre ++ concatKeys path` 恰好是 `pre ++ cur` 的 `netKey`。
根状态 `pre = []` 时，路径键就是选中的整网键。 -/
theorem zipper_statePaths_fullKey {n : Nat} {pre L : List Layer}
    {q : List (List Int) × (List Layer × List Layer)}
    (hq : q ∈ statePathsFrom layerZipperStep layerZipperFinish n (pre, L)) :
    netKey pre ++ concatKeys q.1 = netKey (q.2.1 ++ q.2.2) := by
  induction n generalizing pre L q with
  | zero =>
      simp only [statePathsFrom, List.mem_singleton] at hq
      cases hq
      simp [layerZipperFinish, netKey_append, concatKeys]
  | succ n ih =>
      rw [mem_statePathsFrom_succ] at hq
      obtain ⟨c, hc, r, hr, rfl⟩ := hq
      cases c with
      | mk k s =>
          cases s with
          | mk cpre ccur =>
              cases L with
              | nil => simp [layerZipperStep] at hc
              | cons l rest =>
                  cases rest with
                  | nil => simp [layerZipperStep] at hc
                  | cons L1 post =>
                      simp only [layerZipperStep, List.mem_map] at hc
                      obtain ⟨i, _hi, hceq⟩ := hc
                      cases hceq
                      have hrec := ih (pre := pre ++ [candidateLayer l i])
                        (L := candidateNextLayer L1 l i :: post) hr
                      rw [netKey_append] at hrec
                      simp only [netKey, List.map_cons, List.map_nil,
                        concatKeys, List.append_nil, List.append_assoc] at hrec ⊢
                      exact hrec

/-- 只要有一步可走，zipper 至少产生一条路径。 -/
theorem zipper_step_ne_nil {pre : List Layer} {l L1 : Layer} {post : List Layer} :
    layerZipperStep (pre, l :: L1 :: post) ≠ [] := by
  intro hnil
  have hlen0 : (List.range (candidateCount l)).length = 0 := by
    simpa [layerZipperStep] using congrArg List.length hnil
  rw [List.length_range] at hlen0
  have hpos : 0 < candidateCount l := candidateCount_pos l
  omega

/-- 在层数足够的输入上，`statePathsFrom` 非空。 -/
theorem zipper_paths_ne_nil {n : Nat} {pre L : List Layer}
    (hlen : n < L.length) :
    statePathsFrom layerZipperStep layerZipperFinish n (pre, L) ≠ [] := by
  induction n generalizing pre L with
  | zero => simp [statePathsFrom]
  | succ n ih =>
      cases L with
      | nil => simp at hlen
      | cons l rest =>
          cases rest with
          | nil => simp at hlen
          | cons L1 post =>
              have hstep : layerZipperStep (pre, l :: L1 :: post) ≠ [] :=
                zipper_step_ne_nil
              obtain ⟨c, hc⟩ := List.exists_mem_of_ne_nil _ hstep
              have hcur := zipper_child_cur_length hc
              change c.snd.snd.length + 1 = (l :: L1 :: post).length at hcur
              have hlt : n < c.snd.snd.length := by omega
              have hrec := ih (pre := c.snd.1) (L := c.snd.snd) hlt
              obtain ⟨r, hr⟩ := List.exists_mem_of_ne_nil _ hrec
              intro hnil
              have hmem : (c.1 :: r.1, r.2) ∈
                  statePathsFrom layerZipperStep layerZipperFinish (n + 1)
                    (pre, l :: L1 :: post) := by
                simp only [statePathsFrom, List.mem_flatMap, List.mem_map]
                exact ⟨c, hc, r, hr, rfl⟩
              rw [hnil] at hmem
              exact List.not_mem_nil hmem

/-- **选中状态给出完整最小网**：
走满 `n = L.length - 1` 步后，`chooseFirstMinState?` 选中的状态 `q`：

- 整网 `q.2.1 ++ q.2.2` 的 `netKey` 等于全部 zipper 路径的最小键；
- `pre` 长度为 `n`，`cur` 恰剩一层，整网长度等于输入层数；
- 因而 `q.2.1 ++ q.2.2` 是一张完整的、键最小的网。

注意 tie-breaking：`chooseFirstMinState?` 在整键相等时保留列表中第一个，对应
Rust `search` 的严格 `<`；在 zipper 的候选分支顺序下，选中的就是 Rust 会保留的
那一张最小网。 -/
theorem zipper_chooseFirstMin_fullKey {n : Nat} {L : List Layer}
    (hlen : n + 1 = L.length) :
    ∃ q : List (List Int) × (List Layer × List Layer),
      chooseFirstMinState? (statePathsFrom layerZipperStep layerZipperFinish n ([], L)) = some q ∧
      netKey (q.2.1 ++ q.2.2)
        = keyMin? ((statePathsFrom layerZipperStep layerZipperFinish n ([], L)).map
            (fun r => concatKeys r.1)) ∧
      q.2.1.length = n ∧
      q.2.2.length = 1 ∧
      (q.2.1 ++ q.2.2).length = L.length := by
  have hne : statePathsFrom layerZipperStep layerZipperFinish n ([], L) ≠ [] :=
    zipper_paths_ne_nil (pre := []) (by omega)
  have hsome := chooseFirstMinState?_isSome hne
  cases hch : chooseFirstMinState? (statePathsFrom layerZipperStep layerZipperFinish n ([], L)) with
  | none => simp [hch] at hsome
  | some q =>
      have hmem := chooseFirstMinState?_mem hch
      have hfull := zipper_statePaths_fullKey (pre := []) hmem
      have hcur := zipper_statePaths_cur_length (pre := []) hmem
      have hpre := zipper_statePaths_pre_length (pre := []) hmem
      have hnil : ([] : List Layer).length = 0 := rfl
      rw [hnil] at hpre
      have hkey := chooseFirstMinState?_key
        (statePathsFrom layerZipperStep layerZipperFinish n ([], L))
      rw [hch] at hkey
      refine ⟨q, rfl, ?_, ?_, ?_, ?_⟩
      · have hsk : netKey (q.2.1 ++ q.2.2) = concatKeys q.1 := by
          simpa [netKey, concatKeys] using hfull.symm
        rw [hsk]
        exact hkey
      · simpa using hpre
      · omega
      · simp only [List.length_append]
        omega

/-- `n = L.length - 1` 的便捷包装：输入至少一层时，选中的状态给出完整最小网。 -/
theorem zipper_chooseFirstMin_fullNet {L : List Layer} (hL : 1 ≤ L.length) :
    ∃ q : List (List Int) × (List Layer × List Layer),
      chooseFirstMinState? (statePathsFrom layerZipperStep layerZipperFinish (L.length - 1) ([], L)) = some q ∧
      netKey (q.2.1 ++ q.2.2)
        = keyMin? ((statePathsFrom layerZipperStep layerZipperFinish (L.length - 1) ([], L)).map
            (fun r => concatKeys r.1)) ∧
      q.2.1.length = L.length - 1 ∧
      q.2.2.length = 1 ∧
      (q.2.1 ++ q.2.2).length = L.length := by
  have hlen : L.length - 1 + 1 = L.length := by omega
  exact zipper_chooseFirstMin_fullKey (n := L.length - 1) hlen

end NetZipper
end GaugeSearch
end WSP
end TritFormal
