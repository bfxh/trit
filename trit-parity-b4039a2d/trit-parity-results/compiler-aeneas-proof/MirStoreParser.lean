import MirStoreSemantics

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 4000000
set_option maxRecDepth 8192

namespace MirStore

inductive Kw where
  | kwCopy | kwMove | kwConst | kwLe | kwLt | kwGt | kwEq
  | kwAdd | kwAddWithOverflow | kwAddUnchecked | kwSub | kwRem | kwDiv | kwShl
  | kwBitOr | kwBitAnd | kwOffset | kwNotOp | kwFrom | kwAs | kwSome
  | kwTransmute | kwPtrToPtr | kwIntToInt | kwDiscriminant | kwSwitchInt | kwOtherwise
  | kwGoto | kwReturn | kwUnreachable | kwAssume | kwAssert | kwSuccess | kwUnwind
  | kwContinue | kwResume | kwDrop | kwTrue | kwFalse | kwMut | kwRaw | kwU64 | kwMax
  | kwPhantomData | kwCleanup | kwOther
  deriving Repr, DecidableEq

inductive Tok where
  | tLoc (n : Nat)
  | tNum (n : Nat)
  | tBB (n : Nat)
  | tKw (k : Kw)
  | tLP | tRP | tLB | tRB | tLC | tRC | tComma | tSemi | tDot | tStar | tAmp | tBang
  | tEqS | tColon | tLtS | tGtS | tArrow | tStr | tBad
  deriving Repr, DecidableEq

inductive LineItem where
  | liBlock (lbl : Nat) (cleanup : Bool)
  | liStmt (s : St)
  | liTerm (t : Tm)
  deriving Repr, DecidableEq

structure CurBlock where
  label : Nat
  cleanup : Bool
  stmtsRev : List St
  term : Option Tm
  deriving Repr, DecidableEq

structure FoldState where
  scopeDepth : Nat
  blocksRev : List Blk
  cur : Option CurBlock
  params : List Nat
  started : Bool
  fnDone : Bool
  deriving Repr, DecidableEq

def elemTok (t : Tok) (l : List Tok) : Bool :=
  match l with
  | [] => false
  | x :: xs => if t = x then true else elemTok t xs

def skipTypeAux (fuel : Nat) (da dp db dc : Nat) (stops : List Tok) (toks : List Tok) : List Tok :=
  match fuel with
  | 0 => toks
  | k + 1 =>
      match toks with
      | [] => []
      | t :: rest =>
          if da == 0 && dp == 0 && db == 0 && dc == 0 && elemTok t stops then t :: rest
          else
            match t with
            | .tLtS => skipTypeAux k (da + 1) dp db dc stops rest
            | .tGtS => skipTypeAux k (da - 1) dp db dc stops rest
            | .tLP => skipTypeAux k da (dp + 1) db dc stops rest
            | .tRP => skipTypeAux k da (dp - 1) db dc stops rest
            | .tLB => skipTypeAux k da dp (db + 1) dc stops rest
            | .tRB => skipTypeAux k da dp (db - 1) dc stops rest
            | .tLC => skipTypeAux k da dp db (dc + 1) stops rest
            | .tRC => skipTypeAux k da dp db (dc - 1) stops rest
            | _ => skipTypeAux k da dp db dc stops rest

def skipType (stops : List Tok) (toks : List Tok) : List Tok :=
  skipTypeAux (toks.length + 1) 0 0 0 0 stops toks

def skipOptionalColonType (stops : List Tok) (toks : List Tok) : List Tok :=
  match toks with
  | .tColon :: rest => skipType stops rest
  | _ => toks

def parseSuffixes (base : Nat) (steps : List PStep) (toks : List Tok) : PPlace × List Tok :=
  match toks with
  | .tDot :: .tNum idx :: rest => parseSuffixes base (steps ++ [.field idx]) rest
  | .tLB :: .tLoc sl :: .tRB :: rest => parseSuffixes base (steps ++ [.indexLocal sl]) rest
  | _ => (⟨base, steps⟩, toks)

