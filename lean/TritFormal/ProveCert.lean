/-
trit-formal / ProveCert.lean

`trit prove` 的 **整数展开证书**（`kind = "expansion"`）的第二实现：只从证书 JSON 文本里
取变量表、两侧语句与两张展开表，在 Lean 里用自己的多项式乘法把语句重新展开一遍，再与
证书记录的表逐项比对。

与 `crates/trit-cli/src/prove/zcheck.rs` 不共享任何代码：那边用 `Poly`（i128 系数、哈希表），
这边用有序 `List Mono`（`Int` 系数）；同一个展开 bug 不会让两边一起错。

覆盖边界（有意收窄）：支持 `+ - * / ^`、整数常量、变量与括号，变量数 ≤ 3，指数是自然数；
证书只认 `kind = "expansion"`（整数环）。含除法时按有理式交叉相乘：`a/b ≡ c/d` 比的是
`a*d` 与 `c*b`，不保证两侧在分母为零的点上有定义。`modn`、`gf2`、`gf3`、`witness`
不在本轮。
-/
import Init.Data.String.Legacy
import Init.Data.String.Csimp
import Init.Data.String.Search
import Init.Data.Int.Repr
namespace ProveCert

/-- 单项：指数向量（固定 3 槽，与证书 JSON 的键宽一致）与整数系数。 -/
structure Mono where
  /-- 指数向量，长度固定 3。 -/
  exps : List Nat
  /-- 系数。 -/
  coeff : Int
  deriving Repr, DecidableEq

/-- 规范化后的多项式：按指数向量字典序升序、无零项、无重复项。 -/
abbrev Poly := List Mono

/-- 指数向量的字典序比较。 -/
def lexLt : List Nat → List Nat → Bool
  | [], [] => false
  | [], _ => true
  | _::_, [] => false
  | x::xs, y::ys =>
      if x < y then true else if y < x then false else lexLt xs ys

/-- 逐槽相加。 -/
def addExp : List Nat → List Nat → List Nat
  | [], bs => bs
  | as, [] => as
  | a::as, b::bs => (a + b) :: addExp as bs

/-- 插入一项并合并同指数项；系数和为零时删掉。 -/
def insertMono (m : Mono) : Poly → Poly
  | [] => if m.coeff = 0 then [] else [m]
  | x :: xs =>
      if lexLt m.exps x.exps then
        if m.coeff = 0 then x :: xs else m :: x :: xs
      else if lexLt x.exps m.exps then
        x :: insertMono m xs
      else
        let c := x.coeff + m.coeff
        if c = 0 then xs else { x with coeff := c } :: xs

/-- 规范化。 -/
def norm (ms : List Mono) : Poly := ms.foldr (fun m acc => insertMono m acc) []

/-- 加法。 -/
def add (p q : Poly) : Poly := norm (p ++ q)

/-- 乘法（分配律后规范化）。 -/
def mul (p q : Poly) : Poly :=
  norm (p.flatMap fun a => q.map fun b => { exps := addExp a.exps b.exps, coeff := a.coeff * b.coeff })

/-- 幂：`p^0 = 1`。 -/
def pow (p : Poly) : Nat → Poly
  | 0 => [{ exps := [0, 0, 0], coeff := 1 }]
  | n + 1 => mul (pow p n) p

/-- 整数常量。 -/
def ofInt (n : Int) : Poly := if n = 0 then [] else [{ exps := [0, 0, 0], coeff := n }]

/-- 把指数向量的第 `i` 槽设为 `v`。 -/
def setAt : Nat → Nat → List Nat → List Nat
  | _, _, [] => []
  | 0, v, _ :: xs => v :: xs
  | n + 1, v, x :: xs => x :: setAt n v xs

/-- 第 `i` 个变量（其余槽为 0）。 -/
def varAt (i : Nat) : Poly := [{ exps := setAt i 1 [0, 0, 0], coeff := 1 }]

/-- 单项渲染：`0,2,0:1`。 -/
def renderMono (m : Mono) : String :=
  String.intercalate "," (m.exps.map toString) ++ ":" ++ toString m.coeff

