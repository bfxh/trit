import Trit.Bulk

namespace TritFormal.Bulk

private def symbol : K3 → String
  | .T => "T" | .U => "U" | .F => "F"

private def line (id : String) (result : Except String String) : IO Unit :=
  let field := match result with
    | .ok json => "\"expected\":" ++ json
    | .error err => "\"error\":\"" ++ err ++ "\""
  IO.println ("{\"id\":\"" ++ id ++ "\"," ++ field ++ "}")

private def quoted (t : K3) := "\"" ++ symbol t ++ "\""

private def image (b : Wire) : Except String String := do
  let xs ← (List.range b.len).mapM fun i => read b i
  return "[" ++ String.intercalate "," (xs.map quoted) ++ "]"

private def pattern (i : Nat) : K3 :=
  if i % 17 == 1 || i % 64 == 0 then .U
  else if i % 5 < 2 then .T else .F

/-- Fixtures describe inputs, not answers. All positive and negative records go through `read`. -/
def emitVectors : IO Unit := do
  for n in [0,1,63,64,65,130] do
    let b := encode (fromTernary ((List.range n).map pattern))
    line s!"bulk.view.mixed.{n}" (image b)
    line s!"bulk.get.oob.{n}" ((read b n).map quoted)
  let binary := (List.range 65).map fun i => if i % 3 == 1 then K3.T else K3.F
  line "bulk.view.binary.65" (image (encode (fromTernary binary)))
  let sparse := (List.range 130).map fun i => if i == 127 then K3.U else if i == 128 then K3.T else K3.F
  line "bulk.view.sparse.130" (image (encode (fromTernary sparse)))
  let b := encode (fromTernary ((List.range 130).map pattern))
  for i in [0,1,62,63,64,65,126,127,128,129,131] do
    line s!"bulk.get.130.{i}" ((read b i).map quoted)
  for i in [0,63,64,128,129] do
    let bad : TVec := ⟨130, (· == i), (· == i)⟩
    line s!"bulk.view.invalid.{i}" (image (encode bad))

/-- Differential-test mode only: one ASCII F/U/T string per line, including the empty vector.
    Rust supplies the input; the output for each line is computed here, never echoed. -/
def queryStream : IO Unit := do
  let input ← IO.getStdin
  let output ← IO.getStdout
  let mut k := 0
  repeat
    let s ← input.getLine
    if s.isEmpty then break
    let chars := (s.dropEndWhile (fun c => c == '\n' || c == '\r')).toString.toList
    let xs := chars.mapM fun c => match c with
      | 'F' => Except.ok K3.F | 'U' => .ok K3.U | 'T' => .ok K3.T
      | _ => .error "invalid_trit"
    line s!"bulk.random.{k}" (xs.bind fun values => image (encode (fromTernary values)))
    output.flush
    k := k + 1

end TritFormal.Bulk
