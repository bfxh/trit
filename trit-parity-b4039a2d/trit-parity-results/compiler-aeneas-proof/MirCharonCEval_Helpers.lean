import MirCharonCEval_Part01

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc
abbrev cModelMapOrRun (stmtId : Nat) (self : CInput → CRes) (vals : List MVal) (e : CEnv) : CRes :=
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

abbrev cModelIterAllRun (self : CInput → CRes) (vals : List MVal) (e : CEnv) : CRes :=
  match vals with
  | [.ptr r, envV] =>
      match readAtRef e.st e.locs r with
      | some (MVal.prod [.u cw, .u ew]) =>
          match cUserFunBody 191 with
          | some cb => self (.inIterAll cb r envV cw.toNat ew.toNat e)
          | none => CRes.cUb UB_BADVAL e.st
      | _ => CRes.cUb UB_BADVAL e.st
  | _ => CRes.cUb UB_BADVAL e.st
end MirAlloc
