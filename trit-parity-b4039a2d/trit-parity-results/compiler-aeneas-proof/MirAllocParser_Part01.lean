import MirAllocSemantics

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 20000000
set_option maxRecDepth 32768

namespace MirAlloc
inductive Kw where
  | kwCopy | kwMove | kwConst | kwLe | kwLt | kwGt | kwEq
  | kwAdd | kwAddWithOverflow | kwAddUnchecked | kwMulWithOverflow | kwSub | kwRem | kwDiv | kwShl
  | kwBitOr | kwBitAnd | kwOffset | kwNotOp | kwFrom | kwAs | kwSome
  | kwTransmute | kwPtrToPtr | kwIntToInt | kwDiscriminant | kwSwitchInt | kwOtherwise
  | kwGoto | kwReturn | kwUnreachable | kwAssume | kwAssert | kwSuccess | kwUnwind
  | kwContinue | kwResume | kwDrop | kwTrue | kwFalse | kwMut | kwRaw | kwU64 | kwMax
  | kwPhantomData | kwCleanup | kwOk | kwErr | kwBreak | kwNone | kwNonNull | kwOption | kwTerminate
  | kwReplaceUnknowns | kwRustAlloc | kwNoAllocShim | kwGrowOne | kwHandleError | kwColdPath | kwAllocError
  | kwOther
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

def variantTagOfKw (k : Kw) : Option Nat :=
  match k with
  | .kwSome => some 1
  | .kwNone => some 0
  | .kwOk => some 0
  | .kwErr => some 1
  | .kwBreak => some 1
  | _ => none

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
              | .tKw .kwAs :: .tKw vk :: rTail =>
                  match variantTagOfKw vk with
                  | some vt => some (⟨p.slot, p.steps ++ [.variant vt]⟩, rTail)
                  | none => none
              | _ => none
            let (pFin, rFin) := match p' with | some pr => pr | none => (p, r1)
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
  | .kwTransmute => some .transmutePtr
  | .kwPtrToPtr => some .ptrToPtr
  | .kwIntToInt => some .intToInt
  | _ => none

def castTypePtrLike (ts : List Tok) : Bool :=
  match ts with
  | [] => false
  | .tLP :: _ => false
  | t :: rest =>
      if t == .tStar || t == .tKw .kwNonNull then true else castTypePtrLike rest

def findCastLP (da : Nat) (toks : List Tok) : List Tok :=
  match toks with
  | [] => []
  | t :: rest =>
      match t with
      | .tLP => if da == 0 then t :: rest else findCastLP da rest
      | .tLtS => findCastLP (da + 1) rest
      | .tGtS => findCastLP (da - 1) rest
      | _ => findCastLP da rest

def typeTokensBeforeCastLP (da : Nat) (toks : List Tok) : List Tok :=
  match toks with
  | [] => []
  | t :: rest =>
      match t with
      | .tLP => if da == 0 then [] else t :: typeTokensBeforeCastLP da rest
      | .tLtS => t :: typeTokensBeforeCastLP (da + 1) rest
      | .tGtS => t :: typeTokensBeforeCastLP (da - 1) rest
      | _ => t :: typeTokensBeforeCastLP da rest

def skipToFrom (toks : List Tok) : List Tok :=
  match toks with
  | [] => []
  | t :: rest => match t with | .tKw .kwFrom => t :: rest | _ => skipToFrom rest

def findKwLP (kw : Kw) (da : Nat) (prevIsKw : Bool) (toks : List Tok) : Option (List Tok) :=
  match toks with
  | [] => none
  | t :: rest =>
      match t with
      | .tLtS => findKwLP kw (da + 1) false rest
      | .tGtS => findKwLP kw (da - 1) false rest
      | .tLP => if da == 0 then (if prevIsKw then some (t :: rest) else none) else findKwLP kw da false rest
      | _ => findKwLP kw da (t == .tKw kw) rest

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

def hasKwBeforeLC (kw : Kw) (ts : List Tok) : Bool :=
  match ts with
  | [] => false
  | t :: rest =>
      if t = .tLC then false
      else if t = .tKw kw then true
      else hasKwBeforeLC kw rest

def bopKOfKw (k : Kw) : Option BOp :=
  match k with
  | .kwLe => some .le
  | .kwLt => some .lt
  | .kwGt => some .gt
  | .kwEq => some .eq
  | .kwAdd => some .add
  | .kwAddWithOverflow => some .addWithOverflow
  | .kwAddUnchecked => some .addUnchecked
  | .kwMulWithOverflow => some .mulWithOverflow
  | .kwSub => some .sub
  | .kwRem => some .rem
  | .kwDiv => some .div
  | .kwShl => some .shl
  | .kwBitOr => some .bitOr
  | .kwBitAnd => some .bitAnd
  | .kwOffset => some .offset
  | _ => none

def noLpLc (ts : List Tok) : Bool :=
  match ts with
  | [] => true
  | t :: rest => (!(t == .tLP || t == .tLC)) && noLpLc rest

