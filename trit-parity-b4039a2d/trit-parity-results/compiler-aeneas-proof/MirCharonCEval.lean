import MirCharonAstC13
import MirAllocAst

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

structure CEnv where
  locs : List (Nat × MVal)
  st : MState
  uw : UwState
  frameId : Nat
  nextFrame : Nat

inductive CRes where
  | cNext (e : CEnv)
  | cBreak (d : Nat) (e : CEnv)
  | cCont (d : Nat) (e : CEnv)
  | cRet (e : CEnv)
  | cUnw (e : CEnv)
  | cCallOk (val : MVal) (e : CEnv)
  | cUb (code : Nat) (s : MState)
  | cTerm (code : Nat) (s : MState)
  | cOOB (s : MState)

inductive CInput where
  | inStmts (stmts : List CStmt) (e : CEnv)
  | inOne (st : CStmt) (e : CEnv)
  | inLoop (body : CBlock) (e : CEnv)
  | inUserBody (body : CBody) (vals : List MVal) (e : CEnv)
  | inModelCall (stmtId funId : Nat) (vals : List MVal) (e : CEnv)
  | inIterAll (cb : CBody) (iterR : PRef) (envV : MVal) (curAddr endAddr : Nat) (e : CEnv)

inductive CAlgKind where
  | kleene
  | lukasiewicz
  | bochvar
  deriving Repr, DecidableEq

def algToAlgTag (a : CAlgKind) : Nat :=
  match a with
  | .kleene => 0
  | .lukasiewicz => 1
  | .bochvar => 2

def cAlgVal (a : CAlgKind) : MVal := MVal.en (algToAlgTag a) []

def encSlot (frameId slot : Nat) : Nat :=
  frameId * 1048576 + slot

def cStepsToPSteps (steps : List CPStep) : List PStep :=
  match steps with
  | [] => []
  | st :: rest =>
      match st with
      | .cDeref => PStep.deref :: cStepsToPSteps rest
      | .cField none idx => PStep.field idx :: cStepsToPSteps rest
      | .cField (some v) idx => PStep.variant v :: PStep.field idx :: cStepsToPSteps rest

def mapPPlace (frameId : Nat) (p : CPlace) : PPlace :=
  PPlace.mk (encSlot frameId p.slot) (cStepsToPSteps p.steps)

def mapBOp (bop : CBOp) : BOp :=
  match bop with
  | .cbBitAnd => BOp.bitAnd
  | .cbBitOr => BOp.bitOr
  | .cbEq => BOp.eq
  | .cbRem => BOp.rem
  | .cbShl => BOp.shl
  | .cbSub => BOp.sub
  | .cbAdd => BOp.add

def mapOperandRV (frameId : Nat) (op : COperand) : Option RV :=
  match op with
  | .coMove p => some (RV.readP (mapPPlace frameId p))
  | .coCopy p => some (RV.readP (mapPPlace frameId p))
  | .coConst c =>
      match c with
      | .cBoolC b => some (RV.constB b)
      | .cIntC n => some (RV.constN n)
  | .coGlobal gid => if gid = 6 then some RV.constMax else none

def mapRV (frameId : Nat) (rv : CRValue) : Option RV :=
  match rv with
  | .crUse op => mapOperandRV frameId op
  | .crRef p _rk => some (RV.addrP (mapPPlace frameId p))
  | .crAggregate _ _ _ _ => none
  | .crNot arg =>
      match mapOperandRV frameId arg with
      | some rv => some (RV.bitNot rv)
      | none => none
  | .crBinary op a b =>
      match mapOperandRV frameId a, mapOperandRV frameId b with
      | some ra, some rb => some (RV.bin (mapBOp op) ra rb)
      | _, _ => none

def cDropKindOf (funId : Nat) : Option DropKind :=
  match funId with
  | 49 => some DropKind.dkOptVec
  | 148 => some DropKind.dkVec
  | _ => none

def mapDropSlot (slot : Nat) : Nat :=
  if slot = 17 then 11 else slot

def cBoundsPcOfStmt (stmtId : Nat) : Nat :=
  match stmtId with
  | 298 => 7041
  | 1190 => 7041
  | 331 => 7043
  | 1223 => 7043
  | 652 => 7010
  | 1544 => 7010
  | 2041 => 7046
  | 2083 => 7046
  | 2062 => 7050
  | 2104 => 7050
  | _ => 7043

