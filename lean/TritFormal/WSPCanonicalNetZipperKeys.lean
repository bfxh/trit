/-
trit-formal / WSPCanonicalNetZipperKeys.lean

`WSPCanonicalNetZipper` 的键序与维数续篇：在 zipper 路径模型上证明过滤/全候选
first-min 选中状态一致，并把整网键序在均匀 scale 下降到骨架键序，最后接到
过滤搜索的最小键。
-/

import TritFormal.WSPCanonicalNetZipper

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
open TritFormal.WSP.GaugeIndex
open TritFormal.WSP.GaugePrefilter
open TritFormal.WSP.GaugeScan
open TritFormal.WSP.GaugeChoice
open TritFormal.WSP.CanonicalKey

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


/-- 反例锚点：空网的键列表不等于单元素键列表。 -/
theorem zipper_keys_nil_ne_singleton :
    (netKey [] : List Int) ≠ [0] := by
  simp [netKey, concatKeys]

-- @proof-triple positive: layerKey_lengths_map_eq_of_dims
-- @proof-triple negative: zipper_keys_nil_ne_singleton
-- @proof-triple hardened: netKey_lt_iff_skeleton_lt_of_dims_uniform

end NetZipper
end GaugeSearch
end WSP
end TritFormal