def ALIGN8_FULL : List Tok := [(.tKw .kwConst), (.tKw .kwOther), .tColon, .tColon, (.tKw .kwOther), .tColon, .tColon, (.tKw .kwOther), .tLC, .tLC, (.tKw .kwOther), .tColon, (.tKw .kwOther), .tColon, .tColon, (.tKw .kwOther), .tColon, .tColon, (.tKw .kwOther), .tColon, .tColon, (.tKw .kwOther), .tRC, .tRC]

def ZRV_FULL : List Tok := [(.tKw .kwConst), (.tKw .kwOther), .tColon, .tColon, (.tKw .kwOther), .tColon, .tColon, (.tKw .kwOther), .tLC, .tLC, (.tKw .kwOther), .tColon, (.tKw .kwNonNull), .tColon, .tColon, .tLtS, (.tKw .kwOther), .tGtS, .tLC, .tLC, (.tKw .kwOther), .tColon, .tLC, (.tNum 0), (.tKw .kwOther), (.tKw .kwAs), .tStar, (.tKw .kwConst), (.tKw .kwOther), .tRC, (.tKw .kwOther), .tBang, (.tKw .kwOther), .tRC, .tRC, .tComma, (.tKw .kwOther), .tColon, (.tKw .kwOther), .tColon, .tColon, (.tKw .kwOther), .tColon, .tColon, (.tKw .kwOther), .tColon, .tColon, (.tKw .kwOther), .tLP, (.tNum 0), (.tKw .kwOther), (.tNum 0), .tDot, .tDot, .tEqS, (.tNum 9223372036854775807), .tRP, .tComma, (.tKw .kwOther), .tColon, (.tKw .kwOther), .tColon, .tColon, (.tKw .kwOther), .tColon, .tColon, (.tKw .kwOther), .tRC, .tRC]

def ZTR_FULL : List Tok := [(.tKw .kwConst), (.tKw .kwOther), .tLC, .tLC, (.tKw .kwOther), .tColon, (.tKw .kwOther), .tRC, .tRC]

def ZERO_RVINNER_RV : RV := .prod3 (.ptrConst DANGLING_U64_PTR) (.constN 0) .constUnit

def ZERO_TRYRES_RV : RV := .prod1 (.en0 0)

def startsWithToks (pre ts : List Tok) : Bool :=
  match pre with
  | [] => true
  | p :: prest =>
      match ts with
      | [] => false
      | c :: csrest => (p == c) && startsWithToks prest csrest

def trySpecialConst (toks : List Tok) : Option (RV × List Tok) :=
  if startsWithToks ALIGN8_FULL toks then some (.constAlign8, toks.drop ALIGN8_FULL.length)
  else if startsWithToks ZRV_FULL toks then some (ZERO_RVINNER_RV, toks.drop ZRV_FULL.length)
  else if startsWithToks ZTR_FULL toks then some (ZERO_TRYRES_RV, toks.drop ZTR_FULL.length)
  else none

def findKwNoneRest (toks : List Tok) : Option (List Tok) :=
  match toks with
  | [] => none
  | t :: rest =>
      if t = .tKw .kwNone then some rest
      else if t == .tLP || t == .tSemi || t == .tLC || t == .tEqS then none
      else findKwNoneRest rest

def fieldsToRVal (fs : List RV) : Option RV :=
  match fs with
  | [a] => some (.prod1 a)
  | [a, b] => some (.prod2 a b)
  | [a, b, c] => some (.prod3 a b c)
  | _ => none

mutual
def parseRValList (fuel : Nat) (toks : List Tok) : Option (List RV × List Tok) :=
  match fuel with
  | 0 => none
  | k + 1 =>
      match toks with
      | .tRP :: rest => some ([], rest)
      | _ =>
          match parseRVal k toks with
          | some (e, r1) =>
              match r1 with
              | .tRP :: rest => some ([e], rest)
              | .tComma :: rest2 =>
                  match parseRValList k rest2 with
                  | some (es, rest3) => some (e :: es, rest3)
                  | none => none
              | _ => none
          | none => none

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

def parseCtorFromSpecs (fuel : Nat) (specs : List (Kw × Nat)) (toks : List Tok) : Option (RV × List Tok) :=
  match fuel with
  | 0 => none
  | k + 1 =>
      match specs with
      | [] =>
          match findKwNoneRest toks with
          | some r => some (.constOptNone, r)
          | none => none
      | (kw, tag) :: restSpecs =>
          match findKwLP kw 0 false toks with
          | some (.tLP :: r1) =>
              match parseRVal k r1 with
              | some (e, r2) =>
                  match r2 with
                  | .tRP :: r3 =>
                      if tag = 100 then some (.optSome e, r3)
                      else some (.en1 tag e, r3)
                  | _ => none
              | none => none
          | _ => parseCtorFromSpecs k restSpecs toks

