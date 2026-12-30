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

inductive RV where
  | constN (n : Nat)
  | constMax
  | constUnit
  | constAlign8
  | constOptNone
  | ptrConst (a : Nat)
  | constB (b : Bool)
  | readP (p : PPlace)
  | addrP (p : PPlace)
  | disc (p : PPlace)
  | optSome (e : RV)
  | en0 (tag : Nat)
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

def goWTarget (s : MState) (locs : List (Nat × MVal))
    (curT : WTarget) (sliceBase : Option Nat) (curVal : MVal) (steps : List PStep) : Option WTarget :=
  match steps with
  | [] => some curT
  | st :: rest =>
      match st with
      | .field idx =>
          match getField curVal idx with
          | some nv => goWTarget s locs (wtAddStep curT (.field idx)) sliceBase nv rest
          | none => none
      | .variant tag =>
          match projVariant tag curVal with
          | some nv => goWTarget s locs (wtAddStep curT (.variant tag)) sliceBase nv rest
          | none => none
      | .deref =>
          match curVal with
          | .ptr r =>
              match readAtRef s locs r with
              | some nv => goWTarget s locs (.lMem r) none nv rest
              | none => none
          | .fat sb _ => goWTarget s locs (.lMem ⟨sb, [], false⟩) (some sb) curVal rest
          | _ => none
      | .indexLocal sl =>
          match sliceBase, lookupL locs sl with
          | some sb, some (.u idxW) =>
              let na := sb + 8 * idxW.toNat
              if !heapAddrOk s.live na then none
              else
                match lookupL s.mem na with
                | some nv => goWTarget s locs (.lMem ⟨na, [], false⟩) sliceBase nv rest
                | none => none
          | _, _ => none

def storeAtRef (s : MState) (locs : List (Nat × MVal)) (r : PRef) (nv : MVal) :
    Option (List (Nat × MVal) × MState) :=
  if r.localRoot then
    match lookupL locs r.baseAddr with
    | some lv =>
        match updateMValPath lv r.path nv with
        | some nlv => some (setLocal locs r.baseAddr nlv, s)
        | none => none
    | none => none
  else if !heapAddrOk s.live r.baseAddr then none
  else
    match lookupL s.mem r.baseAddr with
    | some bv =>
        match updateMValPath bv r.path nv with
        | some nbv => some (locs, { s with mem := setLocal s.mem r.baseAddr nbv })
        | none => none
    | none => none

def applyStore (s : MState) (locs : List (Nat × MVal)) (p : PPlace) (nv : MVal) :
    Option (List (Nat × MVal) × MState) :=
  match p.steps with
  | [] => some (setLocal locs p.slot nv, s)
  | _ :: _ =>
      match lookupL locs p.slot with
      | some v0 =>
          match goWTarget s locs (.lLoc p.slot []) none v0 p.steps with
          | some (.lLoc slot path) =>
              match lookupL locs slot with
              | some lv =>
                  match updateMValPath lv path nv with
                  | some nlv => some (setLocal locs slot nlv, s)
                  | none => none
              | none => none
          | some (.lMem r) => storeAtRef s locs r nv
          | none => none
      | none => none

theorem applyStore_local_nil (s : MState) (locs : List (Nat × MVal)) (k : Nat) (nv : MVal) :
    applyStore s locs ⟨k, []⟩ nv = some (setLocal locs k nv, s) := by rfl