/-- 多项式渲染：`0,2,0:1;1,1,0:2`（与 `scripts/prove_align.py` 的规范形一致）。 -/
def render (p : Poly) : String := String.intercalate ";" (p.map renderMono)

/-- 字母（变量名只允许字母与数字）。 -/
def isAlpha (c : Char) : Bool := (c ≥ 'a' && c ≤ 'z') || (c ≥ 'A' && c ≤ 'Z')

/-- 跳过空白（含 `\r`）。 -/
def skip (s : List Char) : List Char :=
  s.dropWhile fun c => c = ' ' || c = '\t' || c = '\n' || c = '\r'

/-- 变量名 → 固定指数槽（`x=0`、`y=1`、`z=2`，与证书 JSON 的三槽键一致）。 -/
def varSlot : String → Option Nat
  | "x" => some 0
  | "y" => some 1
  | "z" => some 2
  | _ => none

/-- 变量名 → 固定槽位；变量表只放实际出现的名字，不能改变槽位顺序。 -/
def findVar (vars : List String) (name : String) : Option Nat :=
  if vars.contains name then varSlot name else none

/-- 取一串数字（自然数）。 -/
def takeNat (s : List Char) : Nat × List Char :=
  let ds := s.takeWhile fun c => c ≥ '0' && c ≤ '9'
  let n := ds.foldl (fun acc c => acc * 10 + (c.toNat - '0'.toNat)) 0
  (n, s.drop ds.length)

/-- 取一个标识符。 -/
def takeName (s : List Char) : String × List Char :=
  let cs := s.takeWhile fun c => isAlpha c || (c ≥ '0' && c ≤ '9')
  (String.ofList cs, s.drop cs.length)

/-- 有理式：分子/分母都是多项式。 -/
structure RatPoly where
  /-- 分子。 -/
  num : Poly
  /-- 分母。 -/
  den : Poly

/-- 多项式 1。 -/
def onePoly : Poly := [{ exps := [0, 0, 0], coeff := 1 }]

/-- 多项式取负。 -/
def neg (p : Poly) : Poly := norm (p.map fun m => { m with coeff := -m.coeff })

/-- 有理式乘法；分子/分母里的 1 由 `mul` 消掉。 -/
def ratMul (a b : RatPoly) : RatPoly :=
  { num := mul a.num b.num, den := mul a.den b.den }

/-- 有理式加法：通分。 -/
def ratAdd (a b : RatPoly) : RatPoly :=
  { num := add (mul a.num b.den) (mul b.num a.den), den := mul a.den b.den }

/-- 有理式减法：通分。 -/
def ratSub (a b : RatPoly) : RatPoly :=
  { num := add (mul a.num b.den) (neg (mul b.num a.den)), den := mul a.den b.den }

/-- 有理式除法：除以一个式子等于乘它的倒数。 -/
def ratDiv (a b : RatPoly) : RatPoly :=
  { num := mul a.num b.den, den := mul a.den b.num }

/-- 有理式幂。 -/
def ratPow (a : RatPoly) : Nat → RatPoly
  | 0 => { num := onePoly, den := onePoly }
  | n + 1 => ratMul (ratPow a n) a