def cMapOrClosureDefId (stmtId : Nat) : Option Nat :=
  match stmtId with
  | 390 => some 40
  | 447 => some 41
  | 1282 => some 155
  | 1339 => some 156
  | _ => none

def cUserFunBody (defId : Nat) : Option CBody :=
  match defId with
  | 12 => some charonAst_did12
  | 13 => some charonAst_did13
  | 23 => some charonAst_did23
  | 25 => some charonAst_did25
  | 34 => some charonAst_did34
  | 36 => some charonAst_did36
  | 40 => some charonAst_did40
  | 41 => some charonAst_did41
  | 155 => some charonAst_did155
  | 156 => some charonAst_did156
  | 191 => some charonAst_did191
  | 212 => some charonAst_did212
  | _ => none

inductive CFunModel where
  | cmUserAst (defId : Nat)
  | cmWithCapacity
  | cmBranch
  | cmFromResidual
  | cmIsNone
  | cmVecLen
  | cmIntoIter
  | cmRangeNext
  | cmVecIndex
  | cmOptionAsRef
  | cmMapOr
  | cmVecIndexMut
  | cmVecPush
  | cmDivCeil
  | cmVecDeref
  | cmSliceIter
  | cmIterAll
  deriving Repr

def cCallModelMap (funId : Nat) : Option CFunModel :=
  match funId with
  | 22 => some CFunModel.cmWithCapacity
  | 23 => some (CFunModel.cmUserAst 23)
  | 24 => some CFunModel.cmBranch
  | 25 => some (CFunModel.cmUserAst 25)
  | 26 => some CFunModel.cmIsNone
  | 27 => some CFunModel.cmFromResidual
  | 28 => some CFunModel.cmVecLen
  | 30 => some CFunModel.cmIntoIter
  | 31 => some CFunModel.cmRangeNext
  | 32 => some CFunModel.cmVecIndex
  | 33 => some CFunModel.cmOptionAsRef
  | 34 => some (CFunModel.cmUserAst 34)
  | 35 => some CFunModel.cmMapOr
  | 36 => some (CFunModel.cmUserAst 36)
  | 37 => some CFunModel.cmVecIndexMut
  | 38 => some CFunModel.cmVecPush
  | 149 => some CFunModel.cmVecDeref
  | 150 => some CFunModel.cmSliceIter
  | 151 => some CFunModel.cmIterAll
  | 152 => some CFunModel.cmDivCeil
  | 191 => some (CFunModel.cmUserAst 191)
  | 212 => some (CFunModel.cmUserAst 212)
  | _ => none

def cFunCallKindA (funId : Nat) : Option CallKindA :=
  match funId with
  | 22 => some CallKindA.ctRustAlloc
  | 38 => some CallKindA.ctGrowOne
  | _ => none

def cBindSlotsFrom (frameId : Nat) (slot : Nat) (vals : List MVal)
    (locs : List (Nat × MVal)) : List (Nat × MVal) :=
  match vals with
  | [] => locs
  | v :: rest => cBindSlotsFrom frameId (slot + 1) rest (setLocal locs (encSlot frameId slot) v)

def cWrapAggregate (adtId : Nat) (isTuple : Bool) (variantOpt : Option Nat)
    (fvals : List MVal) : Option MVal :=
  if isTuple then some (MVal.prod fvals)
  else
    match variantOpt with
    | none => some (MVal.prod fvals)
    | some v =>
        if adtId = 5 then
          if v = 0 then some (MVal.opt none)
          else if v = 1 then
            match fvals with
            | [x] => some (MVal.opt (some x))
            | _ => none
          else none
        else some (MVal.en v fvals)

def cPatTag (p : CPat) : Option Nat :=
  match p with
  | .cpBool b => some (if b then 1 else 0)
  | .cpInt n => some n
  | .cpDisc _ v => some v

def cSelectBranch (tag : Nat) (branches : List (CPat × Nat)) (fallback : Option Nat) : Option Nat :=
  match branches with
  | [] => fallback
  | (p, t) :: rest =>
      match cPatTag p with
      | some pt => if pt = tag then some t else cSelectBranch tag rest fallback
      | none => cSelectBranch tag rest fallback

def cEvalOperand (s : MState) (locs : List (Nat × MVal)) (frameId : Nat) (op : COperand) : Option MVal :=
  match op with
  | .coMove p => readPlace s locs (mapPPlace frameId p)
  | .coCopy p => readPlace s locs (mapPPlace frameId p)
  | .coConst c =>
      match c with
      | .cBoolC b => some (MVal.b b)
      | .cIntC n => some (MVal.u (BitVec.ofNat 64 n))
  | .coGlobal gid =>
      if gid = 6 then some (MVal.u (BitVec.ofNat 64 18446744073709551615)) else none

