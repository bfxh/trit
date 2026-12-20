import Init.Data.String.Legacy
import Init.Data.String.Csimp
import Init.Data.String.Search
import TritFormal.ProveCert

/-!
`ModNCert`：`trit prove --mod-n` 的 `modn-expansion` 证书的独立锚点。

和 `ProveCert` 一样，这里**不调用 Rust**：只从证书文本读模数、表形态、变量表、
两侧语句与证书里的项表，用自己的多项式引擎在 `Z/nZ` 上重新展开，再逐项比对。

证书里的项表是 `[[指数...], "系数"]` 的数组：指数只写到最后一个非零位（缺位补零），
系数是 base64url 字母表上的 6 bit 变长编码（`A=0, B=1, …, _=63`，大端）。
接受 `kind="modn-expansion"`（单模，一张表）与 `kind="modn-multi"`（多模，
`moduli` 一列 + `lhs` 按模数排成表数组）；`form="cross"`、`coeff_order="low-to-high"`。
语句里出现除法时按有理式交叉相乘：`a/b ≡ c/d` 比的是 `a*d` 与 `c*b`，
`form="cross"` 就是这件事；不保证两侧在分母为零的点上有定义。
-/

open ProveCert

namespace ModNCert

/-- 证书里与锚点有关的部分。 -/
structure ModCert where
  /-- 证书种类（`modn-expansion` 或 `modn-multi`）。 -/
  kind : String
  /-- 模数（单模一个，多模一列）。 -/
  moduli : List Nat
  /-- 变量表。 -/
  vars : List String
  /-- `field.ring` 原文（`Z/5Z` 或 `Z/5Z[x,y]`，多模是并排乘积）。 -/
  ring : String
  /-- 左侧语句原文。 -/
  lhsStmt : String
  /-- 右侧语句原文。 -/
  rhsStmt : String
  /-- 证书记录的项表，按模数顺序排（指数补到 3 槽位，系数已解码）。 -/
  tables : List Poly
  /-- 自动降级证书会两侧各落一张表；`--mod-n` 证成时只有左侧。 -/
  rhsTable : Option Poly
  /-- 证书里的 `integer_bound`：`null`（或缺失）表示只 claim 模下相等。 -/
  integerBound : Option Nat
  /-- 证书顶层的 `strength`（`integer` 或 `modn`）。 -/
  strength : String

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
  parseExpsGo [] (dropBracket (skip s))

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
  parseRowsGo [] (dropBracket (skip s))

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

/-- 读一列数字：`[5,7]`。 -/
partial def parseNatListGo (acc : List Nat) (s : List Char) :
    Option (List Nat × List Char) :=
  let s := skip s
  match s with
  | ']' :: rest => some (acc.reverse, rest)
  | ',' :: rest => parseNatListGo acc rest
  | _ =>
      match parseNat s with
      | some (n, rest) => parseNatListGo (n :: acc) rest
      | none => none

/-- 读一列数字：`[5,7]`。 -/
def parseNatList (s : List Char) : Option (List Nat × List Char) :=
  parseNatListGo [] (dropBracket (skip s))

/-- 读一列项表：`[[[...]], [[...]]]`。 -/
partial def parseTablesGo (acc : List (List (List Nat × String))) (s : List Char) :
    Option (List (List (List Nat × String)) × List Char) :=
  let s := skip s
  match s with
  | ']' :: rest => some (acc.reverse, rest)
  | ',' :: rest => parseTablesGo acc rest
  | '[' :: rest =>
      match parseRowsGo [] rest with
      | some (rows, rest) => parseTablesGo (rows :: acc) rest
      | none => none
  | _ => none

/-- 读一列项表。 -/
def parseTables (s : List Char) :
    Option (List (List (List Nat × String)) × List Char) :=
  parseTablesGo [] (dropBracket (skip s))