/-- `mode = 1`: atom only (no outer suffixes); `mode = 2`: inside parentheses (handles `as Some` and `: type`
without consuming closing `)`); otherwise full place with outer suffixes. Structural on `fuel`. -/
def parsePlaceGen (fuel : Nat) (mode : Nat) (toks : List Tok) : Option (PPlace × List Tok) :=
  match fuel with
  | 0 => none
  | k + 1 =>
      if mode == 1 then
        match toks with
        | .tLoc n :: rest => some (⟨n, []⟩, rest)
        | .tLP :: rest =>
            match parsePlaceGen k 2 rest with
            | some (p, r1) =>
                match r1 with
                | .tRP :: r2 => some (p, r2)
                | _ => none
            | none => none
        | _ => none
      else if mode == 2 then
        match parsePlaceGen k 0 toks with
        | some (p, r1) =>
            let p' :=
              match r1 with
              | .tKw .kwAs :: .tKw .kwSome :: _ => some (⟨p.slot, p.steps ++ [.variant]⟩, r1.drop 2)
              | _ => none
            let (pFin, rFin) :=
              match p' with
              | some pr => pr
              | none => (p, r1)
            some (pFin, skipOptionalColonType [.tRP] rFin)
        | none => none
      else
        match toks with
        | .tLoc n :: rest =>
            let (pf, rEnd) := parseSuffixes n [] rest
            some (pf, rEnd)
        | .tStar :: rest =>
            match parsePlaceGen k 1 rest with
            | some (inner, r) =>
                let p0 : PPlace := ⟨inner.slot, .deref :: inner.steps⟩
                let (pf, rEnd) := parseSuffixes p0.slot p0.steps r
                some (pf, rEnd)
            | none => none
        | .tLP :: rest =>
            match parsePlaceGen k 2 rest with
            | some (inner, r1) =>
                match r1 with
                | .tRP :: r2 =>
                    let (pf, rEnd) := parseSuffixes inner.slot inner.steps r2
                    some (pf, rEnd)
                | _ => none
            | none => none
        | _ => none

def castKOfKw (k : Kw) : Option CastK :=
  match k with
  | .kwTransmute => some .transmute
  | .kwPtrToPtr => some .ptrToPtr
  | .kwIntToInt => some .intToInt
  | _ => none

def findCastLP (da : Nat) (toks : List Tok) : List Tok :=
  match toks with
  | [] => []
  | t :: rest =>
      match t with
      | .tLP => if da == 0 then t :: rest else findCastLP da rest
      | .tLtS => findCastLP (da + 1) rest
      | .tGtS => findCastLP (da - 1) rest
      | _ => findCastLP da rest

def skipToFrom (toks : List Tok) : List Tok :=
  match toks with
  | [] => []
  | t :: rest => match t with | .tKw .kwFrom => t :: rest | _ => skipToFrom rest

/-- Tracks `<...>` angle depth `da` so inner tuples like `Option::<(usize, &mut u64)>::Some(...)`
do not confuse the outer `Some` argument parenthesis with inner type parentheses. -/
def findSomeLP (da : Nat) (prevIsSome : Bool) (toks : List Tok) : Option (List Tok) :=
  match toks with
  | [] => none
  | t :: rest =>
      match t with
      | .tLtS => findSomeLP (da + 1) false rest
      | .tGtS => findSomeLP (da - 1) false rest
      | .tLP => if da == 0 then (if prevIsSome then some (t :: rest) else none) else findSomeLP da false rest
      | _ =>
          let nxt := match t with | .tKw .kwSome => true | _ => false
          findSomeLP da nxt rest

def topLcAux (da : Nat) (ts : List Tok) : Bool :=
  match ts with
  | [] => false
  | t :: rest =>
      match t with
      | .tLtS => topLcAux (da + 1) rest
      | .tGtS => topLcAux (da - 1) rest
      | .tLC => if da == 0 then true else topLcAux da rest
      | .tLP => if da == 0 then false else topLcAux da rest
      | _ => topLcAux da rest

def topLcFirst (toks : List Tok) : Bool := topLcAux 0 toks

def findTopLC (da : Nat) (ts : List Tok) : Option (List Tok) :=
  match ts with
  | [] => none
  | t :: rest =>
      match t with
      | .tLtS => findTopLC (da + 1) rest
      | .tGtS => findTopLC (da - 1) rest
      | .tLC => if da == 0 then some (t :: rest) else findTopLC da rest
      | _ => findTopLC da rest

