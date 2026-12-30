import ResearchVecMemoryProbe
import ExtractBulkShared
import ExtractBulkQueryConcrete

namespace ResearchVecRelation

open Aeneas Aeneas.Std Result
open ExtractBulkShared

def aeneasWords (av : alloc.vec.Vec Std.U64) : List Word :=
  av.val.map (fun x => x.bv)

def Repr (h : Heap) (v : Vec) (av : alloc.vec.Vec Std.U64) : Prop :=
  v.Wf h ∧ v.len = av.val.length ∧ av.val.length ≤ v.cap ∧
    v.view h = aeneasWords av

theorem repr_deref (h : Heap) (v : Vec) (av : alloc.vec.Vec Std.U64)
    (hr : Repr h v av) :
    (alloc.vec.Vec.deref av).val.map (fun x : Std.U64 => x.bv) = v.view h := by
  rcases hr with ⟨_, _, _, hview⟩
  rw [hview]
  simp [aeneasWords, alloc.vec.Vec.deref]

theorem repr_index (h : Heap) (v : Vec) (av : alloc.vec.Vec Std.U64)
    (hr : Repr h v av) (i : Usize) (hi : i.val < av.val.length) :
    ∃ x : Std.U64,
      alloc.vec.Vec.index (core.slice.index.SliceIndexUsizeSlice Std.U64) av i = ok x ∧
      x.bv = (v.view h).getD i.val 0 := by
  rcases hr with ⟨hwf, hlen, hcap, hview⟩
  have hltv : i.val < v.len := by omega
  refine ⟨av.val[i.val], ?_, ?_⟩
  · exact vec_index_ok av i hi
  · rw [hview]
    simp [aeneasWords, List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi]

theorem repr_push_within_cap (h : Heap) (v : Vec) (av : alloc.vec.Vec Std.U64)
    (hr : Repr h v av) (hroom : v.len < v.cap) (hbound : av.val.length < Usize.max)
    (x : Std.U64) :
    ∃ av1 : alloc.vec.Vec Std.U64,
      alloc.vec.Vec.push av x = ok av1 ∧
      Repr (h.writeCell v.addr v.len x.bv) { v with len := v.len + 1 } av1 := by
  rcases hr with ⟨hwf, hlen, hcap, hview⟩
  obtain ⟨av1, hpush, hval1⟩ := vec_push_ok av x hbound
  refine ⟨av1, hpush, ?_⟩
  obtain ⟨hpwf, hpview⟩ := Vec.push_within_cap hwf hroom x.bv
  refine ⟨hpwf, ?_, ?_, ?_⟩
  · rw [hval1, List.length_append, hlen]
    simp
  · rw [hval1, List.length_append, hlen]
    simp
    omega
  · rw [hpview, hview]
    simp [aeneasWords, hval1, List.map_append]

theorem repr_growth_alloc (h : Heap) (v : Vec) (av : alloc.vec.Vec Std.U64)
    (hr : Repr h v av) (fresh : Nat) (_hfresh : h fresh = none)
    (hbound : av.val.length < Usize.max) (x : Std.U64) :
    ∃ av1 : alloc.vec.Vec Std.U64,
      alloc.vec.Vec.push av x = ok av1 ∧
      Repr (Heap.alloc h fresh (aeneasWords av ++ [x.bv]))
        { addr := fresh, len := v.len + 1, cap := v.len + 1 } av1 := by
  rcases hr with ⟨hwf, hlen, hcap, hview⟩
  obtain ⟨av1, hpush, hval1⟩ := vec_push_ok av x hbound
  refine ⟨av1, hpush, ?_⟩
  have hcells_len : (aeneasWords av ++ [x.bv]).length = v.len + 1 := by
    simp [aeneasWords, hlen]
  refine ⟨?_, ?_, ?_, ?_⟩
  · refine ⟨aeneasWords av ++ [x.bv], ?_, ?_, ?_⟩
    · simp [Heap.alloc]
    · simp [hcells_len]
    · simp [hcells_len]
  · rw [hval1, List.length_append, hlen]
    simp
  · rw [hval1, List.length_append, hlen]
    simp
  · simp only [Vec.view, Heap.alloc, ↓reduceIte]
    rw [List.take_of_length_le (by omega)]
    simp [aeneasWords, hval1, List.map_append]

def SliceRepr (h : Heap) (v : Vec) (s : Slice Std.U64) : Prop :=
  s.val.map (fun x => x.bv) = v.view h

