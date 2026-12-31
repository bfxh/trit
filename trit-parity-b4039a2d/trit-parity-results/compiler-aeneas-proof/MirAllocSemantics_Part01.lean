import Aeneas

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 20000000
set_option maxRecDepth 32768

namespace MirAlloc
abbrev W := BitVec 64

inductive PStep where
  | deref | field (idx : Nat) | variant (tag : Nat) | indexLocal (slot : Nat)
  deriving Repr, DecidableEq

structure PRef where
  baseAddr : Nat
  path : List PStep
  localRoot : Bool
  deriving Repr, DecidableEq

structure PPlace where
  slot : Nat
  steps : List PStep
  deriving Repr, DecidableEq

inductive MVal where
  | undef
  | u (x : W)
  | u32 (x : BitVec 32)
  | b (x : Bool)
  | ptr (r : PRef)
  | fat (dataAddr : Nat) (lenW : W)
  | prod (fields : List MVal)
  | opt (o : Option MVal)
  | en (tag : Nat) (fs : List MVal)
  deriving Repr, BEq

inductive CastK where
  | transmutePtr | transmuteInt | ptrToPtr | intToInt
  deriving Repr, DecidableEq

inductive BOp where
  | add | addUnchecked | addWithOverflow | mulWithOverflow | sub | rem | div | shl
  | bitOr | bitAnd | eq | lt | gt | le | offset
  deriving Repr, DecidableEq

inductive RVExtra where
  | constMax
  | constUnit
  | constAlign8
  | constOptNone
  | ptrConst (a : Nat)
  | constB (b : Bool)
  | en0 (tag : Nat)
  deriving Repr, DecidableEq

inductive RV where
  | extra (e : RVExtra)
  | constN (n : Nat)
  | readP (p : PPlace)
  | addrP (p : PPlace)
  | disc (p : PPlace)
  | optSome (e : RV)
  | en1 (tag : Nat) (a : RV)
  | en2 (tag : Nat) (a b : RV)
  | prod1 (a : RV)
  | prod2 (a b : RV)
  | prod3 (a b c : RV)
  | cast (ck : CastK) (e : RV)
  | bin (bop : BOp) (a b : RV)
  | bitNot (e : RV)
  | notBool (e : RV)
  | rawSlice (a b : RV)
  deriving Repr, DecidableEq

inductive DropKind where
  | dkOptVec | dkVec
  deriving Repr, DecidableEq

inductive St where
  | assignP (p : PPlace) (e : RV)
  | assume (e : RV)
  | dropS (dk : DropKind) (p : PPlace)
  deriving Repr, DecidableEq

inductive CallKindA where
  | ctFuncA (fid : Nat)
  | ctRustAlloc | ctNoAllocShim | ctGrowOne | ctHandleError | ctColdPath
  deriving Repr, DecidableEq

inductive UTarget where
  | uContinue | uUnreachable | uBlock (lbl : Nat) | uTerminate
  deriving Repr, DecidableEq

inductive Tm where
  | ret
  | goto (t : Nat)
  | switchInt (e : RV) (cases : List (Nat × Nat)) (oth : Nat)
  | unreachable
  | resume
  | assertTerm (e : RV) (succ : Nat) (uw : UTarget)
  | dropT (dk : DropKind) (p : PPlace) (target : Nat) (uw : UTarget)
  | callA (ck : CallKindA) (args : List RV) (dest : Nat) (target : Option Nat) (uw : UTarget)
  deriving Repr, DecidableEq

structure Blk where
  label : Nat
  cleanup : Bool
  stmts : List St
  term : Tm
  deriving Repr, DecidableEq

structure Func where
  fid : Nat
  params : List Nat
  entry : Nat
  blocks : List Blk
  deriving Repr, DecidableEq

structure UwState where
  code : Nat
  cblocks : List Nat
  drops : List Nat
  deriving Repr, DecidableEq

/-- Shared machine state: byte-address `mem`, live heap block table `(base, byteSize)`,
monotonic bump `nextPtr` (never recycled on free), and append-only allocation/deallocation logs. -/

structure MState where
  mem : List (Nat × MVal)
  live : List (Nat × Nat)
  nextPtr : Nat
  allocLog : List (Nat × Nat)
  freeLog : List (Nat × Nat)
  deriving Repr, BEq

