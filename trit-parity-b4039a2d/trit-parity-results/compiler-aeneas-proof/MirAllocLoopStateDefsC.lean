import MirAllocAndLoopToBB
import MirAllocAndLoopToP10
import MirAllocAndLoopToP01
import MirAllocAndLoopToP11

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option linter.unreachableTactic false
set_option linter.unnecessarySimpa false
set_option maxHeartbeats 100000000
set_option maxRecDepth 100000

namespace MirAlloc

def loopStepS_and_bb (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase w : Nat) (s : MState) : MState :=
  { s with mem := (setLocal s.mem ((DO_SELF + 8 * ((BitVec.ofNat 64 w)).toNat)) (MVal.u ((specWordAnd (nthW ones1 w) (nthW ones2 w) (unkAtW none w) (unkAtW none w) (specMaskOf w bitLen (specLastMask bitLen)) algTag).1))) }

def loopStateAt_and_bb (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase : Nat) : Nat → MState → MState
  | 0, s => s
  | n + 1, s => loopStepS_and_bb bitLen algTag ones1 ones2 ws1 ws2 uBase n (loopStateAt_and_bb bitLen algTag ones1 ones2 ws1 ws2 uBase n s)

theorem loopStateAt_and_bb_zero (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase : Nat) (s : MState) :
    loopStateAt_and_bb bitLen algTag ones1 ones2 ws1 ws2 uBase 0 s = s := by rfl

theorem loopStateAt_and_bb_succ (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase : Nat) (n : Nat) (s : MState) :
    loopStateAt_and_bb bitLen algTag ones1 ones2 ws1 ws2 uBase (n + 1) s = loopStepS_and_bb bitLen algTag ones1 ones2 ws1 ws2 uBase n (loopStateAt_and_bb bitLen algTag ones1 ones2 ws1 ws2 uBase n s) := by rfl

def loopStepS_and_p10 (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase w : Nat) (s : MState) : MState :=
  { { s with mem := (setLocal s.mem ((DO_SELF + 8 * ((BitVec.ofNat 64 w)).toNat)) (MVal.u ((specWordAnd (nthW ones1 w) (nthW ones2 w) (unkAtW (some ws1) w) (unkAtW none w) (specMaskOf w bitLen (specLastMask bitLen)) algTag).1))) } with mem := (setLocal { s with mem := (setLocal s.mem ((DO_SELF + 8 * ((BitVec.ofNat 64 w)).toNat)) (MVal.u ((specWordAnd (nthW ones1 w) (nthW ones2 w) (unkAtW (some ws1) w) (unkAtW none w) (specMaskOf w bitLen (specLastMask bitLen)) algTag).1))) }.mem ((uBase + 8 * ((BitVec.ofNat 64 w)).toNat)) (MVal.u ((specWordAnd (nthW ones1 w) (nthW ones2 w) (unkAtW (some ws1) w) (unkAtW none w) (specMaskOf w bitLen (specLastMask bitLen)) algTag).2))) }

def loopStateAt_and_p10 (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase : Nat) : Nat → MState → MState
  | 0, s => s
  | n + 1, s => loopStepS_and_p10 bitLen algTag ones1 ones2 ws1 ws2 uBase n (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 uBase n s)

theorem loopStateAt_and_p10_zero (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase : Nat) (s : MState) :
    loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 uBase 0 s = s := by rfl

theorem loopStateAt_and_p10_succ (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase : Nat) (n : Nat) (s : MState) :
    loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 uBase (n + 1) s = loopStepS_and_p10 bitLen algTag ones1 ones2 ws1 ws2 uBase n (loopStateAt_and_p10 bitLen algTag ones1 ones2 ws1 ws2 uBase n s) := by rfl

def loopStepS_and_p01 (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase w : Nat) (s : MState) : MState :=
  { { s with mem := (setLocal s.mem ((DO_SELF + 8 * ((BitVec.ofNat 64 w)).toNat)) (MVal.u ((specWordAnd (nthW ones1 w) (nthW ones2 w) (unkAtW none w) (unkAtW (some ws2) w) (specMaskOf w bitLen (specLastMask bitLen)) algTag).1))) } with mem := (setLocal { s with mem := (setLocal s.mem ((DO_SELF + 8 * ((BitVec.ofNat 64 w)).toNat)) (MVal.u ((specWordAnd (nthW ones1 w) (nthW ones2 w) (unkAtW none w) (unkAtW (some ws2) w) (specMaskOf w bitLen (specLastMask bitLen)) algTag).1))) }.mem ((uBase + 8 * ((BitVec.ofNat 64 w)).toNat)) (MVal.u ((specWordAnd (nthW ones1 w) (nthW ones2 w) (unkAtW none w) (unkAtW (some ws2) w) (specMaskOf w bitLen (specLastMask bitLen)) algTag).2))) }

def loopStateAt_and_p01 (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase : Nat) : Nat → MState → MState
  | 0, s => s
  | n + 1, s => loopStepS_and_p01 bitLen algTag ones1 ones2 ws1 ws2 uBase n (loopStateAt_and_p01 bitLen algTag ones1 ones2 ws1 ws2 uBase n s)