theorem repr_slice (h : Heap) (v : Vec) (av : alloc.vec.Vec Std.U64)
    (hr : Repr h v av) :
    SliceRepr h v (alloc.vec.Vec.deref av) := by
  rcases hr with ⟨_, _, _, hview⟩
  unfold SliceRepr
  rw [hview]
  simp [aeneasWords, alloc.vec.Vec.deref]

theorem repr_index_mut (h : Heap) (v : Vec) (av : alloc.vec.Vec Std.U64)
    (hr : Repr h v av) (i : Usize) (hi : i.val < av.val.length) :
    ∃ (x : Std.U64) (back : Std.U64 → alloc.vec.Vec Std.U64),
      alloc.vec.Vec.index_mut (core.slice.index.SliceIndexUsizeSlice Std.U64) av i = ok (x, back) ∧
      x.bv = (v.view h).getD i.val 0 ∧
      ∀ y : Std.U64,
        Repr (h.writeCell v.addr i.val y.bv) v (back y) := by
  rcases hr with ⟨hwf, hlen, hcap, hview⟩
  obtain ⟨x, back, hindex, hx, hback⟩ := vec_index_mut_eq av i hi
  refine ⟨x, back, hindex, ?_, ?_⟩
  · rw [hx, hview]
    simp [aeneasWords, List.getD_eq_getElem?_getD, List.getElem?_eq_getElem hi]
  · intro y
    have hwf0 := hwf
    rcases hwf with ⟨cells, hget, hle_cells, hcap_cells⟩
    have hcap_i : i.val < v.cap := by omega
    have hwf' : v.Wf (h.writeCell v.addr i.val y.bv) :=
      Vec.writeCell_wf hwf0 i.val hcap_i y.bv
    refine ⟨hwf', ?_, ?_, ?_⟩
    · rw [hback y, List.length_set, ← hlen]
    · rw [hback y, List.length_set]
      exact hcap
    · have hview_new : v.view (h.writeCell v.addr i.val y.bv) =
          (cells.set i.val y.bv).take v.len := by
        simp [Vec.view, Heap.writeCell, hget]
      have hview_old : v.view h = cells.take v.len := by
        simp [Vec.view, hget]
      rw [hview_new, List.take_set, ← hview_old, hview]
      simp [aeneasWords, hback y, List.map_set]