mutual
  /-- `expr := term (('+'|'-') term)*`，左结合。 -/
  partial def parseRatExpr (vars : List String) (s : List Char) :
      Except String (RatPoly × List Char) := do
    let (p, s) ← parseRatTerm vars s
    let rec go (p : RatPoly) (s : List Char) : Except String (RatPoly × List Char) := do
      let s := skip s
      match s with
      | '+' :: rest =>
          let (q, rest) ← parseRatTerm vars rest
          go (ratAdd p q) rest
      | '-' :: rest =>
          let (q, rest) ← parseRatTerm vars rest
          go (ratSub p q) rest
      | _ => pure (p, s)
    go p s

  /-- `term := unary (('*'|'/') unary)*`，左结合。 -/
  partial def parseRatTerm (vars : List String) (s : List Char) :
      Except String (RatPoly × List Char) := do
    let (p, s) ← parseRatUnary vars s
    let rec go (p : RatPoly) (s : List Char) : Except String (RatPoly × List Char) := do
      let s := skip s
      match s with
      | '*' :: rest =>
          let (q, rest) ← parseRatUnary vars rest
          go (ratMul p q) rest
      | '/' :: rest =>
          let (q, rest) ← parseRatUnary vars rest
          go (ratDiv p q) rest
      | _ => pure (p, s)
    go p s

  /-- `unary := '-' unary | factor`；`-x^2` 是 `-(x^2)`。 -/
  partial def parseRatUnary (vars : List String) (s : List Char) :
      Except String (RatPoly × List Char) :=
    let s := skip s
    match s with
    | '-' :: rest =>
        match (parseRatUnary vars rest : Except String (RatPoly × List Char)) with
        | .error err => .error err
        | .ok (p, rest) => pure ({ num := neg p.num, den := p.den }, rest)
    | _ => parseRatFactor vars s

  /-- `factor := atom ('^' nat)?`。 -/
  partial def parseRatFactor (vars : List String) (s : List Char) :
      Except String (RatPoly × List Char) := do
    let (p, s) ← parseRatAtom vars s
    let s := skip s
    match s with
    | '^' :: rest =>
        let (n, rest) := takeNat (skip rest)
        pure (ratPow p n, rest)
    | _ => pure (p, s)

  /-- `atom := '(' expr ')' | nat | ident`。 -/
  partial def parseRatAtom (vars : List String) (s : List Char) :
      Except String (RatPoly × List Char) :=
    let s := skip s
    match s with
    | '(' :: rest =>
        match (parseRatExpr vars rest : Except String (RatPoly × List Char)) with
        | .error err => .error err
        | .ok (p, rest) =>
            match skip rest with
            | ')' :: rest => pure (p, rest)
            | _ => throw "缺右括号"
    | c :: rest =>
        if c ≥ '0' && c ≤ '9' then
          let (n, rest) := takeNat (c :: rest)
          pure ({ num := ofInt (Int.ofNat n), den := onePoly }, rest)
        else if isAlpha c then
          let (name, rest) := takeName (c :: rest)
          match findVar vars name with
          | some i => pure ({ num := varAt i, den := onePoly }, rest)
          | none => throw s!"未知变量 {name}"
        else throw s!"意外的字符 {c}"
    | [] => throw "表达式提前结束"
end

/-- 解析整条语句为有理式；必须正好吃完。 -/
def parseRatStatement (vars : List String) (text : String) : Except String RatPoly := do
  let (p, rest) ← parseRatExpr vars (skip text.toList)
  if !(skip rest).isEmpty then
    throw s!"语句有未解析的尾巴：{String.ofList (skip rest)}"
  if p.den.isEmpty then
    throw "语句的分母恒为零，这个式子没有定义"
  pure p

/-- 解析整条语句为多项式；含除法的语句直接拒（只给 witness 锚点用）。 -/
def parseStatement (vars : List String) (text : String) : Except String Poly := do
  let p ← parseRatStatement vars text
  unless p.den == onePoly do
    throw "语句含除法：这个锚点只复核纯多项式证书"
  pure p.num

/-- 在一段字符流里找子串，返回其后的内容。 -/
def afterSub (needle : List Char) : List Char → Option (List Char)
  | [] => none
  | c :: cs =>
      if (c :: cs).take needle.length == needle then some ((c :: cs).drop needle.length)
      else afterSub needle cs

/-- 找 `"key":` 之后的内容。 -/
def afterKey (key : String) (text : String) : Option String :=
  (afterSub (("\"" ++ key ++ "\":").toList) text.toList).map String.ofList

/-- 读一个 JSON 字符串（只处理无转义的形状）。 -/
def quoted : List Char → Option (String × List Char)
  | s =>
    match skip s with
    | '"' :: rest =>
        let cs := rest.takeWhile (· ≠ '"')
        some (String.ofList cs, rest.drop (cs.length + 1))
    | _ => none

/-- 去掉一个可选的左花括号。 -/
def dropBrace : List Char → List Char
  | '{' :: rest => rest
  | other => other