def cEvalOperands (s : MState) (locs : List (Nat × MVal)) (frameId : Nat) (ops : List COperand) : Option (List MVal) :=
  match ops with
  | [] => some []
  | op :: rest =>
      match cEvalOperand s locs frameId op, cEvalOperands s locs frameId rest with
      | some v, some vs => some (v :: vs)
      | _, _ => none

def cEvalRVal (s : MState) (locs : List (Nat × MVal)) (frameId : Nat) (rv : CRValue) : Option MVal :=
  match mapRV frameId rv with
  | some rvA => evalR s locs rvA
  | none =>
      match rv with
      | .crAggregate adtId isTuple variantOpt fields =>
          match cEvalOperands s locs frameId fields with
          | some fvals => cWrapAggregate adtId isTuple variantOpt fvals
          | none => none
      | _ => none

def cScrTag (s : MState) (locs : List (Nat × MVal)) (frameId : Nat) (scr : CScrutinee) : Option Nat :=
  match scr with
  | .csDisc p =>
      match evalR s locs (RV.disc (mapPPlace frameId p)) with
      | some v => switchTagOf v
      | none => none
  | .csVal op =>
      match cEvalOperand s locs frameId op with
      | some v => switchTagOf v
      | none => none

def cInvalidatePlace (s : MState) (locs : List (Nat × MVal)) (p : PPlace) : List (Nat × MVal) × MState :=
  match applyStore s locs p MVal.undef with
  | some (l2, s2) => (l2, s2)
  | none => (locs, s)

def cInvalidateOpMoves (s : MState) (locs : List (Nat × MVal)) (frameId : Nat) (op : COperand) : List (Nat × MVal) × MState :=
  match op with
  | .coMove p => cInvalidatePlace s locs (mapPPlace frameId p)
  | _ => (locs, s)

def cInvalidateOpsMoves (s : MState) (locs : List (Nat × MVal)) (frameId : Nat)
    (ops : List COperand) : List (Nat × MVal) × MState :=
  match ops with
  | [] => (locs, s)
  | op :: rest =>
      let (l1, s1) := cInvalidateOpMoves s locs frameId op
      cInvalidateOpsMoves s1 l1 frameId rest

def cInvalidateRvMoves (s : MState) (locs : List (Nat × MVal)) (frameId : Nat)
    (rv : CRValue) : List (Nat × MVal) × MState :=
  match rv with
  | .crUse op => cInvalidateOpMoves s locs frameId op
  | .crAggregate _ _ _ fields => cInvalidateOpsMoves s locs frameId fields
  | .crNot a => cInvalidateOpMoves s locs frameId a
  | .crBinary _ a b =>
      let (l1, s1) := cInvalidateOpMoves s locs frameId a
      cInvalidateOpMoves s1 l1 frameId b
  | .crRef _ _ => (locs, s)

def cVecParts (v : MVal) : Option (Nat × Nat × Nat) :=
  match v with
  | .prod [buf, lenV] =>
      match buf with
      | .prod [inner, _m] =>
          match inner with
          | .prod [ptrV, capV, _al] =>
              match ptrV, capV, lenV with
              | .ptr pr, .u cw, .u lw => some (pr.baseAddr, cw.toNat, lw.toNat)
              | _, _, _ => none
          | _ => none
      | _ => none
  | _ => none

def cShouldDrop (dk : DropKind) (v : MVal) : Bool :=
  match dk, v with
  | .dkVec, vv => (cVecParts vv).isSome
  | .dkOptVec, .opt none => false
  | .dkOptVec, .opt (some tv) => (cVecParts tv).isSome
  | _, _ => false

def cStmtsListHasDrop (sts : List CStmt) : Bool :=
  match sts with
  | [] => false
  | s :: rest =>
      match s.kind with
      | .ckDrop _ _ _ => true
      | _ => cStmtsListHasDrop rest

