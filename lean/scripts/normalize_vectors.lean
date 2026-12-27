import Init.System.IO
import TritFormal.ProveCert

/-!
`normalize_vectors`：把 `trit prove --normalize` 的规范形证书在 Lean 里独立解析、
独立重算交叉相乘等式，打印 `<路径>\tnormalize\t<分子规范形>\t<分母规范形>`。

由 `scripts/prove_align.py` 调用；任何一份与证书记录不符就退出 1。
-/

open ProveCert

def main (args : List String) : IO UInt32 := do
  if args.isEmpty then
    IO.eprintln "用法：normalize_vectors <cert.json>..."
    return 2
  let mut bad := 0
  for path in args do
    let text ← IO.FS.readFile path
    match parseNormalize text with
    | .error err =>
        IO.eprintln s!"{path}: 解析失败：{err}"
        bad := bad + 1
    | .ok cert =>
        match verifyNormalize cert with
        | .error err =>
            IO.eprintln s!"{path}: 复核失败：{err}"
            bad := bad + 1
        | .ok (num, den) =>
            IO.println s!"{path}\tnormalize\t{num}\t{den}"
  return if bad == 0 then 0 else 1