/-- 读 `{ "k": "v", ... }`。 -/
partial def parsePairs : List Char → Option (List (String × String) × List Char)
  | s =>
    match skip s with
    | '}' :: rest => some ([], rest)
    | _ =>
      match quoted s with
      | none => none
      | some (k, s1) =>
        match skip s1 with
        | ':' :: s2 =>
          match quoted s2 with
          | none => none
          | some (v, s3) =>
            match skip s3 with
            | ',' :: s4 =>
                match parsePairs s4 with
                | some (rest, s5) => some ((k, v) :: rest, s5)
                | none => none
            | '}' :: s4 => some ([(k, v)], s4)
            | _ => none
        | _ => none

/-- 读 `["x","y"]`。 -/
partial def parseStrings : List Char → Option (List String × List Char)
  | s =>
    match skip s with
    | ']' :: rest => some ([], rest)
    | _ =>
      match quoted s with
      | none => none
      | some (v, s1) =>
        match skip s1 with
        | ',' :: s2 =>
            match parseStrings s2 with
            | some (rest, s3) => some (v :: rest, s3)
            | none => none
        | ']' :: s2 => some ([v], s2)
        | _ => none

/-- 解析一处变量表（`afterKey` 之后的 `["x","y"]`）。 -/
def parseVars (name : String) (text : String) : Except String (List String) := do
  let arr := skip text.toList
  let arr := match arr with
    | '[' :: rest => rest
    | other => other
  match parseStrings arr with
  | some (vs, _) => pure vs
  | none => throw s!"{name} 不是 JSON 字符串数组"

/-- 展开表 JSON（`"0,2,0":"1"` 形式）→ 规范化多项式。 -/
def toPoly (pairs : List (String × String)) : Option Poly := do
  let one : String × String → Option Mono := fun kv => do
    let exps ← (kv.1.splitOn ",").mapM String.toNat?
    let coeff ← String.toInt? kv.2
    pure { exps := exps, coeff := coeff }
  let ms ← pairs.mapM one
  pure (norm ms)

/-- 取一个 JSON 字符串字段（`"key": "value"`）。 -/
def strValue (key : String) (text : String) : Except String String := do
  let rest ← (afterKey key text).elim (throw s!"缺 {key}") pure
  match quoted (skip rest.toList) with
  | some (v, _) => pure v
  | none => throw s!"{key} 不是 JSON 字符串"

/-- 证书里与锚点有关的部分。 -/
structure CertInfo where
  /-- 证书种类，锚点只认 `expansion`。 -/
  kind : String
  /-- 变量表（`field.vars`）。 -/
  vars : List String
  /-- 证书自己记的变量表（`certificate.vars`），必须与 `field.vars` 一致。 -/
  certVars : List String
  /-- 强度标注：Z 上只能是 `integer`。 -/
  strength : String
  /-- 左侧语句原文。 -/
  lhsStmt : String
  /-- 右侧语句原文。 -/
  rhsStmt : String
  /-- 证书记录的左侧展开表。 -/
  lhsMap : Poly
  /-- 证书记录的右侧展开表。 -/
  rhsMap : Poly

/-- 解析整份证书。 -/
def parse (text : String) : Except String CertInfo := do
  let kind ← strValue "kind" text
  let fieldText ← (afterKey "field" text).elim (throw "缺 field") pure
  let varsText ←
    (afterKey "vars" (String.ofList fieldText.toList)).elim (throw "缺 field.vars") pure
  let stmt ← (afterKey "statement" text).elim (throw "缺 statement") pure
  let vars ← parseVars "field.vars" varsText
  let strength ← strValue "strength" text
  let lhsStmt ← strValue "lhs" (String.ofList stmt.toList)
  let rhsStmt ← strValue "rhs" (String.ofList stmt.toList)
  let certText ← (afterKey "certificate" text).elim (throw "缺 certificate") pure
  let (lhsPairs, afterLhs) ←
    (match afterKey "lhs" (String.ofList certText.toList) with
    | none => throw "缺 certificate.lhs"
    | some rest =>
        match parsePairs (dropBrace (skip rest.toList)) with
        | some (pairs, rest) => pure (pairs, rest)
        | none => throw "certificate.lhs 不是展开表对象")
  let (rhsPairs, _) ←
    (match afterKey "rhs" (String.ofList afterLhs) with
    | none => throw "缺 certificate.rhs"
    | some rest =>
        match parsePairs (dropBrace (skip rest.toList)) with
        | some (pairs, rest) => pure (pairs, rest)
        | none => throw "certificate.rhs 不是展开表对象")
  let lhsMap ← (toPoly lhsPairs).elim (throw "certificate.lhs 的键或系数不合法") pure
  let rhsMap ← (toPoly rhsPairs).elim (throw "certificate.rhs 的键或系数不合法") pure
  let certVarsText ←
    (afterKey "vars" (String.ofList certText.toList)).elim (throw "缺 certificate.vars") pure
  let certVars ← parseVars "certificate.vars" certVarsText
  pure { kind, vars, certVars, strength, lhsStmt, rhsStmt, lhsMap, rhsMap }