def cOutcomeOfFrame (frameId : Nat) (r : CRes) : Outcome :=
  match r with
  | .cNext e =>
      match lookupL e.locs (encSlot frameId 0) with
      | some v => Outcome.ok v e.st
      | none => Outcome.ub UB_BADVAL e.st
  | .cRet e =>
      match lookupL e.locs (encSlot frameId 0) with
      | some v => Outcome.ok v e.st
      | none => Outcome.ub UB_BADVAL e.st
  | .cUnw e => Outcome.panicked e.uw.code e.uw.cblocks e.uw.drops e.st
  | .cUb c s => Outcome.ub c s
  | .cTerm c s => Outcome.terminated c s
  | .cOOB s => Outcome.outOfBudget s
  | .cBreak _ e => Outcome.ub UB_UNREACH e.st
  | .cCont _ e => Outcome.ub UB_UNREACH e.st
  | .cCallOk v e => Outcome.ok v e.st

def cModelWithCapacity (vals : List MVal) (e : CEnv) : CRes :=
  match vals with
  | [.u cw] =>
      let cap := cw.toNat
      if cap = 0 then
        CRes.cCallOk (vecValA 8 0 0) e
      else
        let sz := cap * 8
        match evalNonFnCall CallKindA.ctRustAlloc [MVal.u (BitVec.ofNat 64 sz), MVal.u (BitVec.ofNat 64 8)] e.locs e.st with
        | .cOk (MVal.ptr pr) _ s2 => CRes.cCallOk (vecValA pr.baseAddr cap 0) { e with st := s2 }
        | .cOk _ _ s2 => CRes.cUb UB_BADVAL s2
        | .cUb c s2 => CRes.cUb c s2
        | .cTerm c s2 => CRes.cTerm c s2
        | .cPan pc _cb _ds _s2 => CRes.cUb (UB_UNWIND_UNREACH_BASE + pc) e.st
  | _ => CRes.cUb UB_BADVAL e.st

def cModelBranch (vals : List MVal) (e : CEnv) : CRes :=
  match vals with
  | [v] =>
      match v with
      | .en 0 fs => CRes.cCallOk (MVal.en 0 fs) e
      | .en 1 _ => CRes.cCallOk (MVal.en 1 [v]) e
      | _ => CRes.cUb UB_BADVAL e.st
  | _ => CRes.cUb UB_BADVAL e.st

def cModelFromResidual (vals : List MVal) (e : CEnv) : CRes :=
  match vals with
  | [v] =>
      match v with
      | .en 1 _ => CRes.cCallOk v e
      | _ => CRes.cUb UB_BADVAL e.st
  | _ => CRes.cUb UB_BADVAL e.st

def cModelIsNone (vals : List MVal) (e : CEnv) : CRes :=
  match vals with
  | [.ptr r] =>
      match readAtRef e.st e.locs r with
      | some (.opt o) =>
          match o with
          | none => CRes.cCallOk (MVal.b true) e
          | some _ => CRes.cCallOk (MVal.b false) e
      | _ => CRes.cUb UB_BADVAL e.st
  | _ => CRes.cUb UB_BADVAL e.st

def cModelVecLen (vals : List MVal) (e : CEnv) : CRes :=
  match vals with
  | [.ptr r] =>
      match readAtRef e.st e.locs r with
      | some vv =>
          match cVecParts vv with
          | some (_, _, len) => CRes.cCallOk (MVal.u (BitVec.ofNat 64 len)) e
          | none => CRes.cUb UB_BADVAL e.st
      | none => CRes.cUb UB_BADVAL e.st
  | _ => CRes.cUb UB_BADVAL e.st

def cModelIntoIter (vals : List MVal) (e : CEnv) : CRes :=
  match vals with
  | [v] => CRes.cCallOk v e
  | _ => CRes.cUb UB_BADVAL e.st

def cModelRangeNext (vals : List MVal) (e : CEnv) : CRes :=
  match vals with
  | [.ptr r] =>
      match readAtRef e.st e.locs r with
      | some (MVal.prod [.u sv, .u ev]) =>
          let sN := sv.toNat
          let eN := ev.toNat
          if sN < eN then
            let newIter := MVal.prod [MVal.u (BitVec.ofNat 64 (sN + 1)), MVal.u ev]
            match storeAtRef e.st e.locs r newIter with
            | some (locs2, s2) =>
                CRes.cCallOk (MVal.opt (some (MVal.u sv))) { e with locs := locs2, st := s2 }
            | none => CRes.cUb UB_BADVAL e.st
          else
            CRes.cCallOk (MVal.opt none) e
      | _ => CRes.cUb UB_BADVAL e.st
  | _ => CRes.cUb UB_BADVAL e.st

