import MirAllocAst

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 200000000
set_option maxRecDepth 100000

namespace MirAlloc

theorem natBeq_iff (a b : Nat) : (a == b) = true ↔ a = b := by simp

theorem notNatBeq_iff (a b : Nat) : (!(a == b)) = true ↔ a ≠ b := by simp

def natMemB (x : Nat) (l : List Nat) : Bool :=
  match l with
  | [] => false
  | y :: rest => (x == y) || natMemB x rest

theorem natMemB_iff (x : Nat) (l : List Nat) : natMemB x l = true ↔ x ∈ l := by
  induction l with
  | nil => simp [natMemB]
  | cons y ys ih =>
      simp only [natMemB, Bool.or_eq_true, natBeq_iff, List.mem_cons, ih]

theorem notNatMemB_iff (x : Nat) (l : List Nat) : (!natMemB x l) = true ↔ x ∉ l := by
  constructor
  · intro h hx
    have hm : natMemB x l = true := (natMemB_iff x l).mpr hx
    rw [hm] at h
    simp at h
  · intro hx
    cases h : natMemB x l with
    | true =>
        have hm : x ∈ l := (natMemB_iff x l).mp h
        exact absurd hm hx
    | false => rfl

def natNodupB (l : List Nat) : Bool :=
  match l with
  | [] => true
  | x :: rest => (!natMemB x rest) && natNodupB rest

theorem natNodupB_iff (l : List Nat) : natNodupB l = true ↔ l.Nodup := by
  induction l with
  | nil => simp [natNodupB]
  | cons x xs ih =>
      simp only [natNodupB, Bool.and_eq_true, notNatMemB_iff, List.nodup_cons, ih]

def pairBeqB (a b : Nat × Nat) : Bool := (a.1 == b.1) && (a.2 == b.2)

theorem pairBeqB_iff (a b : Nat × Nat) : pairBeqB a b = true ↔ a = b := by
  simp only [pairBeqB, Bool.and_eq_true, natBeq_iff, Prod.ext_iff]

def pairMemB (p : Nat × Nat) (l : List (Nat × Nat)) : Bool :=
  match l with
  | [] => false
  | q :: rest => pairBeqB p q || pairMemB p rest

theorem pairMemB_iff (p : Nat × Nat) (l : List (Nat × Nat)) : pairMemB p l = true ↔ p ∈ l := by
  induction l with
  | nil => simp [pairMemB]
  | cons q qs ih =>
      simp only [pairMemB, Bool.or_eq_true, pairBeqB_iff, List.mem_cons, ih]

def listAllB {α : Type _} (f : α → Bool) (l : List α) : Bool :=
  match l with
  | [] => true
  | x :: rest => f x && listAllB f rest

theorem listAllB_iff {α : Type _} (f : α → Bool) (l : List α) :
    listAllB f l = true ↔ ∀ x, x ∈ l → f x = true := by
  induction l with
  | nil => simp [listAllB]
  | cons a xs ih => simp [listAllB, ih, List.mem_cons, or_imp, forall_and]

-- Extractors

def optU64Nat (o : Option MVal) : Option Nat :=
  match o with
  | some (.u w) => some w.toNat
  | _ => none

def wordsWList (mem : List (Nat × MVal)) (base : Nat) (n : Nat) : Option (List W) :=
  match n with
  | 0 => some []
  | k + 1 =>
      match lookupL mem base, wordsWList mem (base + 8) k with
      | some (.u w), some ws => some (w :: ws)
      | _, _ => none

def vecInfo (v : MVal) : Option (Nat × Nat × Nat) :=
  match v with
  | .prod [buf, .u lw] =>
      match buf with
      | .prod [inner, _m] =>
          match inner with
          | .prod [.ptr r, .u cw, _al] => some (r.baseAddr, cw.toNat, lw.toNat)
          | _ => none
      | _ => none
  | _ => none

def optVecInfo (v : Option MVal) : Option (Option (Nat × Nat × Nat)) :=
  match v with
  | none => none
  | some (.opt none) => some none
  | some (.opt (some uv)) => (vecInfo uv).map (fun t => some t)
  | _ => none

def uoFlat (uo : Option (Nat × Nat × Nat)) : List Nat :=
  match uo with
  | none => [0, 0, 0, 0]
  | some (b, c, l) => [1, b, c, l]

def triFlat (mem : List (Nat × MVal)) (tAddr : Nat) : Option (List Nat) :=
  match lookupL mem tAddr with
  | some (.prod [lenV, onesV, unkV]) =>
      match optU64Nat (some lenV), vecInfo onesV, optVecInfo (some unkV) with
      | some ln, some (ob, oc, ol), some uo => some (ln :: ob :: oc :: ol :: uoFlat uo)
      | _, _, _ => none
  | _ => none

