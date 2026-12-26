/-
trit-formal / WSPCanonicalStateSearchLayers.lean

具体层栈的骨架与维度续篇：携带骨架块与 scale 尾块的 `layerFullBranches` /
`layerFinishFull`、`layerDims` 与 `StateDimsEq`、候选层迁移保维度、形状合法时
分支键等长与骨架/尾块一致性、真实层栈的 `layerBranches_keys` 与均匀性。
-/

import TritFormal.WSPCanonicalStateSearchScale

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
/-- 携带骨架块与 scale 尾块的真实分支。子状态同样丢掉已完成的当前层。 -/
def layerFullBranches : List Layer → List ((List Int × List Int) × List Layer)
  | l :: L1 :: post =>
      (List.range (candidateCount l)).map (fun i =>
        ((layerKey (candidateLayer l i), layerTail (candidateLayer l i)),
         candidateNextLayer L1 l i :: post))
  | _ => []

/-- 层表状态的叶子：骨架键与 scale 尾。 -/
def layerFinishFull : List Layer → List Int × List Int
  | [] => ([], [])
  | [l] => (layerKey l, layerTail l)
  | _ :: rest => layerFinishFull rest

/-- 层的维度指纹：`rows × cols`。候选层与列动作只改内容，不改这个指纹。 -/
def layerDims (l : Layer) : Nat × Nat := (l.rows, l.cols)

/-- 两个层栈逐位同维度。 -/
def StateDimsEq (L S : List Layer) : Prop :=
  S.map layerDims = L.map layerDims

theorem StateDimsEq.refl (L : List Layer) : StateDimsEq L L := rfl

theorem StateDimsEq.symm {L S : List Layer} (h : StateDimsEq L S) :
    StateDimsEq S L := Eq.symm h

theorem StateDimsEq.trans {A B C : List Layer}
    (h1 : StateDimsEq A B) (h2 : StateDimsEq B C) : StateDimsEq A C :=
  Eq.trans h2 h1

theorem StateDimsEq.length_eq {L S : List Layer} (h : StateDimsEq L S) :
    S.length = L.length := by
  have := congrArg List.length h
  simpa [StateDimsEq] using this

theorem StateDimsEq.drop {L S : List Layer} (h : StateDimsEq L S) (k : Nat) :
    StateDimsEq (L.drop k) (S.drop k) := by
  unfold StateDimsEq at *
  rw [List.map_drop, List.map_drop, h]

theorem layerDims_unitScale (l : Layer) :
    layerDims (unitScaleLayer l) = layerDims l := rfl

/-- 逐层做 scale 归一不改变层栈的维度指纹。 -/
theorem stateDimsEq_unitScale (L : List Layer) :
    StateDimsEq (L.map unitScaleLayer) L := by
  unfold StateDimsEq
  rw [List.map_map]
  apply List.map_congr_left
  intro l _hl
  rfl

theorem Layer.applyColSwaps_dims (idxs : List Nat) (l : Layer) :
    layerDims (l.applyColSwaps idxs) = layerDims l := by
  induction idxs generalizing l with
  | nil => rfl
  | cons i is ih =>
      rw [Layer.applyColSwaps_cons, ih]
      rfl

theorem Layer.applyColNegs_dims (idxs : List Nat) (l : Layer) :
    layerDims (l.applyColNegs idxs) = layerDims l := by
  induction idxs generalizing l with
  | nil => rfl
  | cons i is ih =>
      rw [Layer.applyColNegs_cons, ih]
      rfl

/-- `layerBranches` 的每个子状态比原状态少一层：完成的当前层被丢掉。 -/
theorem layerBranches_child_length {L : List Layer} {c : List Int × List Layer}
    (hc : c ∈ layerBranches L) : c.2.length + 1 = L.length := by
  cases L with
  | nil => simp [layerBranches] at hc
  | cons l L' =>
      cases L' with
      | nil => simp [layerBranches] at hc
      | cons L1 post =>
          simp only [layerBranches, List.mem_map] at hc
          obtain ⟨i, _hi, rfl⟩ := hc
          simp