inductive Outcome where
  | ok (v : MVal) (s : MState)
  | panicked (code : Nat) (cblocks : List Nat) (drops : List Nat) (s : MState)
  | ub (code : Nat) (s : MState)
  | terminated (code : Nat) (s : MState)
  | outOfBudget (s : MState)
  deriving Repr, BEq

inductive StRes where
  | sOk (locs : List (Nat × MVal)) (s : MState) (uw : UwState)
  | sUb (code : Nat) (s : MState)
  deriving Repr, BEq

inductive DropRes where
  | dOk (locs : List (Nat × MVal)) (s : MState)
  | dUb (code : Nat) (s : MState)
  deriving Repr, BEq

inductive CallRes where
  | cOk (retVal : MVal) (locsAfter : List (Nat × MVal)) (s : MState)
  | cPan (code : Nat) (cblocks : List Nat) (drops : List Nat) (s : MState)
  | cUb (code : Nat) (s : MState)
  | cTerm (code : Nat) (s : MState)
  deriving Repr, BEq

def HEAP_LO : Nat := 4294967296

def DANGLING_U64_PTR : Nat := 8

def ISIZE_MAX : Nat := 9223372036854775807

def MAX_LAYOUT_SZ : Nat := 9223372036854775800

def MAX_CAP_U64 : Nat := 1152921504606846975

def UB_UNREACH : Nat := 900001

def UB_ASSUME : Nat := 900002

def UB_BADVAL : Nat := 900003

def UB_ALLOC_LAYOUT : Nat := 900020

def UB_FREE_INVALID : Nat := 900021

def UB_DROP_BADVAL : Nat := 900022

def UB_UNWIND_UNREACH_BASE : Nat := 950000

def PC_ASSERT_BASE : Nat := 7000

def PC_ALLOC_ABORT : Nat := 700100

def PC_CAP_OVERFLOW : Nat := 700101

def PC_TERM_BASE : Nat := 700200

def FID_AND : Nat := 6000

def FID_OR : Nat := 6001

def FID_REPL : Nat := 6002

def nthOpt {α : Type _} (l : List α) (j : Nat) : Option α :=
  match l, j with
  | [], _ => none
  | x :: _, 0 => some x
  | _ :: xs, j + 1 => nthOpt xs j

def setLocal (locs : List (Nat × MVal)) (k : Nat) (v : MVal) : List (Nat × MVal) := (k, v) :: locs

def lookupL (locs : List (Nat × MVal)) (k : Nat) : Option MVal :=
  match locs with
  | [] => none
  | (j, v) :: rest => if j = k then some v else lookupL rest k

theorem lookupL_set_self (locs : List (Nat × MVal)) (k : Nat) (v : MVal) :
    lookupL (setLocal locs k v) k = some v := by
  simp [lookupL, setLocal]

theorem lookupL_set_ne (locs : List (Nat × MVal)) (k j : Nat) (v : MVal) (h : k ≠ j) :
    lookupL (setLocal locs k v) j = lookupL locs j := by
  simp [lookupL, setLocal, h]

def setNth {α : Type _} (l : List α) (i : Nat) (x : α) : Option (List α) :=
  match l, i with
  | [], _ => none
  | _ :: xs, 0 => some (x :: xs)
  | y :: xs, j + 1 =>
      match setNth xs j x with
      | some tail' => some (y :: tail')
      | none => none

def getField (v : MVal) (idx : Nat) : Option MVal :=
  match v with
  | .prod fs => nthOpt fs idx
  | _ => none

def projVariant (tag : Nat) (v : MVal) : Option MVal :=
  match v with
  | .opt (some x) => if tag = 1 then some (.prod [x]) else none
  | .en t fs => if t = tag then some (.prod fs) else none
  | _ => none

def pairInLive (live : List (Nat × Nat)) (base byteSize : Nat) : Bool :=
  match live with
  | [] => false
  | (b, sz) :: rest => if b == base && sz == byteSize then true else pairInLive rest base byteSize

def heapWordInLive (live : List (Nat × Nat)) (addr : Nat) : Bool :=
  match live with
  | [] => false
  | (b, sz) :: rest => if b ≤ addr && addr + 8 ≤ b + sz then true else heapWordInLive rest addr

def heapAddrOk (live : List (Nat × Nat)) (addr : Nat) : Bool :=
  if addr < HEAP_LO then true else heapWordInLive live addr

