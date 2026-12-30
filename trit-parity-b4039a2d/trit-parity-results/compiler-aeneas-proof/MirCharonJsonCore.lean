set_option linter.unusedVariables false
set_option linter.unusedSimpArgs false
set_option maxHeartbeats 100000000
set_option maxRecDepth 200000

namespace MirAlloc

inductive CJVal where
  | cjNull
  | cjBool (b : Bool)
  | cjNum (n : Nat)
  | cjStr (bs : List Nat)
  | cjArr (xs : List CJVal)
  | cjObj (fs : List (List Nat × CJVal))
  deriving Repr, BEq

def isWsCJ (b : Nat) : Bool :=
  Nat.beq b 32 || Nat.beq b 9 || Nat.beq b 10 || Nat.beq b 13

def isDigCJ (b : Nat) : Bool :=
  Nat.ble 48 b && Nat.ble b 57

def isHexCJ (b : Nat) : Bool :=
  (Nat.ble 48 b && Nat.ble b 57) || (Nat.ble 65 b && Nat.ble b 70) || (Nat.ble 97 b && Nat.ble b 102)

def hexValCJ (b : Nat) : Nat :=
  if Nat.ble 48 b && Nat.ble b 57 then b - 48
  else if Nat.ble 65 b && Nat.ble b 70 then b - 55
  else b - 87

def cjEscapeByte (e : Nat) : Option Nat :=
  match e with
  | 34 => some 34
  | 92 => some 92
  | 47 => some 47
  | 98 => some 8
  | 102 => some 12
  | 110 => some 10
  | 114 => some 13
  | 116 => some 9
  | _ => none

def getByteCJ (buf : List Nat) (i : Nat) : Option Nat :=
  buf[i]?