/-- `layerBranches` 的每个子状态与“丢掉已完成当前层”的原状态逐位同维度。 -/
theorem layerBranches_child_dims {L : List Layer} {c : List Int × List Layer}
    (hc : c ∈ layerBranches L) : StateDimsEq (L.drop 1) c.2 := by
  cases L with
  | nil => simp [layerBranches] at hc
  | cons l L' =>
      cases L' with
      | nil => simp [layerBranches] at hc
      | cons L1 post =>
          simp only [layerBranches, List.mem_map] at hc
          obtain ⟨i, _hi, rfl⟩ := hc
          change layerDims (candidateNextLayer L1 l i) :: List.map layerDims post =
            layerDims L1 :: List.map layerDims post
          rw [show layerDims (candidateNextLayer L1 l i) = layerDims L1 from by
                unfold candidateNextLayer
                rw [Layer.applyColNegs_dims, Layer.applyColSwaps_dims]]

theorem Layer.applyColSwaps_rows (idxs : List Nat) (l : Layer) :
    (l.applyColSwaps idxs).rows = l.rows := by
  induction idxs generalizing l with
  | nil => rfl
  | cons i is ih =>
      rw [Layer.applyColSwaps_cons, ih]
      rfl

theorem Layer.applyColNegs_rows (idxs : List Nat) (l : Layer) :
    (l.applyColNegs idxs).rows = l.rows := by
  induction idxs generalizing l with
  | nil => rfl
  | cons i is ih =>
      rw [Layer.applyColNegs_cons, ih]
      rfl

theorem Layer.applyColSwaps_s (idxs : List Nat) (l : Layer) :
    (l.applyColSwaps idxs).s = l.s := by
  induction idxs generalizing l with
  | nil => rfl
  | cons i is ih =>
      rw [Layer.applyColSwaps_cons, ih]
      rfl

theorem Layer.applyColNegs_s (idxs : List Nat) (l : Layer) :
    (l.applyColNegs idxs).s = l.s := by
  induction idxs generalizing l with
  | nil => rfl
  | cons i is ih =>
      rw [Layer.applyColNegs_cons, ih]
      rfl