def readPurePath (v : MVal) (path : List PStep) : Option MVal :=
  match path with
  | [] => some v
  | st :: rest =>
      match st with
      | .field idx =>
          match getField v idx with
          | some nv => readPurePath nv rest
          | none => none
      | .variant tag =>
          match projVariant tag v with
          | some nv => readPurePath nv rest
          | none => none
      | .deref => none
      | .indexLocal _ => none

def readAtRef (s : MState) (locs : List (Nat × MVal)) (r : PRef) : Option MVal :=
  if r.localRoot then
    match lookupL locs r.baseAddr with
    | some bv => readPurePath bv r.path
    | none => none
  else if !heapAddrOk s.live r.baseAddr then none
  else
    match lookupL s.mem r.baseAddr with
    | some bv => readPurePath bv r.path
    | none => none

def addPath (curP : Option PRef) (st : PStep) : Option PRef :=
  match curP with
  | some cp => some ⟨cp.baseAddr, cp.path ++ [st], cp.localRoot⟩
  | none => none

def goPlace (s : MState) (locs : List (Nat × MVal))
    (curP : Option PRef) (sliceBase : Option Nat) (curVal : MVal) (steps : List PStep) :
    Option (Option PRef × MVal) :=
  match steps with
  | [] => some (curP, curVal)
  | st :: rest =>
      match st with
      | .field idx =>
          match getField curVal idx with
          | some nv => goPlace s locs (addPath curP (.field idx)) sliceBase nv rest
          | none => none
      | .variant tag =>
          match projVariant tag curVal with
          | some nv => goPlace s locs (addPath curP (.variant tag)) sliceBase nv rest
          | none => none
      | .deref =>
          match curVal with
          | .ptr r =>
              match readAtRef s locs r with
              | some nv => goPlace s locs (some r) none nv rest
              | none => none
          | .fat sb _ => goPlace s locs (some ⟨sb, [], false⟩) (some sb) curVal rest
          | _ => none
      | .indexLocal sl =>
          match sliceBase, lookupL locs sl with
          | some sb, some (.u idxW) =>
              let na := sb + 8 * idxW.toNat
              if !heapAddrOk s.live na then none
              else
                match lookupL s.mem na with
                | some nv => goPlace s locs (some ⟨na, [], false⟩) sliceBase nv rest
                | none => none
          | _, _ => none

def readPlace (s : MState) (locs : List (Nat × MVal)) (p : PPlace) : Option MVal :=
  match lookupL locs p.slot with
  | some v0 =>
      match goPlace s locs (some ⟨p.slot, [], true⟩) none v0 p.steps with
      | some (_, v) => some v
      | none => none
  | none => none

def addrOfPlace (s : MState) (locs : List (Nat × MVal)) (p : PPlace) : Option MVal :=
  match lookupL locs p.slot with
  | some v0 =>
      match goPlace s locs (some ⟨p.slot, [], true⟩) none v0 p.steps with
      | some (cp, val) =>
          match val with
          | .fat _ _ => some val
          | _ =>
              match cp with
              | some rp => some (.ptr rp)
              | none => none
      | none => none
  | none => none

def updateMValPath (v : MVal) (path : List PStep) (nv : MVal) : Option MVal :=
  match path with
  | [] => some nv
  | st :: rest =>
      match st with
      | .field idx =>
          match v with
          | .prod fs =>
              match nthOpt fs idx with
              | some fv =>
                  match updateMValPath fv rest nv with
                  | some nfv =>
                      match setNth fs idx nfv with
                      | some nfs => some (.prod nfs)
                      | none => none
                  | none => none
              | none => none
          | _ => none
      | .variant tag =>
          match v with
          | .opt (some inner) =>
              if tag == 1 then
                match updateMValPath (.prod [inner]) rest nv with
                | some (.prod [nx]) => some (.opt (some nx))
                | _ => none
              else none
          | .en t fs =>
              if t == tag then
                match updateMValPath (.prod fs) rest nv with
                | some (.prod nfs) => some (.en t nfs)
                | _ => none
              else none
          | _ => none
      | .deref => none
      | .indexLocal _ => none

inductive WTarget where
  | lLoc (slot : Nat) (path : List PStep)
  | lMem (r : PRef)
  deriving Repr

def wtAddStep (t : WTarget) (st : PStep) : WTarget :=
  match t with
  | .lLoc s ps => .lLoc s (ps ++ [st])
  | .lMem r => .lMem ⟨r.baseAddr, r.path ++ [st], r.localRoot⟩

end MirAlloc