def bopKOfKw (k : Kw) : Option BOp :=
  match k with
  | .kwLe => some .le
  | .kwLt => some .lt
  | .kwGt => some .gt
  | .kwEq => some .eq
  | .kwAdd => some .add
  | .kwAddWithOverflow => some .addWithOverflow
  | .kwAddUnchecked => some .addUnchecked
  | .kwSub => some .sub
  | .kwRem => some .rem
  | .kwDiv => some .div
  | .kwShl => some .shl
  | .kwBitOr => some .bitOr
  | .kwBitAnd => some .bitAnd
  | .kwOffset => some .offset
  | _ => none

mutual
/-- Parses comma-separated struct fields into a list of field values. -/
def parseStructFieldsGo (fuel : Nat) (acc : List RV) (toks : List Tok) : Option (List RV × List Tok) :=
  match fuel with
  | 0 => none
  | k + 1 =>
      match toks with
      | .tKw _ :: .tColon :: r1 =>
          match parseRVal k r1 with
          | some (e, r2) =>
              match r2 with
              | .tComma :: rest2 =>
                  match rest2 with
                  | .tRC :: r3 => some (List.reverse (e :: acc), r3)
                  | _ => parseStructFieldsGo k (e :: acc) rest2
              | .tRC :: r3 => some (List.reverse (e :: acc), r3)
              | _ => none
          | none => none
      | _ => none

def fieldsToRVal (fs : List RV) : Option RV :=
  match fs with
  | [a, b] => some (.prod2 a b)
  | [a, b, c] => some (.prod3 a b c)
  | _ => none

/-- Explicit fuel recursion on subexpression parsing (`Call` is intentionally NOT supported). -/
def parseRVal (fuel : Nat) (toks : List Tok) : Option (RV × List Tok) :=
  match fuel with
  | 0 => none
  | k + 1 =>
      match toks with
      | .tKw .kwCopy :: rest | .tKw .kwMove :: rest =>
          match parsePlaceGen k 0 rest with
          | some (p, r1) =>
              let r2 := skipOptionalColonType [.tRP, .tComma, .tSemi] r1
              match r2 with
              | .tKw .kwAs :: ra =>
                  match findCastLP 0 ra with
                  | .tLP :: .tKw ckw :: .tRP :: r3 =>
                      match castKOfKw ckw with
                      | some ck => some (.cast ck (.readP p), r3)
                      | none => none
                  | _ => none
              | _ => some (.readP p, r2)
          | none => none
      | .tKw .kwConst :: rConst =>
          match rConst with
          | .tNum n :: rest => some (.constN n, rest)
          | .tKw .kwTrue :: rest => some (.constB true, rest)
          | .tKw .kwFalse :: rest => some (.constB false, rest)
          | .tKw .kwU64 :: .tColon :: .tColon :: .tKw .kwMax :: rest => some (.constMax, rest)
          | .tLP :: .tRP :: rest => some (.constUnit, rest)
          | .tKw .kwPhantomData :: rest =>
              some (.constUnit, skipType [.tComma, .tRC, .tSemi, .tRP] rest)
          | _ => none
      | .tKw .kwDiscriminant :: .tLP :: rest =>
          match parsePlaceGen k 0 rest with
          | some (p, r1) =>
              match skipOptionalColonType [.tRP] r1 with
              | .tRP :: r2 => some (.disc p, r2)
              | _ => none
          | none => none
      | .tBang :: rest =>
          match parseRVal k rest with
          | some (e, r) => some (.notBool e, r)
          | none => none
      | .tAmp :: rest =>
          let rAmp :=
            match rest with
            | .tKw .kwRaw :: .tKw .kwMut :: r2 => r2
            | .tKw .kwMut :: r2 => r2
            | _ => rest
          match parsePlaceGen k 0 rAmp with
          | some (p, r1) => some (.addrP p, skipOptionalColonType [.tRP, .tComma, .tSemi] r1)
          | none => none
      | .tKw .kwNotOp :: .tLP :: rest =>
          match parseRVal k rest with
          | some (e, r1) =>
              match r1 with
              | .tRP :: r2 => some (.bitNot e, r2)
              | _ => none
          | none => none
      | .tStar :: rest =>
          match skipToFrom rest with
          | .tKw .kwFrom :: .tLP :: r1 =>
              match parseRVal k r1 with
              | some (a, r2) =>
                  match r2 with
                  | .tComma :: r3 =>
                      match parseRVal k r3 with
                      | some (b, r4) =>
                          match r4 with
                          | .tRP :: r5 => some (.rawSlice a b, r5)
                          | _ => none
                      | none => none
                  | _ => none
              | none => none
          | _ => none
      | .tLP :: rest =>
          match parseRVal k rest with
          | some (a, r1) =>
              match r1 with
              | .tComma :: r2 =>
                  match parseRVal k r2 with
                  | some (b, r3) =>
                      match r3 with
                      | .tRP :: r4 => some (.prod2 a b, r4)
                      | _ => none
                  | none => none
              | .tRP :: r4 => some (a, r4)
              | _ => none
          | none => none
      | .tKw kb :: rest =>
          match bopKOfKw kb with
          | some bop =>
              match rest with
              | .tLP :: r1 =>
                  match parseRVal k r1 with
                  | some (a, r2) =>
                      match r2 with
                      | .tComma :: r3 =>
                          match parseRVal k r3 with
                          | some (b, r4) =>
                              match r4 with
                              | .tRP :: r5 => some (.bin bop a b, r5)
                              | _ => none
                          | none => none
                      | _ => none
                  | none => none
              | _ => none
          | none =>
              if topLcFirst toks then
                match findTopLC 0 toks with
                | some (.tLC :: rLC) =>
                    match parseStructFieldsGo k [] rLC with
                    | some (fs, rOut) =>
                        match fieldsToRVal fs with
                        | some rv => some (rv, rOut)
                        | none => none
                    | none => none
                | _ => none
              else
                match findSomeLP 0 false toks with
                | some (.tLP :: r1) =>
                    match parseRVal k r1 with
                    | some (e, r2) =>
                        match r2 with
                        | .tRP :: r3 => some (.optSome e, r3)
                        | _ => none
                    | none => none
                | _ => none
      | _ => none