theorem loopStateAt_and_p01_zero (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase : Nat) (s : MState) :
    loopStateAt_and_p01 bitLen algTag ones1 ones2 ws1 ws2 uBase 0 s = s := by rfl

theorem loopStateAt_and_p01_succ (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase : Nat) (n : Nat) (s : MState) :
    loopStateAt_and_p01 bitLen algTag ones1 ones2 ws1 ws2 uBase (n + 1) s = loopStepS_and_p01 bitLen algTag ones1 ones2 ws1 ws2 uBase n (loopStateAt_and_p01 bitLen algTag ones1 ones2 ws1 ws2 uBase n s) := by rfl

def loopStepS_and_p11 (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase w : Nat) (s : MState) : MState :=
  { { s with mem := (setLocal s.mem ((DO_SELF + 8 * ((BitVec.ofNat 64 w)).toNat)) (MVal.u ((specWordAnd (nthW ones1 w) (nthW ones2 w) (unkAtW (some ws1) w) (unkAtW (some ws2) w) (specMaskOf w bitLen (specLastMask bitLen)) algTag).1))) } with mem := (setLocal { s with mem := (setLocal s.mem ((DO_SELF + 8 * ((BitVec.ofNat 64 w)).toNat)) (MVal.u ((specWordAnd (nthW ones1 w) (nthW ones2 w) (unkAtW (some ws1) w) (unkAtW (some ws2) w) (specMaskOf w bitLen (specLastMask bitLen)) algTag).1))) }.mem ((uBase + 8 * ((BitVec.ofNat 64 w)).toNat)) (MVal.u ((specWordAnd (nthW ones1 w) (nthW ones2 w) (unkAtW (some ws1) w) (unkAtW (some ws2) w) (specMaskOf w bitLen (specLastMask bitLen)) algTag).2))) }

def loopStateAt_and_p11 (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase : Nat) : Nat → MState → MState
  | 0, s => s
  | n + 1, s => loopStepS_and_p11 bitLen algTag ones1 ones2 ws1 ws2 uBase n (loopStateAt_and_p11 bitLen algTag ones1 ones2 ws1 ws2 uBase n s)

theorem loopStateAt_and_p11_zero (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase : Nat) (s : MState) :
    loopStateAt_and_p11 bitLen algTag ones1 ones2 ws1 ws2 uBase 0 s = s := by rfl

theorem loopStateAt_and_p11_succ (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase : Nat) (n : Nat) (s : MState) :
    loopStateAt_and_p11 bitLen algTag ones1 ones2 ws1 ws2 uBase (n + 1) s = loopStepS_and_p11 bitLen algTag ones1 ones2 ws1 ws2 uBase n (loopStateAt_and_p11 bitLen algTag ones1 ones2 ws1 ws2 uBase n s) := by rfl

def loopStepS_or_bb (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase w : Nat) (s : MState) : MState :=
  { s with mem := (setLocal s.mem ((DO_SELF + 8 * ((BitVec.ofNat 64 w)).toNat)) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (unkAtW none w) (unkAtW none w) (specMaskOf w bitLen (specLastMask bitLen)) algTag).1))) }

def loopStateAt_or_bb (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase : Nat) : Nat → MState → MState
  | 0, s => s
  | n + 1, s => loopStepS_or_bb bitLen algTag ones1 ones2 ws1 ws2 uBase n (loopStateAt_or_bb bitLen algTag ones1 ones2 ws1 ws2 uBase n s)

theorem loopStateAt_or_bb_zero (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase : Nat) (s : MState) :
    loopStateAt_or_bb bitLen algTag ones1 ones2 ws1 ws2 uBase 0 s = s := by rfl

theorem loopStateAt_or_bb_succ (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase : Nat) (n : Nat) (s : MState) :
    loopStateAt_or_bb bitLen algTag ones1 ones2 ws1 ws2 uBase (n + 1) s = loopStepS_or_bb bitLen algTag ones1 ones2 ws1 ws2 uBase n (loopStateAt_or_bb bitLen algTag ones1 ones2 ws1 ws2 uBase n s) := by rfl

def loopStepS_or_p10 (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase w : Nat) (s : MState) : MState :=
  { { s with mem := (setLocal s.mem ((DO_SELF + 8 * ((BitVec.ofNat 64 w)).toNat)) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (unkAtW (some ws1) w) (unkAtW none w) (specMaskOf w bitLen (specLastMask bitLen)) algTag).1))) } with mem := (setLocal { s with mem := (setLocal s.mem ((DO_SELF + 8 * ((BitVec.ofNat 64 w)).toNat)) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (unkAtW (some ws1) w) (unkAtW none w) (specMaskOf w bitLen (specLastMask bitLen)) algTag).1))) }.mem ((uBase + 8 * ((BitVec.ofNat 64 w)).toNat)) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (unkAtW (some ws1) w) (unkAtW none w) (specMaskOf w bitLen (specLastMask bitLen)) algTag).2))) }