theorem repr_truncate (h : Heap) (v : Vec) (av : alloc.vec.Vec Std.U64)
    (hr : Repr h v av) (n : Usize) :
    ∃ av1 : alloc.vec.Vec Std.U64,
      extract_bulk_query.alloc.vec.Vec.truncate alloc.alloc.Global av n = ok av1 ∧
      Repr h { v with len := min n.val v.len } av1 := by
  rcases hr with ⟨hwf, hlen, hcap, hview⟩
  obtain ⟨av1, htr, hval1⟩ :
      ∃ av1 : alloc.vec.Vec Std.U64,
        extract_bulk_query.alloc.vec.Vec.truncate alloc.alloc.Global av n = ok av1 ∧
        av1.val = av.val.take n.val := by
    unfold extract_bulk_query.alloc.vec.Vec.truncate extract_bulk_query.vecTruncate
    refine ⟨alloc.vec.Vec.from (av.val.take n.val) _, rfl, ?_⟩
    exact alloc.vec.Vec.from_val _ _
  refine ⟨av1, htr, ?_⟩
  have hwf' : ({ v with len := min n.val v.len } : Vec).Wf h :=
    Vec.truncate_wf hwf n.val
  have hview' : ({ v with len := min n.val v.len } : Vec).view h =
      (v.view h).take n.val :=
    Vec.truncate_view hwf n.val
  refine ⟨hwf', ?_, ?_, ?_⟩
  · rw [hval1, List.length_take, hlen]
  · rw [hval1, List.length_take]
    exact le_trans (Nat.min_le_right _ _) hcap
  · rw [hview', hview]
    simp [aeneasWords, hval1, List.map_take]

theorem getLast_bv_eq_getD (l : List Std.U64) (hne : l ≠ []) :
    (l.getLast hne).bv = (l.map (fun z : Std.U64 => z.bv)).getD (l.length - 1) 0 := by
  have hmap_len : (l.map (fun z : Std.U64 => z.bv)).length = l.length := List.length_map ..
  have hmap_last : (l.map (fun z : Std.U64 => z.bv)).getLast? = some (l.getLast hne).bv := by
    rw [List.getLast?_map, List.getLast?_eq_some_getLast hne]
    rfl
  rw [List.getD_eq_getElem?_getD]
  have hidx : (l.map (fun z : Std.U64 => z.bv))[l.length - 1]? =
      (l.map (fun z : Std.U64 => z.bv)).getLast? := by
    rw [List.getLast?_eq_getElem?, hmap_len]
  rw [hidx, hmap_last]
  rfl

theorem repr_last_mut (h : Heap) (v : Vec) (s : Slice Std.U64)
    (hr : SliceRepr h v s) (hwf : v.Wf h) :
    ∃ (x : Option Std.U64) (back : Option Std.U64 → Slice Std.U64),
      extract_bulk_query.core.slice.Slice.last_mut s = ok (x, back) ∧
      (match x with
       | none => v.len = 0 ∧ back none = s
       | some last =>
           v.len > 0 ∧
           last.bv = (v.view h).getD (v.len - 1) 0 ∧
           back none = s ∧
           ∀ y : Std.U64,
             SliceRepr (h.writeCell v.addr (v.len - 1) y.bv) v (back (some y))) := by
  have hviewlen : (v.view h).length = v.len := Vec.view_length hwf
  have hslice_len : s.val.length = v.len := by
    have h := congrArg List.length hr
    simpa [hviewlen] using h
  unfold extract_bulk_query.core.slice.Slice.last_mut extract_bulk_query.sliceLastMut
  split
  · rename_i hs
    have hview_nil : v.view h = [] := by
      rw [← hr, hs]
      simp
    have hvlen0 : v.len = 0 := by
      have h := hviewlen
      rw [hview_nil] at h
      simpa using h.symm
    refine ⟨none, fun _ => s, rfl, ?_⟩
    exact ⟨hvlen0, rfl⟩
  · rename_i x xs heq
    have hs : s.val = x :: xs := heq
    let l : List Std.U64 := x :: xs
    let last : Std.U64 := l.getLast (by simp [l])
    let back : Option Std.U64 → Slice Std.U64 := fun opt =>
      match opt with
      | none => s
      | some y =>
        Slice.from (l.set (l.length - 1) y) (by
          have hsl : l.length = s.val.length := by
            simp [l, hs]
          rw [List.length_set, hsl]
          exact s.property)
    refine ⟨some last, back, ?_, ?_⟩
    · simp only [l, last, back]
      apply congrArg ok
      apply Prod.ext
      · rfl
      · funext opt
        cases opt with
        | none => rfl
        | some y =>
            apply Slice.ext
            simp [Slice.from_val]
    have hmap : l.map (fun z : Std.U64 => z.bv) = v.view h := by
      have h := hr
      unfold SliceRepr at h
      rw [← h, hs]
    have hlen_l : l.length = v.len := by
      rw [← hslice_len]
      simp [l, hs]
    have hvpos : v.len > 0 := by
      rw [← hlen_l]
      simp [l]
    refine ⟨hvpos, ?_, rfl, ?_⟩
    · have hlast := getLast_bv_eq_getD l (by simp [l])
      rw [show last.bv = (l.getLast (by simp [l])).bv from rfl, hlast, hmap, hlen_l]
    · intro y
      unfold SliceRepr
      have hback : (back (some y)).val = l.set (l.length - 1) y := by
        simp [back, Slice.from_val]
      have hview_new : v.view (h.writeCell v.addr (l.length - 1) y.bv) =
          (v.view h).set (l.length - 1) y.bv := by
        rcases hwf with ⟨cells, hget, hle, hcap⟩
        simp only [Vec.view, Heap.writeCell, hget, ↓reduceIte]
        rw [List.take_set]
      rw [hback, List.map_set, hmap, ← hlen_l, hview_new]

theorem repr_deref_mut (h : Heap) (v : Vec) (av : alloc.vec.Vec Std.U64)
    (hr : Repr h v av) :
    let p := alloc.vec.Vec.deref_mut av
    SliceRepr h v p.1 ∧
      ∀ s' : Slice Std.U64, SliceRepr h v s' → Repr h v (p.2 s') := by
  rcases hr with ⟨hwf, hlen, hcap, hview⟩
  dsimp only [alloc.vec.Vec.deref_mut]
  constructor
  · show SliceRepr h v av.slice
    unfold SliceRepr
    rw [hview]
    rfl
  · intro s' hs'
    unfold SliceRepr at hs'
    have hlen' : s'.val.length = v.len := by
      have h := congrArg List.length hs'
      simpa [Vec.view_length hwf] using h
    have hvcap : v.len ≤ v.cap := by
      rw [hlen]
      exact hcap
    refine ⟨hwf, ?_, ?_, ?_⟩
    · exact hlen'.symm
    · simpa [alloc.vec.Vec.val, hlen'] using hvcap
    · unfold aeneasWords
      exact hs'.symm

end ResearchVecRelation
