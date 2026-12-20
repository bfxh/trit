import Init.System.IO
import TritFormal.WitnessCert

/-!
`witness_vectors`：把 `trit prove` 的反例证书（`kind=witness`）在 Lean 里独立解析、
代入重算，打印 `<路径>\t<kind>\t<左值>\t<右值>\t<x,y,z>`。

由 `scripts/prove_align.py` 调用；任何一份与证书记录不符、或两侧其实相等，就退出 1。
-/

open WitnessCert

def main (args : List String) : IO UInt32 := do
  if args.isEmpty then
    IO.eprintln "用法：witness_vectors <cert.json>..."
    return 2
  let mut bad := 0
  for path in args do
    let text ← IO.FS.readFile path
    match parse text with
    | .error err =>
        IO.eprintln s!"{path}: 解析失败：{err}"
        bad := bad + 1
    | .ok cert =>
        match verify cert with
        | .error err =>
            IO.eprintln s!"{path}: 复核失败：{err}"
            bad := bad + 1
        | .ok (x, y, z, lhs, rhs) =>
            IO.println s!"{path}\twitness\t{render lhs}\t{render rhs}\t{x},{y},{z}"
  return if bad == 0 then 0 else 1
