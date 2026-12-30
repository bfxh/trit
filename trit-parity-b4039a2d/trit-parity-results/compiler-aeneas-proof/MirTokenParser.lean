import MirFullSemantics
set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 4000000
set_option maxRecDepth 8192

namespace MirFull

inductive Kw where
  | kwCopy | kwMove | kwConst | kwLe | kwLt | kwEq | kwAdd | kwAddWithOverflow | kwAddUnchecked
  | kwOffset | kwFrom | kwAs | kwSome | kwTransmute | kwPtrToPtr | kwIntToInt | kwDiscriminant
  | kwSwitchInt | kwOtherwise | kwGoto | kwReturn | kwUnreachable | kwAssume | kwAssert
  | kwSuccess | kwUnwind | kwContinue | kwResume | kwDrop | kwTrue | kwFalse
  | kwCtpop | kwPtrOffset | kwCleanup | kwOther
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
  | liStmt (s : MStmt)
  | liTerm (t : MTerm)
  deriving Repr, DecidableEq

structure CurBlock where
  label : Nat
  cleanup : Bool
  stmtsRev : List MStmt
  term : Option MTerm
  deriving Repr, DecidableEq

structure FoldState where
  scopeDepth : Nat
  blocksRev : List MBlock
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

def bopKOfKw (k : Kw) : Option BOpK :=
  match k with
  | .kwLe => some .le
  | .kwLt => some .lt
  | .kwEq => some .eq
  | .kwAdd => some .add
  | .kwAddWithOverflow => some .addWithOverflow
  | .kwAddUnchecked => some .addUnchecked
  | .kwOffset => some .offset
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

def findSomeLP (prevIsSome : Bool) (toks : List Tok) : Option (List Tok) :=
  match toks with
  | [] => none
  | t :: rest =>
      match t with
      | .tLP => if prevIsSome then some (t :: rest) else none
      | _ =>
          let nxt := match t with | .tKw .kwSome => true | _ => false
          findSomeLP nxt rest

/-- Explicit fuel recursion on subexpression parsing. -/
def parseRVal (fuel : Nat) (toks : List Tok) : Option (RVal × List Tok) :=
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
      | .tKw .kwConst :: .tNum n :: rest => some (.constN n, rest)
      | .tKw .kwConst :: .tKw .kwTrue :: rest => some (.constB true, rest)
      | .tKw .kwConst :: .tKw .kwFalse :: rest => some (.constB false, rest)
      | .tKw .kwDiscriminant :: .tLP :: rest =>
          match parsePlaceGen k 0 rest with
          | some (p, r1) =>
              match skipOptionalColonType [.tRP] r1 with
              | .tRP :: r2 => some (.disc p, r2)
              | _ => none
          | none => none
      | .tBang :: rest =>
          match parseRVal k rest with
          | some (e, r) => some (.notB e, r)
          | none => none
      | .tAmp :: rest =>
          match parsePlaceGen k 0 rest with
          | some (p, r1) => some (.addrP p, skipOptionalColonType [.tRP, .tComma, .tSemi] r1)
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
              match findSomeLP false toks with
              | some (.tLP :: r1) =>
                  match parseRVal k r1 with
                  | some (e, r2) =>
                      match r2 with
                      | .tRP :: r3 => some (.optSome e, r3)
                      | _ => none
                  | none => none
              | _ => none
      | _ => none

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

def parseCallArgsAux (fuel : Nat) (argsRev : List RVal) (toks : List Tok) : Option (List RVal × List Tok) :=
  match fuel with
  | 0 => none
  | k + 1 =>
      match toks with
      | .tRP :: _ => some (List.reverse argsRev, toks)
      | _ =>
          match parseRVal (toks.length + 1) toks with
          | some (a, r1) =>
              match r1 with
              | .tComma :: r2 => parseCallArgsAux k (a :: argsRev) r2
              | _ => some (List.reverse (a :: argsRev), r1)
          | none => none

def findCallLP (da : Nat) (pathRev : List Tok) (toks : List Tok) : Option (List Tok × List Tok) :=
  match toks with
  | [] => none
  | t :: rest =>
      match t with
      | .tLP => if da == 0 then some (List.reverse pathRev, t :: rest) else findCallLP da (t :: pathRev) rest
      | .tLtS => findCallLP (da + 1) (t :: pathRev) rest
      | .tGtS => findCallLP (da - 1) (t :: pathRev) rest
      | _ => findCallLP da (t :: pathRev) rest

def parseCallTerm (dst : Nat) (rest : List Tok) : Option LineItem :=
  match findCallLP 0 [] rest with
  | some (pathToks, .tLP :: rArgs) =>
      let ckOpt :=
        if elemTok (.tKw .kwCtpop) pathToks then some CallKind.ctCtpop
        else if elemTok (.tKw .kwPtrOffset) pathToks then some CallKind.ctPtrOffset
        else none
      match ckOpt with
      | none => none
      | some ck =>
          match parseCallArgsAux (rArgs.length + 1) [] rArgs with
          | some (args, rAfterArgs) =>
              match rAfterArgs with
              | .tRP :: .tArrow :: .tLB :: .tKw .kwReturn :: .tColon :: .tBB target :: .tComma :: .tKw .kwUnwind :: rU =>
                  match parseUnwind rU with
                  | some (uw, rFin) =>
                      match rFin with
                      | [.tRB, .tSemi] => some (.liTerm (.call ck args dst target uw))
                      | _ => none
                  | none => none
              | _ => none
          | none => none
  | _ => none

/-- Parses one non-skipped, non-brace body line with strict full-token consumption. -/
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
          | .tRP :: .tArrow :: .tLB :: .tKw .kwReturn :: .tColon :: .tBB target :: .tComma :: .tKw .kwUnwind :: rU =>
              match parseUnwind rU with
              | some (uw, rFin) =>
                  match rFin with
                  | [.tRB, .tSemi] => some (.liTerm (.dropT p target uw))
                  | _ => none
              | none => none
          | _ => none
      | none => none
  | .tLoc dst :: .tEqS :: rest =>
      match parseRVal (toks.length + 1) rest with
      | some (rv, rFin) =>
          match rFin with
          | [.tSemi] => some (.liStmt (.assign dst rv))
          | _ => parseCallTerm dst rest
      | none => parseCallTerm dst rest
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
          some { st with blocksRev := MBlock.mk cb.label cb.cleanup cb.stmtsRev.reverse tm :: st.blocksRev, cur := none }
      | none => none
  | none => some { st with fnDone := true }


end MirFull
