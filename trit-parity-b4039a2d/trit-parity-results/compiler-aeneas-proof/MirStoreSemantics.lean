import Aeneas

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 20000000
set_option maxRecDepth 32768

namespace MirStore

abbrev W := BitVec 64

inductive PStep where
  | deref | field (idx : Nat) | variant | indexLocal (slot : Nat)
  deriving Repr, DecidableEq

structure PRef where
  baseAddr : Nat
  path : List PStep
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
  deriving Repr

inductive CastK where
  | transmute | ptrToPtr | intToInt
  deriving Repr, DecidableEq

inductive BOp where
  | add | addUnchecked | addWithOverflow | sub | rem | div | shl | bitOr | bitAnd
  | eq | lt | gt | le | offset
  deriving Repr, DecidableEq

inductive RV where
  | constN (n : Nat)
  | constMax
  | constUnit
  | constB (b : Bool)
  | readP (p : PPlace)
  | addrP (p : PPlace)
  | disc (p : PPlace)
  | optSome (e : RV)
  | cast (ck : CastK) (e : RV)
  | bin (bop : BOp) (a b : RV)
  | bitNot (e : RV)
  | notBool (e : RV)
  | rawSlice (a b : RV)
  | prod2 (a b : RV)
  | prod3 (a b c : RV)
  deriving Repr, DecidableEq

inductive St where
  | assignP (p : PPlace) (e : RV)
  | assume (e : RV)
  | dropS (p : PPlace)
  deriving Repr, DecidableEq

inductive UTarget where
  | uContinue | uUnreachable | uBlock (lbl : Nat)
  deriving Repr, DecidableEq

/-- Store-fragment terminators (no `Call`: the real inlined `TriVec::not` has zero `Call` terminators). -/
inductive Tm where
  | ret
  | goto (t : Nat)
  | switchInt (e : RV) (cases : List (Nat × Nat)) (oth : Nat)
  | unreachable
  | resume
  | assertTerm (e : RV) (succ : Nat) (uw : UTarget)
  | dropT (p : PPlace) (target : Nat) (uw : UTarget)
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

/-- Four distinct outcomes; normal `.ok` carries both return value and final mutable `mem`. -/
inductive Outcome where
  | ok (v : MVal) (mem : List (Nat × MVal))
  | panicked (code : Nat) (cblocks : List Nat) (drops : List Nat)
  | ub (code : Nat)
  | outOfBudget
  deriving Repr

inductive StRes where
  | sOk (locs : List (Nat × MVal)) (mem : List (Nat × MVal)) (uw : UwState)
  | sUb (code : Nat)
  deriving Repr

def UB_UNREACH : Nat := 900001
def UB_ASSUME : Nat := 900002
def UB_BADVAL : Nat := 900003
def UB_UNWIND_UNREACH_BASE : Nat := 950000
def PC_ASSERT_BASE : Nat := 7000

def nthOpt {α : Type _} (l : List α) (j : Nat) : Option α :=
  match l, j with
  | [], _ => none
  | x :: _, 0 => some x
  | _ :: xs, j + 1 => nthOpt xs j

/-- Prepending association-list write: `lookupL` searches head first, so prepending is a persistent
store update for both locals and byte-address memory. -/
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
          | .fat sb _ => goPlace mem locs (some ⟨sb, []⟩) (some sb) curVal rest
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
      | some (some rp, v) =>
          match v with
          | .fat _ _ => some v
          | _ => some (.ptr rp)
      | _ => none
  | none => none

def updateMValPath (v : MVal) (path : List PStep) (nv : MVal) : Option MVal :=
  match path with
  | [] => some nv
  | .field idx :: rest =>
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
  | .variant :: rest =>
      match rest with
      | .field idx :: rest2 =>
          if idx == 0 then
            match v with
            | .opt (some inner) =>
                match updateMValPath inner rest2 nv with
                | some ninner => some (.opt (some ninner))
                | none => none
            | _ => none
          else none
      | _ => none
  | .deref :: rest => none
  | .indexLocal s :: rest => none

inductive WTarget where
  | lLoc (slot : Nat) (path : List PStep)
  | lMem (r : PRef)
  deriving Repr

