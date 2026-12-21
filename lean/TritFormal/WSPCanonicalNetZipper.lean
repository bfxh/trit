/-
trit-formal / WSPCanonicalNetZipper.lean

`WSPCanonicalStatePath` 把搜索状态带到叶子，但叶子状态仍是 `layerBranches` 的剩余
后缀：已完成的层被丢掉，无法直接还原“选中的整张网”。本文件补一个携带前缀的
zipper 模型，逐字对应 Rust `search` 的递归状态：

- 状态是 `(pre, cur)`：`pre` 是已经落定的层，`cur` 是尚未处理的层；
- 每步在当前层选一个候选，把候选层追加到 `pre`，并用 `candidateNextLayer`
  改写下一层，然后丢掉当前层；
- 叶子的整网是 `pre ++ cur`，键是 `netKey (pre ++ cur)`；
- 证明路径键恰好等于最终整网键，且选中状态的整网长度等于输入层数；
- `zipper_statePaths_keys_eq_fullPaths`：zipper 全候选键表与
  `fullPathsFrom layerFullBranches` 的完整键表逐项相同；
- `fullPaths_map_fst_eq_pathsFrom` / `fullPaths_skeletonKeys_eq_pathsFrom_keys`：
  完整路径树投影到骨架后，恰好是过滤搜索 `pathsFrom layerBranches` 的路径树和键表。

这样“选中的网”不再需要从键路径反推，而是状态本身直接给出。

边界：`chooseFirstMinState?` 在整键相等时保留第一个，对应 Rust `search` 的严格
`<`；因此本文件证明的是“选中状态是 Rust 同序下会保留的那张最小网”。过滤与全候选
zipper 的 first-min 选中状态已由 `zipper_chooseFirstMin_stateLayerPaths_state_eq`
闭合；`zipper_statePaths_dims` / `zipper_statePaths_uniform` 给出整网维数与均匀
scale 不变量，`zipper_statePaths_netKey_lt_iff_skeleton` 据此把整网键序退化为骨架
键序，`zipper_chooseFirstMin_skeleton_min_filtered` 再用 `keyMin?_map_eq_of_orderIso`
把 first-min 选中网的骨架键接到过滤搜索最小键。Rust
`choices_at_min_layer_key` 的过滤顺序由 `WSPGaugeChoiceFast` 与 `GaugeChoices`
向量逐分支对拍；候选层两两不同在重复行时本身不成立（已知负结果，不作为搜索前提）。
-/

import TritFormal.WSPCanonicalStatePath
import TritFormal.WSPGaugeScan
import TritFormal.WSPCanonicalNetKey
import Init.RCases
import Init.Omega
import Init.NotationExtra
import TritFormal.WSPNetLayers
import TritFormal.WSPGaugeChoiceNet

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace GaugeSearch
namespace NetZipper

open TritFormal.WSP
open TritFormal.WSP.GaugeCandidate
open TritFormal.WSP.GaugeRuleNet
open TritFormal.WSP.GaugeSearch.StateSearch
open TritFormal.WSP.GaugeSearch.StatePath
open TritFormal.WSP.GaugeCandidate
open TritFormal.WSP.GaugeIndex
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

/-- zipper 的分支键表就是候选编号 `0..candidateCount l` 的升序映射：
和 Rust `for &index in &kept` 的展开顺序、以及 `keptByMinKey` 的编号升序
使用同一个索引顺序。 -/
theorem layerZipperStep_keys_eq_range_map (pre : List Layer) (l L1 : Layer) (post : List Layer) :
    (layerZipperStep (pre, l :: L1 :: post)).map (fun c => c.1)
      = (List.range (candidateCount l)).map
          (fun i => fullLayerKey (candidateLayer l i)) := by
  simp [layerZipperStep]