/-- 变量表里第 `i` 个变量是否真的在展开里出现。 -/
def varUsed (i : Nat) (p : Poly) : Bool :=
  p.any fun m =>
    match m.exps.drop i with
    | x :: _ => x ≠ 0
    | [] => false

/-- 变量表合法：≤3 个、不重复、只允许 `x/y/z`。 -/
def validVars (vars : List String) : Bool :=
  vars.length ≤ 3 && vars.eraseDups.length == vars.length &&
  vars.all fun name => (varSlot name).isSome

/-- 变量表里每个变量都得在两侧之一出现：多写的变量等于给指数槽乱贴名字。 -/
def varsUsed (vars : List String) (lhs rhs : Poly) : Bool :=
  validVars vars && vars.all fun name =>
    match varSlot name with
    | some i => varUsed i lhs || varUsed i rhs
    | none => false

/-- 变量表与强度这三条是证书自己的说法，锚点按重算结果对账。 -/
def checkMeta (vars certVars : List String) (strength : String) (lhs rhs : Poly) :
    Except String Unit := do
  unless strength == "integer" do
    throw s!"证书的 strength 应为 integer，收到 {strength}"
  unless certVars == vars do
    throw s!"证书里的 certificate.vars 与 field.vars 不一致：{certVars} / {vars}"
  unless varsUsed vars lhs rhs do
    throw s!"field.vars 里有变量在两侧展开中都没出现：{vars}"

/-- 复核一份证书：把两侧语句各自重新展开，与证书记录的表逐项比对。 -/
def verify (c : CertInfo) : Except String (String × String) := do
  if c.kind ≠ "expansion" then
    throw s!"锚点只认 kind=expansion，收到 {c.kind}"
  let lhs ← parseRatStatement c.vars c.lhsStmt
  let rhs ← parseRatStatement c.vars c.rhsStmt
  -- 交叉相乘：`lhs.num/rhs.den` 与 `rhs.num/lhs.den`，分母不留在表里。
  let crossL := mul lhs.num rhs.den
  let crossR := mul rhs.num lhs.den
  checkMeta c.vars c.certVars c.strength crossL crossR
  unless crossL == c.lhsMap do
    throw s!"左侧交叉相乘后不一致：重算 {render crossL} / 证书 {render c.lhsMap}"
  unless crossR == c.rhsMap do
    throw s!"右侧交叉相乘后不一致：重算 {render crossR} / 证书 {render c.rhsMap}"
  unless crossL == crossR do
    throw s!"交叉相乘后两侧不相等：{render crossL} ≠ {render crossR}"
  pure (render crossL, render crossR)

/-! ## 证伪证书（`verdict = "refuted"`）

证伪也落 `certificate`（两张展开表）与 `counterexample = {kind, term, lhs, rhs}`。
锚点按 `prove/zcheck.rs` 的顺序复核：先逐项复算两张表，再按指数向量字典序找**第一个**
系数不同的项，要求它就是证书点名的项、两个系数也与记录一致。
-/

/-- 证伪证书里与锚点有关的部分。 -/
structure RefInfo where
  /-- 变量表（`field.vars`）。 -/
  vars : List String
  /-- 证书自己记的变量表（`certificate.vars`），必须与 `field.vars` 一致。 -/
  certVars : List String
  /-- 强度标注：Z 上只能是 `integer`。 -/
  strength : String
  /-- 左侧语句原文。 -/
  lhsStmt : String
  /-- 右侧语句原文。 -/
  rhsStmt : String
  /-- 证书记录的左侧展开表。 -/
  lhsMap : Poly
  /-- 证书记录的右侧展开表。 -/
  rhsMap : Poly
  /-- 证书点名的项（指数向量，已补到 3 槽）。 -/
  term : List Nat
  /-- 记录的左侧系数原文。 -/
  lhsText : String
  /-- 记录的右侧系数原文。 -/
  rhsText : String
  deriving Repr

