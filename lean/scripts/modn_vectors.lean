import TritFormal.ModNCert

/-!
`modn_vectors`：把 `trit prove --mod-n` 的模证书在 Lean 里独立解析、独立展开，
每个模数打印一行 `<路径>\t<kind>\t<模数>\t<项表>`（规范形：`0,2,0:1;1,1,0:2`）。

单模证书打一行；`modn-multi` 按模数顺序每个模数打一行。由 `scripts/prove_align.py`
调用；任何一份与证书记录不符就退出 1。
-/

open ModNCert

def main (args : List String) : IO UInt32 := do
  if args.isEmpty then
    IO.eprintln "用法：modn_vectors <cert.json>..."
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
        | .ok rows =>
            for (modulus, table) in rows do
              IO.println s!"{path}\t{cert.kind}\t{modulus}\t{table}"
  return if bad == 0 then 0 else 1