def wtAddStep (t : WTarget) (st : PStep) : WTarget :=
  match t with
  | .lLoc s ps => .lLoc s (ps ++ [st])
  | .lMem r => .lMem ⟨r.baseAddr, r.path ++ [st]⟩

/-- Structural recursion on `steps` resolving a write target location to either a local slot + pure
field path or a memory `PRef` address reference, without reading uninitialized locals on `[]` writes. -/
def goWTarget (mem : List (Nat × MVal)) (locs : List (Nat × MVal))
    (curT : WTarget) (sliceBase : Option Nat) (curVal : MVal) (steps : List PStep) : Option WTarget :=
  match steps with
  | [] => some curT
  | st :: rest =>
      match st with
      | .field idx =>
          match getField curVal idx with
          | some nv => goWTarget mem locs (wtAddStep curT (.field idx)) sliceBase nv rest
          | none => none
      | .variant =>
          match projVariant curVal with
          | some nv => goWTarget mem locs (wtAddStep curT .variant) sliceBase nv rest
          | none => none
      | .deref =>
          match curVal with
          | .ptr r =>
              match readAtRef mem r with
              | some nv => goWTarget mem locs (.lMem r) none nv rest
              | none => none
          | .fat sb _ => goWTarget mem locs (.lMem ⟨sb, []⟩) (some sb) curVal rest
          | _ => none
      | .indexLocal s =>
          match sliceBase, lookupL locs s with
          | some sb, some (.u idxW) =>
              match lookupL mem (sb + 8 * idxW.toNat) with
              | some nv => goWTarget mem locs (.lMem ⟨sb + 8 * idxW.toNat, []⟩) sliceBase nv rest
              | none => none
          | _, _ => none

def resolveWriteTarget (mem : List (Nat × MVal)) (locs : List (Nat × MVal)) (p : PPlace) : Option WTarget :=
  match p.steps with
  | [] => some (.lLoc p.slot [])
  | _ :: _ =>
      match lookupL locs p.slot with
      | some v0 => goWTarget mem locs (.lLoc p.slot []) none v0 p.steps
      | none => none

/-- Apply a store to place `p` of value `nv`: returns `(locs', mem')`. Empty steps overwrite a local
slot directly without reading old value and without touching `mem`. Memory stores prepend to `mem`
association list (`lookupL` head-first), so other addresses keep their previous lookup value. -/
def applyStore (mem : List (Nat × MVal)) (locs : List (Nat × MVal)) (p : PPlace) (nv : MVal) :
    Option (List (Nat × MVal) × List (Nat × MVal)) :=
  match p.steps with
  | [] => some (setLocal locs p.slot nv, mem)
  | _ :: _ =>
      match resolveWriteTarget mem locs p with
      | some (.lLoc slot path) =>
          match lookupL locs slot with
          | some lv =>
              match updateMValPath lv path nv with
              | some nlv => some (setLocal locs slot nlv, mem)
              | none => none
          | none => none
      | some (.lMem r) =>
          match lookupL mem r.baseAddr with
          | some bv =>
              match updateMValPath bv r.path nv with
              | some nbv => some (locs, setLocal mem r.baseAddr nbv)
              | none => none
          | none => none
      | none => none

theorem applyStore_local_nil (mem : List (Nat × MVal)) (locs : List (Nat × MVal)) (k : Nat) (nv : MVal) :
    applyStore mem locs ⟨k, []⟩ nv = some (setLocal locs k nv, mem) := by
  rfl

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
          let ov := decide (sNat ≥ 18446744073709551616)
          some (.prod [.u (x + y), .b ov])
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
      | .ptr r, .u cnt => some (.ptr ⟨r.baseAddr + 8 * cnt.toNat, r.path⟩)
      | _, _ => none

