import MirAllocSemantics
import MirAllocParser_Part01

set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option linter.unusedTactic false
set_option linter.unnecessarySeqFocus false
set_option maxHeartbeats 20000000
set_option maxRecDepth 32768

namespace MirAlloc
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
  else if w == [77, 117, 108, 87, 105, 116, 104, 79, 118, 101, 114, 102, 108, 111, 119] then .kwMulWithOverflow
  else if w == [79, 107] then .kwOk
  else if w == [69, 114, 114] then .kwErr
  else if w == [66, 114, 101, 97, 107] then .kwBreak
  else if w == [78, 111, 110, 101] then .kwNone
  else if w == [78, 111, 110, 78, 117, 108, 108] then .kwNonNull
  else if w == [79, 112, 116, 105, 111, 110] then .kwOption
  else if w == [116, 101, 114, 109, 105, 110, 97, 116, 101] then .kwTerminate
  else if w == [114, 101, 112, 108, 97, 99, 101, 95, 117, 110, 107, 110, 111, 119, 110, 115] then .kwReplaceUnknowns
  else if w == [95, 95, 114, 117, 115, 116, 95, 97, 108, 108, 111, 99] then .kwRustAlloc
  else if w == [95, 95, 114, 117, 115, 116, 95, 110, 111, 95, 97, 108, 108, 111, 99, 95, 115, 104, 105, 109, 95, 105, 115, 95, 117, 110, 115, 116, 97, 98, 108, 101, 95, 118, 50] then .kwNoAllocShim
  else if w == [103, 114, 111, 119, 95, 111, 110, 101] then .kwGrowOne
  else if w == [104, 97, 110, 100, 108, 101, 95, 101, 114, 114, 111, 114] then .kwHandleError
  else if w == [99, 111, 108, 100, 95, 112, 97, 116, 104] then .kwColdPath
  else if w == [65, 108, 108, 111, 99, 69, 114, 114, 111, 114] then .kwAllocError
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

def parseLinesA (lines : List (List Nat)) (st : FoldState) : Option FoldState :=
  match lines with
  | [] => some st
  | l :: rest =>
      match stepLineN st l with
      | some st' => parseLinesA rest st'
      | none => none

def initFoldA : FoldState :=
  { scopeDepth := 0, blocksRev := [], cur := none, params := [], started := false, fnDone := false }

def parseMirAllocLines (fid : Nat) (lines : List (List Nat)) : Option Func :=
  match parseLinesA lines initFoldA with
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

theorem parseLinesA_nil (st : FoldState) : parseLinesA [] st = some st := by
  rw [parseLinesA]

theorem parseLinesA_cons (l : List Nat) (rest : List (List Nat)) (st : FoldState) :
    parseLinesA (l :: rest) st =
      (match stepLineN st l with
       | some st' => parseLinesA rest st'
       | none => none) := by
  rw [parseLinesA]

theorem parseLinesA_append (l1 l2 : List (List Nat)) (st : FoldState) :
    parseLinesA (l1 ++ l2) st =
      (match parseLinesA l1 st with
       | some st' => parseLinesA l2 st'
       | none => none) := by
  induction l1 generalizing st with
  | nil =>
      rw [List.nil_append, parseLinesA_nil]
  | cons l rest ih =>
      rw [List.cons_append, parseLinesA_cons, parseLinesA_cons]
      cases hs : stepLineN st l with
      | none => simp only [hs]
      | some st' =>
          simp only [hs]
          exact ih st'

theorem parseLinesA_append_eq {a b : List (List Nat)} {st0 st1 st2 : FoldState}
    (h1 : parseLinesA a st0 = some st1) (h2 : parseLinesA b st1 = some st2) :
    parseLinesA (a ++ b) st0 = some st2 := by
  rw [parseLinesA_append, h1]
  exact h2

def lineCodesOfStr (s : String) : List Nat := s.toList.map Char.toNat

