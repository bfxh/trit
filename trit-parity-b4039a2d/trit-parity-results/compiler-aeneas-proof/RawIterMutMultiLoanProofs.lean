import Aeneas
import IterMutAdapterModelProofs

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxHeartbeats 2000000
set_option maxRecDepth 8192

namespace RawIterModel

def nthOpt {α : Type _} (l : List α) (j : Nat) : Option α :=
  match l, j with
  | [], _ => none
  | x :: _, 0 => some x
  | _ :: xs, j + 1 => nthOpt xs j

theorem nthOpt_lt {α : Type _} (l : List α) (j : Nat) (h : j < l.length) :
    nthOpt l j = some (l[j]'h) := by
  induction l generalizing j with
  | nil => simp at h
  | cons a l ih =>
      cases j with
      | zero => rfl
      | succ j =>
          have hj : j < l.length := by simp at h; omega
          exact ih j hj

theorem nthOpt_set_self {α : Type _} (l : List α) (i : Nat) (x : α) (hi : i < l.length) :
    nthOpt (l.set i x) i = some x := by
  induction l generalizing i with
  | nil => simp at hi
  | cons a l ih =>
      cases i with
      | zero => rfl
      | succ i =>
          simp only [List.set, nthOpt]
          apply ih
          simp at hi
          omega

theorem nthOpt_set_ne {α : Type _} (l : List α) (i : Nat) (x : α) (j : Nat) (hij : i ≠ j) :
    nthOpt (l.set i x) j = nthOpt l j := by
  induction l generalizing i j with
  | nil => rfl
  | cons a l ih =>
      cases i with
      | zero =>
          cases j with
          | zero => exact (hij rfl).elim
          | succ j => rfl
      | succ i =>
          cases j with
          | zero => rfl
          | succ j =>
              simp only [List.set, nthOpt]
              exact ih i j (by intro h; exact hij (by omega))

theorem option_eq_none_or_some {α : Type _} (o : Option α) :
    o = none ∨ ∃ a, o = some a := by
  cases o with
  | none => exact Or.inl rfl
  | some a => exact Or.inr ⟨a, rfl⟩

/-- Abstract slice allocation with provenance `allocId` and liveness flag. -/
structure RawSliceMem (T : Type _) where
  allocId : Nat
  live : Bool
  elems : List T

/-- A mutable reference derived from a raw pointer: provenance `allocId` plus element index address. -/
structure RawRef where
  allocId : Nat
  addr : Nat
  deriving Repr

/-- Raw-pointer slice iterator state (`cur` cursor pointer offset, `endAddr` one-past-end pointer offset). -/
structure RawIterMut where
  allocId : Nat
  cur : Nat
  endAddr : Nat
  deriving Repr

/-- Models `core::slice::IterMut::next` cursor advance without ending previously yielded references. -/
def rawNext (it : RawIterMut) : Option (RawRef × RawIterMut) :=
  if it.cur < it.endAddr then
    some ({ allocId := it.allocId, addr := it.cur }, { it with cur := it.cur + 1 })
  else none

def derefRead (mem : RawSliceMem T) (r : RawRef) : Option T :=
  if r.allocId = mem.allocId ∧ mem.live = true then nthOpt mem.elems r.addr else none

def derefWrite (mem : RawSliceMem T) (r : RawRef) (v : T) : Option (RawSliceMem T) :=
  if r.allocId = mem.allocId ∧ mem.live = true ∧ r.addr < mem.elems.length then
    some { mem with elems := mem.elems.set r.addr v }
  else none

def RawIterWf (it : RawIterMut) (mem : RawSliceMem T) : Prop :=
  it.cur ≤ it.endAddr ∧ it.endAddr ≤ mem.elems.length ∧ it.allocId = mem.allocId ∧ mem.live = true

theorem rawNext_none_of_exhausted (it : RawIterMut) (h : it.endAddr ≤ it.cur) :
    rawNext it = none := by
  have hnot : ¬ it.cur < it.endAddr := by omega
  simp [rawNext, hnot]

theorem rawNext_some_spec (it : RawIterMut) (h : it.cur < it.endAddr) :
    rawNext it = some ({ allocId := it.allocId, addr := it.cur }, { it with cur := it.cur + 1 }) := by
  simp [rawNext, h]

theorem rawNext_preserves_wf {it it1 : RawIterMut} {mem : RawSliceMem T} {r : RawRef}
    (hwf : RawIterWf it mem) (h : rawNext it = some (r, it1)) : RawIterWf it1 mem := by
  by_cases hlt : it.cur < it.endAddr
  · rw [rawNext_some_spec it hlt] at h
    have hpair := Option.some.inj h
    have hit1 : it1 = { it with cur := it.cur + 1 } := (Prod.mk.injEq _ _ _ _).mp hpair |>.2.symm
    subst it1
    unfold RawIterWf at hwf ⊢
    simp only at hwf ⊢
    rcases hwf with ⟨h1, h2, h3, h4⟩
    exact ⟨by omega, by omega, h3, h4⟩
  · rw [rawNext_none_of_exhausted it (by omega)] at h
    simp at h

theorem rawNext_none_keeps_it_le (it : RawIterMut) (h : rawNext it = none) : it.endAddr ≤ it.cur := by
  by_cases hlt : it.cur < it.endAddr
  · simp [rawNext, hlt] at h
  · omega

theorem derefWrite_record_fields {mem mem' : RawSliceMem T} {r : RawRef} {v : T}
    (h : derefWrite mem r v = some mem') :
    r.allocId = mem.allocId ∧ mem.live = true ∧ r.addr < mem.elems.length ∧
      mem'.elems = mem.elems.set r.addr v ∧ mem'.allocId = mem.allocId ∧ mem'.live = true := by
  unfold derefWrite at h
  by_cases hc : r.allocId = mem.allocId ∧ mem.live = true ∧ r.addr < mem.elems.length
  · simp only [hc, ↓reduceIte] at h
    have hm := Option.some.inj h
    subst mem'
    dsimp only
    exact ⟨hc.1, hc.2.1, hc.2.2, rfl, rfl, by simp [hc.2.1]⟩
  · simp only [hc, ↓reduceIte] at h
    simp at h

theorem derefWrite_dead_none (mem : RawSliceMem T) (r : RawRef) (v : T) (h : mem.live = false) :
    derefWrite mem r v = none := by
  simp [derefWrite, h]

theorem derefWrite_wrong_alloc_none (mem : RawSliceMem T) (r : RawRef) (v : T)
    (h : r.allocId ≠ mem.allocId) : derefWrite mem r v = none := by
  simp [derefWrite, h]

theorem derefWrite_oob_none (mem : RawSliceMem T) (r : RawRef) (v : T)
    (h : mem.elems.length ≤ r.addr) : derefWrite mem r v = none := by
  have hnot : ¬ r.addr < mem.elems.length := by omega
  simp [derefWrite, hnot]

theorem derefWrite_preserves_other_handle_read {mem mem' : RawSliceMem T} {r1 r2 : RawRef} {v : T}
    (h : derefWrite mem r1 v = some mem')
    (hlen2 : r2.addr < mem.elems.length) (hne : r1.addr ≠ r2.addr)
    (hid2 : r2.allocId = mem.allocId) :
    derefRead mem' r2 = derefRead mem r2 := by
  obtain ⟨hid1, hlive, hlen1, helems, halloc, hlive'⟩ := derefWrite_record_fields h
  simp only [derefRead]
  rw [halloc, hlive', helems, hid2]
  simp only [hlive, hid2, and_self, ↓reduceIte]
  apply nthOpt_set_ne
  exact hne


/-- Collects `n` `rawNext` yields into `acc` (consing each yielded pointer index to front)
without ending any previously yielded reference. -/
def rawIterCollect (n : Nat) (it : RawIterMut) (acc : List Nat) : RawIterMut × List Nat :=
  match n with
  | 0 => (it, acc)
  | k + 1 =>
      if it.cur < it.endAddr then
        rawIterCollect k { it with cur := it.cur + 1 } (it.cur :: acc)
      else (it, acc)

theorem rawIterCollect_succ_step (k : Nat) (it : RawIterMut) (acc : List Nat)
    (h : it.cur < it.endAddr) :
    rawIterCollect (k + 1) it acc = rawIterCollect k { it with cur := it.cur + 1 } (it.cur :: acc) := by
  simp [rawIterCollect, h]

theorem rawIterCollect_spec (n : Nat) (L : Nat) (it : RawIterMut) (acc : List Nat)
    (hcur : it.cur ≤ it.endAddr) (hend : it.endAddr ≤ L)
    (hlt : ∀ a ∈ acc, a < it.cur) (hnd : acc.Nodup) :
    ∃ itN accN, rawIterCollect n it acc = (itN, accN) ∧
      (itN.endAddr = it.endAddr ∧ itN.allocId = it.allocId ∧ it.cur ≤ itN.cur ∧ itN.cur ≤ it.endAddr) ∧
      accN.Nodup ∧ (∀ a ∈ accN, a < it.endAddr ∧ a < L) ∧ (∀ a ∈ accN, a < itN.cur) := by
  induction n generalizing it acc with
  | zero =>
      refine ⟨it, acc, rfl, ⟨rfl, rfl, Nat.le_refl _, hcur⟩, hnd, ?_, ?_⟩
      · intro a ha
        have ha' := hlt a ha
        exact ⟨by omega, by omega⟩
      · exact hlt
  | succ k ih =>
      by_cases hstep : it.cur < it.endAddr
      · let it1 : RawIterMut := { it with cur := it.cur + 1 }
        have hcur1 : it1.cur ≤ it.endAddr := by
          show it.cur + 1 ≤ it.endAddr
          omega
        have hlt1 : ∀ a ∈ (it.cur :: acc), a < it1.cur := by
          intro a ha
          rcases List.mem_cons.mp ha with rfl | hmem
          · show it.cur < it.cur + 1
            omega
          · have := hlt a hmem
            change a < it.cur + 1
            omega
        have hnd1 : (it.cur :: acc).Nodup := by
          apply List.nodup_cons.mpr
          constructor
          · intro hmem
            have := hlt it.cur hmem
            omega
          · exact hnd
        obtain ⟨itN, accN, hrun, hB, hndN, hallEnd, hallCur⟩ :=
          ih it1 (it.cur :: acc) hcur1 hend hlt1 hnd1
        dsimp only [it1] at hB hallEnd
        refine ⟨itN, accN, ?_, ?_, hndN, ?_, ?_⟩
        · rw [rawIterCollect_succ_step k it acc hstep]
          exact hrun
        · exact ⟨hB.1, hB.2.1, by omega, hB.2.2.2⟩
        · intro a ha
          have hh := hallEnd a ha
          omega
        · exact hallCur
      · have heq : it.cur = it.endAddr := by omega
        have hrun : rawIterCollect (k + 1) it acc = (it, acc) := by
          simp [rawIterCollect, hstep]
        refine ⟨it, acc, hrun, ⟨rfl, rfl, Nat.le_refl _, hcur⟩, hnd, ?_, ?_⟩
        · intro a ha
          have ha' := hlt a ha
          omega
        · exact hlt

/-- Fresh multi-loan collection from an empty list of yielded handles:
`n` cursor advances yield pairwise distinct addresses all strictly inside allocation bounds. -/
theorem rawIterCollect_fresh (n : Nat) (it : RawIterMut) (L : Nat)
    (hcur : it.cur ≤ it.endAddr) (hend : it.endAddr ≤ L) :
    ∃ itN addrs, rawIterCollect n it [] = (itN, addrs) ∧
      addrs.Nodup ∧ (∀ a ∈ addrs, a < it.endAddr ∧ a < L) := by
  obtain ⟨itN, addrs, hrun, hB, hnd, hallEnd, _⟩ :=
    rawIterCollect_spec n L it [] hcur hend (by simp) (by simp)
  exact ⟨itN, addrs, hrun, hnd, hallEnd⟩


/-- Apply all `(address, value)` writes from handles to slice memory (pure fold model). -/
def writeAll (mem : RawSliceMem T) (ws : List (Nat × T)) : RawSliceMem T :=
  match ws with
  | [] => mem
  | (a, v) :: rest => writeAll { mem with elems := mem.elems.set a v } rest

theorem derefRead_eq_of_cond (mem : RawSliceMem T) (r : RawRef)
    (hcond : r.allocId = mem.allocId ∧ mem.live = true) :
    derefRead mem r = nthOpt mem.elems r.addr := by
  simp only [derefRead]
  rw [ite_eq_left hcond]

theorem writeAll_length (mem : RawSliceMem T) (ws : List (Nat × T)) :
    (writeAll mem ws).elems.length = mem.elems.length := by
  induction ws generalizing mem with
  | nil => rfl
  | cons p rest ih =>
      rcases p with ⟨a, v⟩
      have h1 := ih (mem := { mem with elems := mem.elems.set a v })
      have h2 : (mem.elems.set a v).length = mem.elems.length := List.length_set
      exact h1.trans h2

theorem writeAll_allocId (mem : RawSliceMem T) (ws : List (Nat × T)) :
    (writeAll mem ws).allocId = mem.allocId := by
  induction ws generalizing mem with
  | nil => rfl
  | cons p rest ih =>
      rcases p with ⟨a, v⟩
      exact ih (mem := { mem with elems := mem.elems.set a v })

theorem writeAll_live (mem : RawSliceMem T) (ws : List (Nat × T)) :
    (writeAll mem ws).live = mem.live := by
  induction ws generalizing mem with
  | nil => rfl
  | cons p rest ih =>
      rcases p with ⟨a, v⟩
      exact ih (mem := { mem with elems := mem.elems.set a v })

theorem writeAll_untouched (mem : RawSliceMem T) (ws : List (Nat × T)) (b : Nat)
    (hb : ∀ p ∈ ws, p.1 ≠ b) :
    nthOpt (writeAll mem ws).elems b = nthOpt mem.elems b := by
  induction ws generalizing mem with
  | nil => rfl
  | cons p rest ih =>
      rcases p with ⟨a, v⟩
      have ha : a ≠ b := hb (a, v) (by simp)
      have hrest : ∀ q ∈ rest, q.1 ≠ b := fun q hq => hb q (List.mem_cons_of_mem _ hq)
      show nthOpt (writeAll { mem with elems := mem.elems.set a v } rest).elems b = nthOpt mem.elems b
      rw [ih (mem := { mem with elems := mem.elems.set a v }) hrest]
      exact nthOpt_set_ne mem.elems a v b ha

theorem writeAll_reads_assigned (mem : RawSliceMem T) (ws : List (Nat × T))
    (hnd : (ws.map Prod.fst).Nodup)
    (hbound : ∀ p ∈ ws, p.1 < mem.elems.length) :
    ∀ p ∈ ws, nthOpt (writeAll mem ws).elems p.1 = some p.2 := by
  induction ws generalizing mem with
  | nil => intro p hp; simp at hp
  | cons q rest ih =>
      rcases q with ⟨a, v⟩
      have hnd1 := List.nodup_cons.mp hnd
      have haNotMem : a ∉ rest.map Prod.fst := hnd1.1
      have hrestNd : (rest.map Prod.fst).Nodup := hnd1.2
      have hlen : (mem.elems.set a v).length = mem.elems.length := List.length_set
      have hrestBound : ∀ p ∈ rest, p.1 < (mem.elems.set a v).length := by
        intro p hp
        rw [hlen]
        exact hbound p (List.mem_cons_of_mem _ hp)
      have haLen : a < mem.elems.length := hbound (a, v) (by simp)
      intro p hp
      rcases List.mem_cons.mp hp with rfl | hmem
      · show nthOpt (writeAll { mem with elems := mem.elems.set a v } rest).elems a = some v
        have hne : ∀ r ∈ rest, r.1 ≠ a := by
          intro r hr heq
          apply haNotMem
          exact List.mem_map.mpr ⟨r, hr, heq⟩
        rw [writeAll_untouched _ rest a hne]
        exact nthOpt_set_self mem.elems a v haLen
      · exact ih (mem := { mem with elems := mem.elems.set a v }) hrestNd hrestBound p hmem

/-- Sequential `derefWrite` through a list of live `&mut` handles and values. -/
def derefWriteSeq (mem : RawSliceMem T) (rs : List (RawRef × T)) : Option (RawSliceMem T) :=
  match rs with
  | [] => some mem
  | (r, v) :: rest =>
      match derefWrite mem r v with
      | none => none
      | some m1 => derefWriteSeq m1 rest

theorem derefWrite_eq_some (mem : RawSliceMem T) (r : RawRef) (v : T)
    (hid : r.allocId = mem.allocId) (hlive : mem.live = true) (hlen : r.addr < mem.elems.length) :
    derefWrite mem r v = some { mem with elems := mem.elems.set r.addr v } := by
  simp [derefWrite, hid, hlive, hlen]

theorem derefWriteSeq_eq_writeAll (mem : RawSliceMem T) (rs : List (RawRef × T))
    (hlive : mem.live = true)
    (hid : ∀ p ∈ rs, p.1.allocId = mem.allocId)
    (hbound : ∀ p ∈ rs, p.1.addr < mem.elems.length) :
    derefWriteSeq mem rs =
      some (writeAll mem (rs.map (fun p => (p.1.addr, p.2)))) := by
  induction rs generalizing mem with
  | nil => rfl
  | cons q rest ih =>
      rcases q with ⟨r, v⟩
      have hr_id : r.allocId = mem.allocId := hid (r, v) (List.mem_cons_self ..)
      have hr_len : r.addr < mem.elems.length := hbound (r, v) (List.mem_cons_self ..)
      have hwrite := derefWrite_eq_some mem r v hr_id hlive hr_len
      have hlen_set : (mem.elems.set r.addr v).length = mem.elems.length := List.length_set
      have hid_rest : ∀ p ∈ rest, p.1.allocId = ({ mem with elems := mem.elems.set r.addr v }).allocId :=
        fun p hp => hid p (List.mem_cons_of_mem _ hp)
      have hlive_rest : ({ mem with elems := mem.elems.set r.addr v }).live = true := hlive
      have hbound_rest : ∀ p ∈ rest, p.1.addr < ({ mem with elems := mem.elems.set r.addr v }).elems.length := by
        intro p hp
        show p.1.addr < (mem.elems.set r.addr v).length
        rw [hlen_set]
        exact hbound p (List.mem_cons_of_mem _ hp)
      have htail := ih (mem := { mem with elems := mem.elems.set r.addr v }) hlive_rest hid_rest hbound_rest
      simp only [derefWriteSeq, hwrite, writeAll, List.map_cons]
      exact htail

/-- Build `(handle, value)` pairs from an address list and a value function `f`. -/
def writePairsOf (allocId : Nat) (addrs : List Nat) (f : Nat → T) : List (RawRef × T) :=
  addrs.map (fun a => ({ allocId := allocId, addr := a }, f a))

/-- End-to-end raw-pointer `IterMut` multi-loan theorem. -/
theorem raw_iter_multi_loan_disjoint_writeback
    (n : Nat) (it : RawIterMut) (mem : RawSliceMem T) (f : Nat → T)
    (hwf : RawIterWf it mem) :
    ∃ (itN : RawIterMut) (addrs : List Nat) (mem' : RawSliceMem T),
      rawIterCollect n it [] = (itN, addrs) ∧
      addrs.Nodup ∧
      derefWriteSeq mem (writePairsOf it.allocId addrs f) = some mem' ∧
      mem'.allocId = mem.allocId ∧ mem'.live = true ∧ mem'.elems.length = mem.elems.length ∧
      (∀ a ∈ addrs, derefRead mem' { allocId := it.allocId, addr := a } = some (f a)) ∧
      (∀ b, b < mem.elems.length → b ∉ addrs →
        derefRead mem' { allocId := it.allocId, addr := b } =
          derefRead mem { allocId := it.allocId, addr := b }) ∧
      (∀ b, it.endAddr ≤ b → b < mem.elems.length →
        derefRead mem' { allocId := it.allocId, addr := b } =
          derefRead mem { allocId := it.allocId, addr := b }) := by
  obtain ⟨hcur, hend, halloc, hlive⟩ := hwf
  obtain ⟨itN, addrs, hrun, hnd, hbound⟩ := rawIterCollect_fresh n it mem.elems.length hcur hend
  let ws := (writePairsOf it.allocId addrs f).map (fun p => (p.1.addr, p.2))
  let mem' := writeAll mem ws
  have hmapfst : ((writePairsOf it.allocId addrs f).map (fun p => p.1.addr)) = addrs := by
    simp [writePairsOf, List.map_map, Function.comp_def]
  have hrs_nd : ((writePairsOf it.allocId addrs f).map (fun p => p.1.addr)).Nodup := by
    rw [hmapfst]; exact hnd
  have hrs_id : ∀ p ∈ writePairsOf it.allocId addrs f, p.1.allocId = mem.allocId := by
    intro p hp
    obtain ⟨a, ha, rfl⟩ := List.mem_map.mp hp
    exact halloc
  have hrs_bound : ∀ p ∈ writePairsOf it.allocId addrs f, p.1.addr < mem.elems.length := by
    intro p hp
    obtain ⟨a, ha, rfl⟩ := List.mem_map.mp hp
    exact (hbound a ha).2
  have hseq : derefWriteSeq mem (writePairsOf it.allocId addrs f) = some mem' := by
    have h0 := derefWriteSeq_eq_writeAll mem _ hlive hrs_id hrs_bound
    exact h0
  have hnd_ws : (ws.map Prod.fst).Nodup := by
    simpa [ws, List.map_map, Function.comp_def] using hrs_nd
  have hbound_ws : ∀ p ∈ ws, p.1 < mem.elems.length := by
    intro p hp
    obtain ⟨q, hq, rfl⟩ := List.mem_map.mp hp
    exact hrs_bound q hq
  have halloc_m : mem'.allocId = mem.allocId := writeAll_allocId mem ws
  have hlive_m : mem'.live = true := (writeAll_live mem ws).trans hlive
  have hskip : ∀ b, b < mem.elems.length → b ∉ addrs →
      derefRead mem' { allocId := it.allocId, addr := b } =
        derefRead mem { allocId := it.allocId, addr := b } := by
    intro b hb_len hb_notin
    have hne : ∀ p ∈ ws, p.1 ≠ b := by
      intro p hp heq
      obtain ⟨q, hq, hqp⟩ := List.mem_map.mp hp
      have hqp' : (q.1.addr, q.2) = p := hqp
      have hqa : q.1.addr = b := by
        rw [← hqp'] at heq
        exact heq
      apply hb_notin
      have hqaddr : q.1.addr ∈ addrs := by
        rw [← hmapfst]
        exact List.mem_map.mpr ⟨q, hq, rfl⟩
      rw [← hqa]
      exact hqaddr
    have hnt : nthOpt mem'.elems b = nthOpt mem.elems b := writeAll_untouched mem ws b hne
    rw [derefRead_eq_of_cond mem' _ ⟨by rw [halloc_m, halloc], hlive_m⟩,
        derefRead_eq_of_cond mem _ ⟨halloc, hlive⟩]
    exact hnt
  refine ⟨itN, addrs, mem', hrun, hnd, hseq, halloc_m, hlive_m, writeAll_length mem ws, ?_, hskip, ?_⟩
  · intro a ha
    have hr_mem : ({ allocId := it.allocId, addr := a }, f a) ∈ writePairsOf it.allocId addrs f :=
      List.mem_map.mpr ⟨a, ha, rfl⟩
    have hr_pair_mem : (a, f a) ∈ ws :=
      List.mem_map.mpr ⟨({ allocId := it.allocId, addr := a }, f a), hr_mem, rfl⟩
    have hrd := writeAll_reads_assigned mem ws hnd_ws hbound_ws (a, f a) hr_pair_mem
    rw [derefRead_eq_of_cond mem' _ ⟨by rw [halloc_m, halloc], hlive_m⟩]
    exact hrd
  · intro b hb_end hb_len
    apply hskip b hb_len
    intro hmem
    have := hbound b hmem
    omega


/-! ## Bridge: raw-pointer `IterMut` sequential writeback vs Aeneas `enumerate(IterMut)` model

Aeneas's `core.slice.iter.IterMut` model yields an owned value `T` plus a deferred writeback
closure `back`, whereas real Rust `IterMut::next` yields `&'a mut T` with slice lifetime `'a`.
Here we prove that under the sequential write-before-next discipline (each yielded element is
written through its raw handle before the next cursor advance, the pattern used by `not`-style
adapters), our raw-pointer model and Aeneas's `enumerateIterMutNext`/`enumerateIterMutBack`
model produce identical post-loop slices and cursors for all `n`. -/

namespace AeneasBridge

open Aeneas Aeneas.Std Result

abbrev AenEnum (T : Type _) := core.iter.adapters.enumerate.Enumerate (core.slice.iter.IterMut T)

structure RawAeneasRel (rit : RawIterMut) (mem : RawSliceMem T) (ae : AenEnum T) : Prop where
  cur_eq : rit.cur = ae.iter.i
  end_eq : rit.endAddr = ae.iter.slice.val.length
  elems_eq : mem.elems = ae.iter.slice.val
  alloc_eq : rit.allocId = mem.allocId
  live_eq : mem.live = true
  cur_le : rit.cur ≤ rit.endAddr

theorem aenBack_some_fields (idx : Nat) (e : AenEnum T) (i : Usize) (y : T) :
    (IterMutModelProof.enumerateIterMutBack idx e (some (i, y))).iter.i = e.iter.i ∧
    (IterMutModelProof.enumerateIterMutBack idx e (some (i, y))).iter.slice.val =
      e.iter.slice.val.set idx y ∧
    (IterMutModelProof.enumerateIterMutBack idx e (some (i, y))).count = e.count := by
  refine ⟨rfl, IterMutModelProof.enumerateIterMutBack_some_val idx e i y, ?_⟩
  rfl

def rawBodyOnce (upd : T → T) (mem : RawSliceMem T) (rit : RawIterMut) :
    Option (RawSliceMem T × RawIterMut) :=
  match rawNext rit with
  | none => some (mem, rit)
  | some (r, rit1) =>
      match derefRead mem r with
      | none => none
      | some x =>
          match derefWrite mem r (upd x) with
          | none => none
          | some mem1 => some (mem1, rit1)

def aeneasBodyOnceR (upd : T → T) (ae : AenEnum T) : Result (AenEnum T) := do
  let (opt, it1, back) ← IterMutModelProof.enumerateIterMutNext ae
  match opt with
  | some p => ok (back it1 (some (ae.count, upd p.2)))
  | none => ok it1

def rawLoopState (upd : T → T) (n : Nat) (mem : RawSliceMem T) (rit : RawIterMut) :
    Option (RawSliceMem T × RawIterMut) :=
  match n with
  | 0 => some (mem, rit)
  | k + 1 =>
      match rawBodyOnce upd mem rit with
      | none => none
      | some (m1, i1) => rawLoopState upd k m1 i1

def aeneasLoopStateR (upd : T → T) (n : Nat) (ae : AenEnum T) : Result (AenEnum T) :=
  match n with
  | 0 => ok ae
  | k + 1 => do
      let a1 ← aeneasBodyOnceR upd ae
      aeneasLoopStateR upd k a1

theorem bodyOnce_sim (upd : T → T) (rit : RawIterMut) (mem : RawSliceMem T) (ae : AenEnum T)
    (hrel : RawAeneasRel rit mem ae)
    (hb : ae.count.val + 1 < 2 ^ UScalarTy.Usize.numBits) :
    ∃ (mem1 : RawSliceMem T) (rit1 : RawIterMut) (ae1 : AenEnum T),
      rawBodyOnce upd mem rit = some (mem1, rit1) ∧
      aeneasBodyOnceR upd ae = ok ae1 ∧
      RawAeneasRel rit1 mem1 ae1 ∧
      (ae.iter.i < ae.iter.slice.val.length → ae1.count.val = ae.count.val + 1) ∧
      (¬ ae.iter.i < ae.iter.slice.val.length → ae1.count.val = ae.count.val) := by
  obtain ⟨hcur, hend, hel, halloc, hlive, hcle⟩ := hrel
  by_cases hlt : rit.cur < rit.endAddr
  · have hmemlen : rit.cur < mem.elems.length := by
      rw [hel]
      omega
    have hlt_ae : ae.iter.i < ae.iter.slice.val.length := by omega
    have hrawNext : rawNext rit =
        some ({ allocId := rit.allocId, addr := rit.cur }, { rit with cur := rit.cur + 1 }) :=
      rawNext_some_spec rit hlt
    obtain ⟨x, hx⟩ : ∃ x, nthOpt mem.elems rit.cur = some x :=
      ⟨mem.elems[rit.cur]'hmemlen, nthOpt_lt _ _ hmemlen⟩
    have hread : derefRead mem { allocId := rit.allocId, addr := rit.cur } = some x := by
      simp [derefRead, halloc, hlive, hx]
    have hwrite : derefWrite mem { allocId := rit.allocId, addr := rit.cur } (upd x) =
        some { mem with elems := mem.elems.set rit.cur (upd x) } := by
      simp [derefWrite, halloc, hlive, hmemlen]
    have hraw_eq : rawBodyOnce upd mem rit =
        some ({ mem with elems := mem.elems.set rit.cur (upd x) }, { rit with cur := rit.cur + 1 }) := by
      simp [rawBodyOnce, hrawNext, hread, hwrite]
    have hb' : ae.count.val + (1#usize).val < 2 ^ UScalarTy.Usize.numBits := by
      simpa using hb
    obtain ⟨it1, back, hnext, hi1, hsl1, hc1, hback⟩ :=
      IterMutModelProof.enumerateIterMutNext_lt_spec ae hlt_ae hb'
    have hx' : nthOpt ae.iter.slice.val ae.iter.i = some x := by
      rw [← hel, ← hcur]
      exact hx
    have hx'' : some (ae.iter.slice.val[ae.iter.i]'hlt_ae) = some x :=
      (nthOpt_lt ae.iter.slice.val ae.iter.i hlt_ae).symm.trans hx'
    have hval : ae.iter.slice.val[ae.iter.i]'hlt_ae = x := Option.some.inj hx''
    have hae_eq : aeneasBodyOnceR upd ae =
        ok (back it1 (some (ae.count, upd x))) := by
      simp only [aeneasBodyOnceR, hnext, Std.bind_ok]
      rw [hval]
      rfl
    have hback_eq : back it1 (some (ae.count, upd x)) =
        IterMutModelProof.enumerateIterMutBack ae.iter.i it1 (some (ae.count, upd x)) :=
      hback it1 (some (ae.count, upd x))
    obtain ⟨hb_i, hb_val, hb_cnt⟩ := aenBack_some_fields ae.iter.i it1 ae.count (upd x)
    rw [← hback_eq] at hb_i hb_val hb_cnt
    have hrel1 : RawAeneasRel { rit with cur := rit.cur + 1 }
        { mem with elems := mem.elems.set rit.cur (upd x) }
        (back it1 (some (ae.count, upd x))) := by
      constructor
      · show rit.cur + 1 = (back it1 (some (ae.count, upd x))).iter.i
        rw [hb_i, hi1]
        omega
      · show rit.endAddr = (back it1 (some (ae.count, upd x))).iter.slice.val.length
        rw [hb_val, hsl1, List.length_set]
        exact hend
      · show mem.elems.set rit.cur (upd x) = (back it1 (some (ae.count, upd x))).iter.slice.val
        rw [hb_val, hsl1, hel, hcur]
      · exact halloc
      · exact hlive
      · show rit.cur + 1 ≤ rit.endAddr
        omega
    have hc_lt' : ae.iter.i < ae.iter.slice.val.length →
        (back it1 (some (ae.count, upd x))).count.val = ae.count.val + 1 := by
      intro _
      rw [hb_cnt, hc1]
    have hc_ge' : ¬ ae.iter.i < ae.iter.slice.val.length →
        (back it1 (some (ae.count, upd x))).count.val = ae.count.val := by
      intro hnot
      exact absurd hlt_ae hnot
    exact ⟨{ mem with elems := mem.elems.set rit.cur (upd x) },
      { rit with cur := rit.cur + 1 },
      back it1 (some (ae.count, upd x)), hraw_eq, hae_eq, hrel1, hc_lt', hc_ge'⟩
  · have hge : rit.endAddr ≤ rit.cur := by omega
    have hge_ae : ae.iter.slice.val.length ≤ ae.iter.i := by omega
    have hrawNone : rawNext rit = none := rawNext_none_of_exhausted rit hge
    have hraw_eq : rawBodyOnce upd mem rit = some (mem, rit) := by
      simp [rawBodyOnce, hrawNone]
    have hnext := IterMutModelProof.enumerateIterMutNext_ge_none ae hge_ae
    have hae_eq : aeneasBodyOnceR upd ae = ok ae := by
      simp only [aeneasBodyOnceR, hnext, Std.bind_ok]
      rfl
    have hc_lt' : ae.iter.i < ae.iter.slice.val.length → ae.count.val = ae.count.val + 1 := by
      intro h
      exfalso
      omega
    have hc_ge' : ¬ ae.iter.i < ae.iter.slice.val.length → ae.count.val = ae.count.val := by
      intro _
      rfl
    exact ⟨mem, rit, ae, hraw_eq, hae_eq, ⟨hcur, hend, hel, halloc, hlive, hcle⟩, hc_lt', hc_ge'⟩

theorem loop_sim (upd : T → T) (n : Nat) (mem : RawSliceMem T) (rit : RawIterMut) (ae : AenEnum T)
    (hrel : RawAeneasRel rit mem ae)
    (hbound : ae.count.val + n < 2 ^ UScalarTy.Usize.numBits) :
    ∃ (memN : RawSliceMem T) (ritN : RawIterMut) (aeN : AenEnum T),
      rawLoopState upd n mem rit = some (memN, ritN) ∧
      aeneasLoopStateR upd n ae = ok aeN ∧
      RawAeneasRel ritN memN aeN := by
  induction n generalizing mem rit ae with
  | zero => exact ⟨mem, rit, ae, rfl, rfl, hrel⟩
  | succ k ih =>
      have hb1 : ae.count.val + 1 < 2 ^ UScalarTy.Usize.numBits := by omega
      obtain ⟨mem1, rit1, ae1, hraw1, hae1, hrel1, hc_lt, hc_ge⟩ := bodyOnce_sim upd rit mem ae hrel hb1
      have hbound1 : ae1.count.val + k < 2 ^ UScalarTy.Usize.numBits := by
        by_cases hlt : ae.iter.i < ae.iter.slice.val.length
        · have hc := hc_lt hlt
          omega
        · have hc := hc_ge hlt
          omega
      obtain ⟨memN, ritN, aeN, hrawN, haeN, hrelN⟩ := ih mem1 rit1 ae1 hrel1 hbound1
      refine ⟨memN, ritN, aeN, ?_, ?_, hrelN⟩
      · show (match rawBodyOnce upd mem rit with
              | none => none
              | some (m1, i1) => rawLoopState upd k m1 i1) = _
        rw [hraw1]
        exact hrawN
      · simp only [aeneasLoopStateR, hae1, Std.bind_ok]
        exact haeN

/-- Main adapter equivalence theorem: under the sequential write-before-next discipline,
raw-pointer `rawNext`/`derefRead`/`derefWrite` iteration with per-element update `upd` produces
the exact same post-loop element list and cursor index as Aeneas's `enumerate(IterMut)` model
(`enumerateIterMutNext` + `enumerateIterMutBack`), for all `n`, all `upd`, all slices, provided
`enumerate.count` does not overflow `usize` (`ae.count.val + n < 2^numBits`). -/
theorem raw_loop_eq_aeneas_enumerate_iterMut
    (upd : T → T) (n : Nat) (mem : RawSliceMem T) (rit : RawIterMut) (ae : AenEnum T)
    (hrel : RawAeneasRel rit mem ae)
    (hbound : ae.count.val + n < 2 ^ UScalarTy.Usize.numBits) :
    ∃ (memN : RawSliceMem T) (ritN : RawIterMut) (aeN : AenEnum T),
      rawLoopState upd n mem rit = some (memN, ritN) ∧
      aeneasLoopStateR upd n ae = ok aeN ∧
      memN.elems = aeN.iter.slice.val ∧ ritN.cur = aeN.iter.i := by
  obtain ⟨memN, ritN, aeN, hrawN, haeN, hrelN⟩ := loop_sim upd n mem rit ae hrel hbound
  exact ⟨memN, ritN, aeN, hrawN, haeN, hrelN.elems_eq, hrelN.cur_eq⟩

/-- Instantiation to bitwise `not` on 64-bit plane words (`upd w = ~~~w`). -/
theorem raw_not_loop_eq_aeneas_not_iterMut
    (n : Nat) (mem : RawSliceMem (BitVec 64)) (rit : RawIterMut) (ae : AenEnum (BitVec 64))
    (hrel : RawAeneasRel rit mem ae)
    (hbound : ae.count.val + n < 2 ^ UScalarTy.Usize.numBits) :
    ∃ (memN : RawSliceMem (BitVec 64)) (ritN : RawIterMut) (aeN : AenEnum (BitVec 64)),
      rawLoopState (fun w : BitVec 64 => ~~~w) n mem rit = some (memN, ritN) ∧
      aeneasLoopStateR (fun w : BitVec 64 => ~~~w) n ae = ok aeN ∧
      memN.elems = aeN.iter.slice.val ∧ ritN.cur = aeN.iter.i :=
  raw_loop_eq_aeneas_enumerate_iterMut (fun w : BitVec 64 => ~~~w) n mem rit ae hrel hbound

end AeneasBridge

end RawIterModel