def evalR (mem : List (Nat × MVal)) (locs : List (Nat × MVal)) (e : RV) : Option MVal :=
  match e with
  | .constN n => some (.u (BitVec.ofNat 64 n))
  | .constMax => some (.u (BitVec.ofNat 64 18446744073709551615))
  | .constUnit => some (.prod [])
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
      | some va, some vb => evalBin bop va vb
      | _, _ => none
  | .bitNot e1 =>
      match evalR mem locs e1 with
      | some (.u w) => some (.u (BitVec.not w))
      | _ => none
  | .notBool e1 =>
      match evalR mem locs e1 with
      | some (.b b) => some (.b (!b))
      | _ => none
  | .rawSlice a b =>
      match evalR mem locs a, evalR mem locs b with
      | some (.ptr r), some (.u l) => some (.fat r.baseAddr l)
      | _, _ => none
  | .prod2 a b =>
      match evalR mem locs a, evalR mem locs b with
      | some va, some vb => some (.prod [va, vb])
      | _, _ => none
  | .prod3 a b c =>
      match evalR mem locs a, evalR mem locs b, evalR mem locs c with
      | some va, some vb, some vc => some (.prod [va, vb, vc])
      | _, _, _ => none

def evalStmts (mem : List (Nat × MVal)) (locs : List (Nat × MVal)) (stmts : List St) (uw : UwState) : StRes :=
  match stmts with
  | [] => .sOk locs mem uw
  | .assignP p e :: rest =>
      match evalR mem locs e with
      | some v =>
          match applyStore mem locs p v with
          | some (locs', mem') => evalStmts mem' locs' rest uw
          | none => .sUb UB_BADVAL
      | none => .sUb UB_BADVAL
  | .assume e :: rest =>
      match evalR mem locs e with
      | some (.b true) => evalStmts mem locs rest uw
      | some (.b false) => .sUb UB_ASSUME
      | _ => .sUb UB_BADVAL
  | .dropS p :: rest =>
      evalStmts mem (setLocal locs p.slot .undef) rest { uw with drops := uw.drops ++ [p.slot] }

def findMBlock (lbl : Nat) (bs : List Blk) : Option Blk :=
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

def initLocals (fn : Func) (vals : List MVal) : Option (List (Nat × MVal)) :=
  bindParams fn.params vals

def initUw : UwState := { code := 0, cblocks := [], drops := [] }

/-- Budgeted mutable-memory interpreter for single function body (no `Call` terminators).
Pure structural recursion on `fuel`: all branches recurse with budget `k` on `fuel = k + 1`. -/
def evalBlocks (fuel : Nat) (fn : Func)
    (locs : List (Nat × MVal)) (mem : List (Nat × MVal)) (cur : Nat) (uw : UwState) : Outcome :=
  match fuel with
  | 0 => .outOfBudget
  | k + 1 =>
      match findMBlock cur fn.blocks with
      | none => .ub UB_BADVAL
      | some blk =>
          match evalStmts mem locs blk.stmts uw with
          | .sUb c => .ub c
          | .sOk l1 m1 uw1 =>
              match blk.term with
              | .ret =>
                  match lookupL l1 0 with
                  | some v => .ok v m1
                  | none => .ub UB_BADVAL
              | .goto t => evalBlocks k fn l1 m1 t uw1
              | .switchInt e cases oth =>
                  match evalR m1 l1 e with
                  | some v =>
                      match switchTagOf v with
                      | some tg => evalBlocks k fn l1 m1 (switchTarget tg cases oth) uw1
                      | none => .ub UB_BADVAL
                  | none => .ub UB_BADVAL
              | .unreachable => .ub UB_UNREACH
              | .resume => .panicked uw1.code uw1.cblocks uw1.drops
              | .assertTerm e succ uwT =>
                  match evalR m1 l1 e with
                  | some (.b true) => evalBlocks k fn l1 m1 succ uw1
                  | some (.b false) =>
                      let pc := PC_ASSERT_BASE + cur
                      match uwT with
                      | .uContinue => .panicked pc uw1.cblocks uw1.drops
                      | .uUnreachable => .ub (UB_UNWIND_UNREACH_BASE + pc)
                      | .uBlock lbl =>
                          evalBlocks k fn l1 m1 lbl
                            { code := pc, cblocks := uw1.cblocks ++ [lbl], drops := uw1.drops }
                  | _ => .ub UB_BADVAL
              | .dropT p target _ =>
                  evalBlocks k fn l1 m1 target { uw1 with drops := uw1.drops ++ [p.slot] }

