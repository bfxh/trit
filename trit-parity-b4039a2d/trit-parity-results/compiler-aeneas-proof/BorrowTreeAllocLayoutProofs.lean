import Aeneas

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.dupNamespace false
set_option maxHeartbeats 1000000
set_option maxRecDepth 4096

namespace BorrowAllocProof

inductive BPerm where
  | active
  | frozen
  | reserved
  | disabled
  deriving DecidableEq, BEq, Repr

def permIsDisabled (p : BPerm) : Bool :=
  match p with
  | .disabled => true
  | _ => false

def canWritePerm (p : BPerm) (cell : Bool) : Bool :=
  match p with
  | .disabled => false
  | .frozen => cell
  | .active => true
  | .reserved => true

def targetWritePerm (p : BPerm) : BPerm :=
  match p with
  | .frozen => .frozen
  | _ => .active

def sanitizePerm (p : BPerm) (cell : Bool) : BPerm :=
  match p with
  | .frozen => if cell then .frozen else .disabled
  | .reserved => .disabled
  | other => other

structure BEntry where
  tag : Nat
  parent : Option Nat
  perm : BPerm
  cell : Bool
  deriving Repr, BEq, DecidableEq

abbrev BTree := List BEntry

def tagsOf (l : BTree) : List Nat := l.map (fun e => e.tag)

def findTag (tag : Nat) (l : BTree) : Option BEntry :=
  match l with
  | [] => none
  | e :: es => if e.tag = tag then some e else findTag tag es

def listAllP {α : Type _} (p : α → Bool) (l : List α) : Bool :=
  match l with
  | [] => true
  | x :: xs => p x && listAllP p xs

def upTags (fuel : Nat) (cur : Nat) (l : BTree) : List Nat :=
  match fuel with
  | 0 => []
  | f + 1 =>
      match findTag cur l with
      | none => []
      | some e =>
          match e.parent with
          | none => [cur]
          | some p => cur :: upTags f p l

def pathOK (l : BTree) (pathTags : List Nat) : Bool :=
  listAllP (fun e => !permIsDisabled e.perm) (l.filter (fun e => e.tag ∈ pathTags))

def accessCondOK (isWrite : Bool) (target : Nat) (l : BTree) (te : BEntry) : Bool :=
  pathOK l (upTags (l.length + 1) target l) &&
    (if isWrite = true then canWritePerm te.perm te.cell else true)

def updEntry (isWrite : Bool) (target : Nat) (pathTags : List Nat) (e : BEntry) : BEntry :=
  if e.tag = target then
    { e with perm := (if isWrite = true then targetWritePerm e.perm else e.perm) }
  else if e.tag ∈ pathTags then e
  else if isWrite = true then { e with perm := sanitizePerm e.perm e.cell } else e

def access (isWrite : Bool) (target : Nat) (l : BTree) : Option BTree :=
  match findTag target l with
  | none => none
  | some te =>
      if accessCondOK isWrite target l te = true then
        some (l.map (updEntry isWrite target (upTags (l.length + 1) target l)))
      else none

def retag (parentTag : Nat) (newTag : Nat) (perm : BPerm) (cell : Bool) (l : BTree) : Option BTree :=
  if newTag ∈ tagsOf l then none
  else
    match findTag parentTag l with
    | none => none
    | some _ =>
        some ({ tag := newTag, parent := some parentTag, perm := perm, cell := cell } :: l)

def BTagsNodup (l : BTree) : Prop := (tagsOf l).Nodup

def BParentsValid (l : BTree) : Prop :=
  ∀ e, e ∈ l → ∀ p, e.parent = some p → p ∈ tagsOf l

def BTreeWf (l : BTree) : Prop := BTagsNodup l ∧ BParentsValid l

theorem listAllP_eq_true_iff {α : Type _} (p : α → Bool) (l : List α) :
    listAllP p l = true ↔ ∀ x, x ∈ l → p x = true := by
  induction l with
  | nil => simp [listAllP]
  | cons a l ih =>
      simp only [listAllP, Bool.and_eq_true, List.mem_cons]
      rw [ih]
      constructor
      · rintro ⟨ha, hl⟩ x hx
        rcases hx with rfl | hx
        · exact ha
        · exact hl x hx
      · intro h
        exact ⟨h a (Or.inl rfl), fun x hx => h x (Or.inr hx)⟩

theorem listAllP_eq_false_of_mem {α : Type _} (p : α → Bool) (l : List α) (x : α)
    (hx : x ∈ l) (hpx : p x = false) : listAllP p l = false := by
  induction l with
  | nil => simp at hx
  | cons a l ih =>
      rcases List.mem_cons.mp hx with rfl | h
      · simp [listAllP, hpx]
      · have hl := ih h
        simp [listAllP, hl]

theorem mem_list_filter_iff {α : Type _} (p : α → Bool) (l : List α) (a : α) :
    a ∈ l.filter p ↔ a ∈ l ∧ p a = true := by
  induction l with
  | nil => simp
  | cons x xs ih =>
      by_cases hx : p x = true
      · simp only [List.filter, hx, List.mem_cons, ih]
        by_cases hax : a = x <;> simp_all
      · have hxf : p x = false := by cases h : p x <;> simp_all
        simp only [List.filter, hxf, List.mem_cons, ih]
        by_cases hax : a = x
        · subst hax
          simp [hx] at *
        · simp [hax]

theorem findTag_mem {tag : Nat} {l : BTree} {e : BEntry}
    (h : findTag tag l = some e) : e ∈ l ∧ e.tag = tag := by
  induction l with
  | nil => simp [findTag] at h
  | cons a l ih =>
      by_cases ha : a.tag = tag
      · simp [findTag, ha] at h
        subst h
        exact ⟨by simp, ha⟩
      · simp only [findTag, ha] at h
        obtain ⟨hmem, htag⟩ := ih h
        exact ⟨List.mem_cons_of_mem _ hmem, htag⟩

theorem findTag_none_of_tag_not_mem {tag : Nat} {l : BTree}
    (h : tag ∉ tagsOf l) : findTag tag l = none := by
  induction l with
  | nil => rfl
  | cons a l ih =>
      have hnot : a.tag ≠ tag ∧ tag ∉ tagsOf l := by
        simp only [tagsOf, List.map_cons, List.mem_cons] at h
        tauto
      simp [findTag, hnot.1, ih hnot.2]