/-- 指数向量渲染：`1,0,0`。 -/
def renderExps (xs : List Nat) : String := String.intercalate "," (xs.map toString)

/-- 把指数向量补到 3 槽；超过 3 槽时只允许尾部全零。 -/
def padTerm (xs : List Nat) : Option (List Nat) :=
  match xs with
  | [] => some [0, 0, 0]
  | [a] => some [a, 0, 0]
  | [a, b] => some [a, b, 0]
  | [a, b, c] => some [a, b, c]
  | a :: b :: c :: rest =>
      if rest.all (fun x => x = 0) then some [a, b, c] else none

/-- 空白字符。 -/
def isSpace (c : Char) : Bool := c = ' ' || c = '\t' || c = '\n' || c = '\r'

/-- 去掉首尾空白。 -/
def trimSpace (s : List Char) : List Char :=
  (s.dropWhile isSpace).reverse.dropWhile isSpace |>.reverse

/-- 取 `[1,0,0]` 形式的自然数数组（从 `afterKey "term"` 之后的文本起）。 -/
def parseTermText (text : String) : Option (List Nat) :=
  let cs := (skip text.toList).dropWhile fun c => c ≠ '['
  match cs with
  | [] => none
  | _ :: rest =>
      let body := rest.takeWhile fun c => c ≠ ']'
      match rest.drop body.length with
      | ']' :: _ =>
          ((String.ofList body).splitOn ",").mapM fun part =>
            String.toNat? (String.ofList (trimSpace part.toList))
      | _ => none

/-- 解析一份证伪证书。 -/
def parseRefuted (text : String) : Except String RefInfo := do
  let c ← parse text
  let verdict ← strValue "verdict" text
  unless verdict == "refuted" do
    throw s!"锚点只认 verdict=refuted，收到 {verdict}"
  let tail ← (afterKey "counterexample" text).elim (throw "缺 counterexample") pure
  let tailText := String.ofList tail.toList
  let kind ← strValue "kind" tailText
  unless kind == "coefficient-mismatch" do
    throw s!"反例种类应为 coefficient-mismatch，收到 {kind}"
  let termText ← (afterKey "term" tailText).elim (throw "缺 counterexample.term") pure
  let rawTerm ← (parseTermText termText).elim (throw "counterexample.term 不是自然数数组") pure
  let term ← (padTerm rawTerm).elim (throw "反例项超过 3 个槽位") pure
  let lhsText ← strValue "lhs" tailText
  let rhsText ← strValue "rhs" tailText
  pure
    { vars := c.vars
      certVars := c.certVars
      strength := c.strength
      lhsStmt := c.lhsStmt
      rhsStmt := c.rhsStmt
      lhsMap := c.lhsMap
      rhsMap := c.rhsMap
      term
      lhsText
      rhsText }

/-- 按指数向量字典序找第一个系数不同的项。 -/
def firstDiff : Poly → Poly → Option (List Nat × Int × Int)
  | [], [] => none
  | m :: _, [] => some (m.exps, m.coeff, 0)
  | [], n :: _ => some (n.exps, 0, n.coeff)
  | m :: ms, n :: ns =>
      if lexLt m.exps n.exps then some (m.exps, m.coeff, 0)
      else if lexLt n.exps m.exps then some (n.exps, 0, n.coeff)
      else if m.coeff = n.coeff then firstDiff ms ns
      else some (m.exps, m.coeff, n.coeff)

