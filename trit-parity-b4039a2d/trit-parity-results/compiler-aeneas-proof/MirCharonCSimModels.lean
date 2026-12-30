import MirCharonCSimCore

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

theorem cVecParts_vecValA_lt {base cap len : Nat} (hcap : cap < 18446744073709551616) (hlen : len < 18446744073709551616) :
    cVecParts (vecValA base cap len) = some (base, cap, len) := by
  simp [cVecParts, vecValA, BitVec.toNat_ofNat, Nat.mod_eq_of_lt hcap, Nat.mod_eq_of_lt hlen]

theorem cModelIndex_ok {stmtId : Nat} {base cap len idx : Nat} {r : PRef} {vv : MVal} {e : CEnv} {iw : W}
    (hr : readAtRef e.st e.locs r = some vv)
    (hvp : cVecParts vv = some (base, cap, len))
    (hiw : iw.toNat = idx) (hidx : idx < len) :
    cModelIndex stmtId [MVal.ptr r, MVal.u iw] e =
      CRes.cCallOk (MVal.ptr (PRef.mk (base + 8 * idx) [] false)) e := by
  simp [cModelIndex, hr, hvp, hiw, hidx]

theorem cModelIndex_oob {stmtId : Nat} {base cap len idx : Nat} {r : PRef} {vv : MVal} {e : CEnv} {iw : W}
    (hr : readAtRef e.st e.locs r = some vv)
    (hvp : cVecParts vv = some (base, cap, len))
    (hiw : iw.toNat = idx) (hidx : ¬ idx < len) :
    cModelIndex stmtId [MVal.ptr r, MVal.u iw] e =
      CRes.cUnw { e with uw := { e.uw with code := cBoundsPcOfStmt stmtId } } := by
  simp [cModelIndex, hr, hvp, hiw, hidx]

theorem cModelVecLen_ok {base cap len : Nat} {r : PRef} {vv : MVal} {e : CEnv}
    (hr : readAtRef e.st e.locs r = some vv) (hvp : cVecParts vv = some (base, cap, len)) :
    cModelVecLen [MVal.ptr r] e = CRes.cCallOk (MVal.u (BitVec.ofNat 64 len)) e := by
  simp [cModelVecLen, hr, hvp]

theorem cModelIsNone_none {r : PRef} {e : CEnv} (hr : readAtRef e.st e.locs r = some (MVal.opt none)) :
    cModelIsNone [MVal.ptr r] e = CRes.cCallOk (MVal.b true) e := by
  simp [cModelIsNone, hr]

theorem cModelIsNone_some {r : PRef} {e : CEnv} {v : MVal} (hr : readAtRef e.st e.locs r = some (MVal.opt (some v))) :
    cModelIsNone [MVal.ptr r] e = CRes.cCallOk (MVal.b false) e := by
  simp [cModelIsNone, hr]

theorem cModelOptionAsRef_none {r : PRef} {e : CEnv} (hr : readAtRef e.st e.locs r = some (MVal.opt none)) :
    cModelOptionAsRef [MVal.ptr r] e = CRes.cCallOk (MVal.opt none) e := by
  simp [cModelOptionAsRef, hr]

theorem cModelOptionAsRef_some {r : PRef} {e : CEnv} {v : MVal} (hr : readAtRef e.st e.locs r = some (MVal.opt (some v))) :
    cModelOptionAsRef [MVal.ptr r] e =
      CRes.cCallOk (MVal.opt (some (MVal.ptr { r with path := r.path ++ [PStep.variant 1, PStep.field 0] }))) e := by
  simp [cModelOptionAsRef, hr]

theorem cModelVecDeref_ok {base cap len : Nat} {r : PRef} {vv : MVal} {e : CEnv}
    (hr : readAtRef e.st e.locs r = some vv) (hvp : cVecParts vv = some (base, cap, len)) :
    cModelVecDeref [MVal.ptr r] e = CRes.cCallOk (MVal.fat base (BitVec.ofNat 64 len)) e := by
  simp [cModelVecDeref, hr, hvp]

theorem cModelRangeNext_lt {sN eN : Nat} {r : PRef} {e : CEnv} {l2 : List (Nat × MVal)} {s2 : MState}
    (hsN : sN < 18446744073709551616) (heN : eN < 18446744073709551616)
    (hr : readAtRef e.st e.locs r = some (MVal.prod [MVal.u (BitVec.ofNat 64 sN), MVal.u (BitVec.ofNat 64 eN)]))
    (hlt : sN < eN)
    (hst : storeAtRef e.st e.locs r (MVal.prod [MVal.u (BitVec.ofNat 64 (sN + 1)), MVal.u (BitVec.ofNat 64 eN)]) = some (l2, s2)) :
    cModelRangeNext [MVal.ptr r] e =
      CRes.cCallOk (MVal.opt (some (MVal.u (BitVec.ofNat 64 sN)))) { e with locs := l2, st := s2 } := by
  simp [cModelRangeNext, hr, BitVec.toNat_ofNat, Nat.mod_eq_of_lt hsN, Nat.mod_eq_of_lt heN, hlt, hst]


