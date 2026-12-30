namespace ResearchStackedBorrows

abbrev Tag := Nat

inductive SBPerm where
  | unique
  | sharedRW
  | sharedRO
  | disabled
deriving DecidableEq

structure SBItem where
  tag : Tag
  perm : SBPerm
  guarded : Bool
deriving DecidableEq

abbrev SBStack := List SBItem

def canReadPerm : SBPerm → Bool
  | .unique => true
  | .sharedRW => true
  | .sharedRO => true
  | .disabled => false

def canWritePerm : SBPerm → Bool
  | .unique => true
  | .sharedRW => true
  | .sharedRO => false
  | .disabled => false

def accessRead : SBStack → Tag → Option SBStack
  | [], _ => none
  | i :: rest, tag =>
      if i.tag = tag then
        if canReadPerm i.perm then some (i :: rest) else none
      else
        match accessRead rest tag with
        | none => none
        | some rest' => some (i :: rest')

def accessWrite : SBStack → Tag → Option SBStack
  | [], _ => none
  | i :: rest, tag =>
      if i.tag = tag then
        if canWritePerm i.perm then some (i :: rest) else none
      else
        match accessWrite rest tag with
        | none => none
        | some rest' => some ({ i with perm := SBPerm.disabled } :: rest')

def SBStack.retag (s : SBStack) (tag : Tag) (perm : SBPerm) (prot : Bool := false) : SBStack :=
  { tag := tag, perm := perm, guarded := prot } :: s

def SBStack.pop : SBStack → Option SBStack
  | [] => none
  | i :: rest => if i.guarded then none else some rest

theorem accessRead_self_eq (i : SBItem) (rest : SBStack) (tag : Tag)
    (htag : i.tag = tag) :
    accessRead (i :: rest) tag =
      if canReadPerm i.perm then some (i :: rest) else none := by
  simp [accessRead, htag]

theorem accessWrite_self_eq (i : SBItem) (rest : SBStack) (tag : Tag)
    (htag : i.tag = tag) :
    accessWrite (i :: rest) tag =
      if canWritePerm i.perm then some (i :: rest) else none := by
  simp [accessWrite, htag]

theorem accessWrite_unique_ok (i : SBItem) (rest : SBStack) (tag : Tag)
    (htag : i.tag = tag) (hperm : i.perm = SBPerm.unique) :
    accessWrite (i :: rest) tag = some (i :: rest) := by
  simp [accessWrite, htag, hperm, canWritePerm]

theorem accessWrite_sharedRW_ok (i : SBItem) (rest : SBStack) (tag : Tag)
    (htag : i.tag = tag) (hperm : i.perm = SBPerm.sharedRW) :
    accessWrite (i :: rest) tag = some (i :: rest) := by
  simp [accessWrite, htag, hperm, canWritePerm]

theorem accessWrite_sharedRO_denied (i : SBItem) (rest : SBStack) (tag : Tag)
    (htag : i.tag = tag) (hperm : i.perm = SBPerm.sharedRO) :
    accessWrite (i :: rest) tag = none := by
  simp [accessWrite, htag, hperm, canWritePerm]

theorem accessWrite_disabled_denied (i : SBItem) (rest : SBStack) (tag : Tag)
    (htag : i.tag = tag) (hperm : i.perm = SBPerm.disabled) :
    accessWrite (i :: rest) tag = none := by
  simp [accessWrite, htag, hperm, canWritePerm]

theorem accessRead_disabled_denied (i : SBItem) (rest : SBStack) (tag : Tag)
    (htag : i.tag = tag) (hperm : i.perm = SBPerm.disabled) :
    accessRead (i :: rest) tag = none := by
  simp [accessRead, htag, hperm, canReadPerm]

theorem accessRead_sharedRO_ok (i : SBItem) (rest : SBStack) (tag : Tag)
    (htag : i.tag = tag) (hperm : i.perm = SBPerm.sharedRO) :
    accessRead (i :: rest) tag = some (i :: rest) := by
  simp [accessRead, htag, hperm, canReadPerm]