def isOkUnitRetB (v : MVal) : Bool :=
  match v with
  | .en 0 [.prod []] => true
  | _ => false

theorem isOkUnitRetB_iff (v : MVal) : isOkUnitRetB v = true ↔ v = .en 0 [.prod []] := by
  unfold isOkUnitRetB
  split <;> simp_all

def isShapeErrRetB (v : MVal) (l r : Nat) : Bool :=
  match v with
  | .en 1 [.prod [.u lw, .u rw]] => (lw == BitVec.ofNat 64 l) && (rw == BitVec.ofNat 64 r)
  | _ => false

theorem isShapeErrRetB_iff (v : MVal) (l r : Nat) :
    isShapeErrRetB v l r = true ↔ v = .en 1 [.prod [.u (BitVec.ofNat 64 l), .u (BitVec.ofNat 64 r)]] := by
  unfold isShapeErrRetB
  split <;> simp_all

def expTriFlat (bitLen onesLen : Nat) (expUnk : Option (List W)) : List Nat :=
  [bitLen, DO_SELF, onesLen, onesLen] ++
    (match expUnk with
     | none => [0, 0, 0, 0]
     | some xw => [1, HEAP_LO, onesLen, xw.length])

def unkWordsCheckB (sFin : MState) (expUnk : Option (List W)) : Bool :=
  match expUnk with
  | none => true
  | some xw => wordsWList sFin.mem HEAP_LO xw.length == some xw

def unkWordsProp (sFin : MState) (expUnk : Option (List W)) : Prop :=
  match expUnk with
  | none => True
  | some xw => wordsWList sFin.mem HEAP_LO xw.length = some xw

theorem unkWordsCheckB_iff (sFin : MState) (expUnk : Option (List W)) :
    unkWordsCheckB sFin expUnk = true ↔ unkWordsProp sFin expUnk := by
  cases expUnk <;> simp [unkWordsCheckB, unkWordsProp]

def otherUnkCheckB (memFin mem0 : List (Nat × MVal)) (u2 : Option (List W)) : Bool :=
  match u2 with
  | none => true
  | some ws => wordsWList memFin DU_OTHER ws.length == wordsWList mem0 DU_OTHER ws.length

def otherUnkProp (memFin mem0 : List (Nat × MVal)) (u2 : Option (List W)) : Prop :=
  match u2 with
  | none => True
  | some ws => wordsWList memFin DU_OTHER ws.length = wordsWList mem0 DU_OTHER ws.length

theorem otherUnkCheckB_iff (memFin mem0 : List (Nat × MVal)) (u2 : Option (List W)) :
    otherUnkCheckB memFin mem0 u2 = true ↔ otherUnkProp memFin mem0 u2 := by
  cases u2 <;> simp [otherUnkCheckB, otherUnkProp]

structure CaseInput where
  isOr : Bool
  bitLen1 : Nat
  ones1 : List W
  unk1 : Option (List W)
  bitLen2 : Nat
  ones2 : List W
  unk2 : Option (List W)
  algTag : Nat
  fuel : Nat
  deriving Repr

def bothBinB (u1 u2 : Option (List W)) : Bool := u1.isNone && u2.isNone

def expectedAllocCount (c : CaseInput) : Nat :=
  if bothBinB c.unk1 c.unk2 then 0
  else if c.ones1.length = 0 then 0 else 1

def s0Of (c : CaseInput) : MState :=
  makeInitS c.bitLen1 c.ones1 c.unk1 c.bitLen2 c.ones2 c.unk2

def runOfCase (c : CaseInput) : Outcome :=
  evalFn PROG c.fuel (if c.isOr then FID_OR else FID_AND) (s0Of c) (makeArgs c.algTag)

def heapAccountingB (s0 sFin : MState) : Bool :=
  natNodupB (sFin.live.map Prod.fst) &&
  natNodupB (sFin.allocLog.map Prod.fst) &&
  natNodupB (sFin.freeLog.map Prod.fst) &&
  listAllB (fun p => !natMemB p.1 (sFin.live.map Prod.fst)) sFin.freeLog &&
  listAllB (fun p => pairMemB p s0.live || pairMemB p sFin.allocLog) sFin.live &&
  listAllB (fun p => pairMemB p sFin.live || pairMemB p sFin.freeLog) s0.live &&
  listAllB (fun p => pairMemB p sFin.live || pairMemB p sFin.freeLog) sFin.allocLog