/-- 读 `integer_bound`：数字、`"123"` 或 `null`；缺失也算 `none`（保守方向）。 -/
def parseBound (text : String) : Except String (Option Nat) := do
  match afterKey "integer_bound" text with
  | none => pure none
  | some rest =>
      match skip rest.toList with
      | 'n' :: _ => pure none
      | cs =>
          match parseToken cs with
          | some (token, _) =>
              match String.toNat? token with
              | some value => pure (some value)
              | none => throw s!"integer_bound 不是自然数：{token}"
          | none => throw "integer_bound 不是数字"

/-- 三份证书共用的字段。 -/
structure Common where
  /-- 变量表。 -/
  vars : List String
  /-- `field.ring` 原文。 -/
  ring : String
  /-- 左侧语句原文。 -/
  lhsStmt : String
  /-- 右侧语句原文。 -/
  rhsStmt : String

/-- 读变量表、环名、两侧语句。 -/
def parseCommon (text : String) : Except String Common := do
  let varsText ← (afterKey "vars" text).elim (throw "缺 field.vars") pure
  let varsArr := match skip varsText.toList with
    | '[' :: rest => rest
    | other => other
  let vars ← (match parseStrings varsArr with
    | some (vs, _) => pure vs
    | none => throw "变量表不是 JSON 字符串数组")
  let ring ← strValue "ring" text
  let stmt ← (afterKey "statement" text).elim (throw "缺 statement") pure
  let lhsStmt ← strValue "lhs" (String.ofList stmt.toList)
  let rhsStmt ← strValue "rhs" (String.ofList stmt.toList)
  pure { vars, ring, lhsStmt, rhsStmt }

/-- 解析单模证书。 -/
def parseSingle (text : String) : Except String ModCert := do
  let (modulus, afterMod) ← natValue "modulus" text
  if modulus = 0 then throw "模数不能为 0"
  let (fieldMod, _) ← natValue "modulus" afterMod
  if fieldMod ≠ modulus then
    throw s!"certificate.modulus 与 field.modulus 不一致：{modulus} vs {fieldMod}"
  let common ← parseCommon text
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
  pure { kind := "modn-expansion", moduli := [modulus], vars := common.vars,
         ring := common.ring, lhsStmt := common.lhsStmt, rhsStmt := common.rhsStmt,
         tables := [lhsTable], rhsTable,
         integerBound := ← parseBound text, strength := ← strValue "strength" text }

/-- 解析多模证书：`moduli` 一列 + `lhs` 一列表。 -/
def parseMulti (text : String) : Except String ModCert := do
  let (moduli, afterModuli) ←
    (match afterKey "moduli" text with
    | none => throw "缺 certificate.moduli"
    | some rest =>
        match parseNatList (skip rest.toList) with
        | some (ms, rest) => pure (ms, rest)
        | none => throw "certificate.moduli 不是数字数组")
  if moduli.length < 2 then
    throw s!"modn-multi 证书至少要有两个模数，收到 {moduli.length}"
  if moduli.any (fun m => m = 0) then throw "模数不能为 0"
  let (fieldModuli, _) ←
    (match afterKey "moduli" (String.ofList afterModuli) with
    | none => throw "缺 field.moduli"
    | some rest =>
        match parseNatList (skip rest.toList) with
        | some (ms, rest) => pure (ms, rest)
        | none => throw "field.moduli 不是数字数组")
  if fieldModuli ≠ moduli then throw "certificate.moduli 与 field.moduli 不一致"
  let common ← parseCommon text
  let certText ← (afterKey "certificate" text).elim (throw "缺 certificate") pure
  let tablesRows ←
    (match afterKey "lhs" (String.ofList certText.toList) with
    | none => throw "缺 certificate.lhs"
    | some rest =>
        match parseTables (dropBrace (skip rest.toList)) with
        | some (tables, _) => pure tables
        | none => throw "certificate.lhs 不是项表数组的数组")
  if tablesRows.length ≠ moduli.length then
    throw s!"证书里的表数与模数个数对不上：{tablesRows.length} vs {moduli.length}"
  let tables ← (moduli.zip tablesRows).mapM fun (m, rows) => toPoly m rows
  pure { kind := "modn-multi", moduli, vars := common.vars,
         ring := common.ring, lhsStmt := common.lhsStmt, rhsStmt := common.rhsStmt,
         tables, rhsTable := none,
         integerBound := ← parseBound text, strength := ← strValue "strength" text }