theorem accessWrite_disables_above (above : SBItem) (rest rest' : SBStack) (tag : Tag)
    (hne : above.tag ≠ tag)
    (hres : accessWrite rest tag = some rest') :
    accessWrite (above :: rest) tag = some ({ above with perm := SBPerm.disabled } :: rest') := by
  simp [accessWrite, hne, hres]

theorem accessRead_above_after_write_denied (above target : SBItem) (rest : SBStack) :
    accessRead ({ above with perm := SBPerm.disabled } :: target :: rest) above.tag = none := by
  simp [accessRead, canReadPerm]

theorem retag_unique_write_ok (s : SBStack) (tag : Tag) :
    accessWrite (s.retag tag SBPerm.unique) tag = some (s.retag tag SBPerm.unique) := by
  simp [SBStack.retag, accessWrite, canWritePerm]

theorem retag_sharedRO_read_ok (s : SBStack) (tag : Tag) :
    accessRead (s.retag tag SBPerm.sharedRO) tag = some (s.retag tag SBPerm.sharedRO) := by
  simp [SBStack.retag, accessRead, canReadPerm]

theorem retag_sharedRO_write_denied (s : SBStack) (tag : Tag) :
    accessWrite (s.retag tag SBPerm.sharedRO) tag = none := by
  simp [SBStack.retag, accessWrite, canWritePerm]

theorem pop_guarded_denied (i : SBItem) (rest : SBStack) (hguard : i.guarded = true) :
    SBStack.pop (i :: rest) = none := by
  simp [SBStack.pop, hguard]

theorem pop_unguarded (i : SBItem) (rest : SBStack) (hguard : i.guarded = false) :
    SBStack.pop (i :: rest) = some rest := by
  simp [SBStack.pop, hguard]

theorem retag_pop_restores (s : SBStack) (tag : Tag) (perm : SBPerm) :
    SBStack.pop (s.retag tag perm false) = some s := by
  simp [SBStack.retag, SBStack.pop]

theorem accessRead_length (s : SBStack) (tag : Tag) (s' : SBStack)
    (h : accessRead s tag = some s') : s'.length = s.length := by
  induction s generalizing s' with
  | nil => simp [accessRead] at h
  | cons i rest ih =>
      simp only [accessRead] at h
      by_cases htag : i.tag = tag
      · simp only [htag, ↓reduceIte] at h
        by_cases hcan : canReadPerm i.perm = true
        · simp only [hcan, ↓reduceIte] at h
          injection h with hs'
          subst hs'
          rfl
        · have hcan' : canReadPerm i.perm = false := by
            cases hb : canReadPerm i.perm <;> simp_all
          simp [hcan'] at h
      · simp only [htag, ↓reduceIte] at h
        cases hrec : accessRead rest tag with
        | none => simp [hrec] at h
        | some rest' =>
            simp only [hrec] at h
            injection h with hs'
            subst hs'
            simp [ih rest' hrec]

theorem accessWrite_length (s : SBStack) (tag : Tag) (s' : SBStack)
    (h : accessWrite s tag = some s') : s'.length = s.length := by
  induction s generalizing s' with
  | nil => simp [accessWrite] at h
  | cons i rest ih =>
      simp only [accessWrite] at h
      by_cases htag : i.tag = tag
      · simp only [htag, ↓reduceIte] at h
        by_cases hcan : canWritePerm i.perm = true
        · simp only [hcan, ↓reduceIte] at h
          injection h with hs'
          subst hs'
          rfl
        · have hcan' : canWritePerm i.perm = false := by
            cases hb : canWritePerm i.perm <;> simp_all
          simp [hcan'] at h
      · simp only [htag, ↓reduceIte] at h
        cases hrec : accessWrite rest tag with
        | none => simp [hrec] at h
        | some rest' =>
            simp only [hrec] at h
            injection h with hs'
            subst hs'
            simp [ih rest' hrec]

end ResearchStackedBorrows
