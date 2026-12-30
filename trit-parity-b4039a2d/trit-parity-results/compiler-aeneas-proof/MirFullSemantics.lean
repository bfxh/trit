import Aeneas

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 4000000
set_option maxRecDepth 8192

namespace MirFull

abbrev W := BitVec 64

/-- Pure place projection steps. `PRef.path` contains only `field`/`variant` steps. -/
inductive PStep where
  | deref
  | field (idx : Nat)
  | variant
  | indexLocal (slot : Nat)
  deriving Repr, DecidableEq

/-- Reference target: byte base address in `mem` plus interior field/variant projection path. -/
structure PRef where
  baseAddr : Nat
  path : List PStep
  deriving Repr, DecidableEq

/-- Textual MIR place: always rooted at local slot `_slot`. -/
structure PPlace where
  slot : Nat
  steps : List PStep
  deriving Repr, DecidableEq

inductive CastK where
  | transmute | ptrToPtr | intToInt
  deriving Repr, DecidableEq

inductive BOpK where
  | add | addWithOverflow | addUnchecked | eq | lt | le | offset
  deriving Repr, DecidableEq

inductive RVal where
  | constN (n : Nat)
  | constB (b : Bool)
  | readP (p : PPlace)
  | addrP (p : PPlace)
  | disc (p : PPlace)
  | optSome (e : RVal)
  | cast (ck : CastK) (e : RVal)
  | bin (bop : BOpK) (a b : RVal)
  | notB (e : RVal)
  | rawSlice (a b : RVal)
  deriving Repr, DecidableEq

inductive MStmt where
  | assign (dst : Nat) (e : RVal)
  | assume (e : RVal)
  | dropS (p : PPlace)
  deriving Repr, DecidableEq

inductive CallKind where
  | ctCtpop | ctPtrOffset | ctFunc (fid : Nat)
  deriving Repr, DecidableEq

inductive UTarget where
  | uContinue | uUnreachable | uBlock (lbl : Nat)
  deriving Repr, DecidableEq

inductive MTerm where
  | ret
  | goto (t : Nat)
  | switchInt (e : RVal) (cases : List (Nat × Nat)) (oth : Nat)
  | unreachable
  | resume
  | assertTerm (e : RVal) (succ : Nat) (uw : UTarget)
  | dropT (p : PPlace) (target : Nat) (uw : UTarget)
  | call (ck : CallKind) (args : List RVal) (dest target : Nat) (uw : UTarget)
  deriving Repr, DecidableEq

structure MBlock where
  label : Nat
  cleanup : Bool
  stmts : List MStmt
  term : MTerm
  deriving Repr, DecidableEq

structure MFunc where
  fid : Nat
  params : List Nat
  entry : Nat
  blocks : List MBlock
  deriving Repr, DecidableEq

/-- Explicit byte-address reference target carried by thin pointers `MVal.ptr`. -/
inductive MVal where
  | undef
  | u (x : W)
  | u32 (x : BitVec 32)
  | b (x : Bool)
  | ptr (r : PRef)
  | fat (dataAddr : Nat) (lenW : W)
  | prod (fields : List MVal)
  | opt (o : Option MVal)
  deriving Repr

structure UwState where
  code : Nat
  cblocks : List Nat
  drops : List Nat
  deriving Repr, DecidableEq

/-- Four strictly separated outcomes: normal value, panic unwind (with traces), UB, budget exhaustion. -/
inductive Outcome where
  | ok (v : MVal)
  | panicked (code : Nat) (cblocks : List Nat) (drops : List Nat)
  | ub (code : Nat)
  | outOfBudget
  deriving Repr

inductive StRes where
  | sOk (locs : List (Nat × MVal)) (uw : UwState)
  | sUb (code : Nat)
  deriving Repr

def UB_UNREACH : Nat := 900001
def UB_ASSUME : Nat := 900002
def UB_BADVAL : Nat := 900003
def UB_PTR_OFF : Nat := 900004
def UB_UNWIND_UNREACH_BASE : Nat := 950000
def PC_ASSERT_BASE : Nat := 7000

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