def splitCodesNL (cs : List Nat) : List (List Nat) :=
  match cs with
  | [] => [[]]
  | c :: rest =>
      if c == 10 then [] :: splitCodesNL rest
      else
        match splitCodesNL rest with
        | [] => [[c]]
        | l :: ls => (c :: l) :: ls

def flattenWithNl (lss : List (List Nat)) : List Nat :=
  match lss with
  | [] => []
  | l :: rest => l ++ (10 :: flattenWithNl rest)

def joinLinesWithNl (ls : List String) : String :=
  match ls with
  | [] => ""
  | s :: rest => s ++ ("\n" ++ joinLinesWithNl rest)

def parseMirAllocWholeString (fid : Nat) (raw : String) : Option Func :=
  parseMirAllocLines fid (splitCodesNL (lineCodesOfStr raw))

theorem empty_codes_eq : ("" : String).toList.map Char.toNat = [] := by decide

theorem splitCodesNL_nl_cons (ys : List Nat) :
    splitCodesNL (10 :: ys) = [] :: splitCodesNL ys := by
  simp [splitCodesNL]

theorem splitCodesNL_append_nl (xs ys : List Nat) (hx : (10 : Nat) ∉ xs) :
    splitCodesNL (xs ++ (10 :: ys)) = xs :: splitCodesNL ys := by
  induction xs with
  | nil =>
      simp only [List.nil_append]
      exact splitCodesNL_nl_cons ys
  | cons a xs' ih =>
      have hx' : (10 : Nat) ≠ a ∧ (10 : Nat) ∉ xs' := by simpa [List.mem_cons] using hx
      have ha10 : (a : Nat) ≠ 10 := by
        intro hcon
        exact hx'.1 hcon.symm
      have hab : (a == 10) = false := by simp [ha10]
      simp [List.cons_append, splitCodesNL, hab, ih hx'.2]

theorem splitCodesNL_flattenWithNl (lss : List (List Nat))
    (hno : ∀ l, l ∈ lss → (10 : Nat) ∉ l) :
    splitCodesNL (flattenWithNl lss) = lss ++ [[]] := by
  induction lss with
  | nil => rfl
  | cons l rest ih =>
      have hl : (10 : Nat) ∉ l := hno l (by simp)
      have hrest : ∀ x, x ∈ rest → (10 : Nat) ∉ x := by
        intro x hxm
        exact hno x (List.mem_cons_of_mem l hxm)
      simp only [flattenWithNl, splitCodesNL_append_nl l (flattenWithNl rest) hl, ih hrest, List.cons_append]

theorem lineCodesOfStr_append (a b : String) :
    lineCodesOfStr (a ++ b) = lineCodesOfStr a ++ lineCodesOfStr b := by
  simp only [lineCodesOfStr, String.toList_append, List.map_append]

theorem lineCodesOfStr_nl : lineCodesOfStr "\n" = [10] := by decide

theorem joinLinesWithNl_toCodes (ls : List String) :
    lineCodesOfStr (joinLinesWithNl ls) = flattenWithNl (ls.map lineCodesOfStr) := by
  induction ls with
  | nil =>
      simp only [joinLinesWithNl, List.map_nil, flattenWithNl, lineCodesOfStr, empty_codes_eq]
  | cons s rest ih =>
      simp only [joinLinesWithNl, lineCodesOfStr_append, lineCodesOfStr_nl, List.cons_append, List.nil_append,
        List.map_cons, flattenWithNl, ih]

theorem parseMirAllocWholeString_join_generic (fid : Nat) (ls : List String)
    (hno : ∀ l, l ∈ ls.map lineCodesOfStr → (10 : Nat) ∉ l) :
    parseMirAllocWholeString fid (joinLinesWithNl ls) =
      parseMirAllocLines fid ((ls.map lineCodesOfStr) ++ [[]]) := by
  simp only [parseMirAllocWholeString, joinLinesWithNl_toCodes, splitCodesNL_flattenWithNl _ hno]

end MirAlloc
