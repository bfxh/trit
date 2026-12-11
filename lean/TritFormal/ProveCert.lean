/-
trit-formal / ProveCert.lean

`trit prove` 的 **整数展开证书**（`kind = "expansion"`）的第二实现：只从证书 JSON 文本里
取变量表、两侧语句与两张展开表，在 Lean 里用自己的多项式乘法把语句重新展开一遍，再与
证书记录的表逐项比对。

与 `crates/trit-cli/src/prove/zcheck.rs` 不共享任何代码：那边用 `Poly`（i128 系数、哈希表），
这边用有序 `List Mono`（`Int` 系数）；同一个展开 bug 不会让两边一起错。

覆盖边界（有意收窄）：只支持 `+ * ^`、整数常量、变量与括号，变量数 ≤ 3，指数是自然数；
证书只认 `kind = "expansion"`（整数环）。`modn`、`gf2`、`gf3`、`witness` 与有理式交叉相乘
不在本轮，遇到直接报错而不是假装通过。
-/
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

/-- 变量名 → 下标。 -/
def findVar (vars : List String) (name : String) : Option Nat :=
  let rec go : List String → Nat → Option Nat
    | [], _ => none
    | v :: vs, i => if v = name then some i else go vs (i + 1)
  go vars 0

/-- 取一串数字（自然数）。 -/
def takeNat (s : List Char) : Nat × List Char :=
  let ds := s.takeWhile fun c => c ≥ '0' && c ≤ '9'
  let n := ds.foldl (fun acc c => acc * 10 + (c.toNat - '0'.toNat)) 0
  (n, s.drop ds.length)

/-- 取一个标识符。 -/
def takeName (s : List Char) : String × List Char :=
  let cs := s.takeWhile fun c => isAlpha c || (c ≥ '0' && c ≤ '9')
  (String.ofList cs, s.drop cs.length)

mutual
  /-- `expr := term ('+' term)*`。 -/
  partial def parseExpr (vars : List String) (s : List Char) : Except String (Poly × List Char) := do
    let (p, s) ← parseTerm vars s
    let s := skip s
    match s with
    | '+' :: rest =>
        let (q, rest) ← parseExpr vars rest
        pure (add p q, rest)
    | _ => pure (p, s)

  /-- `term := factor ('*' factor)*`。 -/
  partial def parseTerm (vars : List String) (s : List Char) : Except String (Poly × List Char) := do
    let (p, s) ← parseFactor vars s
    let rec go (p : Poly) (s : List Char) : Except String (Poly × List Char) := do
      let s := skip s
      match s with
      | '*' :: rest =>
          let (q, rest) ← parseFactor vars rest
          go (mul p q) rest
      | _ => pure (p, s)
    go p s

  /-- `factor := atom ('^' nat)?`。 -/
  partial def parseFactor (vars : List String) (s : List Char) : Except String (Poly × List Char) := do
    let (p, s) ← parseAtom vars s
    let s := skip s
    match s with
    | '^' :: rest =>
        let (n, rest) := takeNat (skip rest)
        pure (pow p n, rest)
    | _ => pure (p, s)

  /-- `atom := '(' expr ')' | nat | ident`。 -/
  partial def parseAtom (vars : List String) (s : List Char) : Except String (Poly × List Char) :=
    let s := skip s
    match s with
    | '(' :: rest =>
        match (parseExpr vars rest : Except String (Poly × List Char)) with
        | .error err => .error err
        | .ok (p, rest) =>
            match skip rest with
            | ')' :: rest => pure (p, rest)
            | _ => throw "缺右括号"
    | c :: rest =>
        if c ≥ '0' && c ≤ '9' then
          let (n, rest) := takeNat (c :: rest)
          pure (ofInt (Int.ofNat n), rest)
        else if isAlpha c then
          let (name, rest) := takeName (c :: rest)
          match findVar vars name with
          | some i => pure (varAt i, rest)
          | none => throw s!"未知变量 {name}"
        else throw s!"意外的字符 {c}"
    | [] => throw "表达式提前结束"
end

/-- 解析整条语句；必须正好吃完。 -/
def parseStatement (vars : List String) (text : String) : Except String Poly := do
  let (p, rest) ← parseExpr vars (skip text.toList)
  if (skip rest).isEmpty then pure p else throw s!"语句有未解析的尾巴：{String.ofList (skip rest)}"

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
  /-- 变量表。 -/
  vars : List String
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
  let varsText ← (afterKey "vars" text).elim (throw "缺 field.vars") pure
  let stmt ← (afterKey "statement" text).elim (throw "缺 statement") pure
  let varsArr := skip varsText.toList
  let varsArr := match varsArr with
    | '[' :: rest => rest
    | other => other
  let vars ← (match parseStrings varsArr with
    | some (vs, _) => pure vs
    | none => throw "变量表不是 JSON 字符串数组")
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
  pure { kind, vars, lhsStmt, rhsStmt, lhsMap, rhsMap }

/-- 复核一份证书：把两侧语句各自重新展开，与证书记录的表逐项比对。 -/
def verify (c : CertInfo) : Except String (String × String) := do
  if c.kind ≠ "expansion" then
    throw s!"锚点只认 kind=expansion，收到 {c.kind}"
  let lhs ← parseStatement c.vars c.lhsStmt
  let rhs ← parseStatement c.vars c.rhsStmt
  unless lhs == c.lhsMap do
    throw s!"左侧展开不一致：重算 {render lhs} / 证书 {render c.lhsMap}"
  unless rhs == c.rhsMap do
    throw s!"右侧展开不一致：重算 {render rhs} / 证书 {render c.rhsMap}"
  unless lhs == rhs do
    throw s!"两侧展开不相等：{render lhs} ≠ {render rhs}"
  pure (render lhs, render rhs)

end ProveCert