def loopStateAt_or_p10 (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase : Nat) : Nat → MState → MState
  | 0, s => s
  | n + 1, s => loopStepS_or_p10 bitLen algTag ones1 ones2 ws1 ws2 uBase n (loopStateAt_or_p10 bitLen algTag ones1 ones2 ws1 ws2 uBase n s)

theorem loopStateAt_or_p10_zero (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase : Nat) (s : MState) :
    loopStateAt_or_p10 bitLen algTag ones1 ones2 ws1 ws2 uBase 0 s = s := by rfl

theorem loopStateAt_or_p10_succ (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase : Nat) (n : Nat) (s : MState) :
    loopStateAt_or_p10 bitLen algTag ones1 ones2 ws1 ws2 uBase (n + 1) s = loopStepS_or_p10 bitLen algTag ones1 ones2 ws1 ws2 uBase n (loopStateAt_or_p10 bitLen algTag ones1 ones2 ws1 ws2 uBase n s) := by rfl

def loopStepS_or_p01 (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase w : Nat) (s : MState) : MState :=
  { { s with mem := (setLocal s.mem ((DO_SELF + 8 * ((BitVec.ofNat 64 w)).toNat)) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (unkAtW none w) (unkAtW (some ws2) w) (specMaskOf w bitLen (specLastMask bitLen)) algTag).1))) } with mem := (setLocal { s with mem := (setLocal s.mem ((DO_SELF + 8 * ((BitVec.ofNat 64 w)).toNat)) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (unkAtW none w) (unkAtW (some ws2) w) (specMaskOf w bitLen (specLastMask bitLen)) algTag).1))) }.mem ((uBase + 8 * ((BitVec.ofNat 64 w)).toNat)) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (unkAtW none w) (unkAtW (some ws2) w) (specMaskOf w bitLen (specLastMask bitLen)) algTag).2))) }

def loopStateAt_or_p01 (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase : Nat) : Nat → MState → MState
  | 0, s => s
  | n + 1, s => loopStepS_or_p01 bitLen algTag ones1 ones2 ws1 ws2 uBase n (loopStateAt_or_p01 bitLen algTag ones1 ones2 ws1 ws2 uBase n s)

theorem loopStateAt_or_p01_zero (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase : Nat) (s : MState) :
    loopStateAt_or_p01 bitLen algTag ones1 ones2 ws1 ws2 uBase 0 s = s := by rfl

theorem loopStateAt_or_p01_succ (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase : Nat) (n : Nat) (s : MState) :
    loopStateAt_or_p01 bitLen algTag ones1 ones2 ws1 ws2 uBase (n + 1) s = loopStepS_or_p01 bitLen algTag ones1 ones2 ws1 ws2 uBase n (loopStateAt_or_p01 bitLen algTag ones1 ones2 ws1 ws2 uBase n s) := by rfl

def loopStepS_or_p11 (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase w : Nat) (s : MState) : MState :=
  { { s with mem := (setLocal s.mem ((DO_SELF + 8 * ((BitVec.ofNat 64 w)).toNat)) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (unkAtW (some ws1) w) (unkAtW (some ws2) w) (specMaskOf w bitLen (specLastMask bitLen)) algTag).1))) } with mem := (setLocal { s with mem := (setLocal s.mem ((DO_SELF + 8 * ((BitVec.ofNat 64 w)).toNat)) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (unkAtW (some ws1) w) (unkAtW (some ws2) w) (specMaskOf w bitLen (specLastMask bitLen)) algTag).1))) }.mem ((uBase + 8 * ((BitVec.ofNat 64 w)).toNat)) (MVal.u ((specWordOr (nthW ones1 w) (nthW ones2 w) (unkAtW (some ws1) w) (unkAtW (some ws2) w) (specMaskOf w bitLen (specLastMask bitLen)) algTag).2))) }

def loopStateAt_or_p11 (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase : Nat) : Nat → MState → MState
  | 0, s => s
  | n + 1, s => loopStepS_or_p11 bitLen algTag ones1 ones2 ws1 ws2 uBase n (loopStateAt_or_p11 bitLen algTag ones1 ones2 ws1 ws2 uBase n s)

theorem loopStateAt_or_p11_zero (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase : Nat) (s : MState) :
    loopStateAt_or_p11 bitLen algTag ones1 ones2 ws1 ws2 uBase 0 s = s := by rfl

theorem loopStateAt_or_p11_succ (bitLen algTag : Nat) (ones1 ones2 ws1 ws2 : List W) (uBase : Nat) (n : Nat) (s : MState) :
    loopStateAt_or_p11 bitLen algTag ones1 ones2 ws1 ws2 uBase (n + 1) s = loopStepS_or_p11 bitLen algTag ones1 ones2 ws1 ws2 uBase n (loopStateAt_or_p11 bitLen algTag ones1 ones2 ws1 ws2 uBase n s) := by rfl

end MirAlloc