end

def parsePlaceWrap (toks : List Tok) : Option (PPlace × List Tok) :=
  match parsePlaceGen (toks.length + 1) 0 toks with
  | some (p, r1) => some (p, skipOptionalColonType [.tRP, .tComma, .tSemi] r1)
  | none => none

def parseCasesAux (acc : List (Nat × Nat)) (toks : List Tok) : Option (List (Nat × Nat) × Nat × List Tok) :=
  match toks with
  | .tKw .kwOtherwise :: .tColon :: .tBB oth :: .tRB :: r3 => some (List.reverse acc, oth, r3)
  | .tNum tag :: .tColon :: .tBB blk :: .tComma :: rest => parseCasesAux ((tag, blk) :: acc) rest
  | _ => none

def parseUnwind (toks : List Tok) : Option (UTarget × List Tok) :=
  match toks with
  | .tKw .kwContinue :: r => some (.uContinue, r)
  | .tKw .kwUnreachable :: r => some (.uUnreachable, r)
  | .tColon :: .tBB n :: r => some (.uBlock n, r)
  | _ => none

def skipAssertPayload (dp : Nat) (toks : List Tok) : List Tok :=
  match toks with
  | [] => []
  | t :: rest =>
      match t with
      | .tLP => skipAssertPayload (dp + 1) rest
      | .tRP => if dp == 1 then t :: rest else skipAssertPayload (dp - 1) rest
      | _ => skipAssertPayload dp rest

def parseAssertAfterCond (toksAfterCond : List Tok) : Option (List Tok) :=
  match toksAfterCond with
  | .tComma :: ra =>
      match skipAssertPayload 1 ra with
      | .tRP :: rOut => some rOut
      | _ => none
  | .tRP :: rOut => some rOut
  | _ => none