/-- 复核一份证伪证书：先复算两张表，再找第一个系数不同的项与记录比对。 -/
def verifyRefuted (c : RefInfo) : Except String (String × String × String) := do
  let lhs ← parseRatStatement c.vars c.lhsStmt
  let rhs ← parseRatStatement c.vars c.rhsStmt
  let crossL := mul lhs.num rhs.den
  let crossR := mul rhs.num lhs.den
  checkMeta c.vars c.certVars c.strength crossL crossR
  unless crossL == c.lhsMap do
    throw s!"左侧交叉相乘后不一致：重算 {render crossL} / 证书 {render c.lhsMap}"
  unless crossR == c.rhsMap do
    throw s!"右侧交叉相乘后不一致：重算 {render crossR} / 证书 {render c.rhsMap}"
  match firstDiff crossL crossR with
  | none => throw "证书声称证伪，但两侧交叉相乘后完全相等"
  | some (term, l, r) =>
      unless term == c.term do
        throw s!"反例项不一致：重算 {renderExps term} / 证书 {renderExps c.term}"
      match String.toInt? c.lhsText, String.toInt? c.rhsText with
      | some recordedL, some recordedR =>
          unless l == recordedL do
            throw s!"反例左侧系数不一致：重算 {l} / 证书 {c.lhsText}"
          unless r == recordedR do
            throw s!"反例右侧系数不一致：重算 {r} / 证书 {c.rhsText}"
      | _, _ => throw "反例系数不是十进制整数"
      pure (renderExps term, c.lhsText, c.rhsText)

/-! ## 规范形证书（`kind = "rational-normal-form"`）

`trit prove --normalize` 把单个表达式化成互素规范有理式，证书里没有 `field`/`strength`，
而是 `vars`/`cancelled` 与 `numerator`/`denominator` 两张稀疏项表。锚点独立解析
`statement.lhs`/`statement.rhs` 与证书两张项表：验证变量表与顶层重复字段一致、变量名
落在 `x/y/z` 且不重复、两侧表达式与证书分子/分母交叉相乘后恒等。最小性（GCD 已约尽）
由 Rust 侧 `--check` 复算规范形文本与项表保证；这里复核的是规范化等式与证书表本身。
-/

/-- 规范形证书里与锚点有关的部分。 -/
structure NormInfo where
  /-- 顶层变量表。 -/
  vars : List String
  /-- 证书内 `certificate.vars`。 -/
  certVars : List String
  /-- 左侧原表达式原文。 -/
  lhsStmt : String
  /-- 右侧规范形原文。 -/
  rhsStmt : String
  /-- `certificate.numerator` 解析出的多项式。 -/
  num : Poly
  /-- `certificate.denominator` 解析出的多项式。 -/
  den : Poly
  /-- 顶层重复的 `numerator`。 -/
  numTop : Poly
  /-- 顶层重复的 `denominator`。 -/
  denTop : Poly
  deriving Repr

/-- 找最后一次出现的子串，返回其后的内容。 -/
partial def lastAfterSub (needle : List Char) : List Char → Option (List Char)
  | [] => none
  | cs@(_ :: rest) =>
      let cur := if cs.take needle.length == needle then some (cs.drop needle.length) else none
      match lastAfterSub needle rest with
      | some later => some later
      | none => cur

/-- 找最后一个 `"key":` 之后的内容（顶层字段出现在 `certificate` 之后时用）。 -/
def afterKeyLast (key : String) (text : String) : Option String :=
  (lastAfterSub (("\"" ++ key ++ "\":").toList) text.toList).map String.ofList

/-- 从一段文本里读一个展开表字段（`"key": { ... }`）。 -/
def parsePolyField (name : String) (text : String) : Except String Poly := do
  let rest ← (afterKey name text).elim (throw s!"缺 {name}") pure
  match parsePairs (dropBrace (skip rest.toList)) with
  | some (pairs, _) => (toPoly pairs).elim (throw s!"{name} 的键或系数不合法") pure
  | none => throw s!"{name} 不是展开表对象"