def cModelIndex (stmtId : Nat) (vals : List MVal) (e : CEnv) : CRes :=
  match vals with
  | [.ptr r, .u iw] =>
      match readAtRef e.st e.locs r with
      | none => CRes.cUb UB_BADVAL e.st
      | some vv =>
          match cVecParts vv with
          | none => CRes.cUb UB_BADVAL e.st
          | some (base, _cap, len) =>
              let idx := iw.toNat
              if idx < len then
                CRes.cCallOk (MVal.ptr (PRef.mk (base + 8 * idx) [] false)) e
              else
                let pc := cBoundsPcOfStmt stmtId
                CRes.cUnw { e with uw := { e.uw with code := pc } }
  | _ => CRes.cUb UB_BADVAL e.st

def cModelOptionAsRef (vals : List MVal) (e : CEnv) : CRes :=
  match vals with
  | [.ptr r] =>
      match readAtRef e.st e.locs r with
      | some (.opt o) =>
          match o with
          | none => CRes.cCallOk (MVal.opt none) e
          | some _ =>
              let innerRef : PRef := { r with path := r.path ++ [PStep.variant 1, PStep.field 0] }
              CRes.cCallOk (MVal.opt (some (MVal.ptr innerRef))) e
      | _ => CRes.cUb UB_BADVAL e.st
  | _ => CRes.cUb UB_BADVAL e.st

def cModelVecDeref (vals : List MVal) (e : CEnv) : CRes :=
  match vals with
  | [.ptr r] =>
      match readAtRef e.st e.locs r with
      | some vv =>
          match cVecParts vv with
          | some (base, _cap, len) => CRes.cCallOk (MVal.fat base (BitVec.ofNat 64 len)) e
          | none => CRes.cUb UB_BADVAL e.st
      | none => CRes.cUb UB_BADVAL e.st
  | _ => CRes.cUb UB_BADVAL e.st

def cModelSliceIter (vals : List MVal) (e : CEnv) : CRes :=
  match vals with
  | [.fat baseW lenW] =>
      let b := baseW
      let len := lenW.toNat
      CRes.cCallOk (MVal.prod [MVal.u (BitVec.ofNat 64 b), MVal.u (BitVec.ofNat 64 (b + 8 * len))]) e
  | _ => CRes.cUb UB_BADVAL e.st

def cModelVecPushAfterGrow (elem : MVal) (valsR : PRef) (locs0 : List (Nat × MVal)) (s0 : MState) (e : CEnv) : CRes :=
  match readAtRef s0 locs0 valsR with
  | some vv =>
      match cVecParts vv with
      | some (base, cap, len) =>
          let elemAddr := base + 8 * len
          match storeAtRef s0 locs0 (PRef.mk elemAddr [] false) elem with
          | some (l1, s1) =>
              let newVec := vecValA base cap (len + 1)
              match storeAtRef s1 l1 valsR newVec with
              | some (l2, s2) => CRes.cCallOk (MVal.prod []) { e with locs := l2, st := s2 }
              | none => CRes.cUb UB_BADVAL s1
          | none => CRes.cUb UB_BADVAL s0
      | none => CRes.cUb UB_BADVAL s0
  | none => CRes.cUb UB_BADVAL s0

def cModelVecPush (vals : List MVal) (e : CEnv) : CRes :=
  match vals with
  | [.ptr r, elem] =>
      match readAtRef e.st e.locs r with
      | some vv =>
          match cVecParts vv with
          | some (base, cap, len) =>
              if len < cap then
                let elemAddr := base + 8 * len
                match storeAtRef e.st e.locs (PRef.mk elemAddr [] false) elem with
                | some (l1, s1) =>
                    let newVec := vecValA base cap (len + 1)
                    match storeAtRef s1 l1 r newVec with
                    | some (l2, s2) => CRes.cCallOk (MVal.prod []) { e with locs := l2, st := s2 }
                    | none => CRes.cUb UB_BADVAL s1
                | none => CRes.cUb UB_BADVAL e.st
              else
                let rBuf : PRef := { r with path := r.path ++ [PStep.field 0] }
                match evalNonFnCall CallKindA.ctGrowOne [MVal.ptr rBuf] e.locs e.st with
                | .cOk _ locsG sG => cModelVecPushAfterGrow elem r locsG sG e
                | .cUb c sG => CRes.cUb c sG
                | .cTerm c sG => CRes.cTerm c sG
                | .cPan pc cb ds sG => CRes.cUnw { e with st := sG, uw := { code := pc, cblocks := cb, drops := ds } }
          | none => CRes.cUb UB_BADVAL e.st
      | none => CRes.cUb UB_BADVAL e.st
  | _ => CRes.cUb UB_BADVAL e.st