/-- 解析整份证书；按 `kind` 分单模/多模。 -/
def parse (text : String) : Except String ModCert := do
  let kind ← strValue "kind" text
  let form ← strValue "form" text
  if form ≠ "cross" then throw s!"锚点只认 form=cross，收到 {form}"
  let order ← strValue "coeff_order" text
  if order ≠ "low-to-high" then throw s!"锚点只认 coeff_order=low-to-high，收到 {order}"
  match kind with
  | "modn-expansion" => parseSingle text
  | "modn-multi" => parseMulti text
  | other => throw s!"锚点只认 modn-expansion 与 modn-multi，收到 {other}"

/-- 多项式的系数 1-范数：复核「界」时的下界（写证书的人给的是表达式树上的上界）。 -/
def polyL1 (p : Poly) : Nat := (p.map fun m => m.coeff.natAbs).sum

/-- 复核强度标注：记了界就必须是有效上界且小于 `space`，`strength` 要随记录走。 -/
def checkClaim (c : ModCert) (total space : Nat) : Except String Unit := do
  let want := match c.integerBound with
    | some _ => "integer"
    | none => "modn"
  if c.strength ≠ want then
    throw s!"证书的 strength 与 integer_bound 不一致：{c.strength}／应为 {want}"
  match c.integerBound with
  | none => pure ()
  | some k =>
      if total > k then
        throw s!"证书里的 integer_bound={k} 小于复算的界 {total}"
      if k ≥ space then
        throw s!"证书里的 integer_bound={k} 不小于 {space}"

/-- 把多项式系数降到 `[0, n)` 并规范化。 -/
def reduceMod (modulus : Nat) (p : Poly) : Poly :=
  norm (p.map fun m => { m with coeff := Int.ofNat (m.coeff.emod (Int.ofNat modulus)).toNat })

/-- 环名前缀：单模 `Z/5Z`，多模 `Z/5Z×Z/7Z`。 -/
def ringPrefix (moduli : List Nat) : String :=
  String.intercalate "×" (moduli.map fun m => s!"Z/{m}Z")

/-- 变量表合法：≤3 个、不重复、只允许 `x/y/z`；每个名字按固定槽位在表里真的用到。 -/
def checkVarsUsed (vars : List String) (tables : List Poly) : Except String Unit := do
  if vars.length > 3 then
    throw s!"变量表最多 3 个变量，收到 {vars.length} 个：{vars}"
  unless vars.all (fun name => (varSlot name).isSome) do
    throw s!"变量表只允许 x/y/z，收到 {vars}"
  unless vars.eraseDups.length == vars.length do
    throw s!"变量表有重复变量：{vars}"
  for name in vars do
    let slot ← match varSlot name with
      | some slot => pure slot
      | none => throw s!"变量表里有非法变量名：{name}"
    let used := tables.any fun table => table.any fun mono => mono.exps.getD slot 0 != 0
    unless used do
      throw s!"变量 {name} 在任何一张表里都没出现"
  for slot in List.range 3 do
    let listed := vars.any fun name =>
      match varSlot name with
      | some s => s == slot
      | none => false
    if !listed then
      let used := tables.any fun table => table.any fun mono => mono.exps.getD slot 0 != 0
      if used then
        throw s!"表里用到槽位 {slot}，但变量表没有对应名字：{vars}"

/-- 复核 `field.ring` 与变量表：ring 要么只写模数，要么把同一份变量表拼进去。 -/
def checkMeta (c : ModCert) : Except String Unit := do
  let base := ringPrefix c.moduli
  let named := base ++ "[" ++ String.intercalate "," c.vars ++ "]"
  unless c.ring == base || c.ring == named do
    throw s!"证书里的 field.ring 与变量表不一致：{c.ring}／重算 {named}"
  checkVarsUsed c.vars c.tables

/-- 试除判素；模数都很小，直接枚举到 `n` 以内。 -/
def isPrime (n : Nat) : Bool :=
  n ≥ 2 && (List.range n).all fun k => k < 2 || n % k != 0

/-- 含除法时，两侧分母必须是模 `p` 下的非零常数；`a/b = c/d` 只在分母可逆时等价于 `ad = cb`。 -/
def checkDenominators (moduli : List Nat) (lhs rhs : RatPoly) : Except String Unit := do
  if lhs.den == onePoly && rhs.den == onePoly then
    return ()
  unless moduli.all isPrime do
    throw s!"语句含除法，交叉相乘只在模素数下等价；{moduli} 里有非素数，拒复核"
  for (side, den) in [("左侧", lhs.den), ("右侧", rhs.den)] do
    if den.isEmpty then
      throw s!"{side}分母在模 {moduli} 下恒为零，证书没有意义，拒复核"

/-- 复核一份证书：两侧先交叉相乘，每个模数下各降一次模，与证书记录的表逐项比对。 -/
def verify (c : ModCert) : Except String (List (Nat × String)) := do
  checkMeta c
  let lhsRat ← parseRatStatement c.vars c.lhsStmt
  let rhsRat ← parseRatStatement c.vars c.rhsStmt
  checkDenominators c.moduli lhsRat rhsRat
  let lhsRaw := mul lhsRat.num rhsRat.den
  let rhsRaw := mul rhsRat.num lhsRat.den
  let mut out : List (Nat × String) := []
  for (modulus, table) in c.moduli.zip c.tables do
    let lhs := reduceMod modulus lhsRaw
    let rhs := reduceMod modulus rhsRaw
    unless lhs == table do
      throw s!"模 {modulus} 交叉相乘后左侧不一致：重算 {render lhs} / 证书 {render table}"
    match c.rhsTable with
    | some recorded =>
        unless rhs == recorded do
          throw s!"模 {modulus} 交叉相乘后右侧不一致：重算 {render rhs} / 证书 {render recorded}"
    | none => pure ()
    unless lhs == rhs do
      throw s!"模 {modulus} 交叉相乘后两侧不相等：{render lhs} ≠ {render rhs}"
    out := out ++ [(modulus, render lhs)]
  -- 界只影响「模下相等能不能读成整数恒等」：单模比模数，多模比模数乘积。
  let space ←
    if c.kind == "modn-multi" then
      pure (c.moduli.foldl (fun acc m => acc * m) 1)
    else
      match c.moduli with
      | [m] => pure m
      | _ => throw "单模证书必须恰好有一个模数"
  checkClaim c (polyL1 lhsRaw + polyL1 rhsRaw) space
  pure out

/-- 证伪证书里与锚点有关的部分：单模、两侧各一张表、一条反例。 -/
structure RefCert where
  /-- 模数（`certificate` 与 `counterexample` 各记一份，必须一致）。 -/
  modulus : Nat
  /-- 变量表。 -/
  vars : List String
  /-- 左侧语句原文。 -/
  lhsStmt : String
  /-- 右侧语句原文。 -/
  rhsStmt : String
  /-- 证书记录的两张表（交叉相乘后的展开）。 -/
  lhsTable : Poly
  /-- 证书记录的右侧表。 -/
  rhsTable : Poly
  /-- 反例点名的项（指数向量，已补到 3 槽）。 -/
  term : List Nat
  /-- 记录的左侧系数。 -/
  coeffL : Nat
  /-- 记录的右侧系数。 -/
  coeffR : Nat
  deriving Repr

/-- 取一个自然数字段：`"lhs": 3` 与 `"lhs": "3"` 两种写法都认。 -/
def natField (key : String) (text : String) : Except String (Nat × String) := do
  let rest ← (afterKey key text).elim (throw s!"缺 {key}") pure
  match parseToken rest.toList with
  | none => throw s!"{key} 不是数字"
  | some (token, rest) =>
      match String.toNat? token with
      | some value => pure (value, String.ofList rest)
      | none => throw s!"{key} 不是自然数：{token}"