def evalBin (bop : BOp) (va vb : MVal) : Option MVal :=
  match bop with
  | .add | .addUnchecked =>
      match va, vb with
      | .u x, .u y => some (.u (x + y))
      | _, _ => none
  | .sub =>
      match va, vb with
      | .u x, .u y => some (.u (x - y))
      | _, _ => none
  | .addWithOverflow =>
      match va, vb with
      | .u x, .u y =>
          let sNat := x.toNat + y.toNat
          some (.prod [.u (x + y), .b (decide (sNat ≥ 18446744073709551616))])
      | _, _ => none
  | .mulWithOverflow =>
      match va, vb with
      | .u x, .u y =>
          let sNat := x.toNat * y.toNat
          some (.prod [.u (BitVec.ofNat 64 sNat), .b (decide (sNat ≥ 18446744073709551616))])
      | _, _ => none
  | .rem =>
      match va, vb with
      | .u x, .u y => if y.toNat == 0 then none else some (.u (BitVec.ofNat 64 (x.toNat % y.toNat)))
      | _, _ => none
  | .div =>
      match va, vb with
      | .u x, .u y => if y.toNat == 0 then none else some (.u (BitVec.udiv x y))
      | _, _ => none
  | .shl =>
      match va, vb with
      | .u x, .u y => some (.u (BitVec.shiftLeft x y.toNat))
      | _, _ => none
  | .bitOr =>
      match va, vb with
      | .u x, .u y => some (.u (BitVec.or x y))
      | _, _ => none
  | .bitAnd =>
      match va, vb with
      | .u x, .u y => some (.u (BitVec.and x y))
      | _, _ => none
  | .eq =>
      match va, vb with
      | .u x, .u y => some (.b (x.toNat == y.toNat))
      | .ptr x, .ptr y => some (.b (decide (x = y)))
      | _, _ => none
  | .lt =>
      match va, vb with
      | .u x, .u y => some (.b (decide (x.toNat < y.toNat)))
      | _, _ => none
  | .le =>
      match va, vb with
      | .u x, .u y => some (.b (decide (x.toNat ≤ y.toNat)))
      | _, _ => none
  | .gt =>
      match va, vb with
      | .u x, .u y => some (.b (decide (x.toNat > y.toNat)))
      | _, _ => none
  | .offset =>
      match va, vb with
      | .ptr r, .u cnt => some (.ptr ⟨r.baseAddr + 8 * cnt.toNat, r.path, r.localRoot⟩)
      | _, _ => none