theorem findTag_of_mem_nodup {tag : Nat} {l : BTree} {e : BEntry}
    (hn : BTagsNodup l) (he : e ∈ l) (htag : e.tag = tag) :
    findTag tag l = some e := by
  induction l with
  | nil => simp at he
  | cons a l ih =>
      have hn' : (a.tag :: tagsOf l).Nodup := by
        simpa [BTagsNodup, tagsOf] using hn
      have hnd : a.tag ∉ tagsOf l := (List.nodup_cons.mp hn').1
      have htl : (tagsOf l).Nodup := (List.nodup_cons.mp hn').2
      rcases List.mem_cons.mp he with heq | htail
      · subst heq
        simp [findTag, htag]
      · have ha : a.tag ≠ tag := by
          intro ha
          apply hnd
          have hmem : tag ∈ tagsOf l := List.mem_map.mpr ⟨e, htail, htag⟩
          rw [ha]
          exact hmem
        simp only [findTag, ha]
        apply ih (show BTagsNodup l from htl) htail

theorem tag_mem_pathTags_self {target : Nat} {l : BTree} {te : BEntry}
    (hft : findTag target l = some te) (f : Nat) :
    target ∈ upTags (f + 1) target l := by
  cases epar : te.parent with
  | none => simp [upTags, hft, epar]
  | some p => simp [upTags, hft, epar]

theorem updEntry_tag (isWrite : Bool) (target : Nat) (pathTags : List Nat) (e : BEntry) :
    (updEntry isWrite target pathTags e).tag = e.tag := by
  unfold updEntry
  split_ifs <;> rfl

theorem updEntry_parent (isWrite : Bool) (target : Nat) (pathTags : List Nat) (e : BEntry) :
    (updEntry isWrite target pathTags e).parent = e.parent := by
  unfold updEntry
  split_ifs <;> rfl

theorem updEntry_cell (isWrite : Bool) (target : Nat) (pathTags : List Nat) (e : BEntry) :
    (updEntry isWrite target pathTags e).cell = e.cell := by
  unfold updEntry
  split_ifs <;> rfl

theorem tagsOf_map_upd (isWrite : Bool) (target : Nat) (pathTags : List Nat) (l : BTree) :
    tagsOf (l.map (updEntry isWrite target pathTags)) = tagsOf l := by
  simp only [tagsOf, List.map_map]
  apply List.map_congr_left
  intro e he
  exact updEntry_tag isWrite target pathTags e

theorem findTag_map_upd (tag : Nat) (isWrite : Bool) (target : Nat) (pathTags : List Nat) (l : BTree) :
    findTag tag (l.map (updEntry isWrite target pathTags)) =
      (findTag tag l).map (fun e => updEntry isWrite target pathTags e) := by
  induction l with
  | nil => rfl
  | cons a l ih =>
      by_cases ha : a.tag = tag
      · simp [findTag, ha, updEntry_tag]
      · simp only [List.map_cons, findTag, updEntry_tag, ha]
        exact ih

theorem access_eq_none_of_find_none (isWrite : Bool) (target : Nat) (l : BTree)
    (h : findTag target l = none) : access isWrite target l = none := by
  simp [access, h]

theorem access_some_eq_map {isWrite : Bool} {target : Nat} {l l' : BTree}
    (h : access isWrite target l = some l') :
    l' = l.map (updEntry isWrite target (upTags (l.length + 1) target l)) := by
  unfold access at h
  cases hft : findTag target l with
  | none =>
      simp only [hft] at h
      simp at h
  | some te =>
      simp only [hft] at h
      by_cases hc : accessCondOK isWrite target l te = true
      · simp only [hc, ↓reduceIte] at h
        exact (Option.some.inj h).symm
      · simp only [hc, ↓reduceIte] at h
        simp at h

theorem access_of_find_some_cond_true (isWrite : Bool) (target : Nat) (l : BTree) (te : BEntry)
    (hft : findTag target l = some te) (hc : accessCondOK isWrite target l te = true) :
    access isWrite target l =
      some (l.map (updEntry isWrite target (upTags (l.length + 1) target l))) := by
  simp [access, hft, hc]

theorem tagsOf_access_eq {isWrite : Bool} {target : Nat} {l l' : BTree}
    (h : access isWrite target l = some l') : tagsOf l' = tagsOf l := by
  rw [access_some_eq_map h]
  exact tagsOf_map_upd isWrite target (upTags (l.length + 1) target l) l

theorem BTreeWf_of_map_upd (l : BTree) (isWrite : Bool) (target : Nat) (pathTags : List Nat)
    (hwf : BTreeWf l) :
    BTreeWf (l.map (updEntry isWrite target pathTags)) := by
  obtain ⟨hn, hpv⟩ := hwf
  constructor
  · show (tagsOf (l.map (updEntry isWrite target pathTags))).Nodup
    rw [tagsOf_map_upd]
    exact hn
  · intro e' he' p hp
    obtain ⟨e, he, rfl⟩ := List.mem_map.mp he'
    rw [updEntry_parent] at hp
    have hpmem : p ∈ tagsOf l := hpv e he p hp
    have htags_eq : tagsOf (l.map (updEntry isWrite target pathTags)) = tagsOf l :=
      tagsOf_map_upd isWrite target pathTags l
    rw [htags_eq]
    exact hpmem

theorem BTreeWf_access {isWrite : Bool} {target : Nat} {l l' : BTree}
    (hwf : BTreeWf l) (h : access isWrite target l = some l') : BTreeWf l' := by
  rw [access_some_eq_map h]
  exact BTreeWf_of_map_upd l isWrite target _ hwf

theorem pathOK_eq_false_of_disabled_entry {l : BTree} {pathTags : List Nat} {e : BEntry}
    (he : e ∈ l) (ht : e.tag ∈ pathTags) (hp : permIsDisabled e.perm = true) :
    pathOK l pathTags = false := by
  have hmemf : e ∈ l.filter (fun e => e.tag ∈ pathTags) := by
    exact (mem_list_filter_iff _ _ _).mpr ⟨he, by simp [ht]⟩
  have hall : listAllP (fun e => !permIsDisabled e.perm)
      (l.filter (fun e => e.tag ∈ pathTags)) = false := by
    apply listAllP_eq_false_of_mem _ _ e hmemf
    simp [hp]
  exact hall

theorem pathOK_true_of_all (l : BTree) (pathTags : List Nat)
    (h : ∀ e, e ∈ l → e.tag ∈ pathTags → permIsDisabled e.perm = false) :
    pathOK l pathTags = true := by
  apply (listAllP_eq_true_iff _ _).mpr
  intro e hef
  obtain ⟨hel, htag⟩ := (mem_list_filter_iff _ _ _).mp hef
  have ht : e.tag ∈ pathTags := by simpa using htag
  simp [h e hel ht]

theorem access_disabled_on_path_rejected {isWrite : Bool} {target d : Nat} {l : BTree}
    {te de : BEntry} (hft : findTag target l = some te) (hfd : findTag d l = some de)
    (hde : de.perm = .disabled)
    (hdpath : d ∈ upTags (l.length + 1) target l) :
    access isWrite target l = none := by
  obtain ⟨hmeml, hdtag⟩ := findTag_mem hfd
  have htagpath : de.tag ∈ upTags (l.length + 1) target l := by
    rw [hdtag]
    exact hdpath
  have hpfalse : permIsDisabled de.perm = true := by simp [hde, permIsDisabled]
  have hpathf : pathOK l (upTags (l.length + 1) target l) = false :=
    pathOK_eq_false_of_disabled_entry hmeml htagpath hpfalse
  have hc : accessCondOK isWrite target l te = false := by
    simp [accessCondOK, hpathf]
  simp [access, hft, hc]

theorem access_disabled_target_rejected {isWrite : Bool} {target : Nat} {l : BTree}
    {te : BEntry} (hft : findTag target l = some te) (hde : te.perm = .disabled) :
    access isWrite target l = none := by
  have htmem : target ∈ upTags (l.length + 1) target l := tag_mem_pathTags_self hft l.length
  exact access_disabled_on_path_rejected (isWrite := isWrite) hft hft hde htmem

theorem access_write_frozen_non_cell_target_rejected {target : Nat} {l : BTree} {te : BEntry}
    (hft : findTag target l = some te) (hp : te.perm = .frozen) (hc : te.cell = false) :
    access true target l = none := by
  have hcond : accessCondOK true target l te = false := by
    simp [accessCondOK, canWritePerm, hp, hc]
  simp [access, hft, hcond]

theorem access_ancestor_entry_unchanged {isWrite : Bool} {target tag : Nat} {l l' : BTree}
    {e : BEntry} (htag_ne : tag ≠ target)
    (ht_in_path : tag ∈ upTags (l.length + 1) target l)
    (hfe : findTag tag l = some e) (hacc : access isWrite target l = some l') :
    findTag tag l' = some e := by
  rw [access_some_eq_map hacc, findTag_map_upd, hfe]
  simp only [Option.map_some]
  have h1 : e.tag ≠ target := by
    have := (findTag_mem hfe).2
    rw [this]
    exact htag_ne
  have h2 : e.tag ∈ upTags (l.length + 1) target l := by
    have := (findTag_mem hfe).2
    rw [this]
    exact ht_in_path
  simp [updEntry, h1, h2]

theorem access_offpath_findTag {isWrite : Bool} {target tag : Nat} {l l' : BTree}
    {e : BEntry} (htag_ne : tag ≠ target)
    (ht_not_in_path : tag ∉ upTags (l.length + 1) target l)
    (hfe : findTag tag l = some e) (hacc : access isWrite target l = some l') :
    findTag tag l' = some (updEntry isWrite target (upTags (l.length + 1) target l) e) := by
  rw [access_some_eq_map hacc, findTag_map_upd, hfe]
  rfl

theorem targetWritePerm_ne_disabled (p : BPerm) : targetWritePerm p ≠ .disabled := by
  cases p <;> decide

theorem access_offpath_active_write_survives {target tag : Nat} {l l' : BTree} {e : BEntry}
    (htag_ne : tag ≠ target)
    (ht_not_in_path : tag ∉ upTags (l.length + 1) target l)
    (hfe : findTag tag l = some e) (hep : e.perm = .active)
    (hacc : access true target l = some l') :
    ∃ e', findTag tag l' = some e' ∧ e'.perm = .active ∧ e'.tag = tag := by
  have h := access_offpath_findTag (isWrite := true) htag_ne ht_not_in_path hfe hacc
  have hetag : e.tag = tag := (findTag_mem hfe).2
  have hupd : updEntry true target (upTags (l.length + 1) target l) e =
      { e with perm := .active } := by
    simp [updEntry, hetag, htag_ne, ht_not_in_path, hep, sanitizePerm]
  rw [hupd] at h
  exact ⟨_, h, rfl, hetag⟩

theorem access_offpath_frozen_non_cell_write_disabled {target tag : Nat} {l l' : BTree} {e : BEntry}
    (htag_ne : tag ≠ target)
    (ht_not_in_path : tag ∉ upTags (l.length + 1) target l)
    (hfe : findTag tag l = some e) (hep : e.perm = .frozen) (hec : e.cell = false)
    (hacc : access true target l = some l') :
    (∃ pe, findTag tag l' = some pe ∧ pe.perm = .disabled) ∧ access false tag l' = none := by
  have h := access_offpath_findTag (isWrite := true) htag_ne ht_not_in_path hfe hacc
  have hetag : e.tag = tag := (findTag_mem hfe).2
  have hupd : updEntry true target (upTags (l.length + 1) target l) e =
      { e with perm := .disabled } := by
    simp [updEntry, hetag, htag_ne, ht_not_in_path, hep, hec, sanitizePerm]
  rw [hupd] at h
  refine ⟨⟨_, h, rfl⟩, ?_⟩
  apply access_disabled_target_rejected h
  rfl

theorem access_offpath_frozen_cell_write_stays_frozen {target tag : Nat} {l l' : BTree} {e : BEntry}
    (htag_ne : tag ≠ target)
    (ht_not_in_path : tag ∉ upTags (l.length + 1) target l)
    (hfe : findTag tag l = some e) (hep : e.perm = .frozen) (hec : e.cell = true)
    (hacc : access true target l = some l') :
    ∃ pe, findTag tag l' = some pe ∧ pe.perm = .frozen := by
  have h := access_offpath_findTag (isWrite := true) htag_ne ht_not_in_path hfe hacc
  have hetag : e.tag = tag := (findTag_mem hfe).2
  have hupd : updEntry true target (upTags (l.length + 1) target l) e =
      { e with perm := .frozen } := by
    simp [updEntry, hetag, htag_ne, ht_not_in_path, hep, hec, sanitizePerm]
  rw [hupd] at h
  exact ⟨_, h, rfl⟩

theorem access_target_write_perm_spec {target : Nat} {l l' : BTree} {te : BEntry}
    (hft : findTag target l = some te) (hacc : access true target l = some l') :
    ∃ pe, findTag target l' = some pe ∧
      pe.perm = targetWritePerm te.perm ∧ pe.perm ≠ .disabled := by
  rw [access_some_eq_map hacc, findTag_map_upd, hft]
  simp only [Option.map_some]
  have htag : te.tag = target := (findTag_mem hft).2
  have hupd : updEntry true target (upTags (l.length + 1) target l) te =
      { te with perm := targetWritePerm te.perm } := by
    simp [updEntry, htag]
  rw [hupd]
  exact ⟨{ te with perm := targetWritePerm te.perm }, rfl, rfl, targetWritePerm_ne_disabled te.perm⟩

theorem retag_eq_none_of_dup {parentTag newTag : Nat} {perm : BPerm} {cell : Bool} {l : BTree}
    (hdup : newTag ∈ tagsOf l) : retag parentTag newTag perm cell l = none := by
  simp [retag, hdup]

theorem retag_eq_none_of_parent_missing {parentTag newTag : Nat} {perm : BPerm} {cell : Bool} {l : BTree}
    (hnd : newTag ∉ tagsOf l) (hp : findTag parentTag l = none) :
    retag parentTag newTag perm cell l = none := by
  simp [retag, hnd, hp]

theorem retag_eq_some_of_ok {parentTag newTag : Nat} {perm : BPerm} {cell : Bool} {l : BTree}
    {pe : BEntry} (hnd : newTag ∉ tagsOf l) (hp : findTag parentTag l = some pe) :
    retag parentTag newTag perm cell l =
      some ({ tag := newTag, parent := some parentTag, perm := perm, cell := cell } :: l) := by
  simp [retag, hnd, hp]

theorem retag_preserves_BTreeWf {parentTag newTag : Nat} {perm : BPerm} {cell : Bool} {l l' : BTree}
    {pe : BEntry} (hwf : BTreeWf l) (hnd : newTag ∉ tagsOf l) (hp : findTag parentTag l = some pe)
    (hres : retag parentTag newTag perm cell l = some l') : BTreeWf l' := by
  have heq : l' = { tag := newTag, parent := some parentTag, perm := perm, cell := cell } :: l :=
    Option.some.inj (hres.symm.trans (retag_eq_some_of_ok hnd hp))
  subst heq
  obtain ⟨hn, hpv⟩ := hwf
  have hp_tag : parentTag ∈ tagsOf l := by
    obtain ⟨hemem, het⟩ := findTag_mem hp
    exact List.mem_map.mpr ⟨pe, hemem, het⟩
  constructor
  · show (newTag :: tagsOf l).Nodup
    exact List.nodup_cons.mpr ⟨hnd, hn⟩
  · intro e' he' p hp'
    rcases List.mem_cons.mp he' with rfl | hmem
    · have hp_eq : parentTag = p := Option.some.inj hp'
      rw [← hp_eq]
      exact List.mem_cons_of_mem _ hp_tag
    · exact List.mem_cons_of_mem _ (hpv e' hmem p hp')

theorem retag_findTag_new {parentTag newTag : Nat} {perm : BPerm} {cell : Bool} (l : BTree) :
    findTag newTag ({ tag := newTag, parent := some parentTag, perm := perm, cell := cell } :: l) =
      some { tag := newTag, parent := some parentTag, perm := perm, cell := cell } := by
  simp [findTag]

theorem retag_findTag_other {parentTag newTag tag : Nat} {perm : BPerm} {cell : Bool}
    (hne : tag ≠ newTag) (l : BTree) :
    findTag tag ({ tag := newTag, parent := some parentTag, perm := perm, cell := cell } :: l) =
      findTag tag l := by
  have hne' : newTag ≠ tag := Ne.symm hne
  simp [findTag, hne']

def permOfTagB (tag : Nat) (l : BTree) (dflt : BPerm) : BPerm :=
  match findTag tag l with
  | none => dflt
  | some e => e.perm

/-! ### Kernel-checked executable scenario checks (each stated as `Bool` computation = true) -/

-- Disjoint active sibling branches coexist across writes and reads (tree-shaped, non-LIFO).
def checkDisjointActiveSiblings : Bool :=
  let root : BTree :=
    [ { tag := 1, parent := none, perm := .active, cell := false },
      { tag := 2, parent := some 1, perm := .active, cell := false },
      { tag := 3, parent := some 1, perm := .active, cell := false } ]
  match access true 2 root with
  | none => false
  | some t1 =>
    match access true 3 t1 with
    | none => false
    | some t2 =>
      match access false 2 t2 with
      | none => false
      | some _ =>
          permOfTagB 2 t2 .disabled == .active &&
          permOfTagB 3 t2 .disabled == .active &&
          tagsOf t2 == tagsOf root

theorem scen_disjoint_active_siblings_coexist : checkDisjointActiveSiblings = true := by decide

-- Shared frozen sibling is disabled by sibling write and can neither read nor write afterwards.
def checkSharedSiblingDisabled : Bool :=
  let root : BTree :=
    [ { tag := 1, parent := none, perm := .active, cell := false },
      { tag := 2, parent := some 1, perm := .active, cell := false },
      { tag := 3, parent := some 1, perm := .frozen, cell := false } ]
  match access true 2 root with
  | none => false
  | some t1 =>
      permOfTagB 3 t1 .active == .disabled &&
      (access false 3 t1 == none) &&
      (access true 3 t1 == none)

theorem scen_shared_sibling_disabled_after_sibling_write : checkSharedSiblingDisabled = true := by
  decide

-- Parent remains accessible after child write (reactivation without popping child),
-- and child remains accessible after parent write; frozen sibling is disabled by parent write.
def checkParentReactivation : Bool :=
  let root : BTree :=
    [ { tag := 1, parent := none, perm := .active, cell := false },
      { tag := 2, parent := some 1, perm := .active, cell := false },
      { tag := 4, parent := some 1, perm := .frozen, cell := false } ]
  match access true 2 root with
  | none => false
  | some t1 =>
    match access true 1 t1 with
    | none => false
    | some t2 =>
      match access true 2 t2 with
      | none => false
      | some _ =>
          permOfTagB 2 t2 .disabled == .active &&
          permOfTagB 1 t2 .disabled == .active &&
          (access false 4 t2 == none)

theorem scen_parent_child_alternating_reactivation : checkParentReactivation = true := by decide

-- Two-phase borrow: reserved tag does not block sibling shared read during reservation;
-- writing through reserved tag activates it to active and disables conflicting frozen sibling.
def checkTwoPhaseBorrow : Bool :=
  let root : BTree :=
    [ { tag := 1, parent := none, perm := .active, cell := false },
      { tag := 2, parent := some 1, perm := .reserved, cell := false },
      { tag := 3, parent := some 1, perm := .frozen, cell := false } ]
  let readDuringReserved := (access false 3 root != none)
  match access true 2 root with
  | none => false
  | some t1 =>
      readDuringReserved &&
      permOfTagB 2 t1 .disabled == .active &&
      (access false 3 t1 == none)

theorem scen_two_phase_borrow : checkTwoPhaseBorrow = true := by decide

-- UnsafeCell interior mutability behavior on borrow tree.
def checkUnsafeCellInteriorMut : Bool :=
  let root : BTree :=
    [ { tag := 1, parent := none, perm := .active, cell := false },
      { tag := 2, parent := some 1, perm := .frozen, cell := true },
      { tag := 3, parent := some 1, perm := .frozen, cell := false },
      { tag := 4, parent := some 1, perm := .active, cell := false } ]
  let ucRepeat : Bool :=
    match access true 2 root with
    | none => false
    | some t1 =>
      match access true 2 t1 with
      | none => false
      | some t2 => permOfTagB 2 t2 .disabled == .frozen
  let plainSharedRejected := (access true 3 root == none) && (access false 3 root != none)
  let siblingWriteRespect : Bool :=
    match access true 4 root with
    | none => false
    | some t1 =>
        permOfTagB 2 t1 .disabled == .frozen &&
        (access true 2 t1 != none) &&
        (permOfTagB 3 t1 .active == .disabled)
  ucRepeat && plainSharedRejected && siblingWriteRespect

theorem scen_unsafe_cell_interior_mutability : checkUnsafeCellInteriorMut = true := by decide

-- General + executable retag two-phase insertion scenario (no closed Decidable Exists needed)
theorem scen_retag_two_phase_insertion :
    ∃ l',
      retag 1 2 .reserved false
          [ { tag := 1, parent := none, perm := .active, cell := false } ] = some l' ∧
      BTreeWf l' ∧
      findTag 2 l' = some { tag := 2, parent := some 1, perm := .reserved, cell := false } := by
  let base : BTree := [ { tag := 1, parent := none, perm := .active, cell := false } ]
  have hpe : findTag 1 base = some { tag := 1, parent := none, perm := .active, cell := false } := by
    simp [findTag, base]
  have hnd : (2 : Nat) ∉ tagsOf base := by simp [tagsOf, base]
  have hbase_wf : BTreeWf base := by
    constructor
    · show ([1] : List Nat).Nodup
      decide
    · intro e he p hp
      simp [base] at he
      subst he
      simp at hp
  have hres := retag_eq_some_of_ok (perm := .reserved) (cell := false) hnd hpe
  refine ⟨_, hres, ?_, ?_⟩
  · exact retag_preserves_BTreeWf hbase_wf hnd hpe hres
  · exact retag_findTag_new _


/-! ## Part B: Sized allocator with provenance (`allocId`), bounds and byte store -/

def alignUp (x : Nat) (a : Nat) : Nat := ((x + a - 1) / a) * a

theorem alignUp_eq_mul (x : Nat) (a : Nat) : alignUp x a = a * ((x + a - 1) / a) := by
  unfold alignUp
  exact Nat.mul_comm _ _

theorem alignUp_mod (x : Nat) (a : Nat) : alignUp x a % a = 0 := by
  unfold alignUp
  exact Nat.mul_mod_left _ _

theorem alignUp_bounds (ha : 0 < a) (x : Nat) : x ≤ alignUp x a ∧ alignUp x a < x + a := by
  have hdiv := Nat.div_add_mod (x + a - 1) a
  have hmod := Nat.mod_lt (x + a - 1) ha
  rw [← alignUp_eq_mul] at hdiv
  omega

theorem alignUp_ge (ha : 0 < a) (x : Nat) : x ≤ alignUp x a := (alignUp_bounds ha x).1

structure MBlock where
  id : Nat
  base : Nat
  size : Nat
  align : Nat
  live : Bool
  bytes : List Nat
  deriving Repr, BEq, DecidableEq

structure MState where
  blocks : List MBlock
  nextId : Nat
  nextBase : Nat
  deriving Repr

structure Ptr where
  allocId : Nat
  offset : Nat
  deriving Repr

def findBlockById (id : Nat) (bs : List MBlock) : Option MBlock :=
  match bs with
  | [] => none
  | b :: rest => if b.id = id then some b else findBlockById id rest

def findLiveBlock (id : Nat) (bs : List MBlock) : Option MBlock :=
  match bs with
  | [] => none
  | b :: rest => if b.id = id ∧ b.live = true then some b else findLiveBlock id rest

def pairwiseDisjointRanges (bs : List MBlock) : Prop :=
  List.Pairwise (fun b1 b2 => b1.id ≠ b2.id → b1.base + b1.size ≤ b2.base ∨ b2.base + b2.size ≤ b1.base) bs

def blockIds (m : MState) : List Nat := m.blocks.map (fun b => b.id)

def WfM (m : MState) : Prop :=
  (blockIds m).Nodup ∧
  (∀ b, b ∈ m.blocks → b.id < m.nextId) ∧
  (∀ b, b ∈ m.blocks → 0 < b.align ∧ b.base % b.align = 0) ∧
  (∀ b, b ∈ m.blocks → b.bytes.length = b.size) ∧
  (∀ b, b ∈ m.blocks → b.base + b.size ≤ m.nextBase) ∧
  pairwiseDisjointRanges m.blocks

theorem pairwise_map_rel {α β : Type _} (R : β → β → Prop) (S : α → α → Prop)
    (f : α → β) (l : List α)
    (hmap : ∀ a, a ∈ l → ∀ b, b ∈ l → S a b → R (f a) (f b))
    (h : List.Pairwise S l) :
    List.Pairwise R (l.map f) := by
  induction l with
  | nil => simp
  | cons x xs ih =>
      rw [List.map_cons, List.pairwise_cons]
      obtain ⟨hxs, hrest⟩ := List.pairwise_cons.mp h
      constructor
      · intro b hb
        obtain ⟨a, ha, rfl⟩ := List.mem_map.mp hb
        exact hmap x (by simp) a (List.mem_cons_of_mem _ ha) (hxs a ha)
      · apply ih
        · intro a ha b hb hab
          exact hmap a (List.mem_cons_of_mem _ ha) b (List.mem_cons_of_mem _ hb) hab
        · exact hrest

theorem findLiveBlock_mem {id : Nat} {bs : List MBlock} {b : MBlock}
    (h : findLiveBlock id bs = some b) : b ∈ bs ∧ b.id = id ∧ b.live = true := by
  induction bs with
  | nil => simp [findLiveBlock] at h
  | cons x rest ih =>
      by_cases hx : x.id = id ∧ x.live = true
      · simp [findLiveBlock, hx] at h
        subst h
        exact ⟨by simp, hx⟩
      · simp [findLiveBlock, hx] at h
        obtain ⟨hmem, hid, hl⟩ := ih h
        exact ⟨List.mem_cons_of_mem _ hmem, hid, hl⟩

theorem findBlockById_mem {id : Nat} {bs : List MBlock} {b : MBlock}
    (h : findBlockById id bs = some b) : b ∈ bs ∧ b.id = id := by
  induction bs with
  | nil => simp [findBlockById] at h
  | cons x rest ih =>
      by_cases hx : x.id = id
      · simp [findBlockById, hx] at h
        subst h
        exact ⟨by simp, hx⟩
      · simp [findBlockById, hx] at h
        obtain ⟨hmem, hid⟩ := ih h
        exact ⟨List.mem_cons_of_mem _ hmem, hid⟩

theorem eq_of_id_eq_of_nodup {bs : List MBlock} {x y : MBlock}
    (hn : (bs.map (fun b => b.id)).Nodup) (hx : x ∈ bs) (hy : y ∈ bs)
    (hid : x.id = y.id) : x = y := by
  induction bs with
  | nil => simp at hx
  | cons a rest ih =>
      have hn' : (a.id :: rest.map (fun b => b.id)).Nodup := by simpa using hn
      have hnd : a.id ∉ rest.map (fun b => b.id) := (List.nodup_cons.mp hn').1
      have htl : (rest.map (fun b => b.id)).Nodup := (List.nodup_cons.mp hn').2
      rcases List.mem_cons.mp hx with hxa | hxr <;> rcases List.mem_cons.mp hy with hya | hyr
      · exact hxa.trans hya.symm
      · exfalso
        apply hnd
        have hyx : y.id = x.id := hid.symm
        rw [hxa] at hyx
        exact List.mem_map.mpr ⟨y, hyr, by simpa using hyx⟩
      · exfalso
        apply hnd
        rw [hya] at hid
        exact List.mem_map.mpr ⟨x, hxr, by simpa using hid⟩
      · exact ih htl hxr hyr

theorem findBlockById_of_mem_nodup {id : Nat} {bs : List MBlock} {b : MBlock}
    (hn : (bs.map (fun x => x.id)).Nodup) (hb : b ∈ bs) (hid : b.id = id) :
    findBlockById id bs = some b := by
  induction bs with
  | nil => simp at hb
  | cons a rest ih =>
      have hn' : (a.id :: rest.map (fun x => x.id)).Nodup := by simpa using hn
      have hnd : a.id ∉ rest.map (fun x => x.id) := (List.nodup_cons.mp hn').1
      have htl : (rest.map (fun x => x.id)).Nodup := (List.nodup_cons.mp hn').2
      rcases List.mem_cons.mp hb with heq | htail
      · have hax : a.id = id := by
          rw [← heq]
          exact hid
        simp only [findBlockById, hax, ↓reduceIte]
        exact congrArg some heq.symm
      · have ha : a.id ≠ id := by
          intro ha
          apply hnd
          have hmem : b.id = a.id := by
            rw [ha]
            exact hid
          exact List.mem_map.mpr ⟨b, htail, hmem⟩
        simp [findBlockById, ha, ih htl htail]

theorem findLiveBlock_none_of_forall (id : Nat) (bs : List MBlock)
    (h : ∀ b, b ∈ bs → b.id = id → b.live = false) : findLiveBlock id bs = none := by
  induction bs with
  | nil => rfl
  | cons b rest ih =>
      have ih' := ih (fun b' hb' hid => h b' (List.mem_cons_of_mem _ hb') hid)
      by_cases hbid : b.id = id
      · have hlive : b.live = false := h b (by simp) hbid
        simp [findLiveBlock, hbid, hlive, ih']
      · simp [findLiveBlock, hbid, ih']

theorem findLiveBlock_map_of_live_id (id : Nat) (bs : List MBlock) (f : MBlock → MBlock)
    (hfid : ∀ b, (f b).id = b.id) (hflive : ∀ b, (f b).live = b.live) :
    findLiveBlock id (bs.map f) = (findLiveBlock id bs).map f := by
  induction bs with
  | nil => rfl
  | cons b rest ih =>
      have hcond : ((f b).id = id ∧ (f b).live = true) ↔ (b.id = id ∧ b.live = true) := by
        rw [hfid b, hflive b]
      by_cases hb : b.id = id ∧ b.live = true
      · have hfb : (f b).id = id ∧ (f b).live = true := hcond.mpr hb
        simp [findLiveBlock, hb, hfb]
      · have hfb : ¬ ((f b).id = id ∧ (f b).live = true) := fun h => hb (hcond.mp h)
        simp [findLiveBlock, hb, hfb, ih]

theorem findLiveBlock_of_unique {id : Nat} {bs : List MBlock} {b : MBlock}
    (hb : b ∈ bs) (hlive : b.live = true) (hbid : b.id = id)
    (huniq : ∀ b', b' ∈ bs → b'.id = id → b' = b) :
    findLiveBlock id bs = some b := by
  induction bs with
  | nil => simp at hb
  | cons x rest ih =>
      by_cases hx : x.id = id ∧ x.live = true
      · have hxb : x = b := huniq x (by simp) hx.1
        have h1 : findLiveBlock id (x :: rest) = some x := by
          simp [findLiveBlock, hx]
        exact h1.trans (congrArg some hxb)
      · have hbx : b ≠ x := by
          intro h
          subst h
          apply hx
          exact ⟨hbid, hlive⟩
        have hbrest : b ∈ rest := by
          rcases List.mem_cons.mp hb with h | h
          · exact absurd h hbx
          · exact h
        rw [findLiveBlock]
        simp only [hx, ↓reduceIte]
        apply ih hbrest
        intro b' hb' hid
        exact huniq b' (List.mem_cons_of_mem _ hb') hid

def updBlockLive (did : Nat) (blk : MBlock) : MBlock :=
  { blk with live := if blk.id = did then false else blk.live }

@[simp] theorem updBlockLive_id (did : Nat) (blk : MBlock) : (updBlockLive did blk).id = blk.id := rfl
@[simp] theorem updBlockLive_base (did : Nat) (blk : MBlock) : (updBlockLive did blk).base = blk.base := rfl
@[simp] theorem updBlockLive_size (did : Nat) (blk : MBlock) : (updBlockLive did blk).size = blk.size := rfl
@[simp] theorem updBlockLive_align (did : Nat) (blk : MBlock) : (updBlockLive did blk).align = blk.align := rfl
@[simp] theorem updBlockLive_bytes (did : Nat) (blk : MBlock) : (updBlockLive did blk).bytes = blk.bytes := rfl

def dealloc (m : MState) (did : Nat) : MState :=
  { m with blocks := m.blocks.map (updBlockLive did) }

def ptrRead (m : MState) (p : Ptr) (n : Nat) : Option (List Nat) :=
  match findLiveBlock p.allocId m.blocks with
  | none => none
  | some b =>
      if p.offset + n ≤ b.bytes.length then
        some ((b.bytes.drop p.offset).take n)
      else none

def writeBytesFixed (l : List Nat) (off : Nat) (vals : List Nat) : List Nat :=
  l.take off ++ vals ++ l.drop (off + vals.length)

def updBlockBytes (bid : Nat) (nb : List Nat) (blk : MBlock) : MBlock :=
  { blk with bytes := if blk.id = bid then nb else blk.bytes }

@[simp] theorem updBlockBytes_id (bid : Nat) (nb : List Nat) (blk : MBlock) : (updBlockBytes bid nb blk).id = blk.id := rfl
@[simp] theorem updBlockBytes_base (bid : Nat) (nb : List Nat) (blk : MBlock) : (updBlockBytes bid nb blk).base = blk.base := rfl
@[simp] theorem updBlockBytes_size (bid : Nat) (nb : List Nat) (blk : MBlock) : (updBlockBytes bid nb blk).size = blk.size := rfl
@[simp] theorem updBlockBytes_align (bid : Nat) (nb : List Nat) (blk : MBlock) : (updBlockBytes bid nb blk).align = blk.align := rfl
@[simp] theorem updBlockBytes_live (bid : Nat) (nb : List Nat) (blk : MBlock) : (updBlockBytes bid nb blk).live = blk.live := rfl

theorem updBlockBytes_bytes_eq (bid : Nat) (nb : List Nat) (blk : MBlock) (h : blk.id = bid) :
    (updBlockBytes bid nb blk).bytes = nb := by
  simp [updBlockBytes, h]

theorem updBlockBytes_bytes_ne (bid : Nat) (nb : List Nat) (blk : MBlock) (h : blk.id ≠ bid) :
    (updBlockBytes bid nb blk).bytes = blk.bytes := by
  simp [updBlockBytes, h]

def ptrWrite (m : MState) (p : Ptr) (vals : List Nat) : Option MState :=
  match findLiveBlock p.allocId m.blocks with
  | none => none
  | some b =>
      if p.offset + vals.length ≤ b.bytes.length then
        some { m with blocks := m.blocks.map (updBlockBytes b.id (writeBytesFixed b.bytes p.offset vals)) }
      else none

theorem dealloc_findLiveBlock_none (m : MState) (did : Nat) :
    findLiveBlock did (dealloc m did).blocks = none := by
  apply findLiveBlock_none_of_forall
  intro b hb hid
  obtain ⟨orig, horig, rfl⟩ := List.mem_map.mp hb
  rw [updBlockLive_id] at hid
  by_cases ho : orig.id = did
  · simp [updBlockLive, ho]
  · exact (ho hid).elim

theorem use_after_free_ptrRead_none (m : MState) (did off n : Nat) :
    ptrRead (dealloc m did) { allocId := did, offset := off } n = none := by
  simp [ptrRead, dealloc_findLiveBlock_none]

theorem use_after_free_ptrWrite_none (m : MState) (did off : Nat) (vals : List Nat) :
    ptrWrite (dealloc m did) { allocId := did, offset := off } vals = none := by
  simp [ptrWrite, dealloc_findLiveBlock_none]

theorem dealloc_preserves_WfM (m : MState) (did : Nat) (hwf : WfM m) :
    WfM (dealloc m did) := by
  obtain ⟨h1, h2, h3, h4, h5, h6⟩ := hwf
  have hid_map : blockIds (dealloc m did) = blockIds m := by
    simp only [blockIds, dealloc, List.map_map]
    apply List.map_congr_left
    intro b hb
    rfl
  have hbase : ∀ b' ∈ (dealloc m did).blocks, ∃ orig ∈ m.blocks,
      b'.base = orig.base ∧ b'.size = orig.size ∧ b'.align = orig.align ∧
        b'.bytes = orig.bytes ∧ b'.id = orig.id := by
    intro b' hb'
    obtain ⟨orig, horig, rfl⟩ := List.mem_map.mp hb'
    exact ⟨orig, horig, rfl, rfl, rfl, rfl, rfl⟩
  constructor
  · rw [hid_map]; exact h1
  constructor
  · intro b' hb'
    obtain ⟨orig, horig, _, _, _, _, hid⟩ := hbase b' hb'
    rw [hid]
    exact h2 orig horig
  constructor
  · intro b' hb'
    obtain ⟨orig, horig, hbe, _, hae, _, _⟩ := hbase b' hb'
    rw [hae, hbe]
    exact h3 orig horig
  constructor
  · intro b' hb'
    obtain ⟨orig, horig, _, hse, _, hbye, _⟩ := hbase b' hb'
    rw [hbye, hse]
    exact h4 orig horig
  constructor
  · intro b' hb'
    obtain ⟨orig, horig, hbe, hse, _, _, _⟩ := hbase b' hb'
    change b'.base + b'.size ≤ m.nextBase
    rw [hbe, hse]
    exact h5 orig horig
  · show pairwiseDisjointRanges (dealloc m did).blocks
    unfold pairwiseDisjointRanges dealloc
    apply pairwise_map_rel _ (fun b1 b2 => b1.id ≠ b2.id → b1.base + b1.size ≤ b2.base ∨ b2.base + b2.size ≤ b1.base)
    · intro a ha b hb hab
      have hdisj : a.id ≠ b.id → a.base + a.size ≤ b.base ∨ b.base + b.size ≤ a.base := hab
      intro hne
      have hne' : a.id ≠ b.id := by
        intro heq
        apply hne
        simp only [updBlockLive_id]
        exact heq
      have hd := hdisj hne'
      simpa using hd
    · exact h6


theorem option_eq_none_or_some {α : Type _} (o : Option α) :
    o = none ∨ ∃ a, o = some a := by
  cases o with
  | none => exact Or.inl rfl
  | some a => exact Or.inr ⟨a, rfl⟩

theorem ptrWrite_some_eq {m m' : MState} {p : Ptr} {vals : List Nat}
    (h : ptrWrite m p vals = some m') :
    ∃ b : MBlock, findLiveBlock p.allocId m.blocks = some b ∧
      p.offset + vals.length ≤ b.bytes.length ∧
      m' = { m with blocks := m.blocks.map (updBlockBytes b.id (writeBytesFixed b.bytes p.offset vals)) } := by
  rcases option_eq_none_or_some (findLiveBlock p.allocId m.blocks) with hfb | hex
  · simp [ptrWrite, hfb] at h
  · obtain ⟨b, hfb⟩ := hex
    unfold ptrWrite at h
    simp only [hfb] at h
    by_cases hg : p.offset + vals.length ≤ b.bytes.length
    · simp only [hg, ↓reduceIte] at h
      exact ⟨b, hfb, hg, (Option.some.inj h).symm⟩
    · simp only [hg, ↓reduceIte] at h
      simp at h

theorem writeBytes_length (l vals : List Nat) (off : Nat)
    (h : off + vals.length ≤ l.length) :
    (writeBytesFixed l off vals).length = l.length := by
  simp only [writeBytesFixed, List.length_append, List.length_take, List.length_drop]
  omega

theorem writeBytes_readBack (vals : List Nat) (off : Nat) (l : List Nat)
    (h : off + vals.length ≤ l.length) :
    ((writeBytesFixed l off vals).drop off).take vals.length = vals := by
  induction off generalizing l with
  | zero =>
      simp only [writeBytesFixed, Nat.zero_add, List.take_zero, List.drop_zero, List.nil_append]
      exact List.take_left
  | succ o ih =>
      cases l with
      | nil => simp at h
      | cons x xs =>
          have h' : o + vals.length ≤ xs.length := by
            simp only [List.length_cons] at h
            omega
          have ih' := ih xs h'
          simp only [writeBytesFixed, List.take_succ_cons, Nat.succ_add] at ⊢
          rw [List.drop_succ_cons]
          -- align shapes so ih' applies
          simpa [writeBytesFixed, List.take_succ_cons, List.drop_succ_cons, Nat.succ_add] using ih'

theorem writeBytes_prefix (l vals : List Nat) (off : Nat) (h : off ≤ l.length) :
    (writeBytesFixed l off vals).take off = l.take off := by
  induction off generalizing l with
  | zero => simp [writeBytesFixed]
  | succ o ih =>
      cases l with
      | nil => simp at h
      | cons x xs =>
          have h' : o ≤ xs.length := by
            simp only [List.length_cons] at h
            omega
          have ih' := ih xs h'
          simp only [writeBytesFixed, List.take_succ_cons, Nat.succ_add] at ⊢
          rw [List.drop_succ_cons]
          simpa [writeBytesFixed, List.take_succ_cons, List.drop_succ_cons, Nat.succ_add] using congrArg (List.cons x) ih'

theorem ptrWrite_preserves_WfM {m m' : MState} {p : Ptr} {vals : List Nat}
    (hwf : WfM m) (hwr : ptrWrite m p vals = some m') : WfM m' := by
  obtain ⟨b, hfb, hg, rfl⟩ := ptrWrite_some_eq hwr
  obtain ⟨hbmem, hfbid, hblive⟩ := findLiveBlock_mem hfb
  have hwb_len : (writeBytesFixed b.bytes p.offset vals).length = b.bytes.length :=
    writeBytes_length b.bytes vals p.offset hg
  obtain ⟨h1, h2, h3, h4, h5, h6⟩ := hwf
  have hid_map : blockIds { m with blocks := m.blocks.map (updBlockBytes b.id (writeBytesFixed b.bytes p.offset vals)) } = blockIds m := by
    simp only [blockIds, List.map_map]
    apply List.map_congr_left
    intro blk hblk
    exact updBlockBytes_id _ _ blk
  constructor
  · rw [hid_map]; exact h1
  constructor
  · intro b' hb'
    obtain ⟨orig, horig, rfl⟩ := List.mem_map.mp hb'
    rw [updBlockBytes_id]
    exact h2 orig horig
  constructor
  · intro b' hb'
    obtain ⟨orig, horig, rfl⟩ := List.mem_map.mp hb'
    rw [updBlockBytes_align, updBlockBytes_base]
    exact h3 orig horig
  constructor
  · intro b' hb'
    obtain ⟨orig, horig, rfl⟩ := List.mem_map.mp hb'
    rw [updBlockBytes_size]
    by_cases hob : orig.id = b.id
    · rw [updBlockBytes_bytes_eq _ _ _ hob]
      have horig_eq : orig = b := eq_of_id_eq_of_nodup h1 horig hbmem hob
      subst horig_eq
      rw [hwb_len]
      exact h4 _ hbmem
    · rw [updBlockBytes_bytes_ne _ _ _ hob]
      exact h4 orig horig
  constructor
  · intro b' hb'
    obtain ⟨orig, horig, rfl⟩ := List.mem_map.mp hb'
    change (updBlockBytes _ _ orig).base + (updBlockBytes _ _ orig).size ≤ m.nextBase
    rw [updBlockBytes_base, updBlockBytes_size]
    exact h5 orig horig
  · unfold pairwiseDisjointRanges
    apply pairwise_map_rel _ (fun b1 b2 => b1.id ≠ b2.id → b1.base + b1.size ≤ b2.base ∨ b2.base + b2.size ≤ b1.base)
    · intro a ha b hb hab
      have hab' : a.id ≠ b.id → a.base + a.size ≤ b.base ∨ b.base + b.size ≤ a.base := hab
      simpa using hab'
    · exact h6

theorem ptrWrite_ptrRead_same {m m' : MState} {p : Ptr} {vals : List Nat}
    (hwf : WfM m) (hwr : ptrWrite m p vals = some m') :
    ptrRead m' p vals.length = some vals := by
  obtain ⟨b, hfb, hg, hm'⟩ := ptrWrite_some_eq hwr
  have hmap_live : findLiveBlock p.allocId m'.blocks =
      some (updBlockBytes b.id (writeBytesFixed b.bytes p.offset vals) b) := by
    rw [hm']
    change findLiveBlock p.allocId (m.blocks.map (updBlockBytes b.id (writeBytesFixed b.bytes p.offset vals))) = _
    rw [findLiveBlock_map_of_live_id]
    · rw [hfb]
      rfl
    · intro blk; rfl
    · intro blk; rfl
  have hbytes_eq : (updBlockBytes b.id (writeBytesFixed b.bytes p.offset vals) b).bytes =
      writeBytesFixed b.bytes p.offset vals :=
    updBlockBytes_bytes_eq _ _ _ rfl
  have hlen_eq : (updBlockBytes b.id (writeBytesFixed b.bytes p.offset vals) b).bytes.length =
      b.bytes.length := by
    rw [hbytes_eq]
    exact writeBytes_length b.bytes vals p.offset hg
  have hg' : p.offset + vals.length ≤ (updBlockBytes b.id (writeBytesFixed b.bytes p.offset vals) b).bytes.length := by
    rw [hlen_eq]
    exact hg
  unfold ptrRead
  rw [hmap_live]
  simp only [hg', ↓reduceIte]
  apply congrArg some
  rw [hbytes_eq]
  exact writeBytes_readBack vals p.offset b.bytes hg

theorem ptrWrite_bounds_rejected {m : MState} {p : Ptr} {vals : List Nat} {b : MBlock}
    (hfb : findLiveBlock p.allocId m.blocks = some b)
    (hge : b.bytes.length < p.offset + vals.length) :
    ptrWrite m p vals = none := by
  have hnot : ¬ (p.offset + vals.length ≤ b.bytes.length) := by omega
  simp [ptrWrite, hfb, hnot]

theorem ptrRead_bounds_rejected {m : MState} {p : Ptr} {n : Nat} {b : MBlock}
    (hfb : findLiveBlock p.allocId m.blocks = some b)
    (hge : b.bytes.length < p.offset + n) :
    ptrRead m p n = none := by
  have hnot : ¬ (p.offset + n ≤ b.bytes.length) := by omega
  simp [ptrRead, hfb, hnot]

theorem ptrRead_stale_allocId_none {m : MState} {p : Ptr} {n : Nat}
    (hnone : findLiveBlock p.allocId m.blocks = none) : ptrRead m p n = none := by
  simp [ptrRead, hnone]

def allocState (m : MState) (size align : Nat) : MState :=
  let base := alignUp m.nextBase align
  let nb : MBlock := MBlock.mk m.nextId base size align true (List.replicate size 0)
  { m with blocks := nb :: m.blocks, nextId := m.nextId + 1, nextBase := base + size }

def allocPtr (m : MState) : Ptr := { allocId := m.nextId, offset := 0 }

theorem alloc_preserves_WfM {m : MState} {size align : Nat} (hwf : WfM m) (ha : 0 < align) :
    WfM (allocState m size align) := by
  obtain ⟨h1, h2, h3, h4, h5, h6⟩ := hwf
  let base := alignUp m.nextBase align
  let nb : MBlock := MBlock.mk m.nextId base size align true (List.replicate size 0)
  have hbase_ge : m.nextBase ≤ base := alignUp_ge ha m.nextBase
  have hnotin : m.nextId ∉ blockIds m := by
    intro hmem
    obtain ⟨b, hb, hid⟩ := List.mem_map.mp hmem
    change b.id = m.nextId at hid
    have hbid := h2 b hb
    omega
  have hnb_mem : ∀ b ∈ m.blocks, m.nextId ≠ b.id := by
    intro b hb heq
    have := h2 b hb
    omega
  change WfM { m with blocks := nb :: m.blocks, nextId := m.nextId + 1, nextBase := base + size }
  constructor
  · show (m.nextId :: blockIds m).Nodup
    exact List.nodup_cons.mpr ⟨hnotin, h1⟩
  constructor
  · intro b hb
    rcases List.mem_cons.mp hb with rfl | hmem
    · change m.nextId < m.nextId + 1
      omega
    · have := h2 b hmem
      change b.id < m.nextId + 1
      omega
  constructor
  · intro b hb
    rcases List.mem_cons.mp hb with rfl | hmem
    · exact ⟨ha, alignUp_mod m.nextBase align⟩
    · exact h3 b hmem
  constructor
  · intro b hb
    rcases List.mem_cons.mp hb with rfl | hmem
    · exact List.length_replicate
    · exact h4 b hmem
  constructor
  · intro b hb
    rcases List.mem_cons.mp hb with rfl | hmem
    · change base + size ≤ base + size
      exact Nat.le_refl _
    · change b.base + b.size ≤ base + size
      have hb5 := h5 b hmem
      omega
  · show List.Pairwise _ (nb :: m.blocks)
    rw [List.pairwise_cons]
    constructor
    · intro b hb heq
      have hbn : m.nextId ≠ b.id := hnb_mem b hb
      have hb5 := h5 b hb
      right
      change b.base + b.size ≤ base
      omega
    · exact h6

theorem alloc_ptrRead_ok {m : MState} {size align n : Nat} (hwf : WfM m) (ha : 0 < align) (hle : n ≤ size) :
    ∃ r, ptrRead (allocState m size align) (allocPtr m) n = some r ∧ r.length = n := by
  let nb : MBlock := MBlock.mk m.nextId (alignUp m.nextBase align) size align true (List.replicate size 0)
  have hfl : findLiveBlock (allocPtr m).allocId (allocState m size align).blocks = some nb := by
    simp [findLiveBlock, allocState, allocPtr, nb]
  have hg : (allocPtr m).offset + n ≤ nb.bytes.length := by
    change 0 + n ≤ (List.replicate size 0).length
    simp only [List.length_replicate]
    omega
  refine ⟨((nb.bytes.drop (allocPtr m).offset).take n), ?_, ?_⟩
  · unfold ptrRead
    rw [hfl]
    simp only [hg, ↓reduceIte]
  · simp only [nb, List.length_take, List.length_drop, List.length_replicate]
    change min n (size - 0) = n
    omega

theorem alloc_preserves_other_ptrRead {m : MState} {size align : Nat} {p : Ptr} {n : Nat}
    (hp : p.allocId ≠ m.nextId) :
    ptrRead (allocState m size align) p n = ptrRead m p n := by
  let nb : MBlock := MBlock.mk m.nextId (alignUp m.nextBase align) size align true (List.replicate size 0)
  have hnbid : nb.id = m.nextId := rfl
  have hcond : ¬ (nb.id = p.allocId ∧ nb.live = true) := by
    intro hc
    have h1 : nb.id = p.allocId := hc.1
    rw [hnbid] at h1
    exact hp h1.symm
  have hfl : findLiveBlock p.allocId (allocState m size align).blocks =
      findLiveBlock p.allocId m.blocks := by
    change findLiveBlock p.allocId (nb :: m.blocks) = _
    simp [findLiveBlock, hcond]
  unfold ptrRead
  rw [hfl]


def reuseBlockF (oldId newId : Nat) (blk : MBlock) : MBlock :=
  { blk with
    id := if blk.id = oldId then newId else blk.id,
    live := if blk.id = oldId then true else blk.live }

@[simp] theorem reuseBlockF_base (o n : Nat) (b : MBlock) : (reuseBlockF o n b).base = b.base := rfl
@[simp] theorem reuseBlockF_size (o n : Nat) (b : MBlock) : (reuseBlockF o n b).size = b.size := rfl
@[simp] theorem reuseBlockF_align (o n : Nat) (b : MBlock) : (reuseBlockF o n b).align = b.align := rfl
@[simp] theorem reuseBlockF_bytes (o n : Nat) (b : MBlock) : (reuseBlockF o n b).bytes = b.bytes := rfl

theorem reuseBlockF_id_def (o n : Nat) (b : MBlock) :
    (reuseBlockF o n b).id = (if b.id = o then n else b.id) := rfl

def reuseFreed (m : MState) (oldId : Nat) : Option MState :=
  match findBlockById oldId m.blocks with
  | none => none
  | some b =>
      if b.live = false then
        some { m with
          blocks := m.blocks.map (reuseBlockF oldId m.nextId),
          nextId := m.nextId + 1 }
      else none

theorem pairwise_id_of_map_nodup (l : List MBlock)
    (h : (l.map (fun b => b.id)).Nodup) :
    List.Pairwise (fun a b => a.id ≠ b.id) l := by
  induction l with
  | nil => simp
  | cons x xs ih =>
      have hn' : (x.id :: xs.map (fun b => b.id)).Nodup := by simpa using h
      have hnd : x.id ∉ xs.map (fun b => b.id) := (List.nodup_cons.mp hn').1
      rw [List.pairwise_cons]
      constructor
      · intro b hb heq
        apply hnd
        exact List.mem_map.mpr ⟨b, hb, by omega⟩
      · exact ih (List.nodup_cons.mp hn').2

theorem reuseBlockF_id_eq_imp (oldId nextId : Nat) (a b : MBlock)
    (ha_ne : a.id ≠ nextId) (hb_ne : b.id ≠ nextId)
    (hid : (reuseBlockF oldId nextId a).id = (reuseBlockF oldId nextId b).id) :
    a.id = b.id := by
  rw [reuseBlockF_id_def, reuseBlockF_id_def] at hid
  by_cases ha : a.id = oldId <;> by_cases hb : b.id = oldId <;>
    simp only [ha, hb, ↓reduceIte] at hid ⊢ <;> omega

theorem reuseFreed_preserves_WfM {m m' : MState} {oldId : Nat}
    (hwf : WfM m) (h : reuseFreed m oldId = some m') : WfM m' := by
  have hok : ∃ b : MBlock, findBlockById oldId m.blocks = some b ∧ b.live = false ∧
      m' = { m with blocks := m.blocks.map (reuseBlockF oldId m.nextId), nextId := m.nextId + 1 } := by
    rcases option_eq_none_or_some (findBlockById oldId m.blocks) with hfb | hex
    · simp [reuseFreed, hfb] at h
    · obtain ⟨b, hfb⟩ := hex
      unfold reuseFreed at h
      simp only [hfb] at h
      by_cases hl : b.live = false
      · simp only [hl, ↓reduceIte] at h
        exact ⟨b, hfb, hl, (Option.some.inj h).symm⟩
      · simp only [hl, ↓reduceIte] at h
        simp at h
  obtain ⟨b, hfb, hl, rfl⟩ := hok
  obtain ⟨h1, h2, h3, h4, h5, h6⟩ := hwf
  have hid_eq : blockIds { m with
      blocks := m.blocks.map (reuseBlockF oldId m.nextId), nextId := m.nextId + 1 } =
      m.blocks.map (fun orig => (reuseBlockF oldId m.nextId orig).id) := by
    simp only [blockIds, List.map_map, Function.comp_def]
  have hmap_nodup : (m.blocks.map (fun orig => (reuseBlockF oldId m.nextId orig).id)).Nodup := by
    show List.Pairwise (· ≠ ·) _
    apply pairwise_map_rel (R := (· ≠ ·)) (S := fun a b => a.id ≠ b.id)
    · intro a ha b hb hab heq
      have ha_ne : a.id ≠ m.nextId := by have := h2 a ha; omega
      have hb_ne : b.id ≠ m.nextId := by have := h2 b hb; omega
      have hab_eq : a.id = b.id :=
        reuseBlockF_id_eq_imp oldId m.nextId a b ha_ne hb_ne heq
      exact hab hab_eq
    · exact pairwise_id_of_map_nodup m.blocks h1
  constructor
  · rw [hid_eq]; exact hmap_nodup
  constructor
  · intro b' hb'
    obtain ⟨orig, horig, rfl⟩ := List.mem_map.mp hb'
    change (reuseBlockF oldId m.nextId orig).id < m.nextId + 1
    rw [reuseBlockF_id_def]
    have ho := h2 orig horig
    split <;> omega
  constructor
  · intro b' hb'
    obtain ⟨orig, horig, rfl⟩ := List.mem_map.mp hb'
    change 0 < orig.align ∧ orig.base % orig.align = 0
    exact h3 orig horig
  constructor
  · intro b' hb'
    obtain ⟨orig, horig, rfl⟩ := List.mem_map.mp hb'
    change (reuseBlockF oldId m.nextId orig).bytes.length = orig.size
    rw [reuseBlockF_bytes]
    exact h4 orig horig
  constructor
  · intro b' hb'
    obtain ⟨orig, horig, rfl⟩ := List.mem_map.mp hb'
    change orig.base + orig.size ≤ m.nextBase
    exact h5 orig horig
  · show pairwiseDisjointRanges (m.blocks.map (reuseBlockF oldId m.nextId))
    unfold pairwiseDisjointRanges
    apply pairwise_map_rel _ (fun b1 b2 => b1.id ≠ b2.id → b1.base + b1.size ≤ b2.base ∨ b2.base + b2.size ≤ b1.base)
    · intro a ha b hb hab
      have hab' : a.id ≠ b.id → a.base + a.size ≤ b.base ∨ b.base + b.size ≤ a.base := hab
      intro hne
      have hne' : a.id ≠ b.id := by
        intro heq
        apply hne
        rw [reuseBlockF_id_def, reuseBlockF_id_def, heq]
      have hd := hab' hne'
      simpa using hd
    · exact h6

theorem address_reuse_provenance_separation {m : MState} {oldId : Nat} {b : MBlock}
    (hwf : WfM m) (hb : findBlockById oldId m.blocks = some b)
    (hdead : b.live = false) (hsize : 0 < b.size) :
    ∃ m', reuseFreed m oldId = some m' ∧
      WfM m' ∧
      m.nextId ≠ oldId ∧
      ptrRead m' { allocId := oldId, offset := 0 } 1 = none ∧
      ptrWrite m' { allocId := oldId, offset := 0 } [7] = none ∧
      (∃ r, ptrRead m' { allocId := m.nextId, offset := 0 } 1 = some r) ∧
      (∃ bNew ∈ m'.blocks, bNew.live = true ∧ bNew.id = m.nextId ∧
        bNew.base = b.base ∧ bNew.size = b.size ∧
        bNew.base ≤ b.base + 0 ∧ b.base + 0 < bNew.base + bNew.size) := by
  let mAfter : MState := { m with
    blocks := m.blocks.map (reuseBlockF oldId m.nextId), nextId := m.nextId + 1 }
  have hres : reuseFreed m oldId = some mAfter := by
    simp [reuseFreed, hb, hdead, mAfter]
  have hWfAfter : WfM mAfter := reuseFreed_preserves_WfM hwf hres
  obtain ⟨hbmem, hbid⟩ := findBlockById_mem hb
  have hnext_gt : oldId < m.nextId := by
    have := hwf.2.1 b hbmem
    omega
  have hne : m.nextId ≠ oldId := by omega
  -- Every block in mAfter has id ≠ oldId
  have hall_ne : ∀ b' ∈ mAfter.blocks, b'.id ≠ oldId := by
    intro b' hb'
    obtain ⟨orig, horig, rfl⟩ := List.mem_map.mp hb'
    rw [reuseBlockF_id_def]
    by_cases ho : orig.id = oldId
    · simp only [ho, ↓reduceIte]
      have := hwf.2.1 orig horig
      omega
    · simp only [ho, ↓reduceIte]
      exact ho
  have hfl_old : findLiveBlock oldId mAfter.blocks = none := by
    apply findLiveBlock_none_of_forall
    intro b' hb' hid
    exact absurd hid (hall_ne b' hb')
  have hold_read : ptrRead mAfter { allocId := oldId, offset := 0 } 1 = none := by
    simp [ptrRead, hfl_old]
  have hold_write : ptrWrite mAfter { allocId := oldId, offset := 0 } [7] = none := by
    simp [ptrWrite, hfl_old]
  -- New provenance block
  let bNew : MBlock := reuseBlockF oldId m.nextId b
  have hbn_mem : bNew ∈ mAfter.blocks := by
    show reuseBlockF oldId m.nextId b ∈ m.blocks.map (reuseBlockF oldId m.nextId)
    exact List.mem_map.mpr ⟨b, hbmem, rfl⟩
  have hbn_live : bNew.live = true := by
    simp [bNew, reuseBlockF, hbid]
  have hbn_id : bNew.id = m.nextId := by
    simp [bNew, reuseBlockF_id_def, hbid]
  have hbn_uniq : ∀ b' ∈ mAfter.blocks, b'.id = m.nextId → b' = bNew := by
    intro b' hb' hid
    obtain ⟨orig, horig, rfl⟩ := List.mem_map.mp hb'
    by_cases ho : orig.id = oldId
    · have horig_eq : orig = b :=
        eq_of_id_eq_of_nodup hwf.1 horig hbmem (by omega)
      rw [horig_eq]
    · exfalso
      change (reuseBlockF oldId m.nextId orig).id = m.nextId at hid
      rw [reuseBlockF_id_def] at hid
      simp only [ho, ↓reduceIte] at hid
      have := hwf.2.1 orig horig
      omega
  have hfl_new : findLiveBlock m.nextId mAfter.blocks = some bNew :=
    findLiveBlock_of_unique hbn_mem hbn_live hbn_id hbn_uniq
  have hb_bytes_len : b.bytes.length = b.size := hwf.2.2.2.1 b hbmem
  have hbnew_bytes_len : bNew.bytes.length = b.size := by
    have : bNew.bytes = b.bytes := rfl
    rw [this]
    exact hb_bytes_len
  have hgnew : ({ allocId := m.nextId, offset := 0 } : Ptr).offset + 1 ≤ bNew.bytes.length := by
    change 0 + 1 ≤ bNew.bytes.length
    rw [hbnew_bytes_len]
    omega
  have hnew_read : ∃ r, ptrRead mAfter { allocId := m.nextId, offset := 0 } 1 = some r := by
    refine ⟨((bNew.bytes.drop 0).take 1), ?_⟩
    unfold ptrRead
    change (match findLiveBlock m.nextId mAfter.blocks with
      | none => none
      | some blk => if 0 + 1 ≤ blk.bytes.length then some ((blk.bytes.drop 0).take 1) else none) = _
    rw [hfl_new]
    simp only [hgnew, ↓reduceIte]
  refine ⟨mAfter, hres, hWfAfter, hne, hold_read, hold_write, hnew_read, ?_⟩
  refine ⟨bNew, hbn_mem, hbn_live, hbn_id, ?_, ?_, ?_, ?_⟩
  · rfl
  · rfl
  · change b.base ≤ b.base + 0
    omega
  · have hbb : bNew.base = b.base := rfl
    have hbs : bNew.size = b.size := rfl
    rw [hbb, hbs]
    omega

/-! ## Part C: `repr(C)` layout model and alignment/non-overlap/size theorems -/

structure CField where
  size : Nat
  align : Nat
  deriving Repr, BEq, DecidableEq

structure CSlot where
  off : Nat
  size : Nat
  align : Nat
  deriving Repr, BEq, DecidableEq

def cLayoutFrom (cur : Nat) (fs : List CField) : List CSlot × Nat :=
  match fs with
  | [] => ([], cur)
  | f :: rest =>
      (CSlot.mk (alignUp cur f.align) f.size f.align :: (cLayoutFrom (alignUp cur f.align + f.size) rest).1,
       (cLayoutFrom (alignUp cur f.align + f.size) rest).2)

theorem cLayoutFrom_cons (cur : Nat) (f : CField) (rest : List CField) :
    cLayoutFrom cur (f :: rest) =
      (CSlot.mk (alignUp cur f.align) f.size f.align :: (cLayoutFrom (alignUp cur f.align + f.size) rest).1,
       (cLayoutFrom (alignUp cur f.align + f.size) rest).2) := rfl

def maxFieldAlign (fs : List CField) : Nat :=
  match fs with
  | [] => 1
  | f :: rest => max f.align (maxFieldAlign rest)

def cStructLayout (fs : List CField) : List CSlot × Nat :=
  ((cLayoutFrom 0 fs).1, alignUp (cLayoutFrom 0 fs).2 (maxFieldAlign fs))

theorem cStructLayout_eq (fs : List CField) :
    cStructLayout fs = ((cLayoutFrom 0 fs).1, alignUp (cLayoutFrom 0 fs).2 (maxFieldAlign fs)) := rfl

theorem maxFieldAlign_pos (fs : List CField) : 1 ≤ maxFieldAlign fs := by
  induction fs with
  | nil => exact Nat.le_refl 1
  | cons f rest ih =>
      simp only [maxFieldAlign]
      omega

theorem cLayoutFrom_bounds (fs : List CField) (hpos : ∀ f ∈ fs, 0 < f.align) (cur : Nat) :
    cur ≤ (cLayoutFrom cur fs).2 ∧
      ∀ s ∈ (cLayoutFrom cur fs).1, cur ≤ s.off ∧ s.off + s.size ≤ (cLayoutFrom cur fs).2 := by
  induction fs generalizing cur with
  | nil =>
      simp only [cLayoutFrom]
      constructor
      · exact Nat.le_refl cur
      · intro s hs; simp at hs
  | cons f rest ih =>
      have hfpos : 0 < f.align := hpos f (by simp)
      have hrestpos : ∀ f' ∈ rest, 0 < f'.align := by
        intro f' hf'; exact hpos f' (by simp [hf'])
      have hoff_ge : cur ≤ alignUp cur f.align := alignUp_ge hfpos cur
      have hcur_lt : alignUp cur f.align < cur + f.align := (alignUp_bounds hfpos cur).2
      obtain ⟨ih_end, ih_slots⟩ := ih hrestpos (alignUp cur f.align + f.size)
      rw [cLayoutFrom_cons]
      simp only
      constructor
      · omega
      · intro s hs
        rcases List.mem_cons.mp hs with rfl | hmem
        · exact ⟨hoff_ge, by omega⟩
        · obtain ⟨h1, h2⟩ := ih_slots s hmem
          omega

theorem cLayoutFrom_aligned (fs : List CField) (hpos : ∀ f ∈ fs, 0 < f.align) (cur : Nat) :
    ∀ s ∈ (cLayoutFrom cur fs).1, s.off % s.align = 0 := by
  induction fs generalizing cur with
  | nil => intro s hs; simp [cLayoutFrom] at hs
  | cons f rest ih =>
      have hrestpos : ∀ f' ∈ rest, 0 < f'.align := by
        intro f' hf'; exact hpos f' (by simp [hf'])
      rw [cLayoutFrom_cons]
      intro s hs
      rcases List.mem_cons.mp hs with rfl | hmem
      · exact alignUp_mod cur f.align
      · exact ih hrestpos _ s hmem

theorem cLayoutFrom_pairwise (fs : List CField) (hpos : ∀ f ∈ fs, 0 < f.align) (cur : Nat) :
    List.Pairwise (fun a b : CSlot => a.off + a.size ≤ b.off) (cLayoutFrom cur fs).1 := by
  induction fs generalizing cur with
  | nil => simp [cLayoutFrom]
  | cons f rest ih =>
      have hrestpos : ∀ f' ∈ rest, 0 < f'.align := by
        intro f' hf'; exact hpos f' (by simp [hf'])
      rw [cLayoutFrom_cons]
      rw [List.pairwise_cons]
      constructor
      · intro b hb
        obtain ⟨h1, h2⟩ := (cLayoutFrom_bounds rest hrestpos (alignUp cur f.align + f.size)).2 b hb
        change alignUp cur f.align + f.size ≤ b.off
        omega
      · exact ih hrestpos _

theorem cStructLayout_spec (fs : List CField) (hpos : ∀ f ∈ fs, 0 < f.align) :
    (cStructLayout fs).2 % maxFieldAlign fs = 0 ∧
    List.Pairwise (fun a b : CSlot => a.off + a.size ≤ b.off) (cStructLayout fs).1 ∧
    ∀ s ∈ (cStructLayout fs).1, s.off % s.align = 0 ∧ s.off + s.size ≤ (cStructLayout fs).2 := by
  have hma : 1 ≤ maxFieldAlign fs := maxFieldAlign_pos fs
  have hma_pos : 0 < maxFieldAlign fs := by omega
  have hoff_le : (cLayoutFrom 0 fs).2 ≤ alignUp (cLayoutFrom 0 fs).2 (maxFieldAlign fs) :=
    alignUp_ge hma_pos (cLayoutFrom 0 fs).2
  rw [cStructLayout_eq]
  simp only
  refine ⟨alignUp_mod _ _, cLayoutFrom_pairwise fs hpos 0, ?_⟩
  intro s hs
  have hal := cLayoutFrom_aligned fs hpos 0 s hs
  obtain ⟨-, h2⟩ := (cLayoutFrom_bounds fs hpos 0).2 s hs
  omega

-- Closed layout instances cross-checked with real rustc `repr(C)` in the differential harness
theorem layout_S1_u8_u64_u16 :
    cStructLayout [CField.mk 1 1, CField.mk 8 8, CField.mk 2 2] =
      ([CSlot.mk 0 1 1, CSlot.mk 8 8 8, CSlot.mk 16 2 2], 24) := by decide

theorem layout_S2_u64_u8_u64 :
    cStructLayout [CField.mk 8 8, CField.mk 1 1, CField.mk 8 8] =
      ([CSlot.mk 0 8 8, CSlot.mk 8 1 1, CSlot.mk 16 8 8], 24) := by decide

theorem layout_S3_u32_u128_u8 :
    cStructLayout [CField.mk 4 4, CField.mk 16 16, CField.mk 1 1] =
      ([CSlot.mk 0 4 4, CSlot.mk 16 16 16, CSlot.mk 32 1 1], 48) := by decide

end BorrowAllocProof