def parseRVal (fuel : Nat) (toks : List Tok) : Option (RV × List Tok) :=
  match fuel with
  | 0 => none
  | k + 1 =>
      match trySpecialConst toks with
      | some sc => some sc
      | none =>
          match toks with
          | .tKw .kwCopy :: rest | .tKw .kwMove :: rest =>
              match parsePlaceGen k 0 rest with
              | some (p, r1) =>
                  let r2 := skipOptionalColonType [.tRP, .tComma, .tSemi] r1
                  match r2 with
                  | .tKw .kwAs :: ra =>
                      let ctp := typeTokensBeforeCastLP 0 ra
                      match findCastLP 0 ra with
                      | .tLP :: .tKw ckw :: .tRP :: r3 =>
                          match castKOfKw ckw with
                          | some ck =>
                              if ckw == .kwTransmute then
                                if castTypePtrLike ctp then some (.cast .transmutePtr (.readP p), r3)
                                else some (.cast .transmuteInt (.readP p), r3)
                              else some (.cast ck (.readP p), r3)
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
              | .tKw .kwOther :: _ =>
                  let rest := skipType [.tComma, .tRC, .tSemi, .tRP] rConst
                  let skipped := rConst.take (rConst.length - rest.length)
                  if !skipped.isEmpty && noLpLc skipped then some (.constUnit, rest) else none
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
                | .tKw .kwRaw :: .tKw .kwConst :: r2 => r2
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
          | .tKw kb :: _ =>
              match bopKOfKw kb with
              | some bop =>
                  match toks with
                  | _ :: .tLP :: r1 =>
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
                            if hasKwBeforeLC .kwAllocError toks then
                              match fs with
                              | [fa, fb] => some (.en2 1 fa fb, rOut)
                              | _ => none
                            else
                              match fieldsToRVal fs with
                              | some rv => some (rv, rOut)
                              | none => none
                        | none => none
                    | _ => none
                  else
                    parseCtorFromSpecs k [(.kwSome, 100), (.kwOk, 0), (.kwErr, 1), (.kwBreak, 1)] toks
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
  | .tKw .kwTerminate :: .tLP :: .tKw .kwCleanup :: .tRP :: r => some (.uTerminate, r)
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

def calleeCallKind (calleeToks : List Tok) : Option CallKindA :=
  if elemTok (.tKw .kwReplaceUnknowns) calleeToks then some (.ctFuncA FID_REPL)
  else if elemTok (.tKw .kwRustAlloc) calleeToks then some .ctRustAlloc
  else if elemTok (.tKw .kwNoAllocShim) calleeToks then some .ctNoAllocShim
  else if elemTok (.tKw .kwGrowOne) calleeToks then some .ctGrowOne
  else if elemTok (.tKw .kwHandleError) calleeToks then some .ctHandleError
  else if elemTok (.tKw .kwColdPath) calleeToks then some .ctColdPath
  else none

def dropKindOfPlaceToks (placeToks : List Tok) : DropKind :=
  if elemTok (.tKw .kwOption) placeToks then .dkOptVec else .dkVec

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
          let placeToks := (toks.drop 2).take ((toks.drop 2).length - r1.length)
          let dk := dropKindOfPlaceToks placeToks
          match r1 with
          | [.tRP, .tSemi] => some (.liStmt (.dropS dk p))
          | .tRP :: .tArrow :: .tLB :: .tKw .kwReturn :: .tColon :: .tBB target :: .tComma :: .tKw .kwUnwind :: rU =>
              match parseUnwind rU with
              | some (uw, rFin) =>
                  match rFin with
                  | [.tRB, .tSemi] => some (.liTerm (.dropT dk p target uw))
                  | _ => none
              | none => none
          | _ => none
      | none => none
  | .tLoc dest :: .tEqS :: rRhs =>
      let lpToks := findCastLP 0 rRhs
      let calleeToks := typeTokensBeforeCastLP 0 rRhs
      match calleeCallKind calleeToks, lpToks with
      | some ck, .tLP :: argsToks =>
          match parseRValList (toks.length + 1) argsToks with
          | some (args, ra) =>
              match ra with
              | .tArrow :: .tLB :: .tKw .kwReturn :: .tColon :: .tBB targetLbl :: .tComma :: .tKw .kwUnwind :: rU =>
                  (match parseUnwind rU with
                   | some (uw, [.tRB, .tSemi]) =>
                       some (.liTerm (.callA ck args dest (some targetLbl) uw))
                   | _ => none)
              | .tArrow :: .tKw .kwUnwind :: rU =>
                  (match parseUnwind rU with
                   | some (uw, [.tSemi]) =>
                       some (.liTerm (.callA ck args dest none uw))
                   | _ => none)
              | _ => none
          | none => none
      | _, _ =>
          match parsePlaceWrap toks with
          | some (p, .tEqS :: rValToks) =>
              match parseRVal (toks.length + 1) rValToks with
              | some (rv, [.tSemi]) => some (.liStmt (.assignP p rv))
              | _ => none
          | _ => none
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

end MirAlloc
