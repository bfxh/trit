import Init.System.IO
import TritFormal.ProveCert

/-!
`prove_vectors`：把 `trit prove` 的整数展开证书在 Lean 里独立解析、独立展开，
打印 `<路径>\t<kind>\t<左侧展开>\t<右侧展开>`（规范形：`0,2,0:1;1,1,0:2`）。

证伪证书（`verdict=refuted`）走另一条：先复算两张表，再按指数向量字典序找第一个
系数不同的项，打印 `<路径>\trefuted\t<项>\t<左系数>\t<右系数>`。

由 `scripts/prove_align.py` 调用；任何一份与证书记录不符就退出 1。
-/

open ProveCert

/-- 证书的 verdict；读不出来就当空串（交给 `parse` 报具体错）。 -/
def verdictOf (text : String) : String :=
  match strValue "verdict" text with
  | .ok v => v
  | .error _ => ""

def main (args : List String) : IO UInt32 := do
  if args.isEmpty then
    IO.eprintln "用法：prove_vectors <cert.json>..."
    return 2
  let mut bad := 0
  for path in args do
    let text ← IO.FS.readFile path
    if verdictOf text == "refuted" then
      match parseRefuted text with
      | .error err =>
          IO.eprintln s!"{path}: 解析失败：{err}"
          bad := bad + 1
      | .ok cert =>
          match verifyRefuted cert with
          | .error err =>
              IO.eprintln s!"{path}: 复核失败：{err}"
              bad := bad + 1
          | .ok (term, lhs, rhs) =>
              IO.println s!"{path}\trefuted\t{term}\t{lhs}\t{rhs}"
    else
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