mutual
  def cjSkipWs (fuel : Nat) (buf : List Nat) (pos : Nat) : Option Nat :=
    match fuel with
    | 0 => none
    | n + 1 =>
        match getByteCJ buf pos with
        | none => none
        | some b =>
            match isWsCJ b with
            | true => cjSkipWs n buf (pos + 1)
            | false => some pos

  def cjHex4At (buf : List Nat) (pos : Nat) : Option (Nat × Nat) :=
    match getByteCJ buf pos, getByteCJ buf (pos + 1), getByteCJ buf (pos + 2), getByteCJ buf (pos + 3) with
    | some a, some b, some c, some d =>
        match isHexCJ a, isHexCJ b, isHexCJ c, isHexCJ d with
        | true, true, true, true =>
            some (4096 * hexValCJ a + 256 * hexValCJ b + 16 * hexValCJ c + hexValCJ d, pos + 4)
        | _, _, _, _ => none
    | _, _, _, _ => none

  def cjStrBodyAt (fuel : Nat) (buf : List Nat) (pos : Nat) (acc : List Nat) : Option (List Nat × Nat) :=
    match fuel with
    | 0 => none
    | n + 1 =>
        match getByteCJ buf pos with
        | none => none
        | some c =>
            match Nat.beq c 34 with
            | true => some (acc.reverse, pos + 1)
            | false =>
                match Nat.beq c 92 with
                | true =>
                    match getByteCJ buf (pos + 1) with
                    | none => none
                    | some e =>
                        match Nat.beq e 117 with
                        | true =>
                            match cjHex4At buf (pos + 2) with
                            | none => none
                            | some (code, nextP) =>
                                if Nat.ble code 127 then cjStrBodyAt n buf nextP (code :: acc) else none
                        | false =>
                            match cjEscapeByte e with
                            | none => none
                            | some dec => cjStrBodyAt n buf (pos + 2) (dec :: acc)
                | false =>
                    match Nat.ble c 31 with
                    | true => none
                    | false => cjStrBodyAt n buf (pos + 1) (c :: acc)

  def cjNumLoopAt (fuel : Nat) (buf : List Nat) (pos : Nat) (acc : Nat) : Option (Nat × Nat) :=
    match fuel with
    | 0 => none
    | n + 1 =>
        match getByteCJ buf pos with
        | none => some (acc, pos)
        | some c =>
            match isDigCJ c with
            | true => cjNumLoopAt n buf (pos + 1) (acc * 10 + (c - 48))
            | false => some (acc, pos)

  def cjArrItemsAt (fuel : Nat) (buf : List Nat) (pos : Nat) (accRev : List CJVal) : Option (List CJVal × Nat) :=
    match fuel with
    | 0 => none
    | n + 1 =>
        match cjSkipWs n buf pos with
        | none => none
        | some p1 =>
            match getByteCJ buf p1 with
            | some 93 =>
                match accRev with
                | [] => some ([], p1 + 1)
                | _ :: _ => none
            | _ =>
                match cjValueAt n buf p1 with
                | none => none
                | some (v, p2) =>
                    match cjSkipWs n buf p2 with
                    | none => none
                    | some p3 =>
                        match getByteCJ buf p3 with
                        | some 44 => cjArrItemsAt n buf (p3 + 1) (v :: accRev)
                        | some 93 => some ((v :: accRev).reverse, p3 + 1)
                        | _ => none

  def cjObjItemsAt (fuel : Nat) (buf : List Nat) (pos : Nat) (accRev : List (List Nat × CJVal)) : Option (List (List Nat × CJVal) × Nat) :=
    match fuel with
    | 0 => none
    | n + 1 =>
        match cjSkipWs n buf pos with
        | none => none
        | some p1 =>
            match getByteCJ buf p1 with
            | some 125 =>
                match accRev with
                | [] => some ([], p1 + 1)
                | _ :: _ => none
            | some 34 =>
                match cjStrBodyAt n buf (p1 + 1) [] with
                | none => none
                | some (kb, p2) =>
                    match cjSkipWs n buf p2 with
                    | none => none
                    | some p2s =>
                        match getByteCJ buf p2s with
                        | some 58 =>
                            match cjValueAt n buf (p2s + 1) with
                            | none => none
                            | some (v, p3) =>
                                match cjSkipWs n buf p3 with
                                | none => none
                                | some p3s =>
                                    match getByteCJ buf p3s with
                                    | some 44 => cjObjItemsAt n buf (p3s + 1) ((kb, v) :: accRev)
                                    | some 125 => some (((kb, v) :: accRev).reverse, p3s + 1)
                                    | _ => none
                        | _ => none
            | _ => none

  def cjValueAt (fuel : Nat) (buf : List Nat) (pos : Nat) : Option (CJVal × Nat) :=
    match fuel with
    | 0 => none
    | n + 1 =>
        match cjSkipWs n buf pos with
        | none => none
        | some p1 =>
            match getByteCJ buf p1 with
            | none => none
            | some c =>
                match c with
                | 123 =>
                    match cjObjItemsAt n buf (p1 + 1) [] with
                    | some (fs, p2) => some (CJVal.cjObj fs, p2)
                    | none => none
                | 91 =>
                    match cjArrItemsAt n buf (p1 + 1) [] with
                    | some (xs, p2) => some (CJVal.cjArr xs, p2)
                    | none => none
                | 34 =>
                    match cjStrBodyAt n buf (p1 + 1) [] with
                    | some (bs, p2) => some (CJVal.cjStr bs, p2)
                    | none => none
                | 116 =>
                    match getByteCJ buf (p1 + 1), getByteCJ buf (p1 + 2), getByteCJ buf (p1 + 3) with
                    | some 114, some 117, some 101 => some (CJVal.cjBool true, p1 + 4)
                    | _, _, _ => none
                | 102 =>
                    match getByteCJ buf (p1 + 1), getByteCJ buf (p1 + 2), getByteCJ buf (p1 + 3), getByteCJ buf (p1 + 4) with
                    | some 97, some 108, some 115, some 101 => some (CJVal.cjBool false, p1 + 5)
                    | _, _, _, _ => none
                | 110 =>
                    match getByteCJ buf (p1 + 1), getByteCJ buf (p1 + 2), getByteCJ buf (p1 + 3) with
                    | some 117, some 108, some 108 => some (CJVal.cjNull, p1 + 4)
                    | _, _, _ => none
                | _ =>
                    match isDigCJ c with
                    | false => none
                    | true =>
                        match getByteCJ buf (p1 + 1) with
                        | some c2 =>
                            match Nat.beq c 48 && isDigCJ c2 with
                            | true => none
                            | false =>
                                match cjNumLoopAt n buf (p1 + 1) (c - 48) with
                                | some (num, p2) => some (CJVal.cjNum num, p2)
                                | none => none
                        | none => some (CJVal.cjNum (c - 48), p1 + 1)
end

end MirAlloc
