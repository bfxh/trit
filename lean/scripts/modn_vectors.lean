import Init.System.IO
import TritFormal.ModNCert

/-!
`modn_vectors`：把 `trit prove --mod-n` 的模证书在 Lean 里独立解析、独立展开。

证成证书每个模数打印一行 `<路径>\t<kind>\t<模数>\t<项表>`（规范形：`0,2,0:1;1,1,0:2`）；
`modn-multi` 按模数顺序每个模数打一行。证伪证书打印
`<路径>\trefuted\t<模数>\t<项>\t<左系数>\t<右系数>`，先复算两张表再比反例。

由 `scripts/prove_align.py` 调用；任何一份与证书记录不符就退出 1。
-/

open ProveCert ModNCert

/-- 复核一份证书并打印它那一行；返回是否通过。 -/
def one (path : String) : IO Bool := do
  let text ← IO.FS.readFile path
  match strValue "verdict" text with
  | .error err =>
      IO.eprintln s!"{path}: 解析失败：{err}"
      return false
  | .ok verdict =>
      if verdict == "refuted" then
        match parseRefutedCert text with
        | .error err =>
            IO.eprintln s!"{path}: 解析失败：{err}"
            return false
        | .ok cert =>
            match verifyRefuted cert with
            | .error err =>
                IO.eprintln s!"{path}: 复核失败：{err}"
                return false
            | .ok (modulus, term, coeffL, coeffR) =>
                IO.println s!"{path}\trefuted\t{modulus}\t{renderExps term}\t{coeffL}\t{coeffR}"
                return true
      else
        match ModNCert.parse text with
        | .error err =>
            IO.eprintln s!"{path}: 解析失败：{err}"
            return false
        | .ok cert =>
            match verify cert with
            | .error err =>
                IO.eprintln s!"{path}: 复核失败：{err}"
                return false
            | .ok rows =>
                for (modulus, table) in rows do
                  IO.println s!"{path}\t{cert.kind}\t{modulus}\t{table}"
                return true

def main (args : List String) : IO UInt32 := do
  if args.isEmpty then
    IO.eprintln "用法：modn_vectors <cert.json>..."
    return 2
  let mut bad := 0
  for path in args do
    unless (← one path) do
      bad := bad + 1
  return if bad == 0 then 0 else 1