def evalR (s : MState) (locs : List (Nat × MVal)) (e : RV) : Option MVal :=
  match e with
  | .constN n => some (.u (BitVec.ofNat 64 n))
  | .constMax => some (.u (BitVec.ofNat 64 18446744073709551615))
  | .constUnit => some (.prod [])
  | .constAlign8 => some (.u (BitVec.ofNat 64 8))
  | .constOptNone => some (.opt none)
  | .ptrConst a => some (.ptr ⟨a, [], false⟩)
  | .constB b => some (.b b)
  | .readP p => readPlace s locs p
  | .addrP p => addrOfPlace s locs p
  | .disc p =>
      match readPlace s locs p with
      | some (.opt o) => some (.u (if o.isSome then 1#64 else 0#64))
      | some (.en t _) => some (.u (BitVec.ofNat 64 t))
      | _ => none
  | .optSome e1 =>
      match evalR s locs e1 with
      | some v => some (.opt (some v))
      | none => none
  | .en0 tag => some (.en tag [])
  | .en1 tag a =>
      match evalR s locs a with
      | some va => some (.en tag [va])
      | none => none
  | .en2 tag a b =>
      match evalR s locs a, evalR s locs b with
      | some va, some vb => some (.en tag [va, vb])
      | _, _ => none
  | .prod1 a =>
      match evalR s locs a with
      | some va => some (.prod [va])
      | none => none
  | .prod2 a b =>
      match evalR s locs a, evalR s locs b with
      | some va, some vb => some (.prod [va, vb])
      | _, _ => none
  | .prod3 a b c =>
      match evalR s locs a, evalR s locs b, evalR s locs c with
      | some va, some vb, some vc => some (.prod [va, vb, vc])
      | _, _, _ => none
  | .cast ck e1 =>
      match evalR s locs e1 with
      | some v =>
          match ck with
          | .transmutePtr =>
              match v with
              | .ptr _ => some v
              | .fat _ _ => some v
              | _ => none
          | .transmuteInt =>
              match v with
              | .u _ => some v
              | .u32 x => some (.u (BitVec.ofNat 64 x.toNat))
              | .ptr r => some (.u (BitVec.ofNat 64 r.baseAddr))
              | _ => none
          | .ptrToPtr =>
              match v with
              | .ptr _ => some v
              | .fat a _ => some (.ptr ⟨a, [], false⟩)
              | _ => none
          | .intToInt =>
              match v with
              | .u32 x => some (.u (BitVec.ofNat 64 x.toNat))
              | .u x => some (.u x)
              | _ => none
      | none => none
  | .bin bop a b =>
      match evalR s locs a, evalR s locs b with
      | some va, some vb => evalBin bop va vb
      | _, _ => none
  | .bitNot e1 =>
      match evalR s locs e1 with
      | some (.u w) => some (.u (BitVec.not w))
      | some (.b b) => some (.b (!b))
      | _ => none
  | .notBool e1 =>
      match evalR s locs e1 with
      | some (.b b) => some (.b (!b))
      | _ => none
  | .rawSlice a b =>
      match evalR s locs a, evalR s locs b with
      | some (.ptr r), some (.u lw) => some (.fat r.baseAddr lw)
      | _, _ => none

def evalRList (s : MState) (locs : List (Nat × MVal)) (es : List RV) : Option (List MVal) :=
  match es with
  | [] => some []
  | e :: rest =>
      match evalR s locs e, evalRList s locs rest with
      | some v, some vs => some (v :: vs)
      | _, _ => none

def uninitWordsFrom (cur : Nat) (n : Nat) : List (Nat × MVal) :=
  match n with
  | 0 => []
  | k + 1 => (cur, .undef) :: uninitWordsFrom (cur + 8) k

def alignUp (a al : Nat) : Nat :=
  if al = 0 then a else ((a + al - 1) / al) * al

def freeBlock (s : MState) (base byteSize : Nat) : Option MState :=
  if byteSize = 0 then some s
  else if !pairInLive s.live base byteSize then none
  else
    some {
      s with
      live := s.live.filter (fun q => !(q.1 == base))
      mem := uninitWordsFrom base (byteSize / 8) ++ s.mem
      freeLog := s.freeLog ++ [(base, byteSize)]
    }

def mallocBlock (s : MState) (byteSize al : Nat) : Nat × MState :=
  let b := alignUp s.nextPtr al
  (b, {
    s with
    live := (b, byteSize) :: s.live
    mem := uninitWordsFrom b (byteSize / 8) ++ s.mem
    nextPtr := b + byteSize
    allocLog := s.allocLog ++ [(b, byteSize)]
  })

def vecPtrCap (v : MVal) : Option (Nat × Nat) :=
  match v with
  | .prod [buf, _lenV] =>
      match buf with
      | .prod [inner, _m] =>
          match inner with
          | .prod [ptrV, capV, _al] =>
              match ptrV, capV with
              | .ptr r, .u cw => some (r.baseAddr, cw.toNat)
              | _, _ => none
          | _ => none
      | _ => none
  | _ => none

def freeVecVal (s : MState) (v : MVal) : Option MState :=
  match vecPtrCap v with
  | some (base, cap) => if cap = 0 then some s else freeBlock s base (cap * 8)
  | none => none

def doDrop (s : MState) (locs : List (Nat × MVal)) (dk : DropKind) (p : PPlace) : DropRes :=
  match readPlace s locs p with
  | none => .dUb UB_DROP_BADVAL s
  | some v =>
      let targetOpt : Option MVal :=
        match dk with
        | .dkOptVec =>
            match v with
            | .opt (some tv) => some tv
            | _ => none
        | .dkVec => some v
      match dk, v, targetOpt with
      | .dkOptVec, .opt none, _ =>
          match applyStore s locs p .undef with
          | some (l', s') => .dOk l' s'
          | none => .dUb UB_DROP_BADVAL s
      | _, _, some tv =>
          match vecPtrCap tv with
          | none => .dUb UB_DROP_BADVAL s
          | some _ =>
              match freeVecVal s tv with
              | none => .dUb UB_FREE_INVALID s
              | some s1 =>
                  match applyStore s1 locs p .undef with
                  | some (l', s') => .dOk l' s'
                  | none => .dUb UB_DROP_BADVAL s1
      | _, _, none => .dUb UB_DROP_BADVAL s

def copyWordsMem (srcMem : List (Nat × MVal)) (dstBase srcBase : Nat) (n : Nat) : Option (List (Nat × MVal)) :=
  match n with
  | 0 => some []
  | k + 1 =>
      match lookupL srcMem srcBase, copyWordsMem srcMem (dstBase + 8) (srcBase + 8) k with
      | some v, some tl => some ((dstBase, v) :: tl)
      | _, _ => none

def minNonZeroCapU64 (size : Nat) : Nat :=
  if size = 1 then 8 else if size ≤ 1024 then 4 else 1

def growOneCap (cap : Nat) : Nat :=
  max (max (2 * cap) (cap + 1)) (minNonZeroCapU64 8)

def growOneCall (locs : List (Nat × MVal)) (s : MState) (r : PRef) : CallRes :=
  match readAtRef s locs r with
  | none => .cUb UB_BADVAL s
  | some rv =>
      match rv with
      | .prod [inner, _marker] =>
          match inner with
          | .prod [ptrV, capV, _al] =>
              match ptrV, capV with
              | .ptr pr, .u capW =>
                  let oldBase := pr.baseAddr
                  let cap := capW.toNat
                  let newCap := growOneCap cap
                  if newCap > MAX_CAP_U64 then .cPan PC_CAP_OVERFLOW [] [] s
                  else
                    let newSize := newCap * 8
                    let (newBase, sa) := mallocBlock s newSize 8
                    match copyWordsMem s.mem newBase oldBase cap with
                    | none => .cUb UB_BADVAL s
                    | some cp =>
                        let sb : MState := { sa with mem := cp ++ sa.mem }
                        let scOpt : Option MState := if cap > 0 then freeBlock sb oldBase (cap * 8) else some sb
                        match scOpt with
                        | none => .cUb UB_FREE_INVALID sb
                        | some sc =>
                            match updateMValPath rv [.field 0, .field 0] (.ptr ⟨newBase, [], false⟩) with
                            | none => .cUb UB_BADVAL sc
                            | some nv1 =>
                                match updateMValPath nv1 [.field 0, .field 1] (.u (BitVec.ofNat 64 newCap)) with
                                | none => .cUb UB_BADVAL sc
                                | some nv2 =>
                                    match storeAtRef sc locs r nv2 with
                                    | none => .cUb UB_BADVAL sc
                                    | some (locs2, s2) => .cOk (.prod []) locs2 s2
              | _, _ => .cUb UB_BADVAL s
          | _ => .cUb UB_BADVAL s
      | _ => .cUb UB_BADVAL s

def evalNonFnCall (ck : CallKindA) (vals : List MVal) (locs : List (Nat × MVal)) (s : MState) : CallRes :=
  match ck with
  | .ctRustAlloc =>
      match vals with
      | [.u szW, .u alW] =>
          let sz := szW.toNat
          let al := alW.toNat
          if sz = 0 || al = 0 || sz % al != 0 || (al &&& (al - 1)) != 0 || sz > MAX_LAYOUT_SZ then
            .cUb UB_ALLOC_LAYOUT s
          else
            let b := alignUp s.nextPtr al
            if b + sz ≥ 18446744073709551616 then .cUb UB_ALLOC_LAYOUT s
            else
              let (_b2, s2) := mallocBlock s sz al
              .cOk (.ptr ⟨b, [], false⟩) locs s2
      | _ => .cUb UB_ALLOC_LAYOUT s
  | .ctNoAllocShim => .cOk (.prod []) locs s
  | .ctColdPath => .cOk (.prod []) locs s
  | .ctGrowOne =>
      match vals with
      | [.ptr r] => growOneCall locs s r
      | _ => .cUb UB_BADVAL s
  | .ctHandleError =>
      match vals with
      | [.prod [kindV]] =>
          match kindV with
          | .en 0 _ => .cPan PC_CAP_OVERFLOW [] [] s
          | .en 1 _ => .cTerm PC_ALLOC_ABORT s
          | _ => .cUb UB_BADVAL s
      | _ => .cUb UB_BADVAL s
  | .ctFuncA _ => .cUb UB_BADVAL s

def findMBlock (lbl : Nat) (bs : List Blk) : Option Blk :=
  match bs with
  | [] => none
  | b :: rest => if b.label = lbl then some b else findMBlock lbl rest

def findMFunc (fid : Nat) (prog : List Func) : Option Func :=
  match prog with
  | [] => none
  | f :: rest => if f.fid = fid then some f else findMFunc fid rest

def switchTagOf (v : MVal) : Option Nat :=
  match v with
  | .u x => some x.toNat
  | .b b => some (if b then 1 else 0)
  | _ => none

def switchTarget (tag : Nat) (cases : List (Nat × Nat)) (otherwise : Nat) : Nat :=
  match cases with
  | [] => otherwise
  | (c, b) :: rest => if c = tag then b else switchTarget tag rest otherwise

def bindParams (ps : List Nat) (vs : List MVal) : Option (List (Nat × MVal)) :=
  match ps, vs with
  | [], [] => some []
  | p :: ps, v :: vs =>
      match bindParams ps vs with
      | some r => some ((p, v) :: r)
      | none => none
  | _, _ => none

def initLocals (fn : Func) (vals : List MVal) : Option (List (Nat × MVal)) := bindParams fn.params vals

def initUw : UwState := { code := 0, cblocks := [], drops := [] }

/-- Evaluate straight-line statements in a basic block (structural on `stmts`). -/
def evalStmts (stmts : List St) (locs : List (Nat × MVal)) (s : MState) (uw : UwState) : StRes :=
  match stmts with
  | [] => .sOk locs s uw
  | st :: rest =>
      match st with
      | .assignP p e =>
          match evalR s locs e with
          | some v =>
              match applyStore s locs p v with
              | some (locs', s') => evalStmts rest locs' s' uw
              | none => .sUb UB_BADVAL s
          | none => .sUb UB_BADVAL s
      | .assume e =>
          match evalR s locs e with
          | some (.b true) => evalStmts rest locs s uw
          | some (.b false) => .sUb UB_ASSUME s
          | _ => .sUb UB_BADVAL s
      | .dropS dk p =>
          match doDrop s locs dk p with
          | .dOk l' s' => evalStmts rest l' s' { uw with drops := uw.drops ++ [p.slot] }
          | .dUb c s' => .sUb c s'

/-- Budgeted block interpreter with explicit heap allocator state, Drop glue, and cross-function
MIR `Call` (`ctFuncA`) with unwind propagation. Pure structural recursion on `fuel`. -/
def evalBlocks (prog : List Func) (fuel : Nat) (fn : Func)
    (locs : List (Nat × MVal)) (s : MState) (cur : Nat) (uw : UwState) : Outcome :=
  match fuel with
  | 0 => .outOfBudget s
  | k + 1 =>
      match findMBlock cur fn.blocks with
      | none => .ub UB_BADVAL s
      | some blk =>
          match evalStmts blk.stmts locs s uw with
          | .sUb c s' => .ub c s'
          | .sOk l1 s1 uw1 =>
              match blk.term with
              | .ret =>
                  match lookupL l1 0 with
                  | some v => .ok v s1
                  | none => .ub UB_BADVAL s1
              | .goto t => evalBlocks prog k fn l1 s1 t uw1
              | .unreachable => .ub UB_UNREACH s1
              | .resume => .panicked uw1.code uw1.cblocks uw1.drops s1
              | .switchInt e cases oth =>
                  match evalR s1 l1 e with
                  | some v =>
                      match switchTagOf v with
                      | some tg => evalBlocks prog k fn l1 s1 (switchTarget tg cases oth) uw1
                      | none => .ub UB_BADVAL s1
                  | none => .ub UB_BADVAL s1
              | .assertTerm e succ uwT =>
                  match evalR s1 l1 e with
                  | some (.b true) => evalBlocks prog k fn l1 s1 succ uw1
                  | some (.b false) =>
                      let pc := PC_ASSERT_BASE + cur
                      match uwT with
                      | .uContinue => .panicked pc uw1.cblocks uw1.drops s1
                      | .uUnreachable => .ub (UB_UNWIND_UNREACH_BASE + pc) s1
                      | .uTerminate => .terminated (PC_TERM_BASE + pc) s1
                      | .uBlock lbl =>
                          evalBlocks prog k fn l1 s1 lbl
                            { code := pc, cblocks := uw1.cblocks ++ [lbl], drops := uw1.drops }
                  | _ => .ub UB_BADVAL s1
              | .dropT dk p target _uwT =>
                  match doDrop s1 l1 dk p with
                  | .dOk l' s' =>
                      evalBlocks prog k fn l' s' target { uw1 with drops := uw1.drops ++ [p.slot] }
                  | .dUb c s' => .ub c s'
              | .callA ck args dest targetOpt uwT =>
                  match evalRList s1 l1 args with
                  | none => .ub UB_BADVAL s1
                  | some vals =>
                      match ck with
                      | .ctFuncA cfid =>
                          match findMFunc cfid prog with
                          | none => .ub UB_BADVAL s1
                          | some cfn =>
                              match initLocals cfn vals with
                              | none => .ub UB_BADVAL s1
                              | some clocs =>
                                  match evalBlocks prog k cfn clocs s1 cfn.entry initUw with
                                  | .ok rv s2 =>
                                      match targetOpt with
                                      | some t => evalBlocks prog k fn (setLocal l1 dest rv) s2 t uw1
                                      | none => .ub UB_BADVAL s2
                                  | .ub c s2 => .ub c s2
                                  | .outOfBudget s2 => .outOfBudget s2
                                  | .terminated c s2 => .terminated c s2
                                  | .panicked pc cb ds s2 =>
                                      match uwT with
                                      | .uContinue => .panicked pc cb ds s2
                                      | .uUnreachable => .ub (UB_UNWIND_UNREACH_BASE + pc) s2
                                      | .uTerminate => .terminated (PC_TERM_BASE + pc) s2
                                      | .uBlock lbl =>
                                          evalBlocks prog k fn l1 s2 lbl
                                            { code := pc, cblocks := cb ++ [lbl], drops := ds }
                      | _ =>
                          match evalNonFnCall ck vals l1 s1 with
                          | .cOk rv locs2 s2 =>
                              match targetOpt with
                              | some t => evalBlocks prog k fn (setLocal locs2 dest rv) s2 t uw1
                              | none => .ub UB_BADVAL s2
                          | .cUb c s2 => .ub c s2
                          | .cTerm c s2 => .terminated c s2
                          | .cPan pc cbs drops s2 =>
                              match uwT with
                              | .uContinue => .panicked pc cbs drops s2
                              | .uUnreachable => .ub (UB_UNWIND_UNREACH_BASE + pc) s2
                              | .uTerminate => .terminated (PC_TERM_BASE + pc) s2
                              | .uBlock lbl =>
                                  evalBlocks prog k fn l1 s2 lbl
                                    { code := pc, cblocks := uw1.cblocks ++ [lbl], drops := uw1.drops }

def evalFn (prog : List Func) (fuel : Nat) (fid : Nat) (s : MState) (args : List MVal) : Outcome :=
  match findMFunc fid prog with
  | none => .ub UB_BADVAL s
  | some fn =>
      match initLocals fn args with
      | some l0 => evalBlocks prog fuel fn l0 s fn.entry initUw
      | none => .ub UB_BADVAL s

theorem evalBlocks_zero (prog : List Func) (fn : Func) (locs : List (Nat × MVal)) (s : MState) (cur : Nat) (uw : UwState) :
    evalBlocks prog 0 fn locs s cur uw = .outOfBudget s := by rfl

-- Initial environment builders and pure reference spec

def vecValA (base cap xsLen : Nat) : MVal :=
  .prod [.prod [.prod [.ptr ⟨base, [], false⟩, .u (BitVec.ofNat 64 cap), .prod []], .prod []], .u (BitVec.ofNat 64 xsLen)]

def triValA (bitLen onesBase onesCap onesLen : Nat) (uo : Option (Nat × Nat × Nat)) : MVal :=
  let uv : Option MVal :=
    match uo with
    | none => none
    | some (b, c, l) => some (vecValA b c l)
  .prod [.u (BitVec.ofNat 64 bitLen), vecValA onesBase onesCap onesLen, .opt uv]

def wordsAt (base : Nat) (ws : List W) : List (Nat × MVal) :=
  match ws with
  | [] => []
  | w :: rest => (base, .u w) :: wordsAt (base + 8) rest

def undefWordsRange (base : Nat) (nFrom nTo : Nat) : List (Nat × MVal) :=
  uninitWordsFrom (base + 8 * nFrom) (nTo - nFrom)

def sideEntries (bitLen triAddr onesBase : Nat) (onesWs : List W) (onesCap : Nat)
    (unkBase : Nat) (unkWs : Option (List W)) (unkCap : Nat) : List (Nat × Nat) × List (Nat × MVal) :=
  let uoTri : Option (Nat × Nat × Nat) :=
    match unkWs with
    | none => none
    | some ws => some (unkBase, unkCap, ws.length)
    -- onesLen for TriVec header is `onesWs.length` (matches `ones.len()`)
  let tri := triValA bitLen onesBase onesCap onesWs.length uoTri
  let liveOnes := if onesCap = 0 then [] else [(onesBase, onesCap * 8)]
  let memOnes := if onesCap = 0 then [] else wordsAt onesBase onesWs ++ undefWordsRange onesBase onesWs.length onesCap
  let liveUnk := match unkWs with
    | none => []
    | some _ => if unkCap = 0 then [] else [(unkBase, unkCap * 8)]
  let memUnk := match unkWs with
    | none => []
    | some ws => if unkCap = 0 then [] else wordsAt unkBase ws ++ undefWordsRange unkBase ws.length unkCap
  (liveOnes ++ liveUnk, (triAddr, tri) :: (memOnes ++ memUnk))

-- Fixed initial address layout (all non-heap blocks/buffers < HEAP_LO, spaced by 0x300000 bytes).
def T_SELF : Nat := 0x10000
def T_OTHER : Nat := 0x20000
def DO_SELF : Nat := 0x100000
def DU_SELF : Nat := 0x400000
def DO_OTHER : Nat := 0x700000
def DU_OTHER : Nat := 0xA00000

structure InitLayoutOk (onesSelf onesOther : List W) (unkSelf unkOther : Option (List W)) : Prop where
  b1 : 8 * max onesSelf.length 1 < DU_SELF - DO_SELF
  b2 : 8 * max onesOther.length 1 < DU_OTHER - DO_OTHER

def makeInitS (bitLenSelf : Nat) (onesSelf : List W) (unkSelf : Option (List W))
    (bitLenOther : Nat) (onesOther : List W) (unkOther : Option (List W)) : MState :=
  let capO1 := onesSelf.length
  let capU1 := match unkSelf with | some ws => ws.length | none => 0
  let capO2 := onesOther.length
  let capU2 := match unkOther with | some ws => ws.length | none => 0
  let (_, m1) := sideEntries bitLenSelf T_SELF DO_SELF onesSelf capO1 DU_SELF unkSelf capU1
  let (l1, _) := sideEntries bitLenSelf T_SELF DO_SELF onesSelf capO1 DU_SELF unkSelf capU1
  let (l2, m2) := sideEntries bitLenOther T_OTHER DO_OTHER onesOther capO2 DU_OTHER unkOther capU2
  { mem := m1 ++ m2, live := l1 ++ l2, nextPtr := HEAP_LO, allocLog := [], freeLog := [] }

def makeArgs (algTag : Nat) : List MVal :=
  [.ptr ⟨T_SELF, [], false⟩, .ptr ⟨T_OTHER, [], false⟩, .en algTag []]

def specLastMask (bitLen : Nat) : W :=
  if bitLen % 64 = 0 then BitVec.ofNat 64 18446744073709551615
  else BitVec.ofNat 64 ((1 <<< (bitLen % 64)) - 1)

def specMaskOf (wIdx bitLen : Nat) (lastM : W) : W :=
  let words := (bitLen + 63) / 64
  if wIdx + 1 = words then lastM else BitVec.ofNat 64 18446744073709551615

def specWordAnd (o1 o2 x1 x2 m : W) (algTag : Nat) : W × W :=
  if algTag = 2 then
    let xOut := BitVec.and (BitVec.or x1 x2) m
    let oOut := BitVec.and (BitVec.and (BitVec.and o1 o2) (BitVec.not xOut)) m
    (oOut, xOut)
  else
    let f1 := BitVec.and (BitVec.not o1) (BitVec.not x1)
    let f2 := BitVec.and (BitVec.not o2) (BitVec.not x2)
    let oOut := BitVec.and (BitVec.and o1 o2) m
    let fOut := BitVec.and (BitVec.or f1 f2) m
    let xOut := BitVec.and (BitVec.not (BitVec.or oOut fOut)) m
    (oOut, xOut)

def specWordOr (o1 o2 x1 x2 m : W) (algTag : Nat) : W × W :=
  if algTag = 2 then
    let xOut := BitVec.and (BitVec.or x1 x2) m
    let oOut := BitVec.and (BitVec.and (BitVec.or o1 o2) (BitVec.not xOut)) m
    (oOut, xOut)
  else
    let f1 := BitVec.and (BitVec.not o1) (BitVec.not x1)
    let f2 := BitVec.and (BitVec.not o2) (BitVec.not x2)
    let oOut := BitVec.and (BitVec.or o1 o2) m
    let fOut := BitVec.and (BitVec.and f1 f2) m
    let xOut := BitVec.and (BitVec.not (BitVec.or oOut fOut)) m
    (oOut, xOut)

def nthW (xs : List W) (i : Nat) : W :=
  match xs[i]? with
  | some w => w
  | none => 0#64

def unkAtW (uo : Option (List W)) (i : Nat) : W :=
  match uo with
  | some xs => nthW xs i
  | none => 0#64

def refLoopGo (isOr : Bool) (ones1 : List W) (u1 : Option (List W)) (ones2 : List W) (u2 : Option (List W))
    (bitLen : Nat) (lastM : W) (algTag : Nat) (bothBin : Bool) (w : Nat) : Nat → List W × List W
  | 0 => ([], [])
  | k + 1 =>
      let m := specMaskOf w bitLen lastM
      let (o, x) :=
        if isOr then specWordOr (nthW ones1 w) (nthW ones2 w) (unkAtW u1 w) (unkAtW u2 w) m algTag
        else specWordAnd (nthW ones1 w) (nthW ones2 w) (unkAtW u1 w) (unkAtW u2 w) m algTag
      let (os, xs) := refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag bothBin (w + 1) k
      (o :: os, if bothBin then xs else x :: xs)

inductive RefRes where
  | shapeErr (l r : Nat)
  | ok (onesOut : List W) (unkOut : Option (List W))
  deriving Repr, DecidableEq

def refAssignSpec (isOr : Bool) (ones1 : List W) (u1 : Option (List W)) (ones2 : List W) (u2 : Option (List W))
    (bitLen1 bitLen2 : Nat) (algTag : Nat) : RefRes :=
  if bitLen1 ≠ bitLen2 then .shapeErr bitLen1 bitLen2
  else
    let bothBin := match u1, u2 with | none, none => true | _, _ => false
    let lastM := specLastMask bitLen1
    let (onesOut, pushed) := refLoopGo isOr ones1 u1 ones2 u2 bitLen1 lastM algTag bothBin 0 ones1.length
    let unkOut := if bothBin then none else (if pushed.all (fun w => w == 0#64) then none else some pushed)
    .ok onesOut unkOut

end MirAlloc