/-- Parses one non-skipped, non-brace body line with strict full-token consumption.
Lines containing `Call` terminators are rejected (return `none`). -/
def parseBodyLine (toks : List Tok) : Option LineItem :=
  match toks with
  | .tBB lbl :: rest =>
      match rest with
      | [.tColon, .tLC] => some (.liBlock lbl false)
      | [.tLP, .tKw .kwCleanup, .tRP, .tColon, .tLC] => some (.liBlock lbl true)
      | _ => none
  | .tKw .kwReturn :: rest =>
      match rest with | [.tSemi] => some (.liTerm .ret) | _ => none
  | .tKw .kwGoto :: rest =>
      match rest with | [.tArrow, .tBB n, .tSemi] => some (.liTerm (.goto n)) | _ => none
  | .tKw .kwUnreachable :: rest =>
      match rest with | [.tSemi] => some (.liTerm .unreachable) | _ => none
  | .tKw .kwResume :: rest =>
      match rest with | [.tSemi] => some (.liTerm .resume) | _ => none
  | .tKw .kwSwitchInt :: .tLP :: rest =>
      match parseRVal (toks.length + 1) rest with
      | some (e, r1) =>
          match r1 with
          | .tRP :: .tArrow :: .tLB :: rC =>
              match parseCasesAux [] rC with
              | some (cases, oth, r2) =>
                  match r2 with
                  | [.tSemi] => some (.liTerm (.switchInt e cases oth))
                  | _ => none
              | none => none
          | _ => none
      | none => none
  | .tKw .kwAssert :: .tLP :: rest =>
      match parseRVal (toks.length + 1) rest with
      | some (e, r1) =>
          match parseAssertAfterCond r1 with
          | some (.tArrow :: .tLB :: .tKw .kwSuccess :: .tColon :: .tBB succ :: .tComma :: .tKw .kwUnwind :: rU) =>
              match parseUnwind rU with
              | some (uw, rFin) =>
                  match rFin with
                  | [.tRB, .tSemi] => some (.liTerm (.assertTerm e succ uw))
                  | _ => none
              | none => none
          | _ => none
      | none => none
  | .tKw .kwAssume :: .tLP :: rest =>
      match parseRVal (toks.length + 1) rest with
      | some (e, r1) =>
          match r1 with
          | [.tRP, .tSemi] => some (.liStmt (.assume e))
          | _ => none
      | none => none
  | .tKw .kwDrop :: .tLP :: rest =>
      match parsePlaceWrap rest with
      | some (p, r1) =>
          match r1 with
          | [.tRP, .tSemi] => some (.liStmt (.dropS p))
          | .tRP :: .tArrow :: .tLB :: .tKw .kwReturn :: .tColon :: .tBB target :: .tComma :: .tKw .kwUnwind :: rU =>
              match parseUnwind rU with
              | some (uw, rFin) =>
                  match rFin with
                  | [.tRB, .tSemi] => some (.liTerm (.dropT p target uw))
                  | _ => none
              | none => none
          | _ => none
      | none => none
  | _ =>
      match parsePlaceWrap toks with
      | some (p, .tEqS :: rValToks) =>
          match parseRVal (toks.length + 1) rValToks with
          | some (rv, [.tSemi]) => some (.liStmt (.assignP p rv))
          | _ => none
      | _ => none

def applyItem (st : FoldState) (item : LineItem) : Option FoldState :=
  match item with
  | .liBlock lbl cl =>
      match st.cur with
      | none => some { st with cur := some (CurBlock.mk lbl cl [] none) }
      | some _ => none
  | .liStmt stmt =>
      match st.cur with
      | some cb =>
          match cb.term with
          | none => some { st with cur := some { cb with stmtsRev := stmt :: cb.stmtsRev } }
          | some _ => none
      | none => none
  | .liTerm tm =>
      match st.cur with
      | some cb =>
          match cb.term with
          | none => some { st with cur := some { cb with term := some tm } }
          | some _ => none
      | none => none

def closeCurBlock (st : FoldState) : Option FoldState :=
  match st.cur with
  | some cb =>
      match cb.term with
      | some tm =>
          some { st with blocksRev := Blk.mk cb.label cb.cleanup cb.stmtsRev.reverse tm :: st.blocksRev, cur := none }
      | none => none
  | none => some { st with fnDone := true }


def isSpaceN (c : Nat) : Bool := c == 32 || c == 9 || c == 13
def isDigitN (c : Nat) : Bool := Nat.ble 48 c && Nat.ble c 57
def isAlphaN (c : Nat) : Bool :=
  (Nat.ble 65 c && Nat.ble c 90) || (Nat.ble 97 c && Nat.ble c 122) || (c == 95)
def isWordN (c : Nat) : Bool := isAlphaN c || (Nat.ble 48 c && Nat.ble c 57)

def trimLeftN (cs : List Nat) : List Nat :=
  match cs with
  | [] => []
  | c :: rest => if isSpaceN c then trimLeftN rest else c :: rest

def trimN (cs : List Nat) : List Nat :=
  trimLeftN (List.reverse (trimLeftN (List.reverse cs)))

def startsWithCodes (pre cs : List Nat) : Bool :=
  match pre with
  | [] => true
  | p :: prest =>
      match cs with
      | [] => false
      | c :: csrest => (p == c) && startsWithCodes prest csrest

