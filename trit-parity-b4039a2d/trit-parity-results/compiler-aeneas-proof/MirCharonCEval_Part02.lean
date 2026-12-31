import MirCharonAstC13
import MirAllocAst
import MirCharonCEval_Part01
import MirCharonCEval_Helpers

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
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
              if did = 1000001 then cModelWithCapacity vals e
              else if did = 1000002 then cModelBranch vals e
              else
                match cUserFunBody did with
                | some b => self (.inUserBody b vals e)
                | none => CRes.cUb UB_BADVAL e.st
          | .cmFromResidual => cModelFromResidual vals e
          | .cmIsNone => cModelIsNone vals e
          | .cmVecLen => cModelVecLen vals e
          | .cmIntoIter => cModelIntoIter vals e
          | .cmRangeNext => cModelRangeNext vals e
          | .cmVecIndex => cModelIndex stmtId vals e
          | .cmVecIndexMut => cModelIndex stmtId vals e
          | .cmOptionAsRef => cModelOptionAsRef vals e
          | .cmMapOr => cModelMapOrRun stmtId self vals e
          | .cmVecPush => cModelVecPush vals e
          | .cmDivCeil => cModelDivCeil vals e
          | .cmVecDeref => cModelVecDeref vals e
          | .cmSliceIter => cModelSliceIter vals e
          | .cmIterAll => cModelIterAllRun self vals e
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