theorem candidateLayer_uniform {l : Layer} {q : Rat} {i : Nat}
    (hi : i < candidateCount l) (h : LayerUniformScale q l) :
    LayerUniformScale q (candidateLayer l i) := by
  unfold LayerUniformScale at *
  rw [candidateLayer]
  simp only [signedLayer]
  rw [h]
  have hpoint : ∀ r : Fin l.rows,
      scaleAt (List.replicate l.rows q)
        ((candidatePerm l.rows i).getD r.val 0) = q := by
    intro r
    have hplt : (candidatePerm l.rows i).getD r.val 0 < l.rows :=
      candidatePerm_lt (by simpa [candidateCount] using hi) r.isLt
    have hplt' : (candidatePerm l.rows i)[r.val]?.getD 0 < l.rows := by
      simpa [List.getD_eq_getElem?_getD] using hplt
    unfold scaleAt
    rw [List.getElem?_replicate]
    simp [hplt']
  calc
    (List.finRange l.rows).map (fun r =>
        scaleAt (List.replicate l.rows q)
          ((candidatePerm l.rows i).getD r.val 0))
        = (List.finRange l.rows).map (Function.const (Fin l.rows) q) := by
          apply List.map_congr_left
          intro r _hr
          exact hpoint r
    _ = List.replicate (List.finRange l.rows).length q := List.map_const
    _ = List.replicate l.rows q := by simp

theorem candidateNextLayer_uniform {L1 : Layer} {q : Rat}
    (h : LayerUniformScale q L1) (l : Layer) (i : Nat) :
    LayerUniformScale q (candidateNextLayer L1 l i) := by
  unfold LayerUniformScale at h ⊢
  unfold candidateNextLayer
  rw [Layer.applyColNegs_s, Layer.applyColSwaps_s,
      Layer.applyColNegs_rows, Layer.applyColSwaps_rows]
  exact h

theorem layerFullBranches_child_uniform {L : List Layer} {q : Rat}
    (h : StateUniformScale q L) {c : (List Int × List Int) × List Layer}
    (hc : c ∈ layerFullBranches L) : StateUniformScale q c.2 := by
  cases L with
  | nil => simp [layerFullBranches] at hc
  | cons l rest =>
      cases rest with
      | nil => simp [layerFullBranches] at hc
      | cons L1 post =>
          simp only [layerFullBranches, List.mem_map] at hc
          obtain ⟨i, _hi, rfl⟩ := hc
          intro x hx
          simp only [List.mem_cons] at hx
          rcases hx with rfl | hx
          · exact candidateNextLayer_uniform (h L1 (by simp)) l i
          · exact h x (by simp [hx])

/-- 同层 scale 全相同时，候选层的尾与候选编号无关。 -/
theorem candidateLayer_tail_eq_of_uniform {l : Layer} {q : Rat}
    (h : LayerUniformScale q l) {i j : Nat}
    (hi : i < candidateCount l) (hj : j < candidateCount l) :
    layerTail (candidateLayer l i) = layerTail (candidateLayer l j) := by
  have hi' := candidateLayer_uniform hi h
  have hj' := candidateLayer_uniform hj h
  unfold layerTail
  rw [hi', hj']
  rw [show (candidateLayer l i).rows = l.rows from rfl,
      show (candidateLayer l j).rows = l.rows from rfl]

/-- 同层 scale 全相同时，层的 scale 尾只由 `rows` 与公共有理数决定。 -/
theorem layerTail_eq_of_uniform_rows {l s : Layer} {q : Rat}
    (hl : LayerUniformScale q l) (hs : LayerUniformScale q s)
    (hr : l.rows = s.rows) :
    layerTail l = layerTail s := by
  unfold layerTail LayerUniformScale at *
  rw [hl, hs, hr]

/-- 层表状态的叶子键：最后一层（输出层）的层键。 -/
def layerFinish : List Layer → List Int
  | [] => []
  | [l] => layerKey l
  | _ :: rest => layerFinish rest

theorem layerFinishFull_fst (L : List Layer) :
    (layerFinishFull L).1 = layerFinish L := by
  induction L with
  | nil => rfl
  | cons l ls ih =>
      cases ls with
      | nil => rfl
      | cons l2 ls2 =>
          simp only [layerFinishFull, layerFinish]
          exact ih

/-- 逐位同维、两边 scale 都均匀时，叶子 scale 尾相同；这是 `fullPathsFrom`
    在零步处的尾相等。 -/
theorem layerFinishFull_snd_eq_of_dims_uniform (L S : List Layer) {q : Rat}
    (hd : StateDimsEq L S) (hL : StateUniformScale q L)
    (hS : StateUniformScale q S) :
    (layerFinishFull L).2 = (layerFinishFull S).2 := by
  induction L generalizing S with
  | nil =>
      cases S with
      | nil => rfl
      | cons s ss =>
          have hlen := StateDimsEq.length_eq hd
          have hlen0 := hlen
          simp only [List.length_cons, List.length_nil] at hlen0
          omega
  | cons l ls ih =>
      cases S with
      | nil =>
          have hlen := StateDimsEq.length_eq hd
          have hlen0 := hlen
          simp only [List.length_cons, List.length_nil] at hlen0
          omega
      | cons s ss =>
          cases ls with
          | nil =>
              cases ss with
              | nil =>
                  simp only [layerFinishFull]
                  have hdhead : layerDims s = layerDims l := by
                    simpa [StateDimsEq] using hd
                  have hr : l.rows = s.rows := by
                    rw [show l.rows = (layerDims l).1 from rfl,
                        show s.rows = (layerDims s).1 from rfl, hdhead]
                  exact layerTail_eq_of_uniform_rows (hL l (by simp))
                    (hS s (by simp)) hr
              | cons s2 ss2 =>
                  have hlen := StateDimsEq.length_eq hd
                  have hlen0 := hlen
                  simp only [List.length_cons, List.length_nil] at hlen0
                  omega
          | cons l2 ls =>
              cases ss with
              | nil =>
                  have hlen := StateDimsEq.length_eq hd
                  have hlen0 := hlen
                  simp only [List.length_cons, List.length_nil] at hlen0
                  omega
              | cons s2 ss2 =>
                  simp only [layerFinishFull]
                  exact ih (s2 :: ss2) (by simpa using StateDimsEq.drop hd 1)
                    (fun x hx => hL x (by simp [hx]))
                    (fun x hx => hS x (by simp [hx]))

theorem mem_layerBranches_of_mem_layerFullBranches {L : List Layer}
    {c : (List Int × List Int) × List Layer}
    (hc : c ∈ layerFullBranches L) : (c.1.1, c.2) ∈ layerBranches L := by
  cases L with
  | nil => simp [layerFullBranches] at hc
  | cons l rest =>
      cases rest with
      | nil => simp [layerFullBranches] at hc
      | cons L1 post =>
          simp only [layerFullBranches, layerBranches, List.mem_map] at hc ⊢
          obtain ⟨i, hi, rfl⟩ := hc
          exact ⟨i, hi, rfl⟩

/-- **逐位尾相等**：两条逐位同维、scale 都均匀的层栈，其固定深度完整路径
    的 scale 尾表逐位相同。 -/
theorem layerFullPaths_tail_eq_of_dims_uniform {n : Nat} {q : Rat} :
    ∀ (L S : List Layer), StateDimsEq L S →
      StateUniformScale q L → StateUniformScale q S →
    ∀ p ∈ fullPathsFrom layerFullBranches layerFinishFull n L,
    ∀ r ∈ fullPathsFrom layerFullBranches layerFinishFull n S,
      p.map (fun b => b.2) = r.map (fun b => b.2) := by
  induction n with
  | zero =>
      intro L S hd hL hS p hp r hr
      simp only [fullPathsFrom, List.mem_singleton] at hp hr
      rw [hp, hr]
      simp only [List.map_cons, List.map_nil]
      rw [layerFinishFull_snd_eq_of_dims_uniform L S hd hL hS]
  | succ n ih =>
      intro L S hd hL hS p hp r hr
      cases L with
      | nil => simp [layerFullBranches, fullPathsFrom] at hp
      | cons l rest =>
          cases rest with
          | nil => simp [layerFullBranches, fullPathsFrom] at hp
          | cons L1 post =>
              cases S with
              | nil =>
                  have hlen := StateDimsEq.length_eq hd
                  have hlen0 := hlen
                  simp only [List.length_cons, List.length_nil] at hlen0
                  omega
              | cons s srest =>
                  cases srest with
                  | nil =>
                      have hlen := StateDimsEq.length_eq hd
                      have hlen0 := hlen
                      simp only [List.length_cons, List.length_nil] at hlen0
                      omega
                  | cons S1 spost =>
                      simp only [fullPathsFrom, List.mem_flatMap, List.mem_map] at hp hr
                      obtain ⟨c, hc, pc, hpc, rfl⟩ := hp
                      obtain ⟨d, hdmem, rc, hrc, rfl⟩ := hr
                      have hcB := mem_layerBranches_of_mem_layerFullBranches hc
                      have hdB := mem_layerBranches_of_mem_layerFullBranches hdmem
                      have hcU := layerFullBranches_child_uniform hL hc
                      have hdU := layerFullBranches_child_uniform hS hdmem
                      have hcd : StateDimsEq c.2 d.2 := by
                        unfold StateDimsEq
                        have hc_eq : c.2.map layerDims =
                            (L1 :: post).map layerDims :=
                          layerBranches_child_dims hcB
                        have hd_eq : d.2.map layerDims =
                            (S1 :: spost).map layerDims :=
                          layerBranches_child_dims hdB
                        have hLS : (S1 :: spost).map layerDims =
                            (L1 :: post).map layerDims := by
                          show StateDimsEq (L1 :: post) (S1 :: spost)
                          exact StateDimsEq.drop hd 1
                        exact hd_eq.trans (hLS.trans hc_eq.symm)
                      have hhead : layerDims l = layerDims s := by
                        have hhead' := congrArg List.head? hd
                        simpa [StateDimsEq] using hhead'.symm
                      have hrows : l.rows = s.rows := by
                        simpa [layerDims] using congrArg Prod.fst hhead
                      have htail : c.1.2 = d.1.2 := by
                        have hc' := hc
                        have hd' := hdmem
                        simp only [layerFullBranches, List.mem_map] at hc' hd'
                        obtain ⟨i, hi, rfl⟩ := hc'
                        obtain ⟨j, hj, rfl⟩ := hd'
                        have hcu := candidateLayer_uniform (List.mem_range.mp hi)
                          (hL l (by simp))
                        have hdu := candidateLayer_uniform (List.mem_range.mp hj)
                          (hS s (by simp))
                        have hcr : (candidateLayer l i).rows =
                            (candidateLayer s j).rows := by
                          rw [show (candidateLayer l i).rows = l.rows from rfl,
                              show (candidateLayer s j).rows = s.rows from rfl,
                              hrows]
                        exact layerTail_eq_of_uniform_rows hcu hdu hcr
                      have hrec := ih c.2 d.2 hcd hcU hdU pc hpc rc hrc
                      simp only [List.map_cons]
                      rw [htail, hrec]

theorem layerFullBranches_skeleton : ∀ L : List Layer,
    (layerFullBranches L).map (fun c => (c.1.1, c.2)) = layerBranches L
  | [] => rfl
  | [_] => rfl
  | _ :: _ :: _ => by simp [layerFullBranches, layerBranches]

theorem mem_pathsFrom_of_mem_fullPathsFrom {n : Nat} {L : List Layer}
    {p : List (List Int × List Int)}
    (hp : p ∈ fullPathsFrom layerFullBranches layerFinishFull n L) :
    p.map (fun b => b.1) ∈ pathsFrom layerBranches layerFinish n L := by
  have h : ∀ (n : Nat) (L : List Layer) (p : List (List Int × List Int)),
      p ∈ fullPathsFrom layerFullBranches layerFinishFull n L →
      p.map (fun b => b.1) ∈ pathsFrom layerBranches layerFinish n L := by
    intro n
    induction n with
    | zero =>
        intro L p hp
        simp only [fullPathsFrom, List.mem_singleton] at hp
        subst p
        simp [pathsFrom, layerFinishFull_fst]
    | succ n ih =>
        intro L p hp
        simp only [fullPathsFrom, List.mem_flatMap, List.mem_map] at hp
        obtain ⟨c, hc, q, hq, rfl⟩ := hp
        rw [mem_pathsFrom_succ]
        exact ⟨(c.1.1, c.2), mem_layerBranches_of_mem_layerFullBranches hc,
          q.map (fun b => b.1), ih c.2 q hq, rfl⟩
  exact h n L p hp

/-- `layerBranches` 的分支键表恰是 `candidateKeys l`。 -/
theorem layerBranches_keys (l L1 : Layer) (post : List Layer) :
    (layerBranches (l :: L1 :: post)).map (fun c => c.1) = candidateKeys l := by
  simp [layerBranches, candidateKeys]

/-- 本层形状合法时，`layerBranches` 的各分支键等长。 -/
theorem layerBranches_uniform_of_shape {l L1 : Layer} {post : List Layer}
    (hw : l.w.length = l.rows) (hb : l.b.length = l.rows)
    (hrow : ∀ row ∈ l.w, row.length = l.cols) :
    ∀ c ∈ layerBranches (l :: L1 :: post),
      ∀ c' ∈ layerBranches (l :: L1 :: post), c.1.length = c'.1.length := by
  intro c hc c' hc'
  have hc_key : c.1 ∈ candidateKeys l := by
    have hmem : c.1 ∈ (layerBranches (l :: L1 :: post)).map (fun x => x.1) :=
      List.mem_map.mpr ⟨c, hc, rfl⟩
    simpa [layerBranches_keys] using hmem
  have hc'_key : c'.1 ∈ candidateKeys l := by
    have hmem : c'.1 ∈ (layerBranches (l :: L1 :: post)).map (fun x => x.1) :=
      List.mem_map.mpr ⟨c', hc', rfl⟩
    simpa [layerBranches_keys] using hmem
  exact (candidateKeys_equal_length l hw hb hrow c.1 hc_key).trans
    (candidateKeys_equal_length l hw hb hrow c'.1 hc'_key).symm

/-- 反例锚点：空层栈的叶子键是空表，不会等于单元素键表。 -/
private theorem layerFinish_nil_ne_singleton :
    layerFinish [] ≠ ([0] : List Int) := by
  simp [layerFinish]

-- @proof-triple positive: layerBranches_keys
-- @proof-triple negative: layerFinish_nil_ne_singleton
-- @proof-triple hardened: layerFullPaths_tail_eq_of_dims_uniform

end StateSearch
end GaugeSearch
end WSP
end TritFormal

