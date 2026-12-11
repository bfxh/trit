import TritFormal.ProveCert

/-!
`prove_vectors`：把 `trit prove` 的整数展开证书在 Lean 里独立解析、独立展开，
打印 `<路径>\t<kind>\t<左侧展开>\t<右侧展开>`（规范形：`0,2,0:1;1,1,0:2`）。

由 `scripts/prove_align.py` 调用；任何一份与证书记录不符就退出 1。
-/

open ProveCert

def main (args : List String) : IO UInt32 := do
  if args.isEmpty then
    IO.eprintln "用法：prove_vectors <cert.json>..."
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
        | .ok (lhs, rhs) =>
            IO.println s!"{path}\t{cert.kind}\t{lhs}\t{rhs}"
  return if bad == 0 then 0 else 1
