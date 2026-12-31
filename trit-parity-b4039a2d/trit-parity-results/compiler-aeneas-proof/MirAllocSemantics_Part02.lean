import Aeneas
import MirAllocSemantics_Part01

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 20000000
set_option maxRecDepth 32768

namespace MirAlloc
namespace RV
abbrev constMax : RV := .extra .constMax
abbrev constUnit : RV := .extra .constUnit
abbrev constAlign8 : RV := .extra .constAlign8
abbrev constOptNone : RV := .extra .constOptNone
abbrev ptrConst (a : Nat) : RV := .extra (.ptrConst a)
abbrev constB (b : Bool) : RV := .extra (.constB b)
abbrev en0 (tag : Nat) : RV := .extra (.en0 tag)
end RV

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
  | .extra .constMax => some (.u (BitVec.ofNat 64 18446744073709551615))
  | .extra .constUnit => some (.prod [])
  | .extra .constAlign8 => some (.u (BitVec.ofNat 64 8))
  | .extra .constOptNone => some (.opt none)
  | .extra (.ptrConst a) => some (.ptr ⟨a, [], false⟩)
  | .extra (.constB b) => some (.b b)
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
  | .extra (.en0 tag) => some (.en tag [])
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

end MirAlloc