def endsBraceN (s : List Nat) : Bool :=
  match List.reverse s with
  | c :: _ => c == 123
  | [] => false

def isSingleN (s : List Nat) (code : Nat) : Bool :=
  match s with
  | [c] => c == code
  | _ => false

def isSkipN (s : List Nat) : Bool :=
  match s with
  | [] => true
  | _ =>
      startsWithCodes [108, 101, 116, 32] s ||
      startsWithCodes [100, 101, 98, 117, 103, 32] s ||
      startsWithCodes [83, 116, 111, 114, 97, 103, 101, 76, 105, 118, 101, 40] s ||
      startsWithCodes [83, 116, 111, 114, 97, 103, 101, 68, 101, 97, 100, 40] s ||
      startsWithCodes [47, 47] s ||
      startsWithCodes [97, 108, 108, 111, 99] s

def kwOfCodes (w : List Nat) : Kw :=
  if w == [99, 111, 112, 121] then .kwCopy
  else if w == [109, 111, 118, 101] then .kwMove
  else if w == [99, 111, 110, 115, 116] then .kwConst
  else if w == [76, 101] then .kwLe
  else if w == [76, 116] then .kwLt
  else if w == [71, 116] then .kwGt
  else if w == [69, 113] then .kwEq
  else if w == [65, 100, 100] then .kwAdd
  else if w == [65, 100, 100, 87, 105, 116, 104, 79, 118, 101, 114, 102, 108, 111, 119] then .kwAddWithOverflow
  else if w == [65, 100, 100, 85, 110, 99, 104, 101, 99, 107, 101, 100] then .kwAddUnchecked
  else if w == [83, 117, 98] then .kwSub
  else if w == [82, 101, 109] then .kwRem
  else if w == [68, 105, 118] then .kwDiv
  else if w == [83, 104, 108] then .kwShl
  else if w == [66, 105, 116, 79, 114] then .kwBitOr
  else if w == [66, 105, 116, 65, 110, 100] then .kwBitAnd
  else if w == [79, 102, 102, 115, 101, 116] then .kwOffset
  else if w == [78, 111, 116] then .kwNotOp
  else if w == [102, 114, 111, 109] then .kwFrom
  else if w == [97, 115] then .kwAs
  else if w == [83, 111, 109, 101] then .kwSome
  else if w == [84, 114, 97, 110, 115, 109, 117, 116, 101] then .kwTransmute
  else if w == [80, 116, 114, 84, 111, 80, 116, 114] then .kwPtrToPtr
  else if w == [73, 110, 116, 84, 111, 73, 110, 116] then .kwIntToInt
  else if w == [100, 105, 115, 99, 114, 105, 109, 105, 110, 97, 110, 116] then .kwDiscriminant
  else if w == [115, 119, 105, 116, 99, 104, 73, 110, 116] then .kwSwitchInt
  else if w == [111, 116, 104, 101, 114, 119, 105, 115, 101] then .kwOtherwise
  else if w == [103, 111, 116, 111] then .kwGoto
  else if w == [114, 101, 116, 117, 114, 110] then .kwReturn
  else if w == [117, 110, 114, 101, 97, 99, 104, 97, 98, 108, 101] then .kwUnreachable
  else if w == [97, 115, 115, 117, 109, 101] then .kwAssume
  else if w == [97, 115, 115, 101, 114, 116] then .kwAssert
  else if w == [115, 117, 99, 99, 101, 115, 115] then .kwSuccess
  else if w == [117, 110, 119, 105, 110, 100] then .kwUnwind
  else if w == [99, 111, 110, 116, 105, 110, 117, 101] then .kwContinue
  else if w == [114, 101, 115, 117, 109, 101] then .kwResume
  else if w == [100, 114, 111, 112] then .kwDrop
  else if w == [116, 114, 117, 101] then .kwTrue
  else if w == [102, 97, 108, 115, 101] then .kwFalse
  else if w == [109, 117, 116] then .kwMut
  else if w == [114, 97, 119] then .kwRaw
  else if w == [117, 54, 52] then .kwU64
  else if w == [77, 65, 88] then .kwMax
  else if w == [80, 104, 97, 110, 116, 111, 109, 68, 97, 116, 97] then .kwPhantomData
  else if w == [99, 108, 101, 97, 110, 117, 112] then .kwCleanup
  else .kwOther