def heapAccountingProp (s0 sFin : MState) : Prop :=
  (sFin.live.map Prod.fst).Nodup ∧
  (sFin.allocLog.map Prod.fst).Nodup ∧
  (sFin.freeLog.map Prod.fst).Nodup ∧
  (∀ p, p ∈ sFin.freeLog → p.1 ∉ sFin.live.map Prod.fst) ∧
  (∀ p, p ∈ sFin.live → p ∈ s0.live ∨ p ∈ sFin.allocLog) ∧
  (∀ p, p ∈ s0.live → p ∈ sFin.live ∨ p ∈ sFin.freeLog) ∧
  (∀ p, p ∈ sFin.allocLog → p ∈ sFin.live ∨ p ∈ sFin.freeLog)

theorem heapAccountingB_iff (s0 sFin : MState) :
    heapAccountingB s0 sFin = true ↔ heapAccountingProp s0 sFin := by
  simp only [heapAccountingB, heapAccountingProp, Bool.and_eq_true, natNodupB_iff, listAllB_iff,
    notNatMemB_iff, pairMemB_iff, Bool.or_eq_true, and_assoc]

def otherLivePreservedB (s0 sFin : MState) (c : CaseInput) : Bool :=
  let capO2 := c.ones2.length
  let capU2 := match c.unk2 with | some ws => ws.length | none => 0
  let (l2, _) := sideEntries c.bitLen2 T_OTHER DO_OTHER c.ones2 capO2 DU_OTHER c.unk2 capU2
  listAllB (fun p => pairMemB p sFin.live) l2

def otherLivePreservedProp (s0 sFin : MState) (c : CaseInput) : Prop :=
  ∀ p, p ∈ s0.live → p.1 ≥ DO_OTHER → p ∈ sFin.live

-- Keep `other` liveness checked explicitly via fixed `other` live list passed in Prop too:
def otherLiveListOf (c : CaseInput) : List (Nat × Nat) :=
  let capO2 := c.ones2.length
  let capU2 := match c.unk2 with | some ws => ws.length | none => 0
  (sideEntries c.bitLen2 T_OTHER DO_OTHER c.ones2 capO2 DU_OTHER c.unk2 capU2).1

def otherLiveCheckB (sFin : MState) (c : CaseInput) : Bool :=
  listAllB (fun p => pairMemB p sFin.live) (otherLiveListOf c)

def otherLiveProp (sFin : MState) (c : CaseInput) : Prop :=
  ∀ p, p ∈ otherLiveListOf c → p ∈ sFin.live

theorem otherLiveCheckB_iff (sFin : MState) (c : CaseInput) :
    otherLiveCheckB sFin c = true ↔ otherLiveProp sFin c := by
  simp only [otherLiveCheckB, otherLiveProp, listAllB_iff, pairMemB_iff]

def okFieldsB (rv : MVal) (sFin s0 : MState) (c : CaseInput) (expOnes : List W) (expUnk : Option (List W)) : Bool :=
  isOkUnitRetB rv &&
  (triFlat sFin.mem T_SELF == some (expTriFlat c.bitLen1 c.ones1.length expUnk)) &&
  (wordsWList sFin.mem DO_SELF c.ones1.length == some expOnes) &&
  unkWordsCheckB sFin expUnk &&
  (triFlat sFin.mem T_OTHER == triFlat s0.mem T_OTHER) &&
  (wordsWList sFin.mem DO_OTHER c.ones2.length == wordsWList s0.mem DO_OTHER c.ones2.length) &&
  otherUnkCheckB sFin.mem s0.mem c.unk2 &&
  otherLiveCheckB sFin c &&
  heapAccountingB s0 sFin &&
  (sFin.allocLog.length == expectedAllocCount c)

def okFieldsProp (rv : MVal) (sFin s0 : MState) (c : CaseInput) (expOnes : List W) (expUnk : Option (List W)) : Prop :=
  rv = .en 0 [.prod []] ∧
  triFlat sFin.mem T_SELF = some (expTriFlat c.bitLen1 c.ones1.length expUnk) ∧
  wordsWList sFin.mem DO_SELF c.ones1.length = some expOnes ∧
  unkWordsProp sFin expUnk ∧
  triFlat sFin.mem T_OTHER = triFlat s0.mem T_OTHER ∧
  wordsWList sFin.mem DO_OTHER c.ones2.length = wordsWList s0.mem DO_OTHER c.ones2.length ∧
  otherUnkProp sFin.mem s0.mem c.unk2 ∧
  otherLiveProp sFin c ∧
  heapAccountingProp s0 sFin ∧
  sFin.allocLog.length = expectedAllocCount c

