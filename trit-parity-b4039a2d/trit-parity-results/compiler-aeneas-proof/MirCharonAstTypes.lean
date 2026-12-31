namespace MirAlloc

inductive CPStep where
  | cDeref
  | cField (variantOpt : Option Nat) (idx : Nat)
  deriving Repr

structure CPlace where
  slot : Nat
  steps : List CPStep
  deriving Repr

inductive CRefKind where
  | crShared | crMut | crTwoPhaseMut
  deriving Repr

inductive CConstVal where
  | cBoolC (b : Bool)
  | cIntC (n : Nat)
  deriving Repr

inductive COperand where
  | coMove (p : CPlace)
  | coCopy (p : CPlace)
  | coConst (c : CConstVal)
  | coGlobal (gid : Nat)
  deriving Repr

inductive CBOp where
  | cbBitAnd | cbBitOr | cbEq | cbRem | cbShl | cbSub | cbAdd
  deriving Repr

inductive CRValue where
  | crUse (op : COperand)
  | crRef (p : CPlace) (rk : CRefKind)
  | crAggregate (adtId : Nat) (isTuple : Bool) (variantOpt : Option Nat) (fields : List COperand)
  | crNot (arg : COperand)
  | crBinary (op : CBOp) (a : COperand) (b : COperand)
  deriving Repr

inductive CPat where
  | cpBool (b : Bool)
  | cpInt (n : Nat)
  | cpDisc (adtId : Nat) (variant : Nat)
  deriving Repr

inductive CScrutinee where
  | csDisc (p : CPlace)
  | csVal (op : COperand)
  deriving Repr

mutual
  structure CBlock where
    bid : Nat
    stmts : List CStmt

  inductive CStKind where
    | ckStorageLive (slot : Nat)
    | ckStorageDead (slot : Nat)
    | ckAssign (lhs : CPlace) (rhs : CRValue)
    | ckCall (funId : Nat) (args : List COperand) (dest : CPlace) (onUnwind : CBlock)
    | ckSwitch (scr : CScrutinee) (branches : List (CPat × Nat)) (fallback : Option Nat) (blocks : List CBlock)
    | ckDrop (place : CPlace) (dropFunId : Nat) (onUnwind : CBlock)
    | ckBorrowck
    | ckLoop (body : CBlock)
    | ckBreak (d : Nat)
    | ckContinue (d : Nat)
    | ckReturn
    | ckUnwindResume
    | ckUnwindTerminate

  structure CStmt where
    id : Nat
    kind : CStKind
end

structure CBody where
  argCount : Nat
  blk : CBlock

end MirAlloc
