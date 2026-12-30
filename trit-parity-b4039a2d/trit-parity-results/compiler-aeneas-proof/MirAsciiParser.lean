import MirTokenParser

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 4000000
set_option maxRecDepth 16384

namespace MirFull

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
  else if w == [69, 113] then .kwEq
  else if w == [65, 100, 100] then .kwAdd
  else if w == [65, 100, 100, 87, 105, 116, 104, 79, 118, 101, 114, 102, 108, 111, 119] then .kwAddWithOverflow
  else if w == [65, 100, 100, 85, 110, 99, 104, 101, 99, 107, 101, 100] then .kwAddUnchecked
  else if w == [79, 102, 102, 115, 101, 116] then .kwOffset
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
  else if w == [99, 116, 112, 111, 112] then .kwCtpop
  else if w == [112, 116, 114, 95, 111, 102, 102, 115, 101, 116, 95, 102, 114, 111, 109, 95, 117, 110, 115, 105, 103, 110, 101, 100] then .kwPtrOffset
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

def parseLinesC (lines : List (List Nat)) (st : FoldState) : Option FoldState :=
  match lines with
  | [] => some st
  | l :: rest =>
      match stepLineN st l with
      | some st' => parseLinesC rest st'
      | none => none

def initFoldN : FoldState :=
  { scopeDepth := 0, blocksRev := [], cur := none, params := [], started := false, fnDone := false }

def parseMirLinesC (fid : Nat) (lines : List (List Nat)) : Option MFunc :=
  match parseLinesC lines initFoldN with
  | some st =>
      match st.cur with
      | some _ => none
      | none =>
          if st.scopeDepth == 0 then
            let blocks := List.reverse st.blocksRev
            let entry := match blocks with | b :: _ => b.label | [] => 0
            some (MFunc.mk fid st.params entry blocks)
          else none
  | none => none

theorem parseLinesC_nil (st : FoldState) : parseLinesC [] st = some st := by
  rw [parseLinesC]

theorem parseLinesC_cons (l : List Nat) (rest : List (List Nat)) (st : FoldState) :
    parseLinesC (l :: rest) st =
      (match stepLineN st l with
       | some st' => parseLinesC rest st'
       | none => none) := by
  rw [parseLinesC]

theorem parseLinesC_append (l1 l2 : List (List Nat)) (st : FoldState) :
    parseLinesC (l1 ++ l2) st =
      (match parseLinesC l1 st with
       | some st' => parseLinesC l2 st'
       | none => none) := by
  induction l1 generalizing st with
  | nil =>
      rw [List.nil_append, parseLinesC_nil]
  | cons l rest ih =>
      rw [List.cons_append, parseLinesC_cons, parseLinesC_cons]
      cases hs : stepLineN st l with
      | none => simp only [hs]
      | some st' =>
          simp only [hs]
          exact ih st'

theorem parseLinesC_append_eq {a b : List (List Nat)} {st0 st1 st2 : FoldState}
    (h1 : parseLinesC a st0 = some st1) (h2 : parseLinesC b st1 = some st2) :
    parseLinesC (a ++ b) st0 = some st2 := by
  rw [parseLinesC_append, h1]
  exact h2

end MirFull
