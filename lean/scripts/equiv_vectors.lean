import Init.System.IO
import TritFormal.EquivCert

/-!
`equiv_vectors`：把 `trit prove --normalize LHS RHS` 的判等证书在 Lean 里独立解析、
复核规范形与反例点，打印与 `scripts/prove_align.py` 相同的规范行。
-/

open ProveCert EquivCert

def main (args : List String) : IO UInt32 := do
  if args.isEmpty then
    IO.eprintln "用法：equiv_vectors <cert.json>..."
    return 2
  let mut bad := 0
  for path in args do
    let text ← IO.FS.readFile path
    match parseEquiv text with
    | .error err =>
        IO.eprintln s!"{path}: 解析失败：{err}"
        bad := bad + 1
    | .ok cert =>
        match verifyEquiv cert with
        | .error err =>
            IO.eprintln s!"{path}: 复核失败：{err}"
            bad := bad + 1
        | .ok (verdict, numL, denL, numR, denR, cex) =>
            let base := s!"{path}\tequivalence\t{verdict}\t{numL}\t{denL}\t{numR}\t{denR}"
            match cex with
            | none => IO.println base
            | some (px, py, pz, lhsText, rhsText) =>
                IO.println s!"{base}\t{px},{py},{pz}\t{lhsText}\t{rhsText}"
  return if bad == 0 then 0 else 1