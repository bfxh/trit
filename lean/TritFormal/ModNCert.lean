import TritFormal.ProveCert

/-!
`ModNCert`：`trit prove --mod-n` 的 `modn-expansion` 证书的独立锚点。

和 `ProveCert` 一样，这里**不调用 Rust**：只从证书文本读模数、表形态、变量表、
两侧语句与证书里的项表，用自己的多项式引擎在 `Z/nZ` 上重新展开，再逐项比对。

证书里的项表是 `[[指数...], "系数"]` 的数组：指数只写到最后一个非零位（缺位补零），
系数是 base64url 字母表上的 6 bit 变长编码（`A=0, B=1, …, _=63`，大端）。
只接受 `kind="modn-expansion"`、`form="cross"`、`coeff_order="low-to-high"`；
语句里出现除法（`/`）直接报错——交叉相乘的有理式语义不在本轮锚点范围内。
-/

open ProveCert

namespace ModNCert

/-- 证书里与锚点有关的部分。 -/
structure ModCert where
  /-- 模数。 -/
  modulus : Nat
  /-- 变量表。 -/
  vars : List String
  /-- 左侧语句原文。 -/
  lhsStmt : String
  /-- 右侧语句原文。 -/
  rhsStmt : String
  /-- 证书记录的项表（指数补到 3 槽位，系数已解码）。 -/
  lhsTable : Poly
  /-- 自动降级证书会两侧各落一张表；`--mod-n` 证成时只有左侧。 -/
  rhsTable : Option Poly

/-- base64url 字母表（与 `prove/modn/b64.rs` 同一张）。 -/
def alphabet : List Char :=
  "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_".toList

/-- 一个字符在字母表里的下标。 -/
def digitOf (c : Char) : Option Nat :=
  let rec go : List Char → Nat → Option Nat
    | [], _ => none
    | x :: xs, i => if x = c then some i else go xs (i + 1)
  go alphabet 0

/-- 6 bit 变长系数编码 → 自然数（大端：先出现的字符是高 6 位）。 -/
def decodeCoeff (text : String) : Option Nat :=
  let rec go : List Char → Nat → Option Nat
    | [], acc => some acc
    | c :: cs, acc =>
        match digitOf c with
        | some d => go cs (acc * 64 + d)
        | none => none
  if text.isEmpty then none else go text.toList 0

/-- 去掉一个可选的左方括号。 -/
def dropBracket : List Char → List Char
  | '[' :: rest => rest
  | other => other

/-- 去掉一个可选的左花括号。 -/
def dropBrace : List Char → List Char
  | '{' :: rest => rest
  | other => other

/-- 读一个 JSON 数字。 -/
def parseNat (s : List Char) : Option (Nat × List Char) :=
  let s := skip s
  match s with
  | c :: _ =>
      if c >= '0' && c <= '9' then
        let (n, rest) := takeNat s
        some (n, rest)
      else none
  | [] => none

/-- 读 `"..."` 或裸数字，返回原文（数字形态保留十进制串）。 -/
def parseToken (s : List Char) : Option (String × List Char) :=
  let s := skip s
  match quoted s with
  | some (text, rest) => some (text, rest)
  | none =>
      let ds := s.takeWhile fun c => c >= '0' && c <= '9'
      if ds.isEmpty then none else some (String.ofList ds, s.drop ds.length)

/-- 读指数数组 `[0,2,0]` 或 `[]` 的循环体。 -/
partial def parseExpsGo (acc : List Nat) (s : List Char) :
    Option (List Nat × List Char) :=
  let s := skip s
  match s with
  | ']' :: rest => some (acc.reverse, rest)
  | ',' :: rest => parseExpsGo acc rest
  | _ =>
      match parseNat s with
      | some (n, rest) => parseExpsGo (n :: acc) rest
      | none => none

/-- 读指数数组 `[0,2,0]` 或 `[]`。 -/
def parseExps (s : List Char) : Option (List Nat × List Char) :=
  parseExpsGo [] (dropBracket s)

/-- 读一张项表的循环体。 -/
partial def parseRowsGo (acc : List (List Nat × String)) (s : List Char) :
    Option (List (List Nat × String) × List Char) :=
  let s := skip s
  match s with
  | ']' :: rest => some (acc.reverse, rest)
  | ',' :: rest => parseRowsGo acc rest
  | '[' :: rest =>
      match parseExps rest with
      | none => none
      | some (exps, rest) =>
          match skip rest with
          | ',' :: rest =>
              match parseToken rest with
              | none => none
              | some (coeff, rest) =>
                  match skip rest with
                  | ']' :: rest => parseRowsGo ((exps, coeff) :: acc) rest
                  | _ => none
          | _ => none
  | _ => none

/-- 读一张项表：`[[[0,2],"B"], ...]`。 -/
def parseRows (s : List Char) : Option (List (List Nat × String) × List Char) :=
  parseRowsGo [] (dropBracket s)

/-- 指数补到 3 槽位（证书只写到最后一个非零位）。 -/
def pad3 (exps : List Nat) : List Nat :=
  match exps with
  | [a, b, c] => [a, b, c]
  | [a, b] => [a, b, 0]
  | [a] => [a, 0, 0]
  | [] => [0, 0, 0]
  | other => (other ++ [0, 0, 0]).take 3

/-- 项表 → 多项式；系数必须小于模数（与 Rust 复核同一口径）。 -/
def toPoly (modulus : Nat) (rows : List (List Nat × String)) : Except String Poly := do
  let mut out : List Mono := []
  for (exps, text) in rows do
    let coeff ←
      match decodeCoeff text with
      | some value => pure value
      | none =>
          match text.toNat? with
          | some value => pure value
          | none => throw s!"系数编码不合法：{text}"
    if coeff >= modulus then
      throw s!"证书里的系数 {coeff} 不小于模数 {modulus}"
    if coeff != 0 then
      out := { exps := pad3 exps, coeff := Int.ofNat coeff } :: out
  pure (norm out)

/-- 截到第一个右花括号：证书对象里剩下的都是标量，`rhs` 只可能在 `}` 之前。 -/
def beforeBrace (s : String) : String :=
  String.ofList (s.toList.takeWhile fun c => c != '}')

/-- 取一个数字字段。 -/
def natValue (key : String) (text : String) : Except String (Nat × String) := do
  let rest ← (afterKey key text).elim (throw s!"缺 {key}") pure
  match parseNat rest.toList with
  | some (n, rest) => pure (n, String.ofList rest)
  | none => throw s!"{key} 不是数字"

/-- 解析整份证书。 -/
def parse (text : String) : Except String ModCert := do
  let kind ← strValue "kind" text
  if kind ≠ "modn-expansion" then
    throw s!"锚点只认 kind=modn-expansion，收到 {kind}"
  let (modulus, afterMod) ← natValue "modulus" text
  if modulus = 0 then throw "模数不能为 0"
  let (fieldMod, _) ← natValue "modulus" afterMod
  if fieldMod ≠ modulus then
    throw s!"certificate.modulus 与 field.modulus 不一致：{modulus} vs {fieldMod}"
  let form ← strValue "form" text
  if form ≠ "cross" then throw s!"锚点只认 form=cross，收到 {form}"
  let order ← strValue "coeff_order" text
  if order ≠ "low-to-high" then throw s!"锚点只认 coeff_order=low-to-high，收到 {order}"
  let varsText ← (afterKey "vars" text).elim (throw "缺 field.vars") pure
  let varsArr := match skip varsText.toList with
    | '[' :: rest => rest
    | other => other
  let vars ← (match parseStrings varsArr with
    | some (vs, _) => pure vs
    | none => throw "变量表不是 JSON 字符串数组")
  let stmt ← (afterKey "statement" text).elim (throw "缺 statement") pure
  let lhsStmt ← strValue "lhs" (String.ofList stmt.toList)
  let rhsStmt ← strValue "rhs" (String.ofList stmt.toList)
  if lhsStmt.toList.contains '/' || rhsStmt.toList.contains '/' then
    throw "锚点不覆盖含除法的语句（交叉相乘的有理式语义）"
  let certText ← (afterKey "certificate" text).elim (throw "缺 certificate") pure
  let (lhsRows, afterLhs) ←
    (match afterKey "lhs" (String.ofList certText.toList) with
    | none => throw "缺 certificate.lhs"
    | some rest =>
        match parseRows (dropBrace (skip rest.toList)) with
        | some (rows, rest) => pure (rows, rest)
        | none => throw "certificate.lhs 不是项表数组")
  let lhsTable ← toPoly modulus lhsRows
  let rhsTable ←
    match afterKey "rhs" (beforeBrace (String.ofList afterLhs)) with
    | none => pure none
    | some rest =>
        match parseRows (dropBrace (skip rest.toList)) with
        | some (rows, _) => some <$> toPoly modulus rows
        | none => throw "certificate.rhs 不是项表数组"
  pure { modulus, vars, lhsStmt, rhsStmt, lhsTable, rhsTable }

/-- 把多项式系数降到 `[0, n)` 并规范化。 -/
def reduceMod (modulus : Nat) (p : Poly) : Poly :=
  norm (p.map fun m => { m with coeff := Int.ofNat (m.coeff.emod (Int.ofNat modulus)).toNat })

/-- 复核一份证书：两侧语句各自在 `Z/nZ` 上展开，与证书记录的表逐项比对。 -/
def verify (c : ModCert) : Except String (Nat × String) := do
  let lhs ← parseStatement c.vars c.lhsStmt
  let rhs ← parseStatement c.vars c.rhsStmt
  let lhs := reduceMod c.modulus lhs
  let rhs := reduceMod c.modulus rhs
  unless lhs == c.lhsTable do
    throw s!"左侧展开不一致：重算 {render lhs} / 证书 {render c.lhsTable}"
  match c.rhsTable with
  | some table =>
      unless rhs == table do
        throw s!"右侧展开不一致：重算 {render rhs} / 证书 {render table}"
  | none => pure ()
  unless lhs == rhs do
    throw s!"两侧展开不相等：{render lhs} ≠ {render rhs}"
  pure (c.modulus, render lhs)

end ModNCert