def cDivCeilNat (a b : Nat) : Option Nat :=
  if b = 0 then none else some (a / b + (if a % b = 0 then 0 else 1))

def cModelDivCeil (vals : List MVal) (e : CEnv) : CRes :=
  match vals with
  | [.u aw, .u bw] =>
      match cDivCeilNat aw.toNat bw.toNat with
      | some q => CRes.cCallOk (MVal.u (BitVec.ofNat 64 q)) e
      | none => CRes.cUb UB_BADVAL e.st
  | _ => CRes.cUb UB_BADVAL e.st

theorem algToAlgTag_kleene : algToAlgTag .kleene = 0 := by rfl
theorem algToAlgTag_lukasiewicz : algToAlgTag .lukasiewicz = 1 := by rfl
theorem algToAlgTag_bochvar : algToAlgTag .bochvar = 2 := by rfl
theorem makeArgs_explicit (algTag : Nat) :
    makeArgs algTag = [MVal.ptr (PRef.mk T_SELF [] false), MVal.ptr (PRef.mk T_OTHER [] false), MVal.en algTag []] := by rfl
theorem cAlgVal_eq_makeArgs_third (a : CAlgKind) :
    nthOpt (makeArgs (algToAlgTag a)) 2 = some (cAlgVal a) := by
  cases a <;> rfl

def cEvalBaseStep : CInput → CRes :=
  fun inp =>
    match inp with
    | .inStmts _ e => CRes.cOOB e.st
    | .inOne _ e => CRes.cOOB e.st
    | .inLoop _ e => CRes.cOOB e.st
    | .inUserBody _ _ e => CRes.cOOB e.st
    | .inModelCall _ _ _ e => CRes.cOOB e.st
    | .inIterAll _ _ _ _ _ e => CRes.cOOB e.st

