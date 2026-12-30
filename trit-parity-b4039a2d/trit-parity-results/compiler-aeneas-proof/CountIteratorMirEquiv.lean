import Aeneas

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 2000000
set_option maxRecDepth 8192

namespace CountMir

abbrev W := BitVec 64

/-- Abstract machine values for the MIR + std-iterator fragment. -/
inductive MVal where
  | undef
  | u (x : W)
  | u32 (x : BitVec 32)
  | b (x : Bool)
  | triRef (unknowns : Option (List W))
  | vecRef (xs : List W)
  | optVecRef (o : Option (List W))
  | rawSlice (xs : List W)
  | refU64 (x : W)
  | iterRem (rem : List W)
  | clos (fid : Nat) (caps : List MVal)
  deriving Repr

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

inductive RVal where
  | constU (x : W)
  | copyL (l : Nat)
  | discUnk (l : Nat)
  | fieldUnkRef (l : Nat)
  | optSomeOf (e : RVal)
  | optNone
  | optUnwrapVecRef (l : Nat)
  | optDiscOf (l : Nat)
  | constClos (fid : Nat)
  | mkClos2 (fid : Nat) (a b : RVal)
  | capture (j : Nat)
  | le (a b : RVal)
  | lt (a b : RVal)
  | addU (a b : RVal)
  | eqU (a b : RVal)
  | vecLenOf (l : Nat)
  | rawSliceOfVec (l : Nat)
  | indexRawSliceRef (lPtr : Nat) (idxE : RVal)
  | derefU64 (e : RVal)
  | intToUsize (e : RVal)
  | iterFromVec (l : Nat)
  | iterIsEmpty (l : Nat)
  | iterLen (l : Nat)
  | iterAtRef (lIter : Nat) (idxE : RVal)
  | ctpopU32 (e : RVal)
  deriving Repr