def readDigitsN (acc : Nat) (cs : List Nat) : Nat × List Nat :=
  match cs with
  | [] => (acc, [])
  | c :: rest => if isDigitN c then readDigitsN (acc * 10 + (c - 48)) rest else (acc, c :: rest)

def skipWordN (xs : List Nat) : List Nat :=
  match xs with
  | [] => []
  | c :: rest => if isWordN c then skipWordN rest else c :: rest

def skipSuffixN (cs : List Nat) : List Nat :=
  match cs with
  | u :: c2 :: rest =>
      if u == 95 && isAlphaN c2 then skipWordN (c2 :: rest) else cs
  | _ => cs

def readWordNAux (cs : List Nat) (acc : List Nat) : List Nat × List Nat :=
  match cs with
  | [] => (List.reverse acc, [])
  | c :: rest => if isWordN c then readWordNAux rest (c :: acc) else (List.reverse acc, c :: rest)

def parseBBWordN (w : List Nat) : Option Nat :=
  match w with
  | c1 :: c2 :: more =>
      if c1 == 98 && c2 == 98 then
        if more.isEmpty then none
        else
          let (n, rem) := readDigitsN 0 more
          if rem.isEmpty then some n else none
      else none
  | _ => none

def skipStringN (cs : List Nat) : List Nat :=
  match cs with
  | [] => []
  | c :: rest =>
      if c == 34 then rest
      else if c == 92 then
        match rest with
        | [] => []
        | _ :: rest2 => skipStringN rest2
      else skipStringN rest

def lexAuxN (fuel : Nat) (cs : List Nat) (acc : List Tok) : List Tok :=
  match fuel with
  | 0 => List.reverse (Tok.tBad :: acc)
  | k + 1 =>
      match cs with
      | [] => List.reverse acc
      | c :: rest =>
          if isSpaceN c then lexAuxN k rest acc
          else if c == 45 then
            match rest with
            | r :: rest2 => if r == 62 then lexAuxN k rest2 (.tArrow :: acc) else lexAuxN k rest (.tBad :: acc)
            | [] => List.reverse (.tBad :: acc)
          else if c == 34 then
            lexAuxN k (skipStringN rest) (.tStr :: acc)
          else if c == 39 then
            match rest with
            | r1 :: _ =>
                if isAlphaN r1 then
                  let (_, afterW) := readWordNAux rest []
                  lexAuxN k afterW (.tKw .kwOther :: acc)
                else List.reverse (.tBad :: acc)
            | [] => List.reverse (.tBad :: acc)
          else if c == 95 then
            match rest with
            | d :: _ =>
                if isDigitN d then
                  let (n, afterD) := readDigitsN 0 rest
                  lexAuxN k afterD (.tLoc n :: acc)
                else
                  let (w, afterW) := readWordNAux rest [c]
                  lexAuxN k afterW (.tKw (kwOfCodes w) :: acc)
            | [] => List.reverse (.tBad :: acc)
          else if isDigitN c then
            let (n, afterD) := readDigitsN 0 (c :: rest)
            let afterS := skipSuffixN afterD
            lexAuxN k afterS (.tNum n :: acc)
          else if isAlphaN c then
            let (w, afterW) := readWordNAux rest [c]
            match parseBBWordN w with
            | some bn => lexAuxN k afterW (.tBB bn :: acc)
            | none => lexAuxN k afterW (.tKw (kwOfCodes w) :: acc)
          else if c == 40 then lexAuxN k rest (.tLP :: acc)
          else if c == 41 then lexAuxN k rest (.tRP :: acc)
          else if c == 91 then lexAuxN k rest (.tLB :: acc)
          else if c == 93 then lexAuxN k rest (.tRB :: acc)
          else if c == 123 then lexAuxN k rest (.tLC :: acc)
          else if c == 125 then lexAuxN k rest (.tRC :: acc)
          else if c == 44 then lexAuxN k rest (.tComma :: acc)
          else if c == 59 then lexAuxN k rest (.tSemi :: acc)
          else if c == 46 then lexAuxN k rest (.tDot :: acc)
          else if c == 42 then lexAuxN k rest (.tStar :: acc)
          else if c == 38 then lexAuxN k rest (.tAmp :: acc)
          else if c == 33 then lexAuxN k rest (.tBang :: acc)
          else if c == 61 then lexAuxN k rest (.tEqS :: acc)
          else if c == 58 then lexAuxN k rest (.tColon :: acc)
          else if c == 60 then lexAuxN k rest (.tLtS :: acc)
          else if c == 62 then lexAuxN k rest (.tGtS :: acc)
          else List.reverse (.tBad :: acc)