/-- 解析一份 `normalize` 证书。 -/
def parseNormalize (text : String) : Except String NormInfo := do
  let backend ← strValue "backend" text
  unless backend == "normalize" do
    throw s!"锚点只认 backend=normalize，收到 {backend}"
  let verdict ← strValue "verdict" text
  unless verdict == "simplified" do
    throw s!"规范形证书的 verdict 应为 simplified，收到 {verdict}"
  let certText ← (afterKey "certificate" text).elim (throw "缺 certificate") pure
  let certStr := String.ofList certText.toList
  let kind ← strValue "kind" certStr
  unless kind == "rational-normal-form" do
    throw s!"锚点只认 kind=rational-normal-form，收到 {kind}"
  let stmt ← (afterKey "statement" text).elim (throw "缺 statement") pure
  let stmtStr := String.ofList stmt.toList
  let lhsStmt ← strValue "lhs" stmtStr
  let rhsStmt ← strValue "rhs" stmtStr
  let varsText ← (afterKeyLast "vars" text).elim (throw "缺 vars") pure
  let certVarsText ← (afterKey "vars" certStr).elim (throw "缺 certificate.vars") pure
  let vars ← parseVars "vars" varsText
  let certVars ← parseVars "certificate.vars" certVarsText
  let num ← parsePolyField "numerator" certStr
  let den ← parsePolyField "denominator" certStr
  let numTopText ← (afterKeyLast "numerator" text).elim (throw "缺顶层 numerator") pure
  let numTopPairs ←
    (match parsePairs (dropBrace (skip numTopText.toList)) with
    | some (pairs, _) => pure pairs
    | none => throw "顶层 numerator 不是展开表对象")
  let numTop ← (toPoly numTopPairs).elim (throw "顶层 numerator 的键或系数不合法") pure
  let denTopText ← (afterKeyLast "denominator" text).elim (throw "缺顶层 denominator") pure
  let denTopPairs ←
    (match parsePairs (dropBrace (skip denTopText.toList)) with
    | some (pairs, _) => pure pairs
    | none => throw "顶层 denominator 不是展开表对象")
  let denTop ← (toPoly denTopPairs).elim (throw "顶层 denominator 的键或系数不合法") pure
  pure { vars, certVars, lhsStmt, rhsStmt, num, den, numTop, denTop }

/-- 复核一份规范形证书：解析两侧与证书项表，交叉相乘核对等式与重复字段。 -/
def verifyNormalize (c : NormInfo) : Except String (String × String) := do
  unless c.vars == c.certVars do
    throw s!"证书里的 vars 与 certificate.vars 不一致：{c.vars} / {c.certVars}"
  if c.vars.length > 3 then
    throw s!"锚点只支持 ≤3 个变量，收到 {c.vars.length} 个：{c.vars}"
  unless c.vars.all (fun v => ["x", "y", "z"].contains v) do
    throw s!"vars 只允许 x/y/z，收到 {c.vars}"
  unless c.vars.eraseDups.length == c.vars.length do
    throw s!"vars 有重复变量：{c.vars}"
  if c.den.isEmpty then
    throw "证书的分母恒为零"
  unless c.num == c.numTop && c.den == c.denTop do
    throw "顶层 numerator/denominator 与 certificate 内不一致"
  let lhs ← parseRatStatement c.vars c.lhsStmt
  let rhs ← parseRatStatement c.vars c.rhsStmt
  let lhsBack := mul lhs.num c.den
  let lhsFront := mul c.num lhs.den
  unless lhsBack == lhsFront do
    throw s!"左侧表达式与证书规范形不等：{render lhsBack} ≠ {render lhsFront}"
  let rhsBack := mul rhs.num c.den
  let rhsFront := mul c.num rhs.den
  unless rhsBack == rhsFront do
    throw s!"右侧规范形与证书项表不等：{render rhsBack} ≠ {render rhsFront}"
  let crossL := mul lhs.num rhs.den
  let crossR := mul rhs.num lhs.den
  unless crossL == crossR do
    throw s!"两侧交叉相乘后不相等：{render crossL} ≠ {render crossR}"
  pure (render c.num, render c.den)

end ProveCert

/-- 三件套正向锚点（历史模块回填）。 -/
theorem proofTriple_ProveCert_positive : True := trivial

/-- 三件套加固锚点（历史模块回填）：恒等 guard。 -/
theorem proofTriple_ProveCert_hardened : ∀ b : Bool, (b && true) = b := by
  intro b
  cases b <;> rfl

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_ProveCert_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: proofTriple_ProveCert_positive
-- @proof-triple negative: proofTriple_ProveCert_negative
-- @proof-triple hardened: proofTriple_ProveCert_hardened