def evalR (closV : MVal) (locs : List (Nat × MVal)) (e : RVal) : Option MVal :=
  match e with
  | .constU x => some (.u x)
  | .copyL l => lookupL locs l
  | .discUnk l =>
      match lookupL locs l with
      | some (.triRef uo) => some (.u (if uo.isSome then 1#64 else 0#64))
      | _ => none
  | .fieldUnkRef l =>
      match lookupL locs l with
      | some (.triRef (some xs)) => some (.vecRef xs)
      | _ => none
  | .optSomeOf e1 =>
      match evalR closV locs e1 with
      | some (.vecRef xs) => some (.optVecRef (some xs))
      | _ => none
  | .optNone => some (.optVecRef none)
  | .optUnwrapVecRef l =>
      match lookupL locs l with
      | some (.optVecRef (some xs)) => some (.vecRef xs)
      | _ => none
  | .optDiscOf l =>
      match lookupL locs l with
      | some (.optVecRef o) => some (.u (if o.isSome then 1#64 else 0#64))
      | _ => none
  | .constClos fid => some (.clos fid [])
  | .mkClos2 fid a b =>
      match evalR closV locs a, evalR closV locs b with
      | some va, some vb => some (.clos fid [va, vb])
      | _, _ => none
  | .capture j =>
      match closV with
      | .clos _ caps => nthOpt caps j
      | _ => none
  | .le a b =>
      match evalR closV locs a, evalR closV locs b with
      | some (.u x), some (.u y) => some (.b (x.toNat ≤ y.toNat))
      | _, _ => none
  | .lt a b =>
      match evalR closV locs a, evalR closV locs b with
      | some (.u x), some (.u y) => some (.b (x.toNat < y.toNat))
      | _, _ => none
  | .addU a b =>
      match evalR closV locs a, evalR closV locs b with
      | some (.u x), some (.u y) => some (.u (x + y))
      | _, _ => none
  | .eqU a b =>
      match evalR closV locs a, evalR closV locs b with
      | some (.u x), some (.u y) => some (.b (x == y))
      | _, _ => none
  | .vecLenOf l =>
      match lookupL locs l with
      | some (.vecRef xs) => some (.u (BitVec.ofNat 64 xs.length))
      | _ => none
  | .rawSliceOfVec l =>
      match lookupL locs l with
      | some (.vecRef xs) => some (.rawSlice xs)
      | _ => none
  | .indexRawSliceRef lPtr idxE =>
      match lookupL locs lPtr, evalR closV locs idxE with
      | some (.rawSlice xs), some (.u i) =>
          match nthOpt xs i.toNat with
          | some w => some (.refU64 w)
          | none => none
      | _, _ => none
  | .derefU64 e1 =>
      match evalR closV locs e1 with
      | some (.refU64 x) => some (.u x)
      | _ => none
  | .intToUsize e1 =>
      match evalR closV locs e1 with
      | some (.u32 x) => some (.u (BitVec.zeroExtend 64 x))
      | some (.u x) => some (.u x)
      | _ => none
  | .iterFromVec l =>
      match lookupL locs l with
      | some (.vecRef xs) => some (.iterRem xs)
      | _ => none
  | .iterIsEmpty l =>
      match lookupL locs l with
      | some (.iterRem rem) => some (.b (rem.length == 0))
      | _ => none
  | .iterLen l =>
      match lookupL locs l with
      | some (.iterRem rem) => some (.u (BitVec.ofNat 64 rem.length))
      | _ => none
  | .iterAtRef lIter idxE =>
      match lookupL locs lIter, evalR closV locs idxE with
      | some (.iterRem rem), some (.u i) =>
          match nthOpt rem i.toNat with
          | some w => some (.refU64 w)
          | none => none
      | _, _ => none
  | .ctpopU32 e1 =>
      match evalR closV locs e1 with
      | some (.u w) => some (.u32 (BitVec.setWidth 32 w.cpop))
      | _ => none

def evalRList (closV : MVal) (locs : List (Nat × MVal)) (es : List RVal) : Option (List MVal) :=
  match es with
  | [] => some []
  | e :: rest =>
      match evalR closV locs e, evalRList closV locs rest with
      | some v, some vs => some (v :: vs)
      | _, _ => none

inductive MStmt where
  | assign (dst : Nat) (e : RVal)
  | assume (e : RVal)
  deriving Repr

def evalStmts (stmts : List MStmt) (closV : MVal) (locs : List (Nat × MVal)) :
    Option (List (Nat × MVal)) :=
  match stmts with
  | [] => some locs
  | .assign dst e :: rest =>
      match evalR closV locs e with
      | some v => evalStmts rest closV (setLocal locs dst v)
      | none => none
  | .assume e :: rest =>
      match evalR closV locs e with
      | some (.b true) => evalStmts rest closV locs
      | _ => none

inductive MTerm where
  | ret
  | goto (t : Nat)
  | switchInt (e : RVal) (cases : List (Nat × Nat)) (otherwise : Nat)
  | unreachable
  | assertTerm (e : RVal) (successBlk : Nat)
  | call (calleeE : RVal) (args : List RVal) (destLocal : Nat) (targetBlk : Nat)

structure MBlock where
  label : Nat
  stmts : List MStmt
  term : MTerm

structure MFunc where
  fid : Nat
  isClosureEnv : Bool
  params : List Nat
  entry : Nat
  blocks : List MBlock

/-- Result of evaluating a function: value or error/UB/panic code (0 = budget exhausted). -/
inductive MRes where
  | val (v : MVal)
  | err (code : Nat)
  deriving Repr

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

def initLocals (fn : MFunc) (closV : MVal) (vals : List MVal) : Option (List (Nat × MVal)) :=
  if fn.isClosureEnv then bindParams (1 :: fn.params) (closV :: vals)
  else bindParams fn.params vals

/-- Single non-mutual structural recursion on `fuel` budget: all loops (`goto`/`switchInt`) and all
`Call` transitions recurse with budget `k` (`< k + 1`). Non-`val` results abort the caller. -/
def evalBlocks (prog : List MFunc) (fuel : Nat) (fn : MFunc) (closV : MVal)
    (locs : List (Nat × MVal)) (cur : Nat) : MRes :=
  match fuel with
  | 0 => .err 0
  | k + 1 =>
      match findMBlock cur fn.blocks with
      | none => .err 11
      | some blk =>
          match evalStmts blk.stmts closV locs with
          | none => .err 12
          | some l1 =>
              match blk.term with
              | .ret =>
                  match lookupL l1 0 with
                  | some v => .val v
                  | none => .err 13
              | .goto t => evalBlocks prog k fn closV l1 t
              | .switchInt e cases oth =>
                  match evalR closV l1 e with
                  | some v =>
                      match switchTagOf v with
                      | some tg => evalBlocks prog k fn closV l1 (switchTarget tg cases oth)
                      | none => .err 14
                  | none => .err 14
              | .unreachable => .err 200
              | .assertTerm e succ =>
                  match evalR closV l1 e with
                  | some (.b true) => evalBlocks prog k fn closV l1 succ
                  | some (.b false) => .err 301
                  | _ => .err 15
              | .call calleeE args dest target =>
                  match evalR closV l1 calleeE with
                  | none => .err 16
                  | some cv =>
                      match cv with
                      | .clos cfid _ =>
                          match evalRList closV l1 args with
                          | none => .err 17
                          | some vals =>
                              match findMFunc cfid prog with
                              | none => .err 19
                              | some cfn =>
                                  match initLocals cfn cv vals with
                                  | none => .err 20
                                  | some clocs =>
                                      match evalBlocks prog k cfn cv clocs cfn.entry with
                                      | .val rv => evalBlocks prog k fn closV (setLocal l1 dest rv) target
                                      | .err ec => .err ec
                      | _ => .err 18

theorem evalBlocks_zero (prog : List MFunc) (fn : MFunc) (closV : MVal)
    (locs : List (Nat × MVal)) (cur : Nat) :
    evalBlocks prog 0 fn closV locs cur = .err 0 := by
  rw [evalBlocks]

theorem evalBlocks_succ (prog : List MFunc) (k : Nat) (fn : MFunc) (closV : MVal)
    (locs : List (Nat × MVal)) (cur : Nat) :
    evalBlocks prog (k + 1) fn closV locs cur =
      (match findMBlock cur fn.blocks with
       | none => .err 11
       | some blk =>
           match evalStmts blk.stmts closV locs with
           | none => .err 12
           | some l1 =>
               match blk.term with
               | .ret =>
                   match lookupL l1 0 with
                   | some v => .val v
                   | none => .err 13
               | .goto t => evalBlocks prog k fn closV l1 t
               | .switchInt e cases oth =>
                   match evalR closV l1 e with
                   | some v =>
                       match switchTagOf v with
                       | some tg => evalBlocks prog k fn closV l1 (switchTarget tg cases oth)
                       | none => .err 14
                   | none => .err 14
               | .unreachable => .err 200
               | .assertTerm e succ =>
                   match evalR closV l1 e with
                   | some (.b true) => evalBlocks prog k fn closV l1 succ
                   | some (.b false) => .err 301
                   | _ => .err 15
               | .call calleeE args dest target =>
                   match evalR closV l1 calleeE with
                   | none => .err 16
                   | some cv =>
                       match cv with
                       | .clos cfid _ =>
                           match evalRList closV l1 args with
                           | none => .err 17
                           | some vals =>
                               match findMFunc cfid prog with
                               | none => .err 19
                               | some cfn =>
                                   match initLocals cfn cv vals with
                                   | none => .err 20
                                   | some clocs =>
                                       match evalBlocks prog k cfn cv clocs cfn.entry with
                                       | .val rv => evalBlocks prog k fn closV (setLocal l1 dest rv) target
                                       | .err ec => .err ec
                       | _ => .err 18) := by
  rw [evalBlocks]

/-- Non-recursive entry wrapper for a function call with top-level argument list. -/
def evalFn (prog : List MFunc) (fuel : Nat) (fid : Nat) (closV : MVal) (args : List MVal) : MRes :=
  match findMFunc fid prog with
  | none => .err 19
  | some fn =>
      match initLocals fn closV args with
      | none => .err 20
      | some l0 => evalBlocks prog fuel fn closV l0 fn.entry

theorem evalFn_eq (prog : List MFunc) (fuel : Nat) (fid : Nat) (closV : MVal) (args : List MVal) :
    evalFn prog fuel fid closV args =
      (match findMFunc fid prog with
       | none => .err 19
       | some fn =>
           match initLocals fn closV args with
           | none => .err 20
           | some l0 => evalBlocks prog fuel fn closV l0 fn.entry) := by
  rw [evalFn]

/-! ## Function IDs (local crate MIR functions vs modeled `core` std functions/intrinsics) -/
abbrev fidMapOr : Nat := 1
abbrev fidIterFold : Nat := 2
abbrev fidOuterClosure : Nat := 3
abbrev fidMapFoldClosure : Nat := 4
abbrev fidSumAddClosure : Nat := 5
abbrev fidCountOnesClosure : Nat := 6
abbrev fidCtpop : Nat := 10
abbrev fidMainUnmod : Nat := 100
abbrev fidMainRewrite : Nat := 200

/-- `Option::<&Vec<u64>>::map_or` modeled from real `core/src/option.rs:1224-1233`:
`match self { Some(t) => f(t), None => default }`.
Locals: `_1` self (`optVecRef`), `_2` default, `_3` f closure, `_4` unwrapped inner `&Vec`. -/
def fnOptionMapOr : MFunc :=
  { fid := fidMapOr, isClosureEnv := false, params := [1, 2, 3], entry := 0,
    blocks := [
      { label := 0, stmts := [], term := .switchInt (.optDiscOf 1) [(0, 2), (1, 3)] 4 },
      { label := 1, stmts := [], term := .ret },
      { label := 2, stmts := [.assign 0 (.copyL 2)], term := .goto 1 },
      { label := 3, stmts := [.assign 4 (.optUnwrapVecRef 1)], term := .call (.copyL 3) [.copyL 4] 0 1 },
      { label := 4, stmts := [], term := .unreachable }
    ] }

/-- `<slice::Iter<u64> as Iterator>::fold` modeled from real `core/src/slice/iter/macros.rs:254-284`
with `is_empty`/`len` macros from lines 40-60 (`is_empty` = remaining window empty; `len` = `rem.length`;
non-ZST element reference `&*ptr.add(i)` = `.refU64 (rem[i])`; loop shape: empty check early return, then
do-while `acc = f(acc, elt); i = i + 1; if i == len break`). Locals: `_4` acc, `_5` i, `_6` len, `_9` cond. -/
def fnSliceIterFold : MFunc :=
  { fid := fidIterFold, isClosureEnv := false, params := [1, 2, 3], entry := 0,
    blocks := [
      { label := 0, stmts := [],
        term := .switchInt (.iterIsEmpty 1) [(1, 5)] 1 },
      { label := 1, stmts := [.assign 4 (.copyL 2), .assign 5 (.constU 0), .assign 6 (.iterLen 1)], term := .goto 2 },
      { label := 2, stmts := [], term := .call (.copyL 3) [.copyL 4, .iterAtRef 1 (.copyL 5)] 4 3 },
      { label := 3, stmts := [.assign 5 (.addU (.copyL 5) (.constU 1)), .assign 9 (.eqU (.copyL 5) (.copyL 6))],
        term := .switchInt (.copyL 9) [(1, 4)] 2 },
      { label := 4, stmts := [.assign 0 (.copyL 4)], term := .ret },
      { label := 5, stmts := [.assign 0 (.copyL 2)], term := .ret }
    ] }

/-- Verbatim unmodified `count_unknowns::{closure#0}` from real `.mir` lines 29152-29263
(`bb0`, `bb1` labels, local numbers `_0, _2, _3`).
The `NonNull`/`Transmute`/`Offset` chain building `Iter { ptr, end_or_len }` is represented by
`iterFromVec` producing `.iterRem xs` (remaining window = full slice, cursor at start). -/
def fnOuterClosure : MFunc :=
  { fid := fidOuterClosure, isClosureEnv := true, params := [2], entry := 0,
    blocks := [
      { label := 0, stmts := [.assign 3 (.iterFromVec 2)],
        term := .call (.constClos fidIterFold)
          [.copyL 3, .constU 0, .mkClos2 fidMapFoldClosure (.constClos fidCountOnesClosure) (.constClos fidSumAddClosure)]
          0 1 },
      { label := 1, stmts := [], term := .ret }
    ] }

/-- `map_fold` closure body from real `core/src/iter/adapters/map.rs:84-89`:
`move |acc, elt| g(acc, f(elt))`. Closure env `_1` holds `.clos fidMapFoldClosure [f, g]`;
`params = [2, 3]` (`acc` `_2`, `elt` `_3`). Intermediates `_4` = `f(elt)`. -/
def fnMapFoldClosure : MFunc :=
  { fid := fidMapFoldClosure, isClosureEnv := true, params := [2, 3], entry := 0,
    blocks := [
      { label := 0, stmts := [], term := .call (.capture 0) [.copyL 3] 4 1 },
      { label := 1, stmts := [], term := .call (.capture 1) [.copyL 2, .copyL 4] 0 2 },
      { label := 2, stmts := [], term := .ret }
    ] }

/-- `<usize as Sum>::sum` fold closure `|a, b| a + b` from `core/src/iter/traits/accum.rs:50-57`
(macro `integer_sum_product` invoked with `usize` at line 206; release `Add` matches overflow-checks off). -/
def fnSumAddClosure : MFunc :=
  { fid := fidSumAddClosure, isClosureEnv := true, params := [2, 3], entry := 0,
    blocks := [
      { label := 0, stmts := [.assign 0 (.addU (.copyL 2) (.copyL 3))], term := .ret }
    ] }

/-- Verbatim unmodified `count_unknowns::{closure#0}::{closure#0}` (`|w| w.count_ones() as usize`)
from real `.mir` lines 29265-29286: `_4 = copy (*_2); _3 = ctpop(move _4) -> bb1; _0 = _3 as usize; return`. -/
def fnCountOnesClosure : MFunc :=
  { fid := fidCountOnesClosure, isClosureEnv := true, params := [2], entry := 0,
    blocks := [
      { label := 0, stmts := [.assign 4 (.derefU64 (.copyL 2))], term := .call (.constClos fidCtpop) [.copyL 4] 3 1 },
      { label := 1, stmts := [.assign 0 (.intToUsize (.copyL 3))], term := .ret }
    ] }

/-- MIR `ctpop::<u64>` intrinsic model (`u64::count_ones` = `intrinsics::ctpop`, `uint_macros.rs:161-163`).
Result is `u32` via `BitVec.setWidth 32 w.cpop`. -/
def fnCtpop : MFunc :=
  { fid := fidCtpop, isClosureEnv := false, params := [1], entry := 0,
    blocks := [
      { label := 0, stmts := [.assign 0 (.ctpopU32 (.copyL 1))], term := .ret }
    ] }

/-- Verbatim computational MIR of unmodified `count_unknowns` from `compiler-research-trit-core-orig-full.mir`
lines 29106-29150 (`StorageLive`/`StorageDead` markers elided as no-ops; labels = exact `bbN` numbers). -/
def fnMainUnmod : MFunc :=
  { fid := fidMainUnmod, isClosureEnv := false, params := [1], entry := 0,
    blocks := [
      { label := 0, stmts := [.assign 3 (.discUnk 1)], term := .switchInt (.copyL 3) [(0, 4), (1, 5)] 3 },
      { label := 1, stmts := [], term := .ret },
      { label := 2, stmts := [], term := .call (.constClos fidMapOr) [.copyL 2, .constU 0, .constClos fidOuterClosure] 0 1 },
      { label := 3, stmts := [], term := .unreachable },
      { label := 4, stmts := [.assign 2 .optNone], term := .goto 2 },
      { label := 5, stmts := [.assign 4 (.fieldUnkRef 1), .assign 2 (.optSomeOf (.copyL 4))], term := .goto 2 }
    ] }

/-- Verbatim computational MIR of rewritten `while` `count_unknowns` exported from `count-real-ws`
via `cargo rustc --release --offline -p trit-core --lib -- --emit=mir` (`CARGO_MIR_EXIT=0`),
lines 29172-29270 of emitted `.mir` (`StorageLive`/`StorageDead` markers elided as no-ops; exact `bb0..bb9` labels,
exact local slot numbers `_0, _2.._20`). Pointer fat-pointer construction for `_16` modeled as `rawSliceOfVec`. -/
def fnMainRewrite : MFunc :=
  { fid := fidMainRewrite, isClosureEnv := false, params := [1], entry := 0,
    blocks := [
      { label := 0, stmts := [.assign 13 (.discUnk 1)], term := .switchInt (.copyL 13) [(0, 6), (1, 7)] 5 },
      { label := 1,
        stmts := [.assign 6 (.copyL 4), .assign 7 (.vecLenOf 3),
                  .assign 15 (.le (.copyL 7) (.constU 1152921504606846975)),
                  .assume (.copyL 15), .assign 5 (.lt (.copyL 6) (.copyL 7))],
        term := .switchInt (.copyL 5) [(0, 3)] 2 },
      { label := 2,
        stmts := [.assign 12 (.copyL 4), .assign 18 (.vecLenOf 3), .assign 16 (.rawSliceOfVec 3),
                  .assign 20 (.lt (.copyL 12) (.copyL 18))],
        term := .assertTerm (.copyL 20) 8 },
      { label := 3, stmts := [], term := .goto 4 },
      { label := 4, stmts := [], term := .ret },
      { label := 5, stmts := [], term := .unreachable },
      { label := 6, stmts := [.assign 0 (.constU 0)], term := .goto 4 },
      { label := 7,
        stmts := [.assign 14 (.fieldUnkRef 1), .assign 2 (.optSomeOf (.copyL 14)),
                  .assign 3 (.optUnwrapVecRef 2), .assign 0 (.constU 0), .assign 4 (.constU 0)],
        term := .goto 1 },
      { label := 8, stmts := [.assign 11 (.indexRawSliceRef 16 (.copyL 12)), .assign 10 (.derefU64 (.copyL 11))],
        term := .call (.constClos fidCtpop) [.copyL 10] 9 9 },
      { label := 9,
        stmts := [.assign 8 (.intToUsize (.copyL 9)), .assign 0 (.addU (.copyL 0) (.copyL 8)),
                  .assign 4 (.addU (.copyL 4) (.constU 1))],
        term := .goto 1 }
    ] }

def progCount : List MFunc :=
  [fnOptionMapOr, fnSliceIterFold, fnOuterClosure, fnMapFoldClosure, fnSumAddClosure,
   fnCountOnesClosure, fnCtpop, fnMainUnmod, fnMainRewrite]



theorem opt_cases {α : Type _} (o : Option α) : o = none ∨ ∃ a, o = some a :=
  match o with | none => Or.inl rfl | some a => Or.inr ⟨a, rfl⟩

theorem mres_cases (r : MRes) : (∃ c, r = .err c) ∨ (∃ v, r = .val v) :=
  match r with | .err c => Or.inl ⟨c, rfl⟩ | .val v => Or.inr ⟨v, rfl⟩

theorem evalBlocks_mono (prog : List MFunc) (fuel : Nat) (fn : MFunc) (closV : MVal)
    (locs : List (Nat × MVal)) (cur : Nat) (v : MVal) (h : evalBlocks prog fuel fn closV locs cur = .val v) :
    ∀ (fuel' : Nat), fuel ≤ fuel' → evalBlocks prog fuel' fn closV locs cur = .val v := by
  induction fuel generalizing locs cur fn closV v with
  | zero => simp [evalBlocks_zero] at h
  | succ k ih =>
      intro fuel' hle
      have hf' : fuel' ≠ 0 := by omega
      obtain ⟨k', hkf'⟩ : ∃ k', fuel' = k' + 1 := ⟨fuel' - 1, by omega⟩
      subst hkf'
      have hkk' : k ≤ k' := by omega
      rw [evalBlocks_succ] at h
      rw [evalBlocks_succ]
      rcases opt_cases (findMBlock cur fn.blocks) with hfb | ⟨blk, hfb⟩
      · simp [hfb] at h
      · rcases opt_cases (evalStmts blk.stmts closV locs) with hs | ⟨l1, hs⟩
        · simp [hfb, hs] at h
        · cases hterm : blk.term with
          | ret =>
              simp only [hfb, hs, hterm] at h ⊢
              exact h
          | goto t =>
              simp only [hfb, hs, hterm] at h ⊢
              exact ih _ _ _ _ _ h k' hkk'
          | switchInt e cases oth =>
              rcases opt_cases (evalR closV l1 e) with he | ⟨v1, he⟩
              · simp [hfb, hs, hterm, he] at h
              · rcases opt_cases (switchTagOf v1) with ht | ⟨tg, ht⟩
                · simp [hfb, hs, hterm, he, ht] at h
                · simp only [hfb, hs, hterm, he, ht] at h ⊢
                  exact ih _ _ _ _ _ h k' hkk'
          | unreachable => simp [hfb, hs, hterm] at h
          | assertTerm e succ =>
              rcases opt_cases (evalR closV l1 e) with he | ⟨v1, he⟩
              · simp [hfb, hs, hterm, he] at h
              · cases v1 with
                | b b =>
                    cases b with
                    | true =>
                        simp only [hfb, hs, hterm, he] at h ⊢
                        exact ih _ _ _ _ _ h k' hkk'
                    | false => simp [hfb, hs, hterm, he] at h
                | _ => simp [hfb, hs, hterm, he] at h
          | call calleeE args dest target =>
              rcases opt_cases (evalR closV l1 calleeE) with he | ⟨cv, he⟩
              · simp [hfb, hs, hterm, he] at h
              · cases cv with
                | clos cfid ccaps =>
                    rcases opt_cases (evalRList closV l1 args) with hargs | ⟨vals, hargs⟩
                    · simp [hfb, hs, hterm, he, hargs] at h
                    · rcases opt_cases (findMFunc cfid prog) with hfn | ⟨cfn, hfn⟩
                      · simp [hfb, hs, hterm, he, hargs, hfn] at h
                      · rcases opt_cases (initLocals cfn (.clos cfid ccaps) vals) with hloc | ⟨clocs, hloc⟩
                        · simp [hfb, hs, hterm, he, hargs, hfn, hloc] at h
                        · rcases mres_cases (evalBlocks prog k cfn (.clos cfid ccaps) clocs cfn.entry) with ⟨ec, hcall⟩ | ⟨rv, hcall⟩
                          · simp [hfb, hs, hterm, he, hargs, hfn, hloc, hcall] at h
                          · have hc' : evalBlocks prog k' cfn (.clos cfid ccaps) clocs cfn.entry = .val rv :=
                              ih _ _ _ _ _ hcall k' hkk'
                            simp only [hfb, hs, hterm, he, hargs, hfn, hloc, hcall] at h
                            simp only [hfb, hs, hterm, he, hargs, hfn, hloc, hc'] at ⊢
                            exact ih _ _ _ _ _ h k' hkk'
                | _ => simp [hfb, hs, hterm, he] at h

theorem evalFn_mono (prog : List MFunc) (fuel fuel' : Nat) (fid : Nat) (closV : MVal)
    (args : List MVal) (v : MVal) (hle : fuel ≤ fuel') (h : evalFn prog fuel fid closV args = .val v) :
    evalFn prog fuel' fid closV args = .val v := by
  rw [evalFn_eq] at h ⊢
  rcases opt_cases (findMFunc fid prog) with hfn | ⟨fn, hfn⟩
  · simp [hfn] at h
  · rcases opt_cases (initLocals fn closV args) with hl | ⟨l0, hl⟩
    · simp [hfn, hl] at h
    · simp only [hfn, hl] at h ⊢
      exact evalBlocks_mono prog fuel fn closV l0 fn.entry v h fuel' hle


theorem evalFn_spec_of_ge {prog : List MFunc} {fuel fuel' fid : Nat} {closV : MVal}
    {args : List MVal} {v : MVal} (h : evalFn prog fuel fid closV args = .val v) (hle : fuel ≤ fuel') :
    evalFn prog fuel' fid closV args = .val v :=
  evalFn_mono prog fuel fuel' fid closV args v hle h

theorem evalFn_spec_as_blocks (prog : List MFunc) (fuel fid : Nat) (cv : MVal) (args : List MVal)
    (v : MVal) (cfn : MFunc) (clocs : List (Nat × MVal))
    (hfn : findMFunc fid prog = some cfn) (hloc : initLocals cfn cv args = some clocs)
    (h : evalFn prog fuel fid cv args = .val v) :
    evalBlocks prog fuel cfn cv clocs cfn.entry = .val v := by
  have hb := evalFn_eq prog fuel fid cv args
  rw [h] at hb
  simp only [hfn, hloc] at hb
  exact hb.symm

theorem blk_ret (prog : List MFunc) (fn : MFunc) (closV : MVal)
    (locs l1 : List (Nat × MVal)) (cur : Nat) (blk : MBlock) (v : MVal)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts blk.stmts closV locs = some l1)
    (hterm : blk.term = .ret)
    (hv : lookupL l1 0 = some v) :
    ∀ (fuel' : Nat), 1 ≤ fuel' → evalBlocks prog fuel' fn closV locs cur = .val v := by
  intro fuel' hf
  obtain ⟨m, rfl⟩ : ∃ m, fuel' = m + 1 := ⟨fuel' - 1, by omega⟩
  rw [evalBlocks_succ]
  simp [hblk, hstm, hterm, hv]

theorem blk_goto (prog : List MFunc) (fn : MFunc) (closV : MVal)
    (locs l1 : List (Nat × MVal)) (cur : Nat) (blk : MBlock) (t : Nat) (out : MVal) (fuelNext : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts blk.stmts closV locs = some l1)
    (hterm : blk.term = .goto t)
    (hnext : evalBlocks prog fuelNext fn closV l1 t = .val out) :
    ∀ (fuel' : Nat), fuelNext + 1 ≤ fuel' → evalBlocks prog fuel' fn closV locs cur = .val out := by
  intro fuel' hf
  obtain ⟨m, rfl⟩ : ∃ m, fuel' = m + 1 := ⟨fuel' - 1, by omega⟩
  rw [evalBlocks_succ]
  simp only [hblk, hstm, hterm]
  exact evalBlocks_mono prog fuelNext fn closV l1 t out hnext m (by omega)

theorem blk_switch (prog : List MFunc) (fn : MFunc) (closV : MVal)
    (locs l1 : List (Nat × MVal)) (cur : Nat) (blk : MBlock) (e : RVal)
    (cases : List (Nat × Nat)) (oth : Nat) (v1 : MVal) (tg target : Nat) (out : MVal) (fuelNext : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts blk.stmts closV locs = some l1)
    (hterm : blk.term = .switchInt e cases oth)
    (he : evalR closV l1 e = some v1)
    (htg : switchTagOf v1 = some tg)
    (htarget : switchTarget tg cases oth = target)
    (hnext : evalBlocks prog fuelNext fn closV l1 target = .val out) :
    ∀ (fuel' : Nat), fuelNext + 1 ≤ fuel' → evalBlocks prog fuel' fn closV locs cur = .val out := by
  intro fuel' hf
  obtain ⟨m, rfl⟩ : ∃ m, fuel' = m + 1 := ⟨fuel' - 1, by omega⟩
  rw [evalBlocks_succ]
  simp only [hblk, hstm, hterm, he, htg, htarget]
  exact evalBlocks_mono prog fuelNext fn closV l1 target out hnext m (by omega)

theorem blk_call (prog : List MFunc) (fn : MFunc) (closV : MVal)
    (locs l1 : List (Nat × MVal)) (cur : Nat) (blk : MBlock)
    (calleeE : RVal) (args : List RVal) (dest target : Nat)
    (cfid : Nat) (ccaps : List MVal) (vals : List MVal) (cfn : MFunc) (clocs : List (Nat × MVal))
    (rv out : MVal) (fuelC fuelNext : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts blk.stmts closV locs = some l1)
    (hterm : blk.term = .call calleeE args dest target)
    (he : evalR closV l1 calleeE = some (.clos cfid ccaps))
    (hargs : evalRList closV l1 args = some vals)
    (hfn : findMFunc cfid prog = some cfn)
    (hloc : initLocals cfn (.clos cfid ccaps) vals = some clocs)
    (hcall : evalBlocks prog fuelC cfn (.clos cfid ccaps) clocs cfn.entry = .val rv)
    (hnext : evalBlocks prog fuelNext fn closV (setLocal l1 dest rv) target = .val out) :
    ∀ (fuel' : Nat), fuelC + 1 ≤ fuel' → fuelNext + 1 ≤ fuel' →
      evalBlocks prog fuel' fn closV locs cur = .val out := by
  intro fuel' hfc hfnle
  obtain ⟨m, rfl⟩ : ∃ m, fuel' = m + 1 := ⟨fuel' - 1, by omega⟩
  rw [evalBlocks_succ]
  have hc' : evalBlocks prog m cfn (.clos cfid ccaps) clocs cfn.entry = .val rv :=
    evalBlocks_mono prog fuelC cfn (.clos cfid ccaps) clocs cfn.entry rv hcall m (by omega)
  simp only [hblk, hstm, hterm, he, hargs, hfn, hloc, hc']
  exact evalBlocks_mono prog fuelNext fn closV (setLocal l1 dest rv) target out hnext m (by omega)

def pc64 (w : W) : W := BitVec.zeroExtend 64 (BitVec.setWidth 32 w.cpop)

theorem pc64_toNat (w : W) : (pc64 w).toNat = w.cpop.toNat := by
  have hle : w.cpop.toNat ≤ 64 := BitVec.toNat_cpop_le w
  simp only [pc64, BitVec.toNat_setWidth]
  simp [BitVec.zeroExtend, BitVec.toNat_ofNat]
  omega

def foldPopSum (acc : W) (l : List W) : W :=
  match l with
  | [] => acc
  | w :: ws => foldPopSum (acc + pc64 w) ws

def wordPopSum (l : List W) : W :=
  match l with
  | [] => 0#64
  | w :: ws => pc64 w + wordPopSum ws

theorem wordPopSum_eq_fold (l : List W) : foldPopSum 0#64 l = wordPopSum l := by
  have hgen : ∀ (acc : W) (l : List W), foldPopSum acc l = acc + wordPopSum l := by
    intro acc l
    induction l generalizing acc with
    | nil => simp [foldPopSum, wordPopSum]
    | cons w ws ih =>
        change foldPopSum (acc + pc64 w) ws = acc + (pc64 w + wordPopSum ws)
        rw [ih, BitVec.add_assoc]
  simpa using hgen 0#64 l

theorem nthOpt_append_head {α : Type _} (p s : List α) :
    nthOpt (p ++ s) p.length = nthOpt s 0 := by
  induction p generalizing s with
  | nil => rfl
  | cons a p ih =>
      exact ih s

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

theorem nthOpt_lt_some_aux {α : Type _} (l : List α) (j : Nat) (hj : j < l.length) :
    ∃ v, nthOpt l j = some v := ⟨l[j]'hj, nthOpt_lt l j hj⟩

theorem spec_ctpop (fuel : Nat) (cv : MVal) (w : W) (hf : 64 ≤ fuel) :
    evalFn progCount fuel fidCtpop cv [.u w] = .val (.u32 (BitVec.setWidth 32 w.cpop)) := by
  exact evalFn_spec_of_ge (by rfl : evalFn progCount 64 fidCtpop cv [.u w] = _) hf

theorem spec_sum_add (fuel : Nat) (cv : MVal) (a b : W) (hf : 64 ≤ fuel) :
    evalFn progCount fuel fidSumAddClosure cv [.u a, .u b] = .val (.u (a + b)) := by
  exact evalFn_spec_of_ge (by rfl : evalFn progCount 64 fidSumAddClosure cv [.u a, .u b] = _) hf

theorem spec_count_ones_closure (fuel : Nat) (cv : MVal) (w : W) (hf : 64 ≤ fuel) :
    evalFn progCount fuel fidCountOnesClosure cv [.refU64 w] = .val (.u (pc64 w)) := by
  exact evalFn_spec_of_ge (by rfl : evalFn progCount 64 fidCountOnesClosure cv [.refU64 w] = _) hf

abbrev mapFoldCV : MVal := .clos fidMapFoldClosure [.clos fidCountOnesClosure [], .clos fidSumAddClosure []]

theorem spec_map_fold (fuel : Nat) (acc w : W) (hf : 64 ≤ fuel) :
    evalFn progCount fuel fidMapFoldClosure mapFoldCV [.u acc, .refU64 w] = .val (.u (acc + pc64 w)) := by
  exact evalFn_spec_of_ge (by rfl : evalFn progCount 64 fidMapFoldClosure mapFoldCV [.u acc, .refU64 w] = _) hf

-- Remove duplicate nthOpt_lt_some before nthOpt_lt

theorem spec_option_map_or (fuel : Nat) (cv d : MVal) (xs : List W) (R : List W → MVal) (Kf : Nat)
    (hinner : ∀ (k : Nat), Kf ≤ k →
      evalFn progCount k fidOuterClosure (.clos fidOuterClosure []) [.vecRef xs] = .val (R xs)) :
    Kf + 32 ≤ fuel →
    evalFn progCount fuel fidMapOr cv [.optVecRef (some xs), d, .clos fidOuterClosure []] = .val (R xs) := by
  intro hf
  rw [evalFn_eq]
  have hfn : findMFunc fidMapOr progCount = some fnOptionMapOr := by rfl
  have hloc : initLocals fnOptionMapOr cv [.optVecRef (some xs), d, .clos fidOuterClosure []] =
      some [(1, .optVecRef (some xs)), (2, d), (3, .clos fidOuterClosure [])] := by rfl
  simp only [hfn, hloc]
  set L0 : List (Nat × MVal) := [(1, .optVecRef (some xs)), (2, d), (3, .clos fidOuterClosure [])] with hL0
  have hblk0 : findMBlock 0 fnOptionMapOr.blocks = some
      { label := 0, stmts := [], term := .switchInt (.optDiscOf 1) [(0, 2), (1, 3)] 4 } := by rfl
  have hstm0 : evalStmts ([] : List MStmt) cv L0 = some L0 := by rfl
  have he : evalR cv L0 (.optDiscOf 1) = some (.u 1) := by simp [evalR, lookupL, hL0]
  have htg : switchTagOf (MVal.u (1#64 : W)) = some 1 := by rfl
  have hblk3 : findMBlock 3 fnOptionMapOr.blocks = some
      { label := 3, stmts := [.assign 4 (.optUnwrapVecRef 1)], term := .call (.copyL 3) [.copyL 4] 0 1 } := by rfl
  have hstm3 : evalStmts [.assign 4 (.optUnwrapVecRef 1)] cv L0 = some ((4, .vecRef xs) :: L0) := by
    simp [evalStmts, evalR, lookupL, setLocal, hL0]
  have heC : evalR cv ((4, .vecRef xs) :: L0) (.copyL 3) = some (.clos fidOuterClosure []) := by
    simp [evalR, lookupL, hL0]
  have hargsC : evalRList cv ((4, .vecRef xs) :: L0) [.copyL 4] = some [.vecRef xs] := by
    simp [evalRList, evalR, lookupL, hL0]
  have hfnF : findMFunc fidOuterClosure progCount = some fnOuterClosure := by rfl
  have hlocF : initLocals fnOuterClosure (.clos fidOuterClosure []) [.vecRef xs] =
      some [(1, .clos fidOuterClosure []), (2, .vecRef xs)] := by rfl
  have hcallB := evalFn_spec_as_blocks progCount Kf fidOuterClosure (.clos fidOuterClosure []) [.vecRef xs]
    (R xs) fnOuterClosure [(1, .clos fidOuterClosure []), (2, .vecRef xs)] hfnF hlocF
    (hinner Kf (by omega))
  have hblk1 : findMBlock 1 fnOptionMapOr.blocks = some
      { label := 1, stmts := [], term := .ret } := by rfl
  have hret1 : evalBlocks progCount 1 fnOptionMapOr cv
      (setLocal ((4, .vecRef xs) :: L0) 0 (R xs)) 1 = .val (R xs) :=
    blk_ret progCount fnOptionMapOr cv _ _ 1 _ (R xs) hblk1 (by rfl) rfl (lookupL_set_self _ _ _) 1 (by omega)
  have hc3 : evalBlocks progCount (Kf + 8) fnOptionMapOr cv ((4, .vecRef xs) :: L0) 3 = .val (R xs) :=
    blk_call progCount fnOptionMapOr cv _ _ 3 _ (.copyL 3) [.copyL 4] 0 1 fidOuterClosure [] [.vecRef xs]
      fnOuterClosure [(1, .clos fidOuterClosure []), (2, .vecRef xs)] (R xs) (R xs) Kf 1
      hblk3 hstm3 rfl heC hargsC hfnF hlocF hcallB hret1 (Kf + 8) (by omega) (by omega)
  exact blk_switch progCount fnOptionMapOr cv L0 L0 0 _ _ [(0, 2), (1, 3)] 4 (.u 1) 1 3 (R xs) (Kf + 8)
    hblk0 hstm0 rfl he htg (by decide) hc3 fuel (by omega)

theorem spec_option_map_or_none (fuel : Nat) (cv d : MVal) :
    64 ≤ fuel →
    evalFn progCount fuel fidMapOr cv [.optVecRef none, d, .clos fidOuterClosure []] = .val d := by
  intro hf
  rw [evalFn_eq]
  have hfn : findMFunc fidMapOr progCount = some fnOptionMapOr := by rfl
  have hloc : initLocals fnOptionMapOr cv [.optVecRef none, d, .clos fidOuterClosure []] =
      some [(1, .optVecRef none), (2, d), (3, .clos fidOuterClosure [])] := by rfl
  simp only [hfn, hloc]
  set L0 : List (Nat × MVal) := [(1, .optVecRef none), (2, d), (3, .clos fidOuterClosure [])] with hL0
  have hblk0 : findMBlock 0 fnOptionMapOr.blocks = some
      { label := 0, stmts := [], term := .switchInt (.optDiscOf 1) [(0, 2), (1, 3)] 4 } := by rfl
  have hstm0 : evalStmts ([] : List MStmt) cv L0 = some L0 := by rfl
  have he : evalR cv L0 (.optDiscOf 1) = some (.u 0) := by simp [evalR, lookupL, hL0]
  have htg : switchTagOf (MVal.u (0#64 : W)) = some 0 := by rfl
  have hblk2 : findMBlock 2 fnOptionMapOr.blocks = some
      { label := 2, stmts := [.assign 0 (.copyL 2)], term := .goto 1 } := by rfl
  have hstm2 : evalStmts [.assign 0 (.copyL 2)] cv L0 = some ((0, d) :: L0) := by
    simp [evalStmts, evalR, lookupL, setLocal, hL0]
  have hblk1 : findMBlock 1 fnOptionMapOr.blocks = some
      { label := 1, stmts := [], term := .ret } := by rfl
  have hret1 : evalBlocks progCount 1 fnOptionMapOr cv ((0, d) :: L0) 1 = .val d :=
    blk_ret progCount fnOptionMapOr cv _ _ 1 _ d hblk1 (by rfl) rfl (lookupL_set_self _ _ _) 1 (by omega)
  have hgoto : evalBlocks progCount 2 fnOptionMapOr cv L0 2 = .val d :=
    blk_goto progCount fnOptionMapOr cv _ _ 2 _ 1 d 1 hblk2 hstm2 rfl hret1 2 (by omega)
  exact blk_switch progCount fnOptionMapOr cv L0 L0 0 _ _ [(0, 2), (1, 3)] 4 (.u 0) 0 2 d 2
    hblk0 hstm0 rfl he htg (by decide) hgoto fuel (by omega)



theorem add1_toNat (x : W) (h : x.toNat + 1 < 2^64) : (x + 1#64).toNat = x.toNat + 1 := by
  have h1 : (1#64 : W).toNat = 1 := rfl
  rw [BitVec.toNat_add, h1, Nat.mod_eq_of_lt h]

theorem iter_fold_loop (rem : List W) (cv : MVal) (hremCap : rem.length < 2^64) :
    ∀ (s p : List W) (locs : List (Nat × MVal)) (acc iW : W) (nFuel : Nat),
      s ≠ [] →
      rem = p ++ s →
      lookupL locs 1 = some (.iterRem rem) →
      lookupL locs 3 = some mapFoldCV →
      lookupL locs 4 = some (.u acc) →
      lookupL locs 5 = some (.u iW) →
      iW.toNat = p.length →
      lookupL locs 6 = some (.u (BitVec.ofNat 64 rem.length)) →
      1024 * (s.length + 1) + 32 ≤ nFuel →
      evalBlocks progCount nFuel fnSliceIterFold cv locs 2 = .val (.u (foldPopSum acc s)) := by
  intro s p locs acc iW nFuel
  induction s generalizing p locs acc iW nFuel with
  | nil => intro hne; exact absurd rfl hne
  | cons w ws ih =>
      intro hne hrem h1 h3 h4 h5 hiW h6 hF
      have hs_pos : 0 < (w :: ws).length := by simp
      have hlencons : (w :: ws).length = ws.length + 1 := by simp
      have hremL : rem.length = p.length + (ws.length + 1) := by
        rw [hrem, List.length_append]
        simp [Nat.add_assoc]
      have hp_lt : p.length < rem.length := by omega
      have hi_lt : iW.toNat + 1 < 2^64 := by omega
      have hiNextNat : (iW + 1#64).toNat = p.length + 1 := by
        rw [add1_toNat iW hi_lt, hiW]
      have hlenW : (BitVec.ofNat 64 rem.length).toNat = rem.length := by
        rw [BitVec.toNat_ofNat]
        exact Nat.mod_eq_of_lt hremCap
      have hblock3 : ∀ (l1 : List (Nat × MVal)) (k : Nat),
          lookupL l1 4 = some (.u (acc + pc64 w)) →
          lookupL l1 5 = some (.u iW) →
          lookupL l1 6 = some (.u (BitVec.ofNat 64 rem.length)) →
          lookupL l1 1 = some (.iterRem rem) →
          lookupL l1 3 = some mapFoldCV →
          1024 * (ws.length + 1) + 64 ≤ k →
          evalBlocks progCount k fnSliceIterFold cv l1 3 = .val (.u (foldPopSum acc (w :: ws))) := by
        intro l1 k hl4 hl5 hl6 hl1 hl3 hk
        have hblk3 : findMBlock 3 fnSliceIterFold.blocks = some
            (MBlock.mk 3 [.assign 5 (.addU (.copyL 5) (.constU 1)), .assign 9 (.eqU (.copyL 5) (.copyL 6))]
              (.switchInt (.copyL 9) [(1, 4)] 2)) := by rfl
        set locsB := setLocal (setLocal l1 5 (.u (iW + 1#64))) 9
          (.b ((iW + 1#64) == (BitVec.ofNat 64 rem.length))) with hlocsB_def
        have hstm3 : evalStmts
            [.assign 5 (.addU (.copyL 5) (.constU 1)), .assign 9 (.eqU (.copyL 5) (.copyL 6))] cv l1 =
            some locsB := by
          rw [hlocsB_def]
          simp [evalStmts, evalR, lookupL, setLocal, hl5, hl6]
        by_cases hend : p.length + 1 = rem.length
        · have hws0 : ws.length = 0 := by omega
          have hwsnil : ws = [] := by simpa using hws0
          subst ws
          have hbeq : (iW + 1#64) = (BitVec.ofNat 64 rem.length) := by
            apply BitVec.eq_of_toNat_eq
            rw [hiNextNat, hlenW]
            omega
          have hbeqB : ((iW + 1#64) == (BitVec.ofNat 64 rem.length)) = true := by simp [hbeq]
          have he9t : evalR cv locsB (.copyL 9) = some (.b true) := by
            rw [hlocsB_def]
            simp [evalR, lookupL, setLocal, hbeqB]
          have htg : switchTagOf (MVal.b true) = some 1 := by rfl
          have hblk4 : findMBlock 4 fnSliceIterFold.blocks = some
              (MBlock.mk 4 [.assign 0 (.copyL 4)] .ret) := by rfl
          set locsC := setLocal locsB 0 (.u (acc + pc64 w)) with hlocsC_def
          have hstm4 : evalStmts [.assign 0 (.copyL 4)] cv locsB = some locsC := by
            rw [hlocsC_def]
            have h4 : lookupL locsB 4 = some (.u (acc + pc64 w)) := by
              rw [hlocsB_def]
              simp [lookupL, setLocal, hl4]
            simp [evalStmts, evalR, lookupL, setLocal, h4]
          have hv0 : lookupL locsC 0 = some (.u (acc + pc64 w)) := by
            rw [hlocsC_def]
            exact lookupL_set_self _ _ _
          have hret4 : evalBlocks progCount 1 fnSliceIterFold cv locsB 4 = .val (.u (acc + pc64 w)) := by
            apply blk_ret (hblk := hblk4) (hstm := hstm4) (hterm := rfl) (hv := hv0)
            omega
          have hsw := blk_switch (hblk := hblk3) (hstm := hstm3) (hterm := rfl) (he := he9t) (htg := htg)
            (htarget := (by decide : switchTarget 1 [(1, 4)] 2 = 4)) (hnext := hret4)
          have hfin := hsw k (by omega)
          exact hfin
        · have hbeq : (iW + 1#64) ≠ (BitVec.ofNat 64 rem.length) := by
            intro heq
            have := congrArg BitVec.toNat heq
            rw [hiNextNat, hlenW] at this
            omega
          have hbeqB : ((iW + 1#64) == (BitVec.ofNat 64 rem.length)) = false := by simp [hbeq]
          have he9f : evalR cv locsB (.copyL 9) = some (.b false) := by
            rw [hlocsB_def]
            simp [evalR, lookupL, setLocal, hbeqB]
          have htg : switchTagOf (MVal.b false) = some 0 := by rfl
          have hwsne : ws ≠ [] := by
            intro hwse
            apply hend
            have : ws.length = 0 := by simp [hwse]
            omega
          have hl1B : lookupL locsB 1 = some (.iterRem rem) := by
            rw [hlocsB_def]; simp [lookupL, setLocal, hl1]
          have hl3B : lookupL locsB 3 = some mapFoldCV := by
            rw [hlocsB_def]; simp [lookupL, setLocal, hl3]
          have hl4B : lookupL locsB 4 = some (.u (acc + pc64 w)) := by
            rw [hlocsB_def]; simp [lookupL, setLocal, hl4]
          have hl5B : lookupL locsB 5 = some (.u (iW + 1#64)) := by
            rw [hlocsB_def]; simp [lookupL, setLocal]
          have hiNextLen : (iW + 1#64).toNat = (p ++ [w]).length := by
            rw [hiNextNat]; simp [List.length_append]
          have hl6B : lookupL locsB 6 = some (.u (BitVec.ofNat 64 rem.length)) := by
            rw [hlocsB_def]; simp [lookupL, setLocal, hl6]
          have hremNext : rem = (p ++ [w]) ++ ws := by
            rw [hrem, List.append_assoc]; rfl
          have hIH := ih (p := p ++ [w]) (locs := locsB) (acc := acc + pc64 w) (iW := iW + 1#64)
            (nFuel := 1024 * (ws.length + 1) + 32) hwsne hremNext hl1B hl3B hl4B hl5B hiNextLen hl6B (by omega)
          have hsw := blk_switch (hblk := hblk3) (hstm := hstm3) (hterm := rfl) (he := he9f) (htg := htg)
            (htarget := (by decide : switchTarget 0 [(1, 4)] 2 = 2)) (hnext := hIH)
          have hfin := hsw k (by omega)
          exact hfin
      have hblk2 : findMBlock 2 fnSliceIterFold.blocks = some
          (MBlock.mk 2 [] (.call (.copyL 3) [.copyL 4, .iterAtRef 1 (.copyL 5)] 4 3)) := by rfl
      have hstm2 : evalStmts ([] : List MStmt) cv locs = some locs := by rfl
      have heC : evalR cv locs (.copyL 3) = some mapFoldCV := by simp [evalR, h3]
      have hargs : evalRList cv locs [.copyL 4, .iterAtRef 1 (.copyL 5)] = some [.u acc, .refU64 w] := by
        have hnth := nthOpt_append_head p (w :: ws)
        rw [← hrem] at hnth
        simp only [evalRList, evalR, h1, h4, h5, hiW]
        simp only [hnth]
        rfl
      have hfnF : findMFunc fidMapFoldClosure progCount = some fnMapFoldClosure := by rfl
      have hlocF : initLocals fnMapFoldClosure mapFoldCV [.u acc, .refU64 w] =
          some [(1, mapFoldCV), (2, .u acc), (3, .refU64 w)] := by rfl
      have hcallB : evalBlocks progCount 64 fnMapFoldClosure mapFoldCV
          [(1, mapFoldCV), (2, .u acc), (3, .refU64 w)] fnMapFoldClosure.entry = .val (.u (acc + pc64 w)) :=
        evalFn_spec_as_blocks progCount 64 fidMapFoldClosure mapFoldCV [.u acc, .refU64 w]
          (.u (acc + pc64 w)) fnMapFoldClosure [(1, mapFoldCV), (2, .u acc), (3, .refU64 w)]
          hfnF hlocF (spec_map_fold 64 acc w (by omega))
      have hnext3 := hblock3 (setLocal locs 4 (.u (acc + pc64 w))) (1024 * (ws.length + 1) + 64)
        (lookupL_set_self _ _ _) (by simp [lookupL, setLocal, h5]) (by simp [lookupL, setLocal, h6])
        (by simp [lookupL, setLocal, h1]) (by simp [lookupL, setLocal, h3]) (by omega)
      have hc2 := blk_call (hblk := hblk2) (hstm := hstm2) (hterm := rfl) (he := heC) (hargs := hargs)
        (hfn := hfnF) (hloc := hlocF) (hcall := hcallB) (hnext := hnext3)
      have hc2' := hc2 nFuel (by omega) (by omega)
      exact hc2'

theorem spec_iter_fold (fuel : Nat) (cv : MVal) (rem : List W) (initAcc : W)
    (hremCap : rem.length < 2^64) (hf : 1024 * (rem.length + 1) + 64 ≤ fuel) :
    evalFn progCount fuel fidIterFold cv [.iterRem rem, .u initAcc, mapFoldCV] =
      .val (.u (foldPopSum initAcc rem)) := by
  rw [evalFn_eq]
  have hfn : findMFunc fidIterFold progCount = some fnSliceIterFold := by rfl
  have hloc : initLocals fnSliceIterFold cv [.iterRem rem, .u initAcc, mapFoldCV] =
      some [(1, .iterRem rem), (2, .u initAcc), (3, mapFoldCV)] := by rfl
  simp only [hfn, hloc]
  set L0 : List (Nat × MVal) := [(1, .iterRem rem), (2, .u initAcc), (3, mapFoldCV)] with hL0_def
  have hblk0 : findMBlock 0 fnSliceIterFold.blocks = some
      (MBlock.mk 0 [] (.switchInt (.iterIsEmpty 1) [(1, 5)] 1)) := by rfl
  have hstm0 : evalStmts ([] : List MStmt) cv L0 = some L0 := by rfl
  cases rem with
  | nil =>
      have he : evalR cv L0 (.iterIsEmpty 1) = some (.b true) := by simp [evalR, lookupL, hL0_def]
      have htg : switchTagOf (MVal.b true) = some 1 := by rfl
      have hblk5 : findMBlock 5 fnSliceIterFold.blocks = some
          (MBlock.mk 5 [.assign 0 (.copyL 2)] .ret) := by rfl
      have hstm5 : evalStmts [.assign 0 (.copyL 2)] cv L0 = some (setLocal L0 0 (.u initAcc)) := by
        simp [evalStmts, evalR, lookupL, hL0_def, setLocal]
      have hv0 : lookupL (setLocal L0 0 (.u initAcc)) 0 = some (.u initAcc) := lookupL_set_self _ _ _
      have hret5 : evalBlocks progCount 1 fnSliceIterFold cv L0 5 = .val (.u initAcc) := by
        apply blk_ret (hblk := hblk5) (hstm := hstm5) (hterm := rfl) (hv := hv0)
        omega
      exact (blk_switch (hblk := hblk0) (hstm := hstm0) (hterm := rfl) (he := he) (htg := htg)
        (htarget := (by decide : switchTarget 1 [(1, 5)] 1 = 5)) (hnext := hret5)) fuel (by omega)
  | cons w ws =>
      have he : evalR cv L0 (.iterIsEmpty 1) = some (.b false) := by simp [evalR, lookupL, hL0_def]
      have htg : switchTagOf (MVal.b false) = some 0 := by rfl
      have hblk1 : findMBlock 1 fnSliceIterFold.blocks = some
          (MBlock.mk 1 [.assign 4 (.copyL 2), .assign 5 (.constU 0), .assign 6 (.iterLen 1)] (.goto 2)) := by rfl
      have hstm1 : evalStmts [.assign 4 (.copyL 2), .assign 5 (.constU 0), .assign 6 (.iterLen 1)] cv L0 = some
          (setLocal (setLocal (setLocal L0 4 (.u initAcc)) 5 (MVal.u 0))
            6 (MVal.u (BitVec.ofNat 64 (w :: ws).length))) := by
        simp [evalStmts, evalR, lookupL, hL0_def, setLocal]
      have hlocs1_next : evalBlocks progCount (1024 * ((w :: ws).length + 1) + 32) fnSliceIterFold cv
          (setLocal (setLocal (setLocal L0 4 (.u initAcc)) 5 (MVal.u 0))
            6 (MVal.u (BitVec.ofNat 64 (w :: ws).length))) 2 = .val (.u (foldPopSum initAcc (w :: ws))) := by
        have hl1' : lookupL (setLocal (setLocal (setLocal L0 4 (.u initAcc)) 5 (MVal.u 0))
            6 (MVal.u (BitVec.ofNat 64 (w :: ws).length))) 1 = some (.iterRem (w :: ws)) := by
          simp [lookupL, hL0_def, setLocal]
        have hl3' : lookupL (setLocal (setLocal (setLocal L0 4 (.u initAcc)) 5 (MVal.u 0))
            6 (MVal.u (BitVec.ofNat 64 (w :: ws).length))) 3 = some mapFoldCV := by
          simp [lookupL, hL0_def, setLocal]
        apply iter_fold_loop (w :: ws) cv hremCap (w :: ws) [] _ initAcc (0#64 : W)
          (1024 * ((w :: ws).length + 1) + 32)
        · simp
        · simp
        · exact hl1'
        · exact hl3'
        · simp [lookupL, setLocal]
        · simp [lookupL, setLocal]
        · rfl
        · simp [lookupL, setLocal]
        · omega
      have hgoto1 := blk_goto (prog := progCount) (fn := fnSliceIterFold) (closV := cv)
        (locs := L0) (l1 := setLocal (setLocal (setLocal L0 4 (.u initAcc)) 5 (MVal.u 0))
          6 (MVal.u (BitVec.ofNat 64 (w :: ws).length))) (cur := 1) (blk := MBlock.mk 1
          [.assign 4 (.copyL 2), .assign 5 (.constU 0), .assign 6 (.iterLen 1)] (.goto 2)) (t := 2)
        (out := MVal.u (foldPopSum initAcc (w :: ws))) (fuelNext := 1024 * ((w :: ws).length + 1) + 32)
        hblk1 hstm1 rfl hlocs1_next
      have hg1 := hgoto1 (1024 * ((w :: ws).length + 1) + 32 + 1) (by omega)
      have hfin := (blk_switch (hblk := hblk0) (hstm := hstm0) (hterm := rfl) (he := he) (htg := htg)
        (htarget := (by decide : switchTarget 0 [(1, 5)] 1 = 1)) (hnext := hg1)) fuel (by omega)
      exact hfin



theorem blk_assert (prog : List MFunc) (fn : MFunc) (closV : MVal)
    (locs l1 : List (Nat × MVal)) (cur : Nat) (blk : MBlock) (e : RVal) (succ : Nat)
    (out : MVal) (fuelNext : Nat)
    (hblk : findMBlock cur fn.blocks = some blk)
    (hstm : evalStmts blk.stmts closV locs = some l1)
    (hterm : blk.term = .assertTerm e succ)
    (he : evalR closV l1 e = some (.b true))
    (hnext : evalBlocks prog fuelNext fn closV l1 succ = .val out) :
    ∀ (fuel' : Nat), fuelNext + 1 ≤ fuel' → evalBlocks prog fuel' fn closV locs cur = .val out := by
  intro fuel' hf
  obtain ⟨m, rfl⟩ : ∃ m, fuel' = m + 1 := ⟨fuel' - 1, by omega⟩
  rw [evalBlocks_succ]
  simp only [hblk, hstm, hterm, he]
  exact evalBlocks_mono prog fuelNext fn closV l1 succ out hnext m (by omega)

def unknownsSum (uo : Option (List W)) : W :=
  match uo with
  | none => 0#64
  | some xs => foldPopSum 0#64 xs

theorem spec_outer_closure (fuel : Nat) (cv : MVal) (xs : List W)
    (hlenB : xs.length ≤ 1152921504606846975) (hf : 1024 * (xs.length + 1) + 1024 ≤ fuel) :
    evalFn progCount fuel fidOuterClosure cv [.vecRef xs] = .val (.u (foldPopSum 0#64 xs)) := by
  rw [evalFn_eq]
  have hfn : findMFunc fidOuterClosure progCount = some fnOuterClosure := by rfl
  have hloc : initLocals fnOuterClosure cv [.vecRef xs] = some [(1, cv), (2, .vecRef xs)] := by rfl
  simp only [hfn, hloc]
  set L0 : List (Nat × MVal) := [(1, cv), (2, .vecRef xs)] with hL0_def
  have h2 : lookupL L0 2 = some (.vecRef xs) := by simp [lookupL, hL0_def]
  set locsO1 : List (Nat × MVal) := (setLocal L0 3 (MVal.iterRem xs)) with hlocsO1_def
  have hblk0 : findMBlock 0 fnOuterClosure.blocks = some
      (MBlock.mk 0 [.assign 3 (.iterFromVec 2)]
        (.call (.constClos fidIterFold)
          [.copyL 3, .constU 0, .mkClos2 fidMapFoldClosure (.constClos fidCountOnesClosure) (.constClos fidSumAddClosure)] 0 1)) := by rfl
  have hstm0 : evalStmts [.assign 3 (.iterFromVec 2)] cv L0 = some locsO1 := by
    rw [hlocsO1_def]
    simp [evalStmts, evalR, lookupL, setLocal, h2]
  have heC : evalR cv locsO1 (.constClos fidIterFold) = some (.clos fidIterFold []) := by simp [evalR]
  have h3l1 : lookupL locsO1 3 = some (.iterRem xs) := by
    rw [hlocsO1_def]; exact lookupL_set_self _ _ _
  have hargs : evalRList cv locsO1
      [.copyL 3, .constU 0, .mkClos2 fidMapFoldClosure (.constClos fidCountOnesClosure) (.constClos fidSumAddClosure)] =
      some [.iterRem xs, .u 0#64, mapFoldCV] := by
    simp [evalRList, evalR, h3l1, mapFoldCV]
  have hfnF : findMFunc fidIterFold progCount = some fnSliceIterFold := by rfl
  have hlocF : initLocals fnSliceIterFold (.clos fidIterFold []) [.iterRem xs, .u 0#64, mapFoldCV] =
      some [(1, .iterRem xs), (2, .u 0#64), (3, mapFoldCV)] := by rfl
  have hlenCap : xs.length < 2^64 := by
    have h64 : (2 : Nat) ^ 64 = 18446744073709551616 := by decide
    omega
  have hcallB := evalFn_spec_as_blocks progCount (1024 * (xs.length + 1) + 64) fidIterFold
    (.clos fidIterFold []) [.iterRem xs, .u 0#64, mapFoldCV] (.u (foldPopSum 0#64 xs)) fnSliceIterFold
    [(1, .iterRem xs), (2, .u 0#64), (3, mapFoldCV)] hfnF hlocF
    (spec_iter_fold _ (.clos fidIterFold []) xs (0#64) hlenCap (by omega))
  have hblk1 : findMBlock 1 fnOuterClosure.blocks = some (MBlock.mk 1 [] .ret) := by rfl
  have hstm1 : evalStmts ([] : List MStmt) cv (setLocal locsO1 0 (.u (foldPopSum 0#64 xs))) =
      some (setLocal locsO1 0 (.u (foldPopSum 0#64 xs))) := by rfl
  have hv0 : lookupL (setLocal locsO1 0 (.u (foldPopSum 0#64 xs))) 0 = some (.u (foldPopSum 0#64 xs)) :=
    lookupL_set_self _ _ _
  have hret1 : evalBlocks progCount 1 fnOuterClosure cv (setLocal locsO1 0 (.u (foldPopSum 0#64 xs))) 1 =
      .val (.u (foldPopSum 0#64 xs)) := by
    apply blk_ret (hblk := hblk1) (hstm := hstm1) (hterm := rfl) (hv := hv0)
    omega
  apply blk_call (hblk := hblk0) (hstm := hstm0) (hterm := rfl) (he := heC) (hargs := hargs)
    (hfn := hfnF) (hloc := hlocF) (hcall := hcallB) (hnext := hret1) <;> omega

theorem spec_main_unmod (fuel : Nat) (cv : MVal) (uo : Option (List W))
    (hbound : ∀ xs, uo = some xs → xs.length ≤ 1152921504606846975)
    (hf : 1024 * ((match uo with | some xs => xs.length | none => 0) + 1) + 8192 ≤ fuel) :
    evalFn progCount fuel fidMainUnmod cv [.triRef uo] = .val (.u (unknownsSum uo)) := by
  rw [evalFn_eq]
  have hfn : findMFunc fidMainUnmod progCount = some fnMainUnmod := by rfl
  have hloc : initLocals fnMainUnmod cv [.triRef uo] = some [(1, .triRef uo)] := by rfl
  simp only [hfn, hloc]
  set L0 : List (Nat × MVal) := [(1, .triRef uo)] with hL0_def
  have hblk0 : findMBlock 0 fnMainUnmod.blocks = some
      (MBlock.mk 0 [.assign 3 (.discUnk 1)] (.switchInt (.copyL 3) [(0, 4), (1, 5)] 3)) := by rfl
  have hblk2 : findMBlock 2 fnMainUnmod.blocks = some
      (MBlock.mk 2 [] (.call (.constClos fidMapOr) [.copyL 2, .constU 0, .constClos fidOuterClosure] 0 1)) := by rfl
  have hblk1 : findMBlock 1 fnMainUnmod.blocks = some (MBlock.mk 1 [] .ret) := by rfl
  have hfnMapOr : findMFunc fidMapOr progCount = some fnOptionMapOr := by rfl
  cases uo with
  | none =>
      set L1 := (setLocal L0 3 (MVal.u (0#64 : W))) with hL1_def
      have hstm0 : evalStmts [.assign 3 (.discUnk 1)] cv L0 = some L1 := by
        rw [hL1_def]; simp [evalStmts, evalR, lookupL, setLocal, hL0_def]
      have he : evalR cv L1 (.copyL 3) = some (.u 0#64) := by simp [evalR, lookupL, hL1_def, setLocal, hL0_def]
      have hblk4 : findMBlock 4 fnMainUnmod.blocks = some
          (MBlock.mk 4 [.assign 2 .optNone] (.goto 2)) := by rfl
      set L4 := (setLocal L1 2 (.optVecRef none)) with hL4_def
      have hstm4 : evalStmts [.assign 2 .optNone] cv L1 = some L4 := by
        rw [hL4_def]; simp [evalStmts, evalR, lookupL, setLocal, hL1_def, hL0_def]
      have hl2 : lookupL L4 2 = some (.optVecRef none) := by rw [hL4_def]; exact lookupL_set_self _ _ _
      have hargs : evalRList cv L4 [.copyL 2, .constU 0, .constClos fidOuterClosure] =
          some [.optVecRef none, .u 0#64, .clos fidOuterClosure []] := by
        simp [evalRList, evalR, lookupL, hl2]
      have hcallB := evalFn_spec_as_blocks progCount 64 fidMapOr (.clos fidMapOr [])
        [.optVecRef none, .u 0#64, .clos fidOuterClosure []] (.u 0#64) fnOptionMapOr
        [(1, .optVecRef none), (2, .u 0#64), (3, .clos fidOuterClosure [])]
        hfnMapOr (by rfl) (spec_option_map_or_none 64 (.clos fidMapOr []) (.u 0#64) (by omega))
      have hret1 : evalBlocks progCount 1 fnMainUnmod cv (setLocal L4 0 (.u (unknownsSum none))) 1 =
          .val (.u (unknownsSum none)) := by
        apply blk_ret (hblk := hblk1) (hstm := by rfl) (hterm := rfl) (hv := lookupL_set_self _ _ _)
        omega
      have hc2 : evalBlocks progCount 256 fnMainUnmod cv L4 2 = .val (.u (unknownsSum none)) := by
        apply blk_call (hblk := hblk2) (hstm := by rfl) (hterm := rfl)
          (he := by simp [evalR]) (hargs := hargs) (hfn := hfnMapOr) (hloc := by rfl)
          (hcall := hcallB) (hnext := hret1) <;> omega
      have hg4 : evalBlocks progCount 512 fnMainUnmod cv L1 4 = .val (.u (unknownsSum none)) := by
        apply blk_goto (hblk := hblk4) (hstm := hstm4) (hterm := rfl) (hnext := hc2) <;> omega
      have htg : switchTagOf (MVal.u (0#64 : W)) = some 0 := by rfl
      apply blk_switch (hblk := hblk0) (hstm := hstm0) (hterm := rfl) (he := he) (htg := htg)
        (htarget := (by decide : switchTarget 0 [(0, 4), (1, 5)] 3 = 4)) (hnext := hg4)
      omega
  | some xs =>
      have hlenB := hbound xs rfl
      set L1 := (setLocal L0 3 (MVal.u (1#64 : W))) with hL1_def
      have hstm0 : evalStmts [.assign 3 (.discUnk 1)] cv L0 = some L1 := by
        rw [hL1_def]; simp [evalStmts, evalR, lookupL, setLocal, hL0_def]
      have he : evalR cv L1 (.copyL 3) = some (.u 1#64) := by simp [evalR, lookupL, hL1_def, setLocal, hL0_def]
      have hblk5 : findMBlock 5 fnMainUnmod.blocks = some
          (MBlock.mk 5 [.assign 4 (.fieldUnkRef 1), .assign 2 (.optSomeOf (.copyL 4))] (.goto 2)) := by rfl
      set L5 := (setLocal (setLocal L1 4 (MVal.vecRef xs)) 2 (MVal.optVecRef (some xs))) with hL5_def
      have hstm5 : evalStmts [.assign 4 (.fieldUnkRef 1), .assign 2 (.optSomeOf (.copyL 4))] cv L1 = some L5 := by
        rw [hL5_def]
        simp [evalStmts, evalR, lookupL, setLocal, hL1_def, hL0_def]
      have hl2 : lookupL L5 2 = some (.optVecRef (some xs)) := by rw [hL5_def]; exact lookupL_set_self _ _ _
      have hargs : evalRList cv L5 [.copyL 2, .constU 0, .constClos fidOuterClosure] =
          some [.optVecRef (some xs), .u 0#64, .clos fidOuterClosure []] := by
        simp [evalRList, evalR, lookupL, hl2]
      set Kf : Nat := 1024 * (xs.length + 1) + 1024 with hKf_def
      have hcallB := evalFn_spec_as_blocks progCount (Kf + 32) fidMapOr (.clos fidMapOr [])
        [.optVecRef (some xs), .u 0#64, .clos fidOuterClosure []] (.u (foldPopSum 0#64 xs)) fnOptionMapOr
        [(1, .optVecRef (some xs)), (2, .u 0#64), (3, .clos fidOuterClosure [])]
        hfnMapOr (by rfl)
        (spec_option_map_or (Kf + 32) (.clos fidMapOr []) (.u 0#64) xs
          (fun ys => MVal.u (foldPopSum 0#64 ys)) Kf
          (fun k hk => spec_outer_closure k (.clos fidOuterClosure []) xs hlenB (by omega)) (by omega))
      have hret1 : evalBlocks progCount 1 fnMainUnmod cv (setLocal L5 0 (.u (unknownsSum (some xs)))) 1 =
          .val (.u (unknownsSum (some xs))) := by
        apply blk_ret (hblk := hblk1) (hstm := by rfl) (hterm := rfl) (hv := lookupL_set_self _ _ _)
        omega
      have hc2 : evalBlocks progCount (Kf + 64) fnMainUnmod cv L5 2 = .val (.u (unknownsSum (some xs))) := by
        apply blk_call (hblk := hblk2) (hstm := by rfl) (hterm := rfl)
          (he := by simp [evalR]) (hargs := hargs) (hfn := hfnMapOr) (hloc := by rfl)
          (hcall := hcallB) (hnext := hret1) <;> omega
      have hg5 : evalBlocks progCount (Kf + 128) fnMainUnmod cv L1 5 = .val (.u (unknownsSum (some xs))) := by
        apply blk_goto (hblk := hblk5) (hstm := hstm5) (hterm := rfl) (hnext := hc2) <;> omega
      have htg : switchTagOf (MVal.u (1#64 : W)) = some 1 := by rfl
      apply blk_switch (hblk := hblk0) (hstm := hstm0) (hterm := rfl) (he := he) (htg := htg)
        (htarget := (by decide : switchTarget 1 [(0, 4), (1, 5)] 3 = 5)) (hnext := hg5)
      rw [hKf_def]
      dsimp only at hf
      omega


def uoLen (uo : Option (List W)) : Nat :=
  match uo with
  | none => 0
  | some xs => xs.length

theorem rewrite_loop (rem : List W) (cv : MVal) (hlenB : rem.length ≤ 1152921504606846975) :
    ∀ (s p : List W) (locs : List (Nat × MVal)) (acc iW : W) (nFuel : Nat),
      rem = p ++ s →
      lookupL locs 3 = some (.vecRef rem) →
      lookupL locs 0 = some (.u acc) →
      lookupL locs 4 = some (.u iW) →
      iW.toNat = p.length →
      4096 * (s.length + 1) + 512 ≤ nFuel →
      evalBlocks progCount nFuel fnMainRewrite cv locs 1 = .val (.u (foldPopSum acc s)) := by
  have hremCap : rem.length < 2^64 := by
    have h64 : (2 : Nat) ^ 64 = 18446744073709551616 := by decide
    omega
  have hconst : (1152921504606846975 : W).toNat = 1152921504606846975 := by decide
  have hlenW : (BitVec.ofNat 64 rem.length).toNat = rem.length := by
    rw [BitVec.toNat_ofNat]
    exact Nat.mod_eq_of_lt hremCap
  intro s p locs acc iW nFuel
  induction s generalizing p locs acc iW nFuel with
  | nil =>
      intro hrem h3 h0 h4 hiW hF
      have hremP : rem = p := by simpa using hrem
      have hi_eq : iW.toNat = rem.length := by rw [hiW, hremP]
      set locsR1 : List (Nat × MVal) := (setLocal (setLocal (setLocal (setLocal locs 6 (MVal.u iW)) 7 (MVal.u (BitVec.ofNat 64 rem.length))) 15 (MVal.b (rem.length ≤ 1152921504606846975))) 5 (MVal.b (iW.toNat < rem.length))) with hLR1_def
      have hblk1 : findMBlock 1 fnMainRewrite.blocks = some
          (MBlock.mk 1 [.assign 6 (.copyL 4), .assign 7 (.vecLenOf 3),
            .assign 15 (.le (.copyL 7) (.constU 1152921504606846975)),
            .assume (.copyL 15), .assign 5 (.lt (.copyL 6) (.copyL 7))]
            (.switchInt (.copyL 5) [(0, 3)] 2)) := by rfl
      have hstm1 : evalStmts [.assign 6 (.copyL 4), .assign 7 (.vecLenOf 3), .assign 15 (.le (.copyL 7) (.constU 1152921504606846975)), .assume (.copyL 15), .assign 5 (.lt (.copyL 6) (.copyL 7))] cv locs = some locsR1 := by
        rw [hLR1_def]
        simp [evalStmts, evalR, lookupL, setLocal, h3, h4, hlenW, hconst, hlenB, hi_eq]
      have he5 : evalR cv locsR1 (.copyL 5) = some (.b false) := by
        rw [hLR1_def]
        simp [evalR, lookupL, setLocal, hi_eq]
      have htg : switchTagOf (MVal.b false) = some 0 := by rfl
      have hblk3 : findMBlock 3 fnMainRewrite.blocks = some (MBlock.mk 3 [] (.goto 4)) := by rfl
      have hblk4 : findMBlock 4 fnMainRewrite.blocks = some (MBlock.mk 4 [] .ret) := by rfl
      have h4R1 : lookupL locsR1 0 = some (.u acc) := by
        rw [hLR1_def]; simp [lookupL, setLocal, h0, h4, h3]
      have hret4 : evalBlocks progCount 1 fnMainRewrite cv locsR1 4 = .val (.u acc) := by
        apply blk_ret (hblk := hblk4) (hstm := by rfl) (hterm := rfl) (hv := h4R1) <;> omega
      have hg3 : evalBlocks progCount 4 fnMainRewrite cv locsR1 3 = .val (.u acc) := by
        apply blk_goto (hblk := hblk3) (hstm := by rfl) (hterm := rfl) (hnext := hret4) <;> omega
      have hsw := (blk_switch (hblk := hblk1) (hstm := hstm1) (hterm := rfl) (he := he5) (htg := htg)
        (htarget := (by decide : switchTarget 0 [(0, 3)] 2 = 3)) (hnext := hg3))
      have hfin := hsw nFuel (by omega)
      exact hfin
  | cons w ws ih =>
      intro hrem h3 h0 h4 hiW hF
      have hremL : rem.length = p.length + (ws.length + 1) := by
        rw [hrem, List.length_append]; simp
      have hp_lt : p.length < rem.length := by omega
      have hlencons : (w :: ws).length = ws.length + 1 := by simp
      have hlt : iW.toNat < rem.length := by rw [hiW]; exact hp_lt
      have hi_lt : iW.toNat + 1 < 2^64 := by omega
      have hiNextNat : (iW + 1#64).toNat = (p ++ [w]).length := by
        rw [add1_toNat iW hi_lt, hiW, List.length_append]; simp
      have hremNext : rem = (p ++ [w]) ++ ws := by
        rw [hrem]; simp [List.append_assoc]
      set locsR1 : List (Nat × MVal) := (setLocal (setLocal (setLocal (setLocal locs 6 (MVal.u iW)) 7 (MVal.u (BitVec.ofNat 64 rem.length))) 15 (MVal.b (rem.length ≤ 1152921504606846975))) 5 (MVal.b (iW.toNat < rem.length))) with hLR1_def
      have hblk1 : findMBlock 1 fnMainRewrite.blocks = some
          (MBlock.mk 1 [.assign 6 (.copyL 4), .assign 7 (.vecLenOf 3),
            .assign 15 (.le (.copyL 7) (.constU 1152921504606846975)),
            .assume (.copyL 15), .assign 5 (.lt (.copyL 6) (.copyL 7))]
            (.switchInt (.copyL 5) [(0, 3)] 2)) := by rfl
      have hstm1 : evalStmts [.assign 6 (.copyL 4), .assign 7 (.vecLenOf 3), .assign 15 (.le (.copyL 7) (.constU 1152921504606846975)), .assume (.copyL 15), .assign 5 (.lt (.copyL 6) (.copyL 7))] cv locs = some locsR1 := by
        rw [hLR1_def]
        simp [evalStmts, evalR, lookupL, setLocal, h3, h4, hlenW, hconst, hlenB]
      have he5 : evalR cv locsR1 (.copyL 5) = some (.b true) := by
        rw [hLR1_def]
        simp [evalR, lookupL, setLocal, hlt]
      have htg : switchTagOf (MVal.b true) = some 1 := by rfl
      -- Block 2 stmts and assert
      set locsR2 : List (Nat × MVal) := (setLocal (setLocal (setLocal (setLocal locsR1 12 (MVal.u iW)) 18 (MVal.u (BitVec.ofNat 64 rem.length))) 16 (MVal.rawSlice rem)) 20 (MVal.b (iW.toNat < rem.length))) with hLR2_def
      have hblk2 : findMBlock 2 fnMainRewrite.blocks = some
          (MBlock.mk 2 [.assign 12 (.copyL 4), .assign 18 (.vecLenOf 3), .assign 16 (.rawSliceOfVec 3),
            .assign 20 (.lt (.copyL 12) (.copyL 18))] (.assertTerm (.copyL 20) 8)) := by rfl
      have hstm2 : evalStmts [.assign 12 (.copyL 4), .assign 18 (.vecLenOf 3), .assign 16 (.rawSliceOfVec 3), .assign 20 (.lt (.copyL 12) (.copyL 18))] cv locsR1 = some locsR2 := by
        rw [hLR2_def]
        simp [evalStmts, evalR, lookupL, setLocal, hLR1_def, h3, h4, hlenW]
      have he20 : evalR cv locsR2 (.copyL 20) = some (.b true) := by
        rw [hLR2_def]
        simp [evalR, lookupL, setLocal, hlt]
      -- Block 8 stmts and ctpop call
      have hnthI : nthOpt rem iW.toNat = some w := by
        rw [hiW, hrem, nthOpt_append_head]
        rfl
      set locsR8 : List (Nat × MVal) := (setLocal (setLocal locsR2 11 (MVal.refU64 w)) 10 (MVal.u w)) with hLR8_def
      have hblk8 : findMBlock 8 fnMainRewrite.blocks = some
          (MBlock.mk 8 [.assign 11 (.indexRawSliceRef 16 (.copyL 12)), .assign 10 (.derefU64 (.copyL 11))]
            (.call (.constClos fidCtpop) [.copyL 10] 9 9)) := by rfl
      have hstm8 : evalStmts [.assign 11 (.indexRawSliceRef 16 (.copyL 12)), .assign 10 (.derefU64 (.copyL 11))] cv locsR2 = some locsR8 := by
        rw [hLR8_def]
        simp [evalStmts, evalR, lookupL, setLocal, hLR2_def, hnthI]
      have heCt : evalR cv locsR8 (.constClos fidCtpop) = some (.clos fidCtpop []) := by simp [evalR]
      have hargsCt : evalRList cv locsR8 [.copyL 10] = some [.u w] := by
        rw [hLR8_def]
        simp [evalRList, evalR, lookupL, setLocal]
      have hfnCt : findMFunc fidCtpop progCount = some fnCtpop := by rfl
      have hlocCt : initLocals fnCtpop (.clos fidCtpop []) [.u w] = some [(1, .u w)] := by rfl
      have hcallCt : evalBlocks progCount 64 fnCtpop (.clos fidCtpop []) [(1, .u w)] fnCtpop.entry =
          .val (.u32 (BitVec.setWidth 32 w.cpop)) :=
        evalFn_spec_as_blocks progCount 64 fidCtpop (.clos fidCtpop []) [.u w]
          (.u32 (BitVec.setWidth 32 w.cpop)) fnCtpop [(1, .u w)] hfnCt hlocCt
          (spec_ctpop 64 (.clos fidCtpop []) w (by omega))
      -- Block 9 stmts on setLocal locsR8 9 rv
      have hl9in4 : True := trivial
      have hg9 : evalBlocks progCount (4096 * (ws.length + 1) + 600) fnMainRewrite cv
          (setLocal locsR8 9 (.u32 (BitVec.setWidth 32 w.cpop))) 9 = .val (.u (foldPopSum (acc + pc64 w) ws)) := by
        set locsR9 : List (Nat × MVal) := (setLocal (setLocal (setLocal (setLocal locsR8 9 (.u32 (BitVec.setWidth 32 w.cpop))) 8 (MVal.u (pc64 w))) 0 (MVal.u (acc + pc64 w))) 4 (MVal.u (iW + 1#64))) with hLR9_def
        have hblk9 : findMBlock 9 fnMainRewrite.blocks = some
            (MBlock.mk 9 [.assign 8 (.intToUsize (.copyL 9)), .assign 0 (.addU (.copyL 0) (.copyL 8)),
              .assign 4 (.addU (.copyL 4) (.constU 1))] (.goto 1)) := by rfl
        have hstm9 : evalStmts [.assign 8 (.intToUsize (.copyL 9)), .assign 0 (.addU (.copyL 0) (.copyL 8)), .assign 4 (.addU (.copyL 4) (.constU 1))] cv (setLocal locsR8 9 (.u32 (BitVec.setWidth 32 w.cpop))) = some locsR9 := by
          rw [hLR9_def]
          simp [evalStmts, evalR, lookupL, setLocal, hLR8_def, hLR2_def, hLR1_def, pc64, h0, h4]
        have hl3N : lookupL locsR9 3 = some (.vecRef rem) := by
          rw [hLR9_def]; simp [lookupL, setLocal, hLR8_def, hLR2_def, hLR1_def, h3]
        have hl0N : lookupL locsR9 0 = some (.u (acc + pc64 w)) := by
          rw [hLR9_def]; simp [lookupL, setLocal]
        have hl4N : lookupL locsR9 4 = some (.u (iW + 1#64)) := by
          rw [hLR9_def]; simp [lookupL, setLocal]
        have hIH := ih (p := p ++ [w]) (locs := locsR9) (acc := acc + pc64 w) (iW := iW + 1#64)
          (nFuel := 4096 * (ws.length + 1) + 512) hremNext hl3N hl0N hl4N hiNextNat (by omega)
        apply blk_goto (hblk := hblk9) (hstm := hstm9) (hterm := rfl) (hnext := hIH) <;> omega
      have hc8 : evalBlocks progCount (4096 * (ws.length + 1) + 700) fnMainRewrite cv locsR2 8 =
          .val (.u (foldPopSum (acc + pc64 w) ws)) := by
        apply blk_call (hblk := hblk8) (hstm := hstm8) (hterm := rfl) (he := heCt) (hargs := hargsCt)
          (hfn := hfnCt) (hloc := hlocCt) (hcall := hcallCt) (hnext := hg9) <;> omega
      have ha2 : evalBlocks progCount (4096 * (ws.length + 1) + 800) fnMainRewrite cv locsR1 2 =
          .val (.u (foldPopSum (acc + pc64 w) ws)) := by
        apply blk_assert (hblk := hblk2) (hstm := hstm2) (hterm := rfl) (he := he20) (hnext := hc8) <;> omega
      have hsw := (blk_switch (hblk := hblk1) (hstm := hstm1) (hterm := rfl) (he := he5) (htg := htg)
        (htarget := (by decide : switchTarget 1 [(0, 3)] 2 = 2)) (hnext := ha2))
      have hfin := hsw nFuel (by omega)
      exact hfin

theorem spec_main_rewrite (fuel : Nat) (cv : MVal) (uo : Option (List W))
    (hbound : ∀ xs, uo = some xs → xs.length ≤ 1152921504606846975)
    (hf : 4096 * (uoLen uo + 1) + 16384 ≤ fuel) :
    evalFn progCount fuel fidMainRewrite cv [.triRef uo] = .val (.u (unknownsSum uo)) := by
  rw [evalFn_eq]
  have hfn : findMFunc fidMainRewrite progCount = some fnMainRewrite := by rfl
  have hloc : initLocals fnMainRewrite cv [.triRef uo] = some [(1, .triRef uo)] := by rfl
  simp only [hfn, hloc]
  set L0 : List (Nat × MVal) := [(1, .triRef uo)] with hL0_def
  have hblk0 : findMBlock 0 fnMainRewrite.blocks = some
      (MBlock.mk 0 [.assign 13 (.discUnk 1)] (.switchInt (.copyL 13) [(0, 6), (1, 7)] 5)) := by rfl
  have hblk4 : findMBlock 4 fnMainRewrite.blocks = some (MBlock.mk 4 [] .ret) := by rfl
  cases uo with
  | none =>
      have hstm0 : evalStmts [.assign 13 (.discUnk 1)] cv L0 = some (setLocal L0 13 (MVal.u 0#64)) := by
        simp [evalStmts, evalR, lookupL, setLocal, hL0_def]
      have he : evalR cv (setLocal L0 13 (MVal.u 0#64)) (.copyL 13) = some (.u 0#64) := by
        simp [evalR, lookupL, setLocal]
      have hblk6 : findMBlock 6 fnMainRewrite.blocks = some
          (MBlock.mk 6 [.assign 0 (.constU 0)] (.goto 4)) := by rfl
      have hstm6 : evalStmts [.assign 0 (.constU 0)] cv (setLocal L0 13 (MVal.u 0#64)) =
          some (setLocal (setLocal L0 13 (MVal.u 0#64)) 0 (MVal.u 0#64)) := by
        simp [evalStmts, evalR, lookupL, setLocal]
      have hret4 : evalBlocks progCount 1 fnMainRewrite cv (setLocal (setLocal L0 13 (MVal.u 0#64)) 0 (MVal.u 0#64)) 4 =
          .val (.u (unknownsSum none)) := by
        apply blk_ret (hblk := hblk4) (hstm := by rfl) (hterm := rfl) (hv := lookupL_set_self _ _ _) <;> omega
      have hg6 : evalBlocks progCount 8 fnMainRewrite cv (setLocal L0 13 (MVal.u 0#64)) 6 =
          .val (.u (unknownsSum none)) := by
        apply blk_goto (hblk := hblk6) (hstm := hstm6) (hterm := rfl) (hnext := hret4) <;> omega
      have htg : switchTagOf (MVal.u (0#64 : W)) = some 0 := by rfl
      have hsw := (blk_switch (hblk := hblk0) (hstm := hstm0) (hterm := rfl) (he := he) (htg := htg)
        (htarget := (by decide : switchTarget 0 [(0, 6), (1, 7)] 5 = 6)) (hnext := hg6))
      exact hsw fuel (by omega)
  | some xs =>
      have hlenB := hbound xs rfl
      have hstm0 : evalStmts [.assign 13 (.discUnk 1)] cv L0 = some (setLocal L0 13 (MVal.u 1#64)) := by
        simp [evalStmts, evalR, lookupL, setLocal, hL0_def]
      have he : evalR cv (setLocal L0 13 (MVal.u 1#64)) (.copyL 13) = some (.u 1#64) := by
        simp [evalR, lookupL, setLocal]
      have hblk7 : findMBlock 7 fnMainRewrite.blocks = some
          (MBlock.mk 7 [.assign 14 (.fieldUnkRef 1), .assign 2 (.optSomeOf (.copyL 14)),
            .assign 3 (.optUnwrapVecRef 2), .assign 0 (.constU 0), .assign 4 (.constU 0)] (.goto 1)) := by rfl
      set locsB7 : List (Nat × MVal) := (setLocal (setLocal (setLocal (setLocal (setLocal (setLocal L0 13 (MVal.u 1#64)) 14 (MVal.vecRef xs)) 2 (MVal.optVecRef (some xs))) 3 (MVal.vecRef xs)) 0 (MVal.u (0#64 : W))) 4 (MVal.u (0#64 : W))) with hLB7_def
      have hstm7 : evalStmts [.assign 14 (.fieldUnkRef 1), .assign 2 (.optSomeOf (.copyL 14)), .assign 3 (.optUnwrapVecRef 2), .assign 0 (.constU 0), .assign 4 (.constU 0)] cv (setLocal L0 13 (MVal.u 1#64)) = some locsB7 := by
        rw [hLB7_def]
        simp [evalStmts, evalR, lookupL, setLocal, hL0_def]
      have hl3B7 : lookupL locsB7 3 = some (.vecRef xs) := by
        rw [hLB7_def]; simp [lookupL, setLocal]
      have hl0B7 : lookupL locsB7 0 = some (.u (0#64 : W)) := by
        rw [hLB7_def]; simp [lookupL, setLocal]
      have hl4B7 : lookupL locsB7 4 = some (.u (0#64 : W)) := by
        rw [hLB7_def]; simp [lookupL, setLocal]
      have hloop := rewrite_loop xs cv hlenB xs [] locsB7 (0#64) (0#64)
        (4096 * (xs.length + 1) + 512)
        (by simp) hl3B7 hl0B7 hl4B7 (by rfl) (by omega)
      have hg7 : evalBlocks progCount (4096 * (xs.length + 1) + 1024) fnMainRewrite cv
          (setLocal L0 13 (MVal.u 1#64)) 7 = .val (.u (foldPopSum 0#64 xs)) := by
        apply blk_goto (hblk := hblk7) (hstm := hstm7) (hterm := rfl) (hnext := hloop) <;> omega
      have htg : switchTagOf (MVal.u (1#64 : W)) = some 1 := by rfl
      have hsw := (blk_switch (hblk := hblk0) (hstm := hstm0) (hterm := rfl) (he := he) (htg := htg)
        (htarget := (by decide : switchTarget 1 [(0, 6), (1, 7)] 5 = 7)) (hnext := hg7))
      have hfin := hsw fuel (by simp [uoLen] at hf; omega)
      exact hfin

theorem count_unknowns_mir_rewrite_equiv (uo : Option (List W)) (cv : MVal)
    (hbound : ∀ xs, uo = some xs → xs.length ≤ 1152921504606846975) :
    ∀ (fuel : Nat), 16384 * (uoLen uo + 1) + 32768 ≤ fuel →
      evalFn progCount fuel fidMainUnmod cv [.triRef uo] = .val (.u (unknownsSum uo)) ∧
      evalFn progCount fuel fidMainRewrite cv [.triRef uo] = .val (.u (unknownsSum uo)) ∧
      evalFn progCount fuel fidMainUnmod cv [.triRef uo] =
        evalFn progCount fuel fidMainRewrite cv [.triRef uo] := by
  intro fuel hf
  cases uo with
  | none =>
      have hu := spec_main_unmod fuel cv none (by intro xs h; simp at h) (by simp [uoLen] at hf ⊢; omega)
      have hr := spec_main_rewrite fuel cv none (by intro xs h; simp at h) (by simp [uoLen] at hf ⊢; omega)
      exact ⟨hu, hr, by rw [hu, hr]⟩
  | some xs =>
      have hbx : xs.length ≤ 1152921504606846975 := hbound xs rfl
      have hu := spec_main_unmod fuel cv (some xs) hbound (by simp [uoLen] at hf ⊢; omega)
      have hr := spec_main_rewrite fuel cv (some xs) hbound (by simp [uoLen] at hf ⊢; omega)
      exact ⟨hu, hr, by rw [hu, hr]⟩




def natPopSumOpt (uo : Option (List W)) : Nat :=
  match uo with
  | none => 0
  | some xs => (xs.map (fun w => w.cpop.toNat)).sum

theorem foldPopSum_toNat_of_bound (l : List W) (acc : W)
    (h : acc.toNat + (l.map (fun w => (pc64 w).toNat)).sum < 2^64) :
    (foldPopSum acc l).toNat = acc.toNat + (l.map (fun w => (pc64 w).toNat)).sum := by
  induction l generalizing acc with
  | nil => simp [foldPopSum]
  | cons w ws ih =>
      simp only [foldPopSum, List.map_cons, List.sum_cons] at h ⊢
      have hstep : (acc + pc64 w).toNat = acc.toNat + (pc64 w).toNat := by
        rw [BitVec.toNat_add]
        apply Nat.mod_eq_of_lt
        omega
      rw [ih (acc + pc64 w) (by omega), hstep]
      omega

theorem wordPopSum_toNat_of_bound (l : List W)
    (h : (l.map (fun w => w.cpop.toNat)).sum < 2^64) :
    (foldPopSum 0#64 l).toNat = (l.map (fun w => w.cpop.toNat)).sum := by
  have hmap : (l.map (fun w => (pc64 w).toNat)).sum = (l.map (fun w => w.cpop.toNat)).sum :=
    congrArg (fun ys : List Nat => ys.sum) (List.map_congr_left (fun w _ => pc64_toNat w))
  have hz : (0#64 : W).toNat = 0 := by rfl
  have h1 := foldPopSum_toNat_of_bound l (0#64) (by rw [hmap, hz]; omega)
  rw [hmap] at h1
  simpa using h1

theorem unknownsSum_toNat (uo : Option (List W))
    (hsum : ∀ xs, uo = some xs → (xs.map (fun w => w.cpop.toNat)).sum < 2^64) :
    (unknownsSum uo).toNat = natPopSumOpt uo := by
  cases uo with
  | none => simp [unknownsSum, natPopSumOpt]
  | some xs => exact wordPopSum_toNat_of_bound xs (hsum xs rfl)

/-- Composed value specification: on all inputs within rustc's emitted `assume` slice length bound
(`len ≤ 2^60 - 1`) and non-wrapping total (`sum popcount < 2^64`), both the unmodified MIR
(`Option::map_or` + iterator `fold` + `map_fold` + `Sum` + `count_ones` closure with `ctpop`) and the
rewritten `while` MIR (`switchInt`/`assume`/`assert` bounds-checked indexing) produce the exact
mathematical `Nat` sum of word popcounts in their returned `usize` `.toNat` (given sufficient budget). -/
theorem count_unknowns_mir_toNat_spec (uo : Option (List W)) (cv : MVal)
    (hbound : ∀ xs, uo = some xs → xs.length ≤ 1152921504606846975)
    (hsum : ∀ xs, uo = some xs → (xs.map (fun w => w.cpop.toNat)).sum < 2^64) :
    ∀ (fuel : Nat), 16384 * (uoLen uo + 1) + 32768 ≤ fuel →
      ∃ rU rR : MVal,
        evalFn progCount fuel fidMainUnmod cv [.triRef uo] = .val rU ∧
        evalFn progCount fuel fidMainRewrite cv [.triRef uo] = .val rR ∧
        rU = rR ∧
        (match rU with | .u x => some x.toNat | _ => none) = some (natPopSumOpt uo) := by
  intro fuel hf
  obtain ⟨hu, hr, -⟩ := count_unknowns_mir_rewrite_equiv uo cv hbound fuel hf
  refine ⟨.u (unknownsSum uo), .u (unknownsSum uo), hu, hr, rfl, ?_⟩
  exact congrArg some (unknownsSum_toNat uo hsum)