def getField (v : MVal) (idx : Nat) : Option MVal :=
  match v with
  | .prod fs => nthOpt fs idx
  | _ => none

/-- MIR `Downcast(Some)` projects an `Option` to the 1-field variant tuple `vProd [payload]`. -/
def projVariant (v : MVal) : Option MVal :=
  match v with
  | .opt (some x) => some (.prod [x])
  | _ => none

def readPurePath (v : MVal) (path : List PStep) : Option MVal :=
  match path with
  | [] => some v
  | .field idx :: rest =>
      match getField v idx with
      | some nv => readPurePath nv rest
      | none => none
  | .variant :: rest =>
      match projVariant v with
      | some nv => readPurePath nv rest
      | none => none
  | .deref :: rest => none
  | .indexLocal s :: rest => none

def readAtRef (mem : List (Nat × MVal)) (r : PRef) : Option MVal :=
  match lookupL mem r.baseAddr with
  | some v => readPurePath v r.path
  | none => none

def addPath (curP : Option PRef) (st : PStep) : Option PRef :=
  match curP with
  | some cp => some ⟨cp.baseAddr, cp.path ++ [st]⟩
  | none => none

/-- Structural recursion on `steps`: walks field/variant/deref/index projections on values in `mem`,
tracking the resolved `PRef` address (when memory-backed) and current value. -/
def goPlace (mem : List (Nat × MVal)) (locs : List (Nat × MVal))
    (curP : Option PRef) (sliceBase : Option Nat) (curVal : MVal) (steps : List PStep) :
    Option (Option PRef × MVal) :=
  match steps with
  | [] => some (curP, curVal)
  | st :: rest =>
      match st with
      | .field idx =>
          match getField curVal idx with
          | some nv => goPlace mem locs (addPath curP (.field idx)) sliceBase nv rest
          | none => none
      | .variant =>
          match projVariant curVal with
          | some nv => goPlace mem locs (addPath curP .variant) sliceBase nv rest
          | none => none
      | .deref =>
          match curVal with
          | .ptr r =>
              match readAtRef mem r with
              | some nv => goPlace mem locs (some r) none nv rest
              | none => none
          | .fat sb _ => goPlace mem locs (some ⟨sb, []⟩) (some sb) .undef rest
          | _ => none
      | .indexLocal s =>
          match sliceBase, lookupL locs s with
          | some sb, some (.u idxW) =>
              match lookupL mem (sb + 8 * idxW.toNat) with
              | some nv => goPlace mem locs (some ⟨sb + 8 * idxW.toNat, []⟩) sliceBase nv rest
              | none => none
          | _, _ => none

def readPlace (mem : List (Nat × MVal)) (locs : List (Nat × MVal)) (p : PPlace) : Option MVal :=
  match lookupL locs p.slot with
  | some v0 =>
      match goPlace mem locs none none v0 p.steps with
      | some (_, v) => some v
      | none => none
  | none => none

def addrOfPlace (mem : List (Nat × MVal)) (locs : List (Nat × MVal)) (p : PPlace) : Option MVal :=
  match lookupL locs p.slot with
  | some v0 =>
      match goPlace mem locs none none v0 p.steps with
      | some (some rp, _) => some (.ptr rp)
      | _ => none
  | none => none