theorem cModelRangeNext_ge {sN eN : Nat} {r : PRef} {e : CEnv}
    (hsN : sN < 18446744073709551616) (heN : eN < 18446744073709551616)
    (hr : readAtRef e.st e.locs r = some (MVal.prod [MVal.u (BitVec.ofNat 64 sN), MVal.u (BitVec.ofNat 64 eN)]))
    (hge : eN ≤ sN) :
    cModelRangeNext [MVal.ptr r] e = CRes.cCallOk (MVal.opt none) e := by
  simp only [cModelRangeNext, hr, BitVec.toNat_ofNat, Nat.mod_eq_of_lt hsN, Nat.mod_eq_of_lt heN]
  simp [hge]

theorem cEvalRVal_use_of_read {frameId : Nat} {s : MState} {locs : List (Nat × MVal)} {p : CPlace} {v : MVal} {isMove : Bool} :
    cEvalOperand s locs frameId (if isMove then .coMove p else .coCopy p) = readPlace s locs (mapPPlace frameId p) := by
  cases isMove <;> rfl

theorem cEvalRVal_crUse_move {frameId : Nat} {s : MState} {locs : List (Nat × MVal)} {p : CPlace} :
    cEvalRVal s locs frameId (CRValue.crUse (COperand.coMove p)) = readPlace s locs (mapPPlace frameId p) := by
  simp [cEvalRVal, mapRV, mapOperandRV, evalR]

theorem cEvalRVal_crUse_copy {frameId : Nat} {s : MState} {locs : List (Nat × MVal)} {p : CPlace} :
    cEvalRVal s locs frameId (CRValue.crUse (COperand.coCopy p)) = readPlace s locs (mapPPlace frameId p) := by
  simp [cEvalRVal, mapRV, mapOperandRV, evalR]

theorem cEvalRVal_crUse_constN {frameId : Nat} {s : MState} {locs : List (Nat × MVal)} {n : Nat} :
    cEvalRVal s locs frameId (CRValue.crUse (COperand.coConst (CConstVal.cIntC n))) = some (MVal.u (BitVec.ofNat 64 n)) := by
  rfl

theorem cEvalRVal_crUse_constB {frameId : Nat} {s : MState} {locs : List (Nat × MVal)} {b : Bool} :
    cEvalRVal s locs frameId (CRValue.crUse (COperand.coConst (CConstVal.cBoolC b))) = some (MVal.b b) := by
  rfl

theorem cEvalRVal_crUse_global6 {frameId : Nat} {s : MState} {locs : List (Nat × MVal)} :
    cEvalRVal s locs frameId (CRValue.crUse (COperand.coGlobal 6)) = some (MVal.u (BitVec.ofNat 64 18446744073709551615)) := by
  simp [cEvalRVal, mapRV, mapOperandRV, evalR, RV.constMax]

theorem cEvalRVal_ref {frameId : Nat} {s : MState} {locs : List (Nat × MVal)} {p : CPlace} {rk : CRefKind} :
    cEvalRVal s locs frameId (CRValue.crRef p rk) = addrOfPlace s locs (mapPPlace frameId p) := by
  simp [cEvalRVal, mapRV, evalR]


theorem cEvalRVal_crBinary {frameId : Nat} {s : MState} {locs : List (Nat × MVal)} {op : CBOp} {a b : COperand}
    {ra rb : RV} {va vb : MVal}
    (ha : mapOperandRV frameId a = some ra) (hb : mapOperandRV frameId b = some rb)
    (hva : evalR s locs ra = some va) (hvb : evalR s locs rb = some vb) :
    cEvalRVal s locs frameId (CRValue.crBinary op a b) = evalBin (mapBOp op) va vb := by
  simp [cEvalRVal, mapRV, ha, hb, evalR, hva, hvb]

theorem cEvalOperand_eq_evalR_map {frameId : Nat} {s : MState} {locs : List (Nat × MVal)} {op : COperand} {rva : RV}
    (h : mapOperandRV frameId op = some rva) :
    cEvalOperand s locs frameId op = evalR s locs rva := by
  cases op with
  | coMove p => simp [mapOperandRV] at h; cases h; simp [cEvalOperand, evalR]
  | coCopy p => simp [mapOperandRV] at h; cases h; simp [cEvalOperand, evalR]
  | coConst c => cases c <;> simp [mapOperandRV] at h <;> cases h <;> simp [cEvalOperand, evalR]
  | coGlobal gid =>
      by_cases hg : gid = 6
      · subst hg; simp [mapOperandRV] at h; cases h; simp [cEvalOperand, evalR]
      · simp [mapOperandRV, hg] at h

end MirAlloc