theorem okFieldsB_iff (rv : MVal) (sFin s0 : MState) (c : CaseInput) (expOnes : List W) (expUnk : Option (List W)) :
    okFieldsB rv sFin s0 c expOnes expUnk = true ↔ okFieldsProp rv sFin s0 c expOnes expUnk := by
  simp only [okFieldsB, okFieldsProp, Bool.and_eq_true, isOkUnitRetB_iff, unkWordsCheckB_iff,
    otherUnkCheckB_iff, otherLiveCheckB_iff, heapAccountingB_iff, natBeq_iff, beq_iff_eq, and_assoc]

def errFieldsB (rv : MVal) (sFin s0 : MState) (l r : Nat) : Bool :=
  isShapeErrRetB rv l r &&
  (sFin.live == s0.live) &&
  (sFin.allocLog == s0.allocLog) &&
  (sFin.freeLog == s0.freeLog) &&
  (sFin.nextPtr == s0.nextPtr) &&
  (triFlat sFin.mem T_SELF == triFlat s0.mem T_SELF) &&
  (triFlat sFin.mem T_OTHER == triFlat s0.mem T_OTHER)

def errFieldsProp (rv : MVal) (sFin s0 : MState) (l r : Nat) : Prop :=
  rv = .en 1 [.prod [.u (BitVec.ofNat 64 l), .u (BitVec.ofNat 64 r)]] ∧
  sFin.live = s0.live ∧
  sFin.allocLog = s0.allocLog ∧
  sFin.freeLog = s0.freeLog ∧
  sFin.nextPtr = s0.nextPtr ∧
  triFlat sFin.mem T_SELF = triFlat s0.mem T_SELF ∧
  triFlat sFin.mem T_OTHER = triFlat s0.mem T_OTHER

theorem errFieldsB_iff (rv : MVal) (sFin s0 : MState) (l r : Nat) :
    errFieldsB rv sFin s0 l r = true ↔ errFieldsProp rv sFin s0 l r := by
  simp only [errFieldsB, errFieldsProp, Bool.and_eq_true, isShapeErrRetB_iff, beq_iff_eq, and_assoc]

def checkOutcomeB (c : CaseInput) (res : Outcome) : Bool :=
  match res with
  | .ok rv sFin =>
      match refAssignSpec c.isOr c.ones1 c.unk1 c.ones2 c.unk2 c.bitLen1 c.bitLen2 c.algTag with
      | .shapeErr l r => errFieldsB rv sFin (s0Of c) l r
      | .ok expOnes expUnk => okFieldsB rv sFin (s0Of c) c expOnes expUnk
  | _ => false

def RunGoodOn (c : CaseInput) (res : Outcome) : Prop :=
  match res with
  | .ok rv sFin =>
      match refAssignSpec c.isOr c.ones1 c.unk1 c.ones2 c.unk2 c.bitLen1 c.bitLen2 c.algTag with
      | .shapeErr l r => errFieldsProp rv sFin (s0Of c) l r
      | .ok expOnes expUnk => okFieldsProp rv sFin (s0Of c) c expOnes expUnk
  | _ => False

theorem checkOutcomeB_iff (c : CaseInput) (res : Outcome) :
    checkOutcomeB c res = true ↔ RunGoodOn c res := by
  cases res with
  | ok rv sFin =>
      simp only [checkOutcomeB, RunGoodOn]
      cases refAssignSpec c.isOr c.ones1 c.unk1 c.ones2 c.unk2 c.bitLen1 c.bitLen2 c.algTag with
      | shapeErr l r => exact errFieldsB_iff rv sFin (s0Of c) l r
      | ok expOnes expUnk => exact okFieldsB_iff rv sFin (s0Of c) c expOnes expUnk
  | panicked _ _ _ _ => simp [checkOutcomeB, RunGoodOn]
  | ub _ _ => simp [checkOutcomeB, RunGoodOn]
  | terminated _ _ => simp [checkOutcomeB, RunGoodOn]
  | outOfBudget _ => simp [checkOutcomeB, RunGoodOn]

def checkCaseB (c : CaseInput) : Bool := checkOutcomeB c (runOfCase c)

def RunGood (c : CaseInput) : Prop := RunGoodOn c (runOfCase c)

theorem checkCaseB_sound (c : CaseInput) (h : checkCaseB c = true) : RunGood c :=
  (checkOutcomeB_iff c (runOfCase c)).mp h

end MirAlloc
