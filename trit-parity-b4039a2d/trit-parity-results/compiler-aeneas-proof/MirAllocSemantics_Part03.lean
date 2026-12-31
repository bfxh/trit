import Aeneas
import MirAllocSemantics_Part02

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 20000000
set_option maxRecDepth 32768

namespace MirAlloc
def specWordOr (o1 o2 x1 x2 m : W) (algTag : Nat) : W × W :=
  if algTag = 2 then
    let xOut := BitVec.and (BitVec.or x1 x2) m
    let oOut := BitVec.and (BitVec.and (BitVec.or o1 o2) (BitVec.not xOut)) m
    (oOut, xOut)
  else
    let f1 := BitVec.and (BitVec.not o1) (BitVec.not x1)
    let f2 := BitVec.and (BitVec.not o2) (BitVec.not x2)
    let oOut := BitVec.and (BitVec.or o1 o2) m
    let fOut := BitVec.and (BitVec.and f1 f2) m
    let xOut := BitVec.and (BitVec.not (BitVec.or oOut fOut)) m
    (oOut, xOut)

def nthW (xs : List W) (i : Nat) : W :=
  match xs[i]? with
  | some w => w
  | none => 0#64

def unkAtW (uo : Option (List W)) (i : Nat) : W :=
  match uo with
  | some xs => nthW xs i
  | none => 0#64

def refLoopGo (isOr : Bool) (ones1 : List W) (u1 : Option (List W)) (ones2 : List W) (u2 : Option (List W))
    (bitLen : Nat) (lastM : W) (algTag : Nat) (bothBin : Bool) (w : Nat) : Nat → List W × List W
  | 0 => ([], [])
  | k + 1 =>
      let m := specMaskOf w bitLen lastM
      let (o, x) :=
        if isOr then specWordOr (nthW ones1 w) (nthW ones2 w) (unkAtW u1 w) (unkAtW u2 w) m algTag
        else specWordAnd (nthW ones1 w) (nthW ones2 w) (unkAtW u1 w) (unkAtW u2 w) m algTag
      let (os, xs) := refLoopGo isOr ones1 u1 ones2 u2 bitLen lastM algTag bothBin (w + 1) k
      (o :: os, if bothBin then xs else x :: xs)

inductive RefRes where
  | shapeErr (l r : Nat)
  | ok (onesOut : List W) (unkOut : Option (List W))
  deriving Repr, DecidableEq

def refAssignSpec (isOr : Bool) (ones1 : List W) (u1 : Option (List W)) (ones2 : List W) (u2 : Option (List W))
    (bitLen1 bitLen2 : Nat) (algTag : Nat) : RefRes :=
  if bitLen1 ≠ bitLen2 then .shapeErr bitLen1 bitLen2
  else
    let bothBin := match u1, u2 with | none, none => true | _, _ => false
    let lastM := specLastMask bitLen1
    let (onesOut, pushed) := refLoopGo isOr ones1 u1 ones2 u2 bitLen1 lastM algTag bothBin 0 ones1.length
    let unkOut := if bothBin then none else (if pushed.all (fun w => w == 0#64) then none else some pushed)
    .ok onesOut unkOut

end MirAlloc