def evalR (mem : List (Nat × MVal)) (locs : List (Nat × MVal)) (e : RVal) : Option MVal :=
  match e with
  | .constN n => some (.u (BitVec.ofNat 64 n))
  | .constB b => some (.b b)
  | .readP p => readPlace mem locs p
  | .addrP p => addrOfPlace mem locs p
  | .disc p =>
      match readPlace mem locs p with
      | some (.opt o) => some (.u (if o.isSome then 1#64 else 0#64))
      | _ => none
  | .optSome e1 =>
      match evalR mem locs e1 with
      | some v => some (.opt (some v))
      | none => none
  | .cast ck e1 =>
      match evalR mem locs e1 with
      | some v =>
          match ck with
          | .transmute =>
              match v with
              | .ptr _ => some v
              | .fat _ _ => some v
              | _ => none
          | .ptrToPtr =>
              match v with
              | .ptr _ => some v
              | .fat a _ => some (.ptr ⟨a, []⟩)
              | _ => none
          | .intToInt =>
              match v with
              | .u32 x => some (.u (BitVec.ofNat 64 x.toNat))
              | .u x => some (.u x)
              | _ => none
      | none => none
  | .bin bop a b =>
      match evalR mem locs a, evalR mem locs b with
      | some va, some vb =>
          match bop with
          | .add | .addUnchecked =>
              match va, vb with
              | .u x, .u y => some (.u (x + y))
              | _, _ => none
          | .addWithOverflow =>
              match va, vb with
              | .u x, .u y =>
                  let sNat := x.toNat + y.toNat
                  let ov := decide (sNat ≥ 18446744073709551616)
                  some (.prod [.u (x + y), .b ov])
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
          | .offset =>
              match va, vb with
              | .ptr r, .u cnt => some (.ptr ⟨r.baseAddr + 8 * cnt.toNat, r.path⟩)
              | _, _ => none
      | _, _ => none
  | .notB e1 =>
      match evalR mem locs e1 with
      | some (.b b) => some (.b (!b))
      | _ => none
  | .rawSlice a b =>
      match evalR mem locs a, evalR mem locs b with
      | some (.ptr r), some (.u l) => some (.fat r.baseAddr l)
      | _, _ => none

def evalRList (mem : List (Nat × MVal)) (locs : List (Nat × MVal)) (es : List RVal) : Option (List MVal) :=
  match es with
  | [] => some []
  | e :: rest =>
      match evalR mem locs e, evalRList mem locs rest with
      | some v, some vs => some (v :: vs)
      | _, _ => none

def evalStmts (mem : List (Nat × MVal)) (stmts : List MStmt) (locs : List (Nat × MVal)) (uw : UwState) : StRes :=
  match stmts with
  | [] => .sOk locs uw
  | .assign dst e :: rest =>
      match evalR mem locs e with
      | some v => evalStmts mem rest (setLocal locs dst v) uw
      | none => .sUb UB_BADVAL
  | .assume e :: rest =>
      match evalR mem locs e with
      | some (.b true) => evalStmts mem rest locs uw
      | some (.b false) => .sUb UB_ASSUME
      | _ => .sUb UB_BADVAL
  | .dropS p :: rest =>
      let uw' := { uw with drops := uw.drops ++ [p.slot] }
      evalStmts mem rest (setLocal locs p.slot .undef) uw'

def findMFunc (fid : Nat) (prog : List MFunc) : Option MFunc :=
  match prog with
  | [] => none
  | f :: rest => if f.fid = fid then some f else findMFunc fid rest

def findMBlock (lbl : Nat) (bs : List MBlock) : Option MBlock :=
  match bs with
  | [] => none
  | b :: rest => if b.label = lbl then some b else findMBlock lbl rest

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

def initLocals (fn : MFunc) (vals : List MVal) : Option (List (Nat × MVal)) :=
  bindParams fn.params vals

/-- Budgeted MIR block interpreter on one function body with explicit memory `mem` and
unwind state `uw`. All branches are structurally recursive on `fuel`. -/
def evalBlocks (prog : List MFunc) (fuel : Nat) (fn : MFunc) (mem : List (Nat × MVal))
    (locs : List (Nat × MVal)) (cur : Nat) (uw : UwState) : Outcome :=
  match fuel with
  | 0 => .outOfBudget
  | k + 1 =>
      match findMBlock cur fn.blocks with
      | none => .ub UB_BADVAL
      | some blk =>
          match evalStmts mem blk.stmts locs uw with
          | .sUb c => .ub c
          | .sOk l1 uw1 =>
              match blk.term with
              | .ret =>
                  match lookupL l1 0 with
                  | some v => .ok v
                  | none => .ub UB_BADVAL
              | .goto t => evalBlocks prog k fn mem l1 t uw1
              | .switchInt e cases oth =>
                  match evalR mem l1 e with
                  | some v =>
                      match switchTagOf v with
                      | some tg => evalBlocks prog k fn mem l1 (switchTarget tg cases oth) uw1
                      | none => .ub UB_BADVAL
                  | none => .ub UB_BADVAL
              | .unreachable => .ub UB_UNREACH
              | .resume => .panicked uw1.code uw1.cblocks uw1.drops
              | .assertTerm e succ uwT =>
                  match evalR mem l1 e with
                  | some (.b true) => evalBlocks prog k fn mem l1 succ uw1
                  | some (.b false) =>
                      let pc := PC_ASSERT_BASE + cur
                      match uwT with
                      | .uContinue => .panicked pc uw1.cblocks uw1.drops
                      | .uUnreachable => .ub (UB_UNWIND_UNREACH_BASE + pc)
                      | .uBlock lbl =>
                          evalBlocks prog k fn mem l1 lbl
                            { code := pc, cblocks := uw1.cblocks ++ [lbl], drops := uw1.drops }
                  | _ => .ub UB_BADVAL
              | .dropT p target _ =>
                  evalBlocks prog k fn mem l1 target { uw1 with drops := uw1.drops ++ [p.slot] }
              | .call ck args dest target uwT =>
                  match ck with
                  | .ctCtpop =>
                      match evalRList mem l1 args with
                      | some [.u w] =>
                          evalBlocks prog k fn mem
                            (setLocal l1 dest (.u32 (BitVec.setWidth 32 w.cpop))) target uw1
                      | _ => .ub UB_BADVAL
                  | .ctPtrOffset =>
                      match evalRList mem l1 args with
                      | some [.ptr ra, .ptr rb] =>
                          if rb.baseAddr ≤ ra.baseAddr then
                            evalBlocks prog k fn mem
                              (setLocal l1 dest (.u (BitVec.ofNat 64 ((ra.baseAddr - rb.baseAddr) / 8))))
                              target uw1
                          else .ub UB_PTR_OFF
                      | _ => .ub UB_BADVAL
                  | .ctFunc cfid =>
                      match evalRList mem l1 args with
                      | none => .ub UB_BADVAL
                      | some vals =>
                          match findMFunc cfid prog with
                          | none => .ub UB_BADVAL
                          | some cfn =>
                              match initLocals cfn vals with
                              | none => .ub UB_BADVAL
                              | some clocs =>
                                  match evalBlocks prog k cfn mem clocs cfn.entry uw1 with
                                  | .ok rv => evalBlocks prog k fn mem (setLocal l1 dest rv) target uw1
                                  | .ub c => .ub c
                                  | .outOfBudget => .outOfBudget
                                  | .panicked pc cb ds =>
                                      match uwT with
                                      | .uContinue => .panicked pc cb ds
                                      | .uUnreachable => .ub (UB_UNWIND_UNREACH_BASE + pc)
                                      | .uBlock lbl =>
                                          evalBlocks prog k fn mem l1 lbl
                                            { code := pc, cblocks := cb ++ [lbl], drops := ds }

def evalFn (prog : List MFunc) (fuel fid : Nat) (mem : List (Nat × MVal)) (args : List MVal) : Outcome :=
  match findMFunc fid prog with
  | none => .ub UB_BADVAL
  | some fn =>
      match initLocals fn args with
      | none => .ub UB_BADVAL
      | some l0 => evalBlocks prog fuel fn mem l0 fn.entry { code := 0, cblocks := [], drops := [] }

/-- `ptr_offset_from_unsigned(end, start)` argument order confirmed from MIR:
`ra` is first arg `end`, `rb` is second arg `start` (`ra.baseAddr` = end, `rb.baseAddr` = start). -/

def FU : MFunc :=
  MFunc.mk 1000 [1] 0 [
      MBlock.mk 0 false [(.assign 3 (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨3, []⟩) [(0, 2), (1, 3)] 1),
      MBlock.mk 1 false [] .unreachable,
      MBlock.mk 2 false [(.assign 0 (.constN 0))] (.goto 4),
      MBlock.mk 3 false [(.assign 4 (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assign 2 (.optSome (.readP ⟨4, []⟩))), (.assign 5 (.readP ⟨2, [.variant, (.field 0)]⟩)), (.assign 9 (.readP ⟨5, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assign 7 (.cast .transmute (.readP ⟨9, []⟩))), (.assign 8 (.readP ⟨5, [.deref, (.field 1)]⟩)), (.assign 6 (.rawSlice (.readP ⟨7, []⟩) (.readP ⟨8, []⟩))), (.assign 11 (.cast .transmute (.readP ⟨6, []⟩))), (.assign 15 (.cast .transmute (.readP ⟨11, []⟩))), (.assign 14 (.cast .ptrToPtr (.readP ⟨15, []⟩))), (.assign 10 (.cast .transmute (.readP ⟨14, []⟩))), (.assign 13 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 12 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨8, []⟩))), (.assign 17 (.cast .transmute (.readP ⟨12, []⟩))), (.assign 26 (.cast .transmute (.readP ⟨17, []⟩))), (.assign 16 (.bin .eq (.readP ⟨13, []⟩) (.readP ⟨26, []⟩)))] (.switchInt (.readP ⟨16, []⟩) [(0, 7)] 6),
      MBlock.mk 4 false [] .ret,
      MBlock.mk 5 false [] (.goto 4),
      MBlock.mk 6 false [(.assign 0 (.constN 0))] (.goto 5),
      MBlock.mk 7 false [(.assign 0 (.constN 0)), (.assign 18 (.constN 0)), (.assign 27 (.cast .transmute (.readP ⟨10, []⟩))), (.assign 28 (.cast .transmute (.readP ⟨17, []⟩)))] (.call .ctPtrOffset [(.readP ⟨28, []⟩), (.readP ⟨27, []⟩)] 19 11 .uUnreachable),
      MBlock.mk 8 false [(.assign 22 (.readP ⟨18, []⟩)), (.assign 29 (.bin .offset (.readP ⟨13, []⟩) (.readP ⟨22, []⟩))), (.assign 21 (.cast .transmute (.readP ⟨29, []⟩))), (.assign 20 (.cast .transmute (.readP ⟨21, []⟩))), (.assign 32 (.readP ⟨20, [.deref]⟩))] (.call .ctCtpop [(.readP ⟨32, []⟩)] 31 12 .uUnreachable),
      MBlock.mk 9 false [] (.goto 5),
      MBlock.mk 10 false [] (.goto 8),
      MBlock.mk 11 false [] (.goto 8),
      MBlock.mk 12 false [(.assign 30 (.cast .intToInt (.readP ⟨31, []⟩))), (.assign 33 (.bin .addWithOverflow (.readP ⟨0, []⟩) (.readP ⟨30, []⟩)))] (.assertTerm (.notB (.readP ⟨33, [(.field 1)]⟩)) 13 .uContinue),
      MBlock.mk 13 false [(.assign 0 (.readP ⟨33, [(.field 0)]⟩)), (.assign 23 (.bin .addUnchecked (.readP ⟨18, []⟩) (.constN 1))), (.assign 18 (.readP ⟨23, []⟩)), (.assign 25 (.readP ⟨18, []⟩)), (.assign 24 (.bin .eq (.readP ⟨19, []⟩) (.readP ⟨25, []⟩)))] (.switchInt (.readP ⟨24, []⟩) [(0, 10)] 9)
    ]

def FR : MFunc :=
  MFunc.mk 2000 [1] 0 [
      MBlock.mk 0 false [(.assign 13 (.disc ⟨1, [.deref, (.field 2)]⟩))] (.switchInt (.readP ⟨13, []⟩) [(0, 6), (1, 7)] 5),
      MBlock.mk 1 false [(.assign 6 (.readP ⟨4, []⟩)), (.assign 7 (.readP ⟨3, [.deref, (.field 1)]⟩)), (.assign 15 (.bin .le (.readP ⟨7, []⟩) (.constN 1152921504606846975))), (.assume (.readP ⟨15, []⟩)), (.assign 5 (.bin .lt (.readP ⟨6, []⟩) (.readP ⟨7, []⟩)))] (.switchInt (.readP ⟨5, []⟩) [(0, 3)] 2),
      MBlock.mk 2 false [(.assign 12 (.readP ⟨4, []⟩)), (.assign 19 (.readP ⟨3, [.deref, (.field 0), (.field 0), (.field 0)]⟩)), (.assign 17 (.cast .transmute (.readP ⟨19, []⟩))), (.assign 18 (.readP ⟨3, [.deref, (.field 1)]⟩)), (.assign 16 (.rawSlice (.readP ⟨17, []⟩) (.readP ⟨18, []⟩))), (.assign 20 (.bin .lt (.readP ⟨12, []⟩) (.readP ⟨18, []⟩)))] (.assertTerm (.readP ⟨20, []⟩) 8 .uContinue),
      MBlock.mk 3 false [] (.goto 4),
      MBlock.mk 4 false [] .ret,
      MBlock.mk 5 false [] .unreachable,
      MBlock.mk 6 false [(.assign 0 (.constN 0))] (.goto 4),
      MBlock.mk 7 false [(.assign 14 (.addrP ⟨1, [.deref, (.field 2), .variant, (.field 0)]⟩)), (.assign 2 (.optSome (.readP ⟨14, []⟩))), (.assign 3 (.readP ⟨2, [.variant, (.field 0)]⟩)), (.assign 0 (.constN 0)), (.assign 4 (.constN 0))] (.goto 1),
      MBlock.mk 8 false [(.assign 11 (.addrP ⟨16, [.deref, (.indexLocal 12)]⟩)), (.assign 10 (.readP ⟨11, [.deref]⟩))] (.call .ctCtpop [(.readP ⟨10, []⟩)] 9 9 .uUnreachable),
      MBlock.mk 9 false [(.assign 8 (.cast .intToInt (.readP ⟨9, []⟩))), (.assign 0 (.bin .add (.readP ⟨0, []⟩) (.readP ⟨8, []⟩))), (.assign 4 (.bin .add (.readP ⟨4, []⟩) (.constN 1)))] (.goto 1)
    ]


abbrev TRI_BASE : Nat := 4096
abbrev DATA_BASE : Nat := 65536

def vecMVal (D len : Nat) : MVal :=
  .prod [.prod [.prod [.ptr ⟨D, []⟩]], .u (BitVec.ofNat 64 len)]

def triMVal (D : Nat) (uo : Option (List W)) : MVal :=
  .prod [.u 0#64, .u 0#64,
    .opt (match uo with | none => none | some xs => some (vecMVal D xs.length))]

def sliceMem (D : Nat) (xs : List W) : List (Nat × MVal) :=
  match xs with
  | [] => []
  | w :: ws => (D, .u w) :: sliceMem (D + 8) ws

def initMem (T D : Nat) (uo : Option (List W)) : List (Nat × MVal) :=
  (T, triMVal D uo) :: sliceMem D (match uo with | none => [] | some xs => xs)


theorem smoke_fu_sample : evalFn [FU, FR] 500 FU.fid (initMem TRI_BASE DATA_BASE (some [3#64, 7#64, 255#64])) [.ptr ⟨TRI_BASE, []⟩] = .ok (.u 13#64) := by rfl
theorem smoke_fr_sample : evalFn [FU, FR] 500 FR.fid (initMem TRI_BASE DATA_BASE (some [3#64, 7#64, 255#64])) [.ptr ⟨TRI_BASE, []⟩] = .ok (.u 13#64) := by rfl

end MirFull