def cEvalStep (self : CInput → CRes) (inp : CInput) : CRes :=
  match inp with
  | .inUserBody body vals callerEnv =>
      if body.argCount = vals.length then
        let fid := callerEnv.nextFrame
        let locs0 := cBindSlotsFrom fid 1 vals callerEnv.locs
        let ce : CEnv := { locs := locs0, st := callerEnv.st, uw := initUw, frameId := fid, nextFrame := fid + 1 }
        match self (.inStmts body.blk.stmts ce) with
        | .cNext e1 =>
            match lookupL e1.locs (encSlot fid 0) with
            | some rv => CRes.cCallOk rv { callerEnv with locs := e1.locs, st := e1.st, nextFrame := e1.nextFrame }
            | none => CRes.cUb UB_BADVAL e1.st
        | .cRet e1 =>
            match lookupL e1.locs (encSlot fid 0) with
            | some rv => CRes.cCallOk rv { callerEnv with locs := e1.locs, st := e1.st, nextFrame := e1.nextFrame }
            | none => CRes.cUb UB_BADVAL e1.st
        | .cUnw e1 => CRes.cUnw { callerEnv with locs := e1.locs, st := e1.st, uw := e1.uw, nextFrame := e1.nextFrame }
        | .cUb c s1 => CRes.cUb c s1
        | .cTerm c s1 => CRes.cTerm c s1
        | .cOOB s1 => CRes.cOOB s1
        | _ => CRes.cUb UB_UNREACH callerEnv.st
      else CRes.cUb UB_BADVAL callerEnv.st

  | .inModelCall stmtId funId vals e =>
      match cCallModelMap funId with
      | some model =>
          match model with
          | .cmUserAst did =>
              match cUserFunBody did with
              | some b => self (.inUserBody b vals e)
              | none => CRes.cUb UB_BADVAL e.st
          | .cmWithCapacity => cModelWithCapacity vals e
          | .cmBranch => cModelBranch vals e
          | .cmFromResidual => cModelFromResidual vals e
          | .cmIsNone => cModelIsNone vals e
          | .cmVecLen => cModelVecLen vals e
          | .cmIntoIter => cModelIntoIter vals e
          | .cmRangeNext => cModelRangeNext vals e
          | .cmVecIndex => cModelIndex stmtId vals e
          | .cmVecIndexMut => cModelIndex stmtId vals e
          | .cmOptionAsRef => cModelOptionAsRef vals e
          | .cmMapOr =>
              match vals with
              | [optV, defV, envV] =>
                  match optV with
                  | .opt none => CRes.cCallOk defV e
                  | .opt (some innerV) =>
                      match cMapOrClosureDefId stmtId with
                      | some did =>
                          match cUserFunBody did with
                          | some cb => self (.inUserBody cb [envV, MVal.prod [innerV]] e)
                          | none => CRes.cUb UB_BADVAL e.st
                      | none => CRes.cUb UB_BADVAL e.st
                  | _ => CRes.cUb UB_BADVAL e.st
              | _ => CRes.cUb UB_BADVAL e.st
          | .cmVecPush => cModelVecPush vals e
          | .cmDivCeil => cModelDivCeil vals e
          | .cmVecDeref => cModelVecDeref vals e
          | .cmSliceIter => cModelSliceIter vals e
          | .cmIterAll =>
              match vals with
              | [.ptr r, envV] =>
                  match readAtRef e.st e.locs r with
                  | some (MVal.prod [.u cw, .u ew]) =>
                      match cUserFunBody 191 with
                      | some cb => self (.inIterAll cb r envV cw.toNat ew.toNat e)
                      | none => CRes.cUb UB_BADVAL e.st
                  | _ => CRes.cUb UB_BADVAL e.st
              | _ => CRes.cUb UB_BADVAL e.st
      | none => CRes.cUb UB_BADVAL e.st

  | .inIterAll cb iterR envV curAddr endAddr e =>
      if endAddr ≤ curAddr then
        CRes.cCallOk (MVal.b true) e
      else
        let envSlotKey := encSlot e.nextFrame 1
        let locsEnv := setLocal e.locs envSlotKey envV
        let envPtrVal := MVal.ptr (PRef.mk envSlotKey [] true)
        let envE : CEnv := { e with locs := locsEnv, nextFrame := e.nextFrame + 1 }
        let elemPtrVal := MVal.ptr (PRef.mk curAddr [] false)
        match self (.inUserBody cb [envPtrVal, MVal.prod [elemPtrVal]] envE) with
        | .cCallOk (.b false) eR => CRes.cCallOk (MVal.b false) eR
        | .cCallOk (.b true) eR =>
            let iterNew := MVal.prod [MVal.u (BitVec.ofNat 64 (curAddr + 8)), MVal.u (BitVec.ofNat 64 endAddr)]
            match storeAtRef eR.st eR.locs iterR iterNew with
            | some (l2, s2) => self (.inIterAll cb iterR envV (curAddr + 8) endAddr { eR with locs := l2, st := s2 })
            | none => CRes.cUb UB_BADVAL eR.st
        | .cCallOk _ eR => CRes.cUb UB_BADVAL eR.st
        | .cUnw eP => CRes.cUnw eP
        | .cUb c s1 => CRes.cUb c s1
        | .cTerm c s1 => CRes.cTerm c s1
        | .cOOB s1 => CRes.cOOB s1
        | other => other

  | .inStmts stmts e =>
      match stmts with
      | [] => CRes.cNext e
      | st :: rest =>
          match self (.inOne st e) with
          | .cNext e1 => self (.inStmts rest e1)
          | other => other

  | .inLoop body e =>
      match self (.inStmts body.stmts e) with
      | .cNext e1 => self (.inLoop body e1)
      | .cCont 0 e1 => self (.inLoop body e1)
      | .cCont (d + 1) e1 => CRes.cCont d e1
      | .cBreak 0 e1 => CRes.cNext e1
      | .cBreak (d + 1) e1 => CRes.cBreak d e1
      | .cRet e1 => CRes.cRet e1
      | .cUnw e1 => CRes.cUnw e1
      | .cUb c s1 => CRes.cUb c s1
      | .cTerm c s1 => CRes.cTerm c s1
      | .cOOB s1 => CRes.cOOB s1
      | other => other

  | .inOne st e =>
      match st.kind with
      | .ckStorageLive _ => CRes.cNext e
      | .ckStorageDead _ => CRes.cNext e
      | .ckBorrowck => CRes.cNext e
      | .ckAssign lhs rhs =>
          match cEvalRVal e.st e.locs e.frameId rhs with
          | none => CRes.cUb UB_BADVAL e.st
          | some v =>
              let (lM, sM) := cInvalidateRvMoves e.st e.locs e.frameId rhs
              match applyStore sM lM (mapPPlace e.frameId lhs) v with
              | some (locs2, s2) => CRes.cNext { e with locs := locs2, st := s2 }
              | none => CRes.cUb UB_BADVAL sM
      | .ckSwitch scr branches fallback blocks =>
          match cScrTag e.st e.locs e.frameId scr with
          | none => CRes.cUb UB_BADVAL e.st
          | some tag =>
              match cSelectBranch tag branches fallback with
              | none => CRes.cUb UB_UNREACH e.st
              | some idx =>
                  match nthOpt blocks idx with
                  | none => CRes.cUb UB_UNREACH e.st
                  | some blk => self (.inStmts blk.stmts e)
      | .ckCall funId args dest ou =>
          match cEvalOperands e.st e.locs e.frameId args with
          | none => CRes.cUb UB_BADVAL e.st
          | some vals =>
              let (lA, sA) := cInvalidateOpsMoves e.st e.locs e.frameId args
              match self (.inModelCall st.id funId vals { e with locs := lA, st := sA }) with
              | .cCallOk val eRes =>
                  match applyStore eRes.st eRes.locs (mapPPlace e.frameId dest) val with
                  | some (locs2, s2) => CRes.cNext { eRes with locs := locs2, st := s2, frameId := e.frameId, uw := e.uw }
                  | none => CRes.cUb UB_BADVAL eRes.st
              | .cUnw eP =>
                  let uwC := if cStmtsListHasDrop ou.stmts then eP.uw.cblocks ++ [23] else eP.uw.cblocks
                  let e1 : CEnv := { eP with locs := eP.locs, st := eP.st, frameId := e.frameId, uw := { eP.uw with cblocks := uwC } }
                  match self (.inStmts ou.stmts e1) with
                  | .cUnw e2 => CRes.cUnw e2
                  | .cNext e2 => CRes.cUnw e2
                  | .cRet e2 => CRes.cUnw e2
                  | .cBreak _ e2 => CRes.cUnw e2
                  | .cCont _ e2 => CRes.cUnw e2
                  | .cUb c s2 => CRes.cUb c s2
                  | .cTerm c s2 => CRes.cTerm c s2
                  | .cOOB s2 => CRes.cOOB s2
                  | other => other
              | .cUb c s1 => CRes.cUb c s1
              | .cTerm c s1 => CRes.cTerm c s1
              | .cOOB s1 => CRes.cOOB s1
              | other => other
      | .ckDrop place dropFunId _ou =>
          match cDropKindOf dropFunId with
          | none => CRes.cUb UB_DROP_BADVAL e.st
          | some dk =>
              match readPlace e.st e.locs (mapPPlace e.frameId place) with
              | none => CRes.cUb UB_DROP_BADVAL e.st
              | some v =>
                  if cShouldDrop dk v then
                    match doDrop e.st e.locs dk (mapPPlace e.frameId place) with
                    | .dOk l2 s2 =>
                        let uw2 : UwState := { e.uw with drops := e.uw.drops ++ [mapDropSlot place.slot] }
                        CRes.cNext { e with locs := l2, st := s2, uw := uw2 }
                    | .dUb c s2 => CRes.cUb c s2
                  else
                    CRes.cNext e
      | .ckLoop body => self (.inLoop body e)
      | .ckBreak d => CRes.cBreak d e
      | .ckContinue d => CRes.cCont d e
      | .ckReturn => CRes.cRet e
      | .ckUnwindResume => CRes.cUnw e
      | .ckUnwindTerminate => CRes.cTerm (PC_TERM_BASE + e.uw.code) e.st

def cEvalF (fuel : Nat) : CInput → CRes :=
  Nat.rec (motive := fun _ => CInput → CRes) cEvalBaseStep (fun _ ih => cEvalStep ih) fuel

def cEvalStmts (fuel : Nat) (stmts : List CStmt) (e : CEnv) : CRes :=
  cEvalF fuel (.inStmts stmts e)

def cEvalBody (fuel : Nat) (body : CBody) (s : MState) (args : List MVal) : Outcome :=
  if body.argCount = args.length then
    let locs0 := cBindSlotsFrom 1 1 args ([] : List (Nat × MVal))
    let e0 : CEnv := { locs := locs0, st := s, uw := initUw, frameId := 1, nextFrame := 2 }
    cOutcomeOfFrame 1 (cEvalStmts fuel body.blk.stmts e0)
  else Outcome.ub UB_BADVAL s

def cEvalEntry (fuel : Nat) (body : CBody) (s : MState) (algTag : Nat) : Outcome :=
  cEvalBody fuel body s (makeArgs algTag)

def cEvalEntryAlg (fuel : Nat) (body : CBody) (s : MState) (a : CAlgKind) : Outcome :=
  cEvalEntry fuel body s (algToAlgTag a)

end MirAlloc