def evalFn (fuel : Nat) (fn : Func) (mem : List (Nat × MVal)) (args : List MVal) : Outcome :=
  match initLocals fn args with
  | none => .ub UB_BADVAL
  | some l0 => evalBlocks fuel fn l0 mem fn.entry initUw

theorem evalBlocks_zero (fn : Func) (locs : List (Nat × MVal)) (mem : List (Nat × MVal)) (cur : Nat) (uw : UwState) :
    evalBlocks 0 fn locs mem cur uw = .outOfBudget := by rfl

theorem evalBlocks_succ (k : Nat) (fn : Func) (locs : List (Nat × MVal)) (mem : List (Nat × MVal)) (cur : Nat) (uw : UwState) :
    evalBlocks (k + 1) fn locs mem cur uw =
      (match findMBlock cur fn.blocks with
       | none => .ub UB_BADVAL
       | some blk =>
           match evalStmts mem locs blk.stmts uw with
           | .sUb c => .ub c
           | .sOk l1 m1 uw1 =>
               match blk.term with
               | .ret =>
                   match lookupL l1 0 with
                   | some v => .ok v m1
                   | none => .ub UB_BADVAL
               | .goto t => evalBlocks k fn l1 m1 t uw1
               | .switchInt e cases oth =>
                   match evalR m1 l1 e with
                   | some v =>
                       match switchTagOf v with
                       | some tg => evalBlocks k fn l1 m1 (switchTarget tg cases oth) uw1
                       | none => .ub UB_BADVAL
                   | none => .ub UB_BADVAL
               | .unreachable => .ub UB_UNREACH
               | .resume => .panicked uw1.code uw1.cblocks uw1.drops
               | .assertTerm e succ uwT =>
                   match evalR m1 l1 e with
                   | some (.b true) => evalBlocks k fn l1 m1 succ uw1
                   | some (.b false) =>
                       let pc := PC_ASSERT_BASE + cur
                       match uwT with
                       | .uContinue => .panicked pc uw1.cblocks uw1.drops
                       | .uUnreachable => .ub (UB_UNWIND_UNREACH_BASE + pc)
                       | .uBlock lbl =>
                           evalBlocks k fn l1 m1 lbl
                             { code := pc, cblocks := uw1.cblocks ++ [lbl], drops := uw1.drops }
                   | _ => .ub UB_BADVAL
               | .dropT p target _ =>
                   evalBlocks k fn l1 m1 target { uw1 with drops := uw1.drops ++ [p.slot] }) := by
  rfl

/-- Smoke 1: store through pointer local `_2` (pointing to byte address 100) updates `mem` at 100 to 42,
leaves address 200 and `locs` intact, and returns local 0 value 99. -/
def smokePtrStoreFn : Func :=
  Func.mk 1 [] 0 [Blk.mk 0 false [(.assignP ⟨2, [.deref]⟩ (.constN 42)), (.assignP ⟨0, []⟩ (.constN 99))] .ret]

theorem smoke_ptr_store_exact :
    evalBlocks 5 smokePtrStoreFn [(2, .ptr ⟨100, []⟩)] [(100, .u 7), (200, .u 99)] 0 initUw =
      .ok (.u 99) (setLocal [(100, .u 7), (200, .u 99)] 100 (.u 42)) := by
  rfl

theorem smoke_ptr_store_other_addr_kept :
    lookupL (setLocal [(100, .u 7), (200, .u 99)] 100 (.u 42)) 200 = some (.u 99) := by
  rfl

/-- Smoke 2: local struct field store `(_4.1) = 77` updates only local slot 4 field 1, never touches `mem`. -/
def smokeLocalFieldFn : Func :=
  Func.mk 2 [] 0 [Blk.mk 0 false [(.assignP ⟨4, [.field 1]⟩ (.constN 77)), (.assignP ⟨0, []⟩ (.constN 5))] .ret]

theorem smoke_local_field_store_exact :
    evalBlocks 5 smokeLocalFieldFn [(4, .prod [.u 1, .u 2])] [(500, .u 11)] 0 initUw =
      .ok (.u 5) [(500, .u 11)] := by
  rfl

end MirStore