def lexLineN (s : List Nat) : List Tok := lexAuxN (s.length + 16) s []

def dropUntilN (code : Nat) (cs : List Nat) : List Nat :=
  match cs with
  | [] => []
  | c :: rest => if c == code then c :: rest else dropUntilN code rest

def takeUntilN (code : Nat) (cs : List Nat) : List Nat :=
  match cs with
  | [] => []
  | c :: rest => if c == code then [] else c :: takeUntilN code rest

def scanParamNumsN (fuel : Nat) (cs : List Nat) : List Nat :=
  match fuel with
  | 0 => []
  | k + 1 =>
      match cs with
      | [] => []
      | c :: rest =>
          if c == 95 then
            match rest with
            | d :: _ =>
                if isDigitN d then
                  let (n, afterD) := readDigitsN 0 rest
                  match trimLeftN afterD with
                  | col :: afterCol => if col == 58 then n :: scanParamNumsN k afterCol else scanParamNumsN k afterD
                  | [] => []
                else scanParamNumsN k rest
            | [] => []
          else scanParamNumsN k rest

def extractParamsN (s : List Nat) : List Nat :=
  match dropUntilN 40 s with
  | [] => []
  | _ :: inside => scanParamNumsN (inside.length + 1) (takeUntilN 41 inside)

def stepLineN (st : FoldState) (line : List Nat) : Option FoldState :=
  let s := trimN line
  if !st.started then
    if startsWithCodes [102, 110, 32] s then
      some { st with started := true, params := extractParamsN s }
    else some st
  else if isSkipN s then some st
  else if startsWithCodes [115, 99, 111, 112, 101, 32] s then
    if endsBraceN s then some { st with scopeDepth := st.scopeDepth + 1 } else none
  else if isSingleN s 125 && st.scopeDepth != 0 then
    some { st with scopeDepth := st.scopeDepth - 1 }
  else if isSingleN s 123 then some st
  else if isSingleN s 125 then closeCurBlock st
  else if st.fnDone then none
  else
    match parseBodyLine (lexLineN s) with
    | some item => applyItem st item
    | none => none

def parseLinesS (lines : List (List Nat)) (st : FoldState) : Option FoldState :=
  match lines with
  | [] => some st
  | l :: rest =>
      match stepLineN st l with
      | some st' => parseLinesS rest st'
      | none => none

def initFoldN : FoldState :=
  { scopeDepth := 0, blocksRev := [], cur := none, params := [], started := false, fnDone := false }

def parseMirStoreLines (fid : Nat) (lines : List (List Nat)) : Option Func :=
  match parseLinesS lines initFoldN with
  | some st =>
      match st.cur with
      | some _ => none
      | none =>
          if st.scopeDepth == 0 then
            let blocks := List.reverse st.blocksRev
            let entry := match blocks with | b :: _ => b.label | [] => 0
            some (Func.mk fid st.params entry blocks)
          else none
  | none => none

theorem parseLinesS_nil (st : FoldState) : parseLinesS [] st = some st := by
  rw [parseLinesS]

theorem parseLinesS_cons (l : List Nat) (rest : List (List Nat)) (st : FoldState) :
    parseLinesS (l :: rest) st =
      (match stepLineN st l with
       | some st' => parseLinesS rest st'
       | none => none) := by
  rw [parseLinesS]

theorem parseLinesS_append (l1 l2 : List (List Nat)) (st : FoldState) :
    parseLinesS (l1 ++ l2) st =
      (match parseLinesS l1 st with
       | some st' => parseLinesS l2 st'
       | none => none) := by
  induction l1 generalizing st with
  | nil =>
      rw [List.nil_append, parseLinesS_nil]
  | cons l rest ih =>
      rw [List.cons_append, parseLinesS_cons, parseLinesS_cons]
      cases hs : stepLineN st l with
      | none => simp only [hs]
      | some st' =>
          simp only [hs]
          exact ih st'

theorem parseLinesS_append_eq {a b : List (List Nat)} {st0 st1 st2 : FoldState}
    (h1 : parseLinesS a st0 = some st1) (h2 : parseLinesS b st1 = some st2) :
    parseLinesS (a ++ b) st0 = some st2 := by
  rw [parseLinesS_append, h1]
  exact h2


end MirStore