/-- 均匀 scale 下，候选层完整键的最小值 = 骨架层键最小值拼上统一尾。 -/
theorem keyMin?_map_fullLayerKey_candidates (l : Layer) (h : LayerShaped l)
    (hu : LayerUniformScale 1 l) :
    keyMin? ((List.range (candidateCount l)).map
      (fun i => fullLayerKey (candidateLayer l i)))
      = (candidateMinKey l).map (fun m => m ++ layerTail l) := by
  rcases h with ⟨hw, hb, hrow, hs⟩
  have hcount : 0 < candidateCount l := by
    unfold candidateCount
    exact Nat.mul_pos (fact_pos l.rows) (Nat.two_pow_pos l.rows)
  have hzeroLayer : candidateLayer l 0 = l := candidateLayer_zero l hw hb hs
  have hkeys : (List.range (candidateCount l)).map
      (fun i => fullLayerKey (candidateLayer l i))
      = (candidateKeys l).map (fun k => k ++ layerTail l) := by
    rw [candidateKeys, List.map_map]
    apply List.map_congr_left
    intro i hi
    have hi' : i < candidateCount l := List.mem_range.mp hi
    have ht := candidateLayer_tail_eq_of_uniform hu hi' hcount
    have ht' : scaleKeys (candidateLayer l i).s = scaleKeys l.s := by
      rw [← layerTail_eq_scaleKeys, ← layerTail_eq_scaleKeys]
      rw [ht, hzeroLayer]
    simp [fullLayerKey, ht', layerTail_eq_scaleKeys]
  rw [hkeys]
  rw [keyMin?_map_append_tail_of_length (n := (layerKey l).length)
    (candidateKeys l) (layerTail l)]
  · rfl
  · intro k hk
    exact candidateKeys_equal_length l hw hb hrow k hk

/-- 当前层完整键的最小值，对应 Rust `min_layer_key` 在完整层键上的结果。 -/
def zipperMinFullKey (l : Layer) : Option (List Int) :=
  keyMin? ((List.range (candidateCount l)).map
    (fun i => fullLayerKey (candidateLayer l i)))

/-- Rust `choices_at_min_layer_key` 的 kept 分支在 zipper 上的对应：只保留
完整层键达到本层最小值的候选，并按编号升序展开。 -/
def layerZipperKeptStep (pre : List Layer) (l L1 : Layer) (post : List Layer) :
    List (List Int × (List Layer × List Layer)) :=
  let bs := layerZipperStep (pre, l :: L1 :: post)
  match zipperMinFullKey l with
  | none => []
  | some m => bs.filter (fun c => decide (c.1 = m))

/-- **`kept` 分支逐分支对拍**：均匀 scale 下，zipper 按完整层键过滤出的分支，
恰好是按 Rust `keptByMinKey` 编号升序展开的分支。 -/
theorem layerZipperKeptStep_eq_keptByMinKey (pre : List Layer) (l L1 : Layer)
    (post : List Layer) (h : LayerShaped l) (hu : LayerUniformScale 1 l)
    {m : List Int} (hm : candidateMinKey l = some m) :
    layerZipperKeptStep pre l L1 post =
      (keptByMinKey l m).map (fun i =>
        (fullLayerKey (candidateLayer l i),
         (pre ++ [candidateLayer l i], candidateNextLayer L1 l i :: post))) := by
  have hmin : zipperMinFullKey l = some (m ++ layerTail l) := by
    rw [zipperMinFullKey, keyMin?_map_fullLayerKey_candidates l h hu, hm]
    rfl
  let br : Nat → List Int × (List Layer × List Layer) := fun i =>
    (fullLayerKey (candidateLayer l i),
     (pre ++ [candidateLayer l i], candidateNextLayer L1 l i :: post))
  have hstep : layerZipperStep (pre, l :: L1 :: post)
      = (List.range (candidateCount l)).map br := by
    simp [layerZipperStep, br]
  unfold layerZipperKeptStep
  rw [hmin]
  simp only
  rw [hstep, List.filter_map, keptByMinKey]
  congr 1
  apply List.filter_congr
  intro i hi
  have hi' : i < candidateCount l := List.mem_range.mp hi
  have hcount : 0 < candidateCount l := by
    unfold candidateCount
    exact Nat.mul_pos (fact_pos l.rows) (Nat.two_pow_pos l.rows)
  have hzeroLayer : candidateLayer l 0 = l :=
    candidateLayer_zero l h.1 h.2.1 h.2.2.2
  have ht := candidateLayer_tail_eq_of_uniform hu hi' hcount
  have ht' : scaleKeys (candidateLayer l i).s = layerTail l := by
    rw [← layerTail_eq_scaleKeys]
    exact ht.trans (by rw [hzeroLayer])
  have hlayer : layerKey (candidateLayer l i) = m ↔
      fullLayerKey (candidateLayer l i) = m ++ layerTail l := by
    rw [fullLayerKey, ht']
    constructor
    · intro hk
      rw [hk]
    · intro hk
      exact List.append_cancel_right hk
  simp [br, hlayer]

/-- 叶子键：只取尚未处理的 `cur`；`pre` 的键已经由路径前缀携带。 -/
def layerZipperFinish (s : List Layer × List Layer) : List Int :=
  netKey s.2

/-- `layerZipperKeptStep` 就是 `minBranches layerZipperStep`：两边都按本层
完整键最小值过滤，只是定义路径不同。 -/
theorem layerZipperKeptStep_eq_minBranches (pre : List Layer) (l L1 : Layer)
    (post : List Layer) :
    layerZipperKeptStep pre l L1 post =
      minBranches layerZipperStep (pre, l :: L1 :: post) := by
  unfold layerZipperKeptStep zipperMinFullKey minBranches layerZipperStep
  dsimp only
  have h : List.map (fun c => c.fst)
      (List.map
        (fun i => (fullLayerKey (candidateLayer l i),
          pre ++ [candidateLayer l i], candidateNextLayer L1 l i :: post))
        (List.range (candidateCount l)))
      = List.map (fun i => fullLayerKey (candidateLayer l i))
          (List.range (candidateCount l)) := by
    simp [List.map_map, Function.comp_def]
  rw [h]
  rfl

/-- 把 `layerZipperKeptStep` 包装成 `statePathsFrom` 需要的单状态 step。 -/
def layerZipperKeptStateStep :
    List Layer × List Layer → List (List Int × (List Layer × List Layer))
  | (pre, l :: L1 :: post) => layerZipperKeptStep pre l L1 post
  | _ => []

theorem layerZipperKeptStateStep_eq_minBranches (s : List Layer × List Layer) :
    layerZipperKeptStateStep s = minBranches layerZipperStep s := by
  cases s with
  | mk pre L =>
      cases L with
      | nil => rfl
      | cons l rest =>
          cases rest with
          | nil => rfl
          | cons L1 post => exact layerZipperKeptStep_eq_minBranches pre l L1 post

/-- 逐层 kept 的 zipper 递归，状态路径表恰好就是 `stateLayerPathsFrom
layerZipperStep`：单层等式沿步数归纳，分支选择与顺序都完全一致。 -/
theorem statePathsFrom_zipperKept_eq_stateLayerPaths (n : Nat)
    (s : List Layer × List Layer) :
    statePathsFrom layerZipperKeptStateStep layerZipperFinish n s
      = stateLayerPathsFrom layerZipperStep layerZipperFinish n s := by
  induction n generalizing s with
  | zero => rfl
  | succ n ih =>
      simp only [statePathsFrom, stateLayerPathsFrom,
        layerZipperKeptStateStep_eq_minBranches]
      apply flatMap_congr
      intro c _hc
      rw [ih]

/-- `flatMap` 的逐项同余：只在共同索引表上比较每项输出。 -/
theorem flatMap_congr_local {α β : Type} (l : List α) (f g : α → List β)
    (h : ∀ a ∈ l, f a = g a) : l.flatMap f = l.flatMap g := by
  induction l with
  | nil => rfl
  | cons a as ih =>
      rw [List.flatMap_cons, List.flatMap_cons, h a (by simp),
        ih (fun x hx => h x (by simp [hx]))]

/-- zipper 全候选路径的键表，逐项等于 `fullPathsFrom layerFullBranches`
的完整键表。这里 `fullPathsFrom` 保留每层的 `(layerKey, layerTail)`，
所以右端先把每对拼成 `fullLayerKey` 再 `concatKeys`。 -/
theorem zipper_statePaths_keys_eq_fullPaths (n : Nat) (pre L : List Layer)
    (hlen : n + 1 = L.length) :
    (statePathsFrom layerZipperStep layerZipperFinish n (pre, L)).map
      (fun q => concatKeys q.1)
    = (fullPathsFrom layerFullBranches layerFinishFull n L).map
      (fun p => concatKeys (p.map (fun b => b.1 ++ b.2))) := by
  induction n generalizing pre L with
  | zero =>
      cases L with
      | nil => simp at hlen
      | cons l rest =>
          cases rest with
          | nil =>
              simp [statePathsFrom, layerZipperFinish, fullPathsFrom, layerFinishFull,
                netKey, fullLayerKey, layerTail_eq_scaleKeys, concatKeys]
          | cons L1 post => simp at hlen
  | succ n ih =>
      cases L with
      | nil => simp at hlen
      | cons l rest =>
          cases rest with
          | nil => simp at hlen
          | cons L1 post =>
              have hlen' : n + 1 = (L1 :: post).length := by simpa using hlen
              simp only [statePathsFrom, fullPathsFrom, layerZipperStep, layerFullBranches,
                List.map_flatMap, List.flatMap_map, List.map_map]
              apply flatMap_congr_local
              intro i hi
              have hkey : fullLayerKey (candidateLayer l i)
                  = layerKey (candidateLayer l i) ++ layerTail (candidateLayer l i) := by
                rw [fullLayerKey, layerTail_eq_scaleKeys]
              rw [hkey]
              have hih := congrArg
                (List.map (fun x => (layerKey (candidateLayer l i) ++ layerTail (candidateLayer l i)) ++ x))
                (ih (pre := pre ++ [candidateLayer l i])
                  (L := candidateNextLayer L1 l i :: post) hlen')
              simpa [List.map_map, Function.comp_def, concatKeys, List.append_assoc] using hih

/-- `fullPathsFrom layerFullBranches` 的骨架投影恰好是过滤搜索
`pathsFrom layerBranches`：两条路径树的形状和每步选中的候选完全一致，
只是完整树额外携带了每层的 `layerTail`。 -/
theorem fullPaths_map_fst_eq_pathsFrom (n : Nat) (L : List Layer) :
    (fullPathsFrom layerFullBranches layerFinishFull n L).map
      (fun p => p.map (fun b => b.1))
    = pathsFrom layerBranches layerFinish n L := by
  induction n generalizing L with
  | zero =>
      cases L with
      | nil => rfl
      | cons l rest =>
          cases rest with
          | nil => simp [fullPathsFrom, pathsFrom, layerFinishFull, layerFinish]
          | cons L1 post =>
              simp [fullPathsFrom, pathsFrom, layerFinishFull, layerFinish, layerFinishFull_fst]
  | succ n ih =>
      cases L with
      | nil => simp [fullPathsFrom, pathsFrom, layerFullBranches, layerBranches]
      | cons l rest =>
          cases rest with
          | nil => simp [fullPathsFrom, pathsFrom, layerFullBranches, layerBranches]
          | cons L1 post =>
              simp only [fullPathsFrom, pathsFrom, layerFullBranches, layerBranches,
                List.map_flatMap, List.flatMap_map, List.map_map]
              apply flatMap_congr_local
              intro i hi
              have hih := congrArg
                (List.map (fun p => layerKey (candidateLayer l i) :: p))
                (ih (candidateNextLayer L1 l i :: post))
              simpa [List.map_map, Function.comp_def] using hih

/-- 投影后的键表也逐项相同：完整路径的骨架键表就是过滤搜索的键表。 -/
theorem fullPaths_skeletonKeys_eq_pathsFrom_keys (n : Nat) (L : List Layer) :
    (fullPathsFrom layerFullBranches layerFinishFull n L).map
      (fun p => concatKeys (p.map (fun b => b.1)))
    = (pathsFrom layerBranches layerFinish n L).map concatKeys := by
  rw [← fullPaths_map_fst_eq_pathsFrom]
  simp [List.map_map]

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

/-- 同一个选中网的最小性也可以直接用 `fullPathsFrom layerFullBranches`
的全路径键表表述，不需要先经过 zipper 的键表。 -/
theorem zipper_chooseFirstMin_fullNet_fullPaths {L : List Layer} (hL : 1 ≤ L.length) :
    ∃ q : List (List Int) × (List Layer × List Layer),
      chooseFirstMinState? (statePathsFrom layerZipperStep layerZipperFinish (L.length - 1) ([], L)) = some q ∧
      netKey (q.2.1 ++ q.2.2)
        = keyMin? ((fullPathsFrom layerFullBranches layerFinishFull (L.length - 1) L).map
            (fun p => concatKeys (p.map (fun b => b.1 ++ b.2)))) ∧
      q.2.1.length = L.length - 1 ∧
      q.2.2.length = 1 ∧
      (q.2.1 ++ q.2.2).length = L.length := by
  obtain ⟨q, hch, hkey, hpre, hcur, hfull⟩ := zipper_chooseFirstMin_fullNet (L := L) hL
  refine ⟨q, hch, ?_, hpre, hcur, hfull⟩
  rw [hkey]
  have hlen : L.length - 1 + 1 = L.length := by omega
  rw [zipper_statePaths_keys_eq_fullPaths (n := L.length - 1) (pre := []) (L := L) hlen]

/-- 完整路径的最小键经过 `layerFullPaths_lt_iff_of_uniform` 传到骨架键：
若 `p` 是完整键表的最小元，则 `p` 的骨架键也是过滤搜索 `pathsFrom layerBranches`
的最小键。 -/
theorem fullPaths_min_skeletonKey_eq_pathsFromMin {n : Nat} {L : List Layer}
    (hshape : StateShaped L) (hU : StateUniformScale 1 L)
    {p : List (List Int × List Int)}
    (hp : p ∈ fullPathsFrom layerFullBranches layerFinishFull n L)
    (hmin : keyMin? ((fullPathsFrom layerFullBranches layerFinishFull n L).map
      (fun p => concatKeys (p.map (fun b => b.1 ++ b.2))))
        = some (concatKeys (p.map (fun b => b.1 ++ b.2)))) :
    keyMin? ((pathsFrom layerBranches layerFinish n L).map concatKeys)
      = some (concatKeys (p.map (fun b => b.1))) := by
  have h := keyMin?_map_eq_of_orderIso
    (l := fullPathsFrom layerFullBranches layerFinishFull n L)
    (f := fun p => concatKeys (p.map (fun b => b.1 ++ b.2)))
    (g := fun p => concatKeys (p.map (fun b => b.1)))
    (fun a ha b hb => layerFullPaths_lt_iff_of_uniform hshape hU ha hb)
    hp hmin
  rwa [fullPaths_skeletonKeys_eq_pathsFrom_keys] at h

/-- first-min zipper 选中的整网，其完整键等于某条完整路径的完整键；
这条路径的骨架键同时是 `pathsFrom layerBranches` 的最小键。
这是在均匀 scale 前提下把“选中网”接到过滤搜索最小键的定理。 -/
theorem zipper_chooseFirstMin_skeletonKey_eq_pathsFromMin {L : List Layer}
    (hL : 1 ≤ L.length) (hshape : StateShaped L) (hU : StateUniformScale 1 L) :
    ∃ q : List (List Int) × (List Layer × List Layer),
      ∃ p : List (List Int × List Int),
        chooseFirstMinState? (statePathsFrom layerZipperStep layerZipperFinish (L.length - 1) ([], L)) = some q ∧
        p ∈ fullPathsFrom layerFullBranches layerFinishFull (L.length - 1) L ∧
        netKey (q.2.1 ++ q.2.2)
          = concatKeys (p.map (fun b => b.1 ++ b.2)) ∧
        keyMin? ((pathsFrom layerBranches layerFinish (L.length - 1) L).map concatKeys)
          = some (concatKeys (p.map (fun b => b.1))) ∧
        q.2.1.length = L.length - 1 ∧ q.2.2.length = 1 ∧
        (q.2.1 ++ q.2.2).length = L.length := by
  obtain ⟨q, hch, hkey, hpre, hcur, hfull⟩ :=
    zipper_chooseFirstMin_fullNet_fullPaths (L := L) hL
  have hmin : keyMin? ((fullPathsFrom layerFullBranches layerFinishFull (L.length - 1) L).map
      (fun p => concatKeys (p.map (fun b => b.1 ++ b.2)))) = some (netKey (q.2.1 ++ q.2.2)) :=
    hkey.symm
  rcases List.mem_map.mp (keyMin?_mem hmin) with ⟨p, hp, hpk⟩
  have hminp : keyMin? ((fullPathsFrom layerFullBranches layerFinishFull (L.length - 1) L).map
      (fun p => concatKeys (p.map (fun b => b.1 ++ b.2))))
      = some (concatKeys (p.map (fun b => b.1 ++ b.2))) := by
    rw [hpk]
    exact hmin
  have hskel := fullPaths_min_skeletonKey_eq_pathsFromMin
    (n := L.length - 1) (L := L) hshape hU hp hminp
  exact ⟨q, p, hch, hp, hpk.symm, hskel, hpre, hcur, hfull⟩

/-- zipper 状态的不变量：`pre ++ cur` 始终是形状合法的层栈。 -/
def ZipperInv (s : List Layer × List Layer) : Prop :=
  StateShaped (s.1 ++ s.2)

/-- 过滤状态路径仍是完整状态路径。 -/
theorem mem_statePaths_of_mem_stateLayerPaths
    {σ : Type} {step : σ → List (List Int × σ)} {finish : σ → List Int} :
    ∀ {n : Nat} {s : σ} {q : List (List Int) × σ},
      q ∈ stateLayerPathsFrom step finish n s → q ∈ statePathsFrom step finish n s := by
  intro n
  induction n with
  | zero =>
      intro s q hq
      simpa [statePathsFrom, stateLayerPathsFrom] using hq
  | succ n ih =>
      intro s q hq
      simp only [stateLayerPathsFrom, List.mem_flatMap, List.mem_map] at hq
      obtain ⟨c, hc, q', hq', rfl⟩ := hq
      simp only [statePathsFrom, List.mem_flatMap, List.mem_map]
      exact ⟨c, minBranches_subset hc, q', ih hq', rfl⟩

/-- zipper 的每个分支都保住 `pre ++ cur` 的形状。 -/
theorem zipper_step_inv {s : List Layer × List Layer} (h : ZipperInv s) :
    ∀ c ∈ layerZipperStep s, ZipperInv c.2 := by
  rcases s with ⟨pre, L⟩
  cases L with
  | nil => simp [layerZipperStep]
  | cons l rest =>
      cases rest with
      | nil => simp [layerZipperStep]
      | cons L1 post =>
          intro c hc
          simp only [layerZipperStep, List.mem_map] at hc
          obtain ⟨i, hi, rfl⟩ := hc
          unfold ZipperInv at h ⊢
          simp only [List.append_assoc, List.singleton_append]
          have hnet : StateShaped (pre ++ l :: L1 :: post) := h
          have hl : LayerShaped l := hnet l (by simp)
          have hL1 : LayerShaped L1 := hnet L1 (by simp)
          have hcand : LayerShaped (candidateLayer l i) :=
            candidateLayer_shaped (List.mem_range.mp hi) hl
          have hnext : LayerShaped (candidateNextLayer L1 l i) :=
            candidateNextLayer_shaped hL1
          intro x hx
          rcases List.mem_append.mp hx with hxpre | hxrest
          · exact hnet x (by
              rw [List.mem_append]
              exact Or.inl hxpre)
          · simp only [List.mem_cons] at hxrest
            rcases hxrest with rfl | hx
            · exact hcand
            · rcases hx with rfl | hxpost
              · exact hnext
              · exact hnet x (by simp [hxpost])

/-- 剩余层数足够时，zipper 在每一步都有分支。 -/
theorem zipper_live (n : Nat) (s : List Layer × List Layer)
    (h : n + 1 ≤ s.2.length) : Live layerZipperStep n s := by
  induction n generalizing s with
  | zero => trivial
  | succ n ih =>
      constructor
      · rcases s with ⟨pre, L⟩
        cases L with
        | nil => simp at h
        | cons l rest =>
            cases rest with
            | nil => simp at h
            | cons L1 post =>
                simp only [layerZipperStep]
                intro hzero
                have hpos : 0 < candidateCount l := by
                  unfold candidateCount
                  exact Nat.mul_pos (fact_pos l.rows) (Nat.two_pow_pos l.rows)
                have hrange : List.range (candidateCount l) ≠ [] := by
                  intro hnil
                  have hlen := congrArg List.length hnil
                  simp at hlen
                  omega
                exact hrange (List.map_eq_nil_iff.mp hzero)
      · intro c hc
        have hcur := zipper_child_cur_length hc
        apply ih
        omega

/-- zipper 同一步的各分支键等长（形状合法时）。 -/
theorem zipper_step_key_lengths {t : List Layer × List Layer} (h : ZipperInv t) :
    ∀ c ∈ layerZipperStep t, ∀ c' ∈ layerZipperStep t,
      c.1.length = c'.1.length := by
  rcases t with ⟨pre, L⟩
  cases L with
  | nil => simp [layerZipperStep]
  | cons l rest =>
      cases rest with
      | nil => simp [layerZipperStep]
      | cons L1 post =>
          intro c hc c' hc'
          simp only [layerZipperStep, List.mem_map] at hc hc'
          obtain ⟨i, hi, rfl⟩ := hc
          obtain ⟨j, hj, rfl⟩ := hc'
          have hl : LayerShaped l := h l (by simp)
          have hci : LayerShaped (candidateLayer l i) :=
            candidateLayer_shaped (List.mem_range.mp hi) hl
          have hcj : LayerShaped (candidateLayer l j) :=
            candidateLayer_shaped (List.mem_range.mp hj) hl
          have h1 := fullLayerKey_length_closed _ hci hci.2.2.2
          have h2 := fullLayerKey_length_closed _ hcj hcj.2.2.2
          rw [h1, h2]
          simp [candidateLayer, signedLayer]

/-- 至少一层时，根状态在 `L.length - 1` 步内始终存活。 -/
theorem zipper_root_live {L : List Layer} (hne : L ≠ []) :
    Live layerZipperStep (L.length - 1) ([], L) := by
  apply zipper_live
  have hpos : 0 < L.length := by
    cases L with
    | nil => contradiction
    | cons l ls => simp
  have hlen : L.length - 1 + 1 ≤ L.length := by omega
  simpa using hlen

/-- zipper 的每条状态路径都满足 `ZipperInv`。 -/
theorem zipper_statePaths_inv (n : Nat) (s : List Layer × List Layer)
    (h : ZipperInv s) :
    ∀ q ∈ statePathsFrom layerZipperStep layerZipperFinish n s, ZipperInv q.2 := by
  induction n generalizing s with
  | zero =>
      intro q hq
      simp only [statePathsFrom, List.mem_singleton] at hq
      cases hq
      exact h
  | succ n ih =>
      intro q hq
      rw [mem_statePathsFrom_succ] at hq
      obtain ⟨c, hc, r, hr, rfl⟩ := hq
      exact ih c.2 (zipper_step_inv h c hc) r hr

/-- **过滤 zipper 与全候选 zipper 的最小键相同**：在形状合法、至少一层时，
逐层 kept 的状态路径表与全候选状态路径表给出同一个最小键。 -/
theorem zipper_stateLayerPaths_min_eq {L : List Layer}
    (hne : L ≠ []) (hL : StateShaped L) :
    keyMin? ((stateLayerPathsFrom layerZipperStep layerZipperFinish
        (L.length - 1) ([], L)).map (fun q => concatKeys q.1))
      = keyMin? ((statePathsFrom layerZipperStep layerZipperFinish
        (L.length - 1) ([], L)).map (fun q => concatKeys q.1)) := by
  have hinv : ZipperInv ([], L) := by simpa [ZipperInv] using hL
  have hlive : Live layerZipperStep (L.length - 1) ([], L) := zipper_root_live hne
  have hgen := keyMin?_layerPaths_eq_keyMin?_paths
    (step := layerZipperStep) (finish := layerZipperFinish)
    (Inv := ZipperInv) (n := L.length - 1) (s := ([], L))
    hinv (fun t ht => zipper_step_inv ht) hlive
    (fun t ht => zipper_step_key_lengths ht)
  have h1 : (stateLayerPathsFrom layerZipperStep layerZipperFinish
        (L.length - 1) ([], L)).map (fun q => concatKeys q.1)
      = (layerPathsFrom layerZipperStep layerZipperFinish
        (L.length - 1) ([], L)).map concatKeys := by
    rw [map_concatKeys_fst, stateLayerPathsFrom_keys]
  have h2 : (statePathsFrom layerZipperStep layerZipperFinish
        (L.length - 1) ([], L)).map (fun q => concatKeys q.1)
      = (pathsFrom layerZipperStep layerZipperFinish
        (L.length - 1) ([], L)).map concatKeys := by
    rw [map_concatKeys_fst, statePathsFrom_keys]
  rw [h1, h2]
  exact hgen

/-- **first-min 选中的状态相同**：逐层 kept 的 zipper 搜索与全候选 zipper 搜索
    在最小键并列时保留第一个，选中同一个 `(pre, cur)` 状态。 -/
theorem zipper_chooseFirstMin_stateLayerPaths_state_eq {L : List Layer}
    (hL : 1 ≤ L.length) (hshape : StateShaped L) :
    (chooseFirstMinState? (stateLayerPathsFrom layerZipperStep layerZipperFinish
        (L.length - 1) ([], L))).map (fun q => q.2)
      = (chooseFirstMinState? (statePathsFrom layerZipperStep layerZipperFinish
        (L.length - 1) ([], L))).map (fun q => q.2) := by
  have hne : L ≠ [] := by
    intro hnil
    simp [hnil] at hL
  let n := L.length - 1
  let psF := stateLayerPathsFrom layerZipperStep layerZipperFinish n ([], L)
  let psA := statePathsFrom layerZipperStep layerZipperFinish n ([], L)
  have hlive : Live layerZipperStep n ([], L) := zipper_root_live hne
  have hFne : psF ≠ [] := by
    intro hnil
    have hmap : psF.map (fun q => q.1) = [] := by simp [hnil]
    have hlayer : layerPathsFrom layerZipperStep layerZipperFinish n ([], L) = [] := by
      simpa [psF, stateLayerPathsFrom_keys] using hmap
    exact live_layerPathsFrom hlive hlayer
  have hAne : psA ≠ [] := by
    intro hnil
    have hmap : psA.map (fun q => q.1) = [] := by simp [hnil]
    have hp : pathsFrom layerZipperStep layerZipperFinish n ([], L) = [] := by
      simpa [psA, statePathsFrom_keys] using hmap
    exact live_paths hlive hp
  have hFsome : (chooseFirstMinState? psF).isSome :=
    chooseFirstMinState?_isSome hFne
  have hAsome : (chooseFirstMinState? psA).isSome :=
    chooseFirstMinState?_isSome hAne
  cases hqf : chooseFirstMinState? psF with
  | none => simp [hqf] at hFsome
  | some qf =>
      cases hqa : chooseFirstMinState? psA with
      | none => simp [hqa] at hAsome
      | some qa =>
          have hqmf : qf ∈ psF := chooseFirstMinState?_mem hqf
          have hqma : qa ∈ psA := chooseFirstMinState?_mem hqa
          have hqmf' : qf ∈ statePathsFrom layerZipperStep layerZipperFinish
              n ([], L) := by
            apply mem_statePaths_of_mem_stateLayerPaths
            simpa [psF] using hqmf
          have hqma' : qa ∈ statePathsFrom layerZipperStep layerZipperFinish
              n ([], L) := by simpa [psA] using hqma
          have hkf := chooseFirstMinState?_key psF
          have hka := chooseFirstMinState?_key psA
          rw [hqf] at hkf
          rw [hqa] at hka
          have hmin := zipper_stateLayerPaths_min_eq hne hshape
          have hkey : concatKeys qf.1 = concatKeys qa.1 := by
            have hsome : some (concatKeys qf.1) = some (concatKeys qa.1) := by
              calc
                some (concatKeys qf.1) = keyMin? (psF.map (fun q => concatKeys q.1)) := hkf
                _ = keyMin? (psA.map (fun q => concatKeys q.1)) := hmin
                _ = some (concatKeys qa.1) := hka.symm
            simpa using hsome
          have hfullF := zipper_statePaths_fullKey (pre := []) hqmf'
          have hfullA := zipper_statePaths_fullKey (pre := []) hqma'
          have hkeyF : concatKeys qf.1 = netKey (qf.2.1 ++ qf.2.2) := by
            simpa [netKey, concatKeys] using hfullF
          have hkeyA : concatKeys qa.1 = netKey (qa.2.1 ++ qa.2.2) := by
            simpa [netKey, concatKeys] using hfullA
          have hnetkey : netKey (qf.2.1 ++ qf.2.2) = netKey (qa.2.1 ++ qa.2.2) := by
            rw [← hkeyF, ← hkeyA, hkey]
          have hshapeF : StateShaped (qf.2.1 ++ qf.2.2) :=
            zipper_statePaths_inv n ([], L) (by simpa [ZipperInv] using hshape) qf hqmf'
          have hshapeA : StateShaped (qa.2.1 ++ qa.2.2) :=
            zipper_statePaths_inv n ([], L) (by simpa [ZipperInv] using hshape) qa hqma'
          have hnet : qf.2.1 ++ qf.2.2 = qa.2.1 ++ qa.2.2 :=
            netKey_inj_of_state_shaped _ _ hshapeF hshapeA hnetkey
          have hpreF := zipper_statePaths_pre_length hqmf'
          have hpreA := zipper_statePaths_pre_length hqma'
          have hprelen : qf.2.1.length = qa.2.1.length := by
            rw [hpreF, hpreA]
          obtain ⟨hpre, hcur⟩ := List.append_inj hnet hprelen
          have hstate : qf.2 = qa.2 := by
            rcases qf with ⟨kf, pf, cf⟩
            rcases qa with ⟨ka, pa, ca⟩
            simp only at hpre hcur ⊢
            rw [hpre, hcur]
          simp [hstate]

/-- **同维、同均匀 scale 的整网键序由骨架键序决定**：`netKey` 在每层
`layerKey` 后追加的 `scaleKeys` 尾在两边逐位同长（维数相同），且这些尾完全相同
（均匀 scale 相同），因此 `netKey` 的比较退化为 `concatKeys (map layerKey)` 的比较。 -/
theorem layerKey_lengths_map_eq_of_dims {L1 L2 : List Layer}
    (h1 : StateShaped L1) (h2 : StateShaped L2) (hd : StateDimsEq L1 L2) :
    L1.map (fun l => (layerKey l).length) =
      L2.map (fun l => (layerKey l).length) := by
  induction L1 generalizing L2 with
  | nil =>
      cases L2 with
      | nil => rfl
      | cons s ss =>
          have hlen := StateDimsEq.length_eq hd
          simp at hlen
  | cons l ls ih =>
      cases L2 with
      | nil =>
          have hlen := StateDimsEq.length_eq hd
          simp at hlen
      | cons s ss =>
          have hhead : layerDims s = layerDims l := by
            have := congrArg List.head? hd
            simpa [StateDimsEq] using this
          have hr : s.rows = l.rows := congrArg Prod.fst hhead
          have hc : s.cols = l.cols := congrArg Prod.snd hhead
          have hkey : (layerKey l).length = (layerKey s).length := by
            rw [layerKey_length_of_shaped l (h1 l (by simp)),
              layerKey_length_of_shaped s (h2 s (by simp)), hr, hc]
          have htail := ih (L2 := ss)
            (fun x hx => h1 x (by simp [hx]))
            (fun x hx => h2 x (by simp [hx]))
            (by
              show StateDimsEq ls ss
              exact StateDimsEq.drop hd 1)
          simp only [List.map_cons]
          rw [hkey, htail]

/-- 同维、同均匀 scale 的两张形状合法网，逐层 `layerTail` 完全相同。 -/
theorem layerTail_map_eq_of_dims_uniform {q : Rat} {L1 L2 : List Layer}
    (h1 : StateShaped L1) (h2 : StateShaped L2)
    (hu1 : StateUniformScale q L1) (hu2 : StateUniformScale q L2)
    (hd : StateDimsEq L1 L2) :
    L1.map (fun l => layerTail l) = L2.map (fun l => layerTail l) := by
  induction L1 generalizing L2 with
  | nil =>
      cases L2 with
      | nil => rfl
      | cons s ss =>
          have hlen := StateDimsEq.length_eq hd
          simp at hlen
  | cons l ls ih =>
      cases L2 with
      | nil =>
          have hlen := StateDimsEq.length_eq hd
          simp at hlen
      | cons s ss =>
          have hhead : layerDims s = layerDims l := by
            have := congrArg List.head? hd
            simpa [StateDimsEq] using this
          have hr : s.rows = l.rows := congrArg Prod.fst hhead
          have hsl : s.s = l.s := by
            have hl := hu1 l (by simp)
            have hs := hu2 s (by simp)
            rw [hl, hs, hr]
          have ht : layerTail l = layerTail s := by
            simp [layerTail, hsl]
          have htail := ih (L2 := ss)
            (fun x hx => h1 x (by simp [hx]))
            (fun x hx => h2 x (by simp [hx]))
            (fun x hx => hu1 x (by simp [hx]))
            (fun x hx => hu2 x (by simp [hx]))
            (by
              show StateDimsEq ls ss
              exact StateDimsEq.drop hd 1)
          simp only [List.map_cons]
          rw [ht, htail]

theorem netKey_lt_iff_skeleton_lt_of_dims_uniform {L1 L2 : List Layer} {q : Rat}
    (h1 : StateShaped L1) (h2 : StateShaped L2)
    (hu1 : StateUniformScale q L1) (hu2 : StateUniformScale q L2)
    (hd : StateDimsEq L1 L2) :
    KeyLt (netKey L1) (netKey L2) ↔
      KeyLt (concatKeys (L1.map layerKey)) (concatKeys (L2.map layerKey)) := by
  let tr1 : List (List Int × List Int) :=
    L1.map (fun l => (layerKey l, layerTail l))
  let tr2 : List (List Int × List Int) :=
    L2.map (fun l => (layerKey l, layerTail l))
  have hlenk : tr1.map (fun b => b.1.length) = tr2.map (fun b => b.1.length) := by
    simp only [tr1, tr2, List.map_map, Function.comp_def]
    exact layerKey_lengths_map_eq_of_dims h1 h2 hd
  have htail : tr1.map (fun b => b.2) = tr2.map (fun b => b.2) := by
    simp only [tr1, tr2, List.map_map, Function.comp_def]
    exact layerTail_map_eq_of_dims_uniform h1 h2 hu1 hu2 hd
  have h := layerFullPaths_lt_iff (p := tr1) (q := tr2) hlenk htail
  change KeyLt (concatKeys (L1.map (fun l => layerKey l ++ scaleKeys l.s)))
      (concatKeys (L2.map (fun l => layerKey l ++ scaleKeys l.s))) ↔
    KeyLt (concatKeys (L1.map layerKey)) (concatKeys (L2.map layerKey))
  simpa [tr1, tr2, layerTail_eq_scaleKeys, List.map_map, Function.comp_def] using h

theorem candidateLayer_dims (l : Layer) (i : Nat) :
    layerDims (candidateLayer l i) = layerDims l := rfl

theorem candidateNextLayer_dims (L1 l : Layer) (i : Nat) :
    layerDims (candidateNextLayer L1 l i) = layerDims L1 := by
  unfold candidateNextLayer
  rw [Layer.applyColNegs_dims, Layer.applyColSwaps_dims]

theorem zipper_step_dims {s : List Layer × List Layer} {L0 : List Layer}
    (h : StateDimsEq (s.1 ++ s.2) L0) :
    ∀ c ∈ layerZipperStep s, StateDimsEq (c.2.1 ++ c.2.2) L0 := by
  rcases s with ⟨pre, L⟩
  cases L with
  | nil => simp [layerZipperStep]
  | cons l rest =>
      cases rest with
      | nil => simp [layerZipperStep]
      | cons L1 post =>
          intro c hc
          simp only [layerZipperStep, List.mem_map] at hc
          obtain ⟨i, _hi, rfl⟩ := hc
          unfold StateDimsEq at h ⊢
          simp only [List.map_append, List.map_cons, List.map_nil] at h ⊢
          rw [candidateLayer_dims, candidateNextLayer_dims]
          simpa [List.append_assoc] using h

theorem zipper_statePaths_dims (n : Nat) (s : List Layer × List Layer)
    {L0 : List Layer} (h : StateDimsEq (s.1 ++ s.2) L0) :
    ∀ q ∈ statePathsFrom layerZipperStep layerZipperFinish n s,
      StateDimsEq (q.2.1 ++ q.2.2) L0 := by
  induction n generalizing s with
  | zero =>
      intro q hq
      simp only [statePathsFrom, List.mem_singleton] at hq
      cases hq
      exact h
  | succ n ih =>
      intro q hq
      rw [mem_statePathsFrom_succ] at hq
      obtain ⟨c, hc, r, hr, rfl⟩ := hq
      exact ih c.2 (zipper_step_dims h c hc) r hr

theorem zipper_step_uniform {s : List Layer × List Layer} {q : Rat}
    (h : StateUniformScale q (s.1 ++ s.2)) :
    ∀ c ∈ layerZipperStep s, StateUniformScale q (c.2.1 ++ c.2.2) := by
  rcases s with ⟨pre, L⟩
  cases L with
  | nil => simp [layerZipperStep]
  | cons l rest =>
      cases rest with
      | nil => simp [layerZipperStep]
      | cons L1 post =>
          intro c hc
          simp only [layerZipperStep, List.mem_map] at hc
          obtain ⟨i, hi, rfl⟩ := hc
          simp only [List.append_assoc, List.singleton_append]
          intro x hx
          rcases List.mem_append.mp hx with hxpre | hxrest
          · exact h x (by
              rw [List.mem_append]
              exact Or.inl hxpre)
          · simp only [List.mem_cons] at hxrest
            rcases hxrest with rfl | hx
            · exact candidateLayer_uniform (List.mem_range.mp hi) (h l (by simp))
            · rcases hx with rfl | hxpost
              · exact candidateNextLayer_uniform (h L1 (by simp)) l i
              · exact h x (by
                  rw [List.mem_append]
                  exact Or.inr (by simp [hxpost]))

theorem zipper_statePaths_uniform (n : Nat) (s : List Layer × List Layer)
    {q : Rat} (h : StateUniformScale q (s.1 ++ s.2)) :
    ∀ r ∈ statePathsFrom layerZipperStep layerZipperFinish n s,
      StateUniformScale q (r.2.1 ++ r.2.2) := by
  induction n generalizing s with
  | zero =>
      intro r hr
      simp only [statePathsFrom, List.mem_singleton] at hr
      cases hr
      exact h
  | succ n ih =>
      intro r hr
      rw [mem_statePathsFrom_succ] at hr
      obtain ⟨c, hc, t, ht, rfl⟩ := hr
      exact ih c.2 (zipper_step_uniform h c hc) t ht

/-- zipper 全候选路径的整网键序与骨架键序等价。 -/
theorem zipper_statePaths_netKey_lt_iff_skeleton {n : Nat} {L : List Layer}
    (hL : StateShaped L) (hU : StateUniformScale 1 L)
    {q1 q2 : List (List Int) × (List Layer × List Layer)}
    (hq1 : q1 ∈ statePathsFrom layerZipperStep layerZipperFinish n ([], L))
    (hq2 : q2 ∈ statePathsFrom layerZipperStep layerZipperFinish n ([], L)) :
    KeyLt (netKey (q1.2.1 ++ q1.2.2)) (netKey (q2.2.1 ++ q2.2.2)) ↔
      KeyLt (concatKeys ((q1.2.1 ++ q1.2.2).map layerKey))
        (concatKeys ((q2.2.1 ++ q2.2.2).map layerKey)) := by
  have hinv : ZipperInv ([], L) := by simpa [ZipperInv] using hL
  have hshape1 := zipper_statePaths_inv n ([], L) hinv q1 hq1
  have hshape2 := zipper_statePaths_inv n ([], L) hinv q2 hq2
  have huni1 : StateUniformScale 1 (q1.2.1 ++ q1.2.2) :=
    zipper_statePaths_uniform n ([], L) (by simpa using hU) q1 hq1
  have huni2 : StateUniformScale 1 (q2.2.1 ++ q2.2.2) :=
    zipper_statePaths_uniform n ([], L) (by simpa using hU) q2 hq2
  have hdim1 : StateDimsEq (q1.2.1 ++ q1.2.2) L :=
    zipper_statePaths_dims n ([], L) (by rfl) q1 hq1
  have hdim2 : StateDimsEq (q2.2.1 ++ q2.2.2) L :=
    zipper_statePaths_dims n ([], L) (by rfl) q2 hq2
  exact netKey_lt_iff_skeleton_lt_of_dims_uniform hshape1 hshape2 huni1 huni2
    (StateDimsEq.trans hdim1 (StateDimsEq.symm hdim2))

/-- **选中网的骨架键就是过滤搜索的最小键**：在 `normalize` 输出形状与单位
scale 下，过滤 zipper 的 first-min 选中状态，其骨架键等于过滤路径表的 `keyMin?`。 -/
theorem zipper_chooseFirstMin_skeleton_min_filtered {L : List Layer}
    (hL : 1 ≤ L.length) (hshape : StateShaped L) (hU : StateUniformScale 1 L) :
    ∃ q : List (List Int) × (List Layer × List Layer),
      chooseFirstMinState? (stateLayerPathsFrom layerZipperStep layerZipperFinish
        (L.length - 1) ([], L)) = some q ∧
      keyMin? ((stateLayerPathsFrom layerZipperStep layerZipperFinish
        (L.length - 1) ([], L)).map
          (fun r => concatKeys ((r.2.1 ++ r.2.2).map layerKey)))
        = some (concatKeys ((q.2.1 ++ q.2.2).map layerKey)) := by
  let n := L.length - 1
  let ps := stateLayerPathsFrom layerZipperStep layerZipperFinish n ([], L)
  have hne : L ≠ [] := by intro hnil; simp [hnil] at hL
  have hlive : Live layerZipperStep n ([], L) := zipper_root_live hne
  have hpsne : ps ≠ [] := by
    intro hnil
    have hmap : ps.map (fun q => q.1) = [] := by simp [hnil]
    have hlayer : layerPathsFrom layerZipperStep layerZipperFinish n ([], L) = [] := by
      simpa [ps, stateLayerPathsFrom_keys] using hmap
    exact live_layerPathsFrom hlive hlayer
  have hsome : (chooseFirstMinState? ps).isSome :=
    chooseFirstMinState?_isSome hpsne
  cases hqf : chooseFirstMinState? ps with
  | none => simp [hqf] at hsome
  | some q =>
      have hqmem : q ∈ ps := chooseFirstMinState?_mem hqf
      have hqfull : q ∈ statePathsFrom layerZipperStep layerZipperFinish n ([], L) := by
        apply mem_statePaths_of_mem_stateLayerPaths
        simpa [ps] using hqmem
      have hff := zipper_statePaths_fullKey (pre := []) hqfull
      have hnet : concatKeys q.1 = netKey (q.2.1 ++ q.2.2) := by
        simpa [netKey, concatKeys] using hff
      have hkf := chooseFirstMinState?_key ps
      rw [hqf] at hkf
      have hkf' : some (concatKeys q.1) =
          keyMin? (ps.map (fun r => concatKeys r.1)) := by
        simpa using hkf
      have hmap : ps.map (fun r => netKey (r.2.1 ++ r.2.2)) =
          ps.map (fun r => concatKeys r.1) := by
        apply List.map_congr_left
        intro r hr
        have hrf : r ∈ statePathsFrom layerZipperStep layerZipperFinish n ([], L) := by
          apply mem_statePaths_of_mem_stateLayerPaths
          simpa [ps] using hr
        have hfk := zipper_statePaths_fullKey (pre := []) hrf
        simpa [netKey, concatKeys] using hfk.symm
      have hminFull : keyMin? (ps.map (fun r => netKey (r.2.1 ++ r.2.2)))
          = some (netKey (q.2.1 ++ q.2.2)) := by
        rw [hmap, ← hkf', hnet]
      have hord : ∀ a ∈ ps, ∀ b ∈ ps,
          KeyLt (netKey (a.2.1 ++ a.2.2)) (netKey (b.2.1 ++ b.2.2)) ↔
          KeyLt (concatKeys ((a.2.1 ++ a.2.2).map layerKey))
            (concatKeys ((b.2.1 ++ b.2.2).map layerKey)) := by
        intro a ha b hb
        have haf : a ∈ statePathsFrom layerZipperStep layerZipperFinish n ([], L) := by
          apply mem_statePaths_of_mem_stateLayerPaths
          simpa [ps] using ha
        have hbf : b ∈ statePathsFrom layerZipperStep layerZipperFinish n ([], L) := by
          apply mem_statePaths_of_mem_stateLayerPaths
          simpa [ps] using hb
        exact zipper_statePaths_netKey_lt_iff_skeleton hshape hU haf hbf
      have hskel := keyMin?_map_eq_of_orderIso ps
        (fun r => netKey (r.2.1 ++ r.2.2))
        (fun r => concatKeys ((r.2.1 ++ r.2.2).map layerKey))
        hord hqmem hminFull
      exact ⟨q, rfl, by simpa [ps] using hskel⟩

end NetZipper
end GaugeSearch
end WSP
end TritFormal

-- @proof-triple positive: layerKey_lengths_map_eq_of_dims
-- @proof-triple negative: zipper_step_ne_nil
-- @proof-triple hardened: netKey_lt_iff_skeleton_lt_of_dims_uniform