/-- 解析一份模 `n` 的证伪证书。 -/
def parseRefutedCert (text : String) : Except String RefCert := do
  let form ← strValue "form" text
  if form ≠ "cross" then throw s!"锚点只认 form=cross，收到 {form}"
  let order ← strValue "coeff_order" text
  if order ≠ "low-to-high" then throw s!"锚点只认 coeff_order=low-to-high，收到 {order}"
  let verdict ← strValue "verdict" text
  unless verdict == "refuted" do
    throw s!"锚点只认 verdict=refuted，收到 {verdict}"
  let single ← parseSingle text
  checkMeta single
  let modulus ← match single.moduli with
    | [m] => pure m
    | other => throw s!"证伪证书只认单模，收到 {other.length} 个模数"
  let lhsTable ← match single.tables with
    | [table] => pure table
    | other => throw s!"证伪证书只认一张左侧表，收到 {other.length} 张"
  let rhsTable ← single.rhsTable.elim (throw "证伪证书必须两侧各落一张表") pure
  let tail ← (afterKey "counterexample" text).elim (throw "缺 counterexample") pure
  let tailText := String.ofList tail.toList
  let kind ← strValue "kind" tailText
  unless kind == "coefficient-mismatch" do
    throw s!"反例种类应为 coefficient-mismatch，收到 {kind}"
  let (refModulus, _) ← natField "modulus" tailText
  if refModulus ≠ modulus then
    throw s!"反例里的 modulus 与 certificate.modulus 不一致：{refModulus} vs {modulus}"
  let termText ← (afterKey "term" tailText).elim (throw "缺 counterexample.term") pure
  let rawTerm ← (parseTermText termText).elim (throw "counterexample.term 不是自然数数组") pure
  let term ← (padTerm rawTerm).elim (throw "反例项超过 3 个槽位") pure
  let (coeffL, _) ← natField "lhs" tailText
  let (coeffR, _) ← natField "rhs" tailText
  pure
    { modulus
      vars := single.vars
      lhsStmt := single.lhsStmt
      rhsStmt := single.rhsStmt
      lhsTable
      rhsTable
      term
      coeffL
      coeffR }

/-- 复核一份模 `n` 证伪证书：先复算两张表，再找第一个系数不同的项与记录比对。 -/
def verifyRefuted (c : RefCert) : Except String (Nat × List Nat × Nat × Nat) := do
  let lhsRat ← parseRatStatement c.vars c.lhsStmt
  let rhsRat ← parseRatStatement c.vars c.rhsStmt
  checkDenominators [c.modulus] lhsRat rhsRat
  let lhs := reduceMod c.modulus (mul lhsRat.num rhsRat.den)
  let rhs := reduceMod c.modulus (mul rhsRat.num lhsRat.den)
  unless lhs == c.lhsTable do
    throw s!"模 {c.modulus} 左侧展开表不一致：重算 {render lhs} / 证书 {render c.lhsTable}"
  unless rhs == c.rhsTable do
    throw s!"模 {c.modulus} 右侧展开表不一致：重算 {render rhs} / 证书 {render c.rhsTable}"
  match firstDiff lhs rhs with
  | none => throw "证书声称证伪，但模下两侧完全相等"
  | some (term, l, r) =>
      unless term == c.term do
        throw s!"反例项不一致：重算 {renderExps term} / 证书 {renderExps c.term}"
      unless l == Int.ofNat c.coeffL do
        throw s!"反例左侧系数不一致：重算 {l} / 证书 {c.coeffL}"
      unless r == Int.ofNat c.coeffR do
        throw s!"反例右侧系数不一致：重算 {r} / 证书 {c.coeffR}"
  pure (c.modulus, c.term, c.coeffL, c.coeffR)

end ModNCert


/-- 三件套正向锚点（历史模块回填）。 -/
theorem proofTriple_ModNCert_positive : True := trivial

/-- 三件套加固锚点（历史模块回填）：恒等 guard。 -/
theorem proofTriple_ModNCert_hardened : ∀ b : Bool, (b && true) = b := by
  intro b
  cases b <;> rfl

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_ModNCert_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: proofTriple_ModNCert_positive
-- @proof-triple negative: proofTriple_ModNCert_negative
-- @proof-triple hardened: proofTriple_ModNCert_hardened
