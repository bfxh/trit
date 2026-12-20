import Init.System.IO
import TritFormal.IrCert

/-!
`ir_vectors`：把每份 `trit-ir` 证书在 Lean 里独立解析、独立重算，打印
`<路径>\t<代数>\t<重算真值串>\t<节点表>`，并核对它与证书自带的那一行一致。

由 `scripts/ir_align.py` 调用（`lake env lean --run scripts/ir_vectors.lean <证书>...`），
与 Rust 侧 `cargo run -p trit-ir --example ir_vectors` 的输出逐字比对。
-/

open IrCert

def main (args : List String) : IO UInt32 := do
  if args.isEmpty then
    IO.eprintln "用法：ir_vectors <cert>..."
    return 2
  let mut bad := 0
  for path in args do
    let text ← IO.FS.readFile path
    match parse text with
    | .error err =>
        IO.eprintln s!"{path}: 解析失败：{err}"
        bad := bad + 1
    | .ok cert =>
        match truthOf cert with
        | .error err =>
            IO.eprintln s!"{path}: 重算失败：{err}"
            bad := bad + 1
        | .ok got =>
            IO.println s!"{path}\t{cert.alg.name}\t{got}\t{skeleton cert}"
            if got ≠ cert.truth then
              IO.eprintln s!"{path}: 证书真值串与 Lean 重算不一致\n  证书 {cert.truth}\n  重算 {got}"
              bad := bad + 1
  return if bad == 0 then 0 else 1
