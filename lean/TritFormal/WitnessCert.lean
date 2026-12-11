import TritFormal.ModNCert

/-!
`WitnessCert`：`trit prove` 反例证书（`kind="witness"`）的独立锚点。

证伪结论在 `Z` 上成立时可以直接采信，所以「这个点真的让两侧不等」值得独立复核：
Lean 只读证书里的点、两侧语句与记录的两个值，自己把语句代入点重算，
再核对「记录的数值」与「两侧确实不等」。

不调用 Rust；只支持整数点与整数多项式（语句里出现除法直接报错）。
-/

open ProveCert ModNCert

namespace WitnessCert

/-- 证书里与锚点有关的部分。 -/
structure WitnessCert where
  /-- 整点 `(x, y, z)`。 -/
  point : Nat × Nat × Nat
  /-- 变量表。 -/
  vars : List String
  /-- 两侧语句原文。 -/
  lhsStmt : String
  /-- 右侧语句原文。 -/
  rhsStmt : String
  /-- 证书记录的左侧值。 -/
  lhsValue : Int
  /-- 证书记录的右侧值。 -/
  rhsValue : Int

/-- 读一个可带负号的整数。 -/
def parseInt (s : List Char) : Option (Int × List Char) :=
  let s := skip s
  match s with
  | '-' :: rest =>
      match parseNat rest with
      | some (n, rest) => some (-(Int.ofNat n), rest)
      | none => none
  | _ =>
      match parseNat s with
      | some (n, rest) => some (Int.ofNat n, rest)
      | none => none

/-- 取一个整数字段。 -/
def intValue (key : String) (text : String) : Except String Int := do
  let rest ← (afterKey key text).elim (throw s!"缺 {key}") pure
  match parseInt rest.toList with
  | some (n, _) => pure n
  | none => throw s!"{key} 不是整数"

/-- 取一个字符串字段并按整数读。 -/
def intText (key : String) (text : String) : Except String Int := do
  let raw ← strValue key text
  if raw.toList.contains '/' then
    throw s!"锚点暂不覆盖分数值：{key}={raw}"
  match parseInt raw.toList with
  | some (n, rest) =>
      if (skip rest).isEmpty then pure n else throw s!"{key} 不是整数：{raw}"
  | none => throw s!"{key} 不是整数：{raw}"

/-- 多项式在整点的值。 -/
def evalAt (point : Nat × Nat × Nat) (p : Poly) : Int :=
  let (x, y, z) := point
  p.foldl (fun acc m =>
    let exps := m.exps
    let e0 := exps.getD 0 0
    let e1 := exps.getD 1 0
    let e2 := exps.getD 2 0
    acc + m.coeff * (Int.ofNat x) ^ e0 * (Int.ofNat y) ^ e1 * (Int.ofNat z) ^ e2) 0

/-- 解析整份反例证书。 -/
def parse (text : String) : Except String WitnessCert := do
  let kind ← strValue "kind" text
  if kind ≠ "witness" then throw s!"锚点只认 kind=witness，收到 {kind}"
  let pointText ← (afterKey "point" text).elim (throw "缺 point") pure
  let pointSlice := beforeBrace (String.ofList pointText.toList)
  let px ← intValue "x" pointSlice
  let py ← intValue "y" pointSlice
  let pz ← intValue "z" pointSlice
  if px < 0 || py < 0 || pz < 0 then throw "锚点只接受非负整点"
  -- 反例证书没有 `field.vars`：点对象固定是 `{x,y,z}`，变量就是这三个名字。
  let vars := ["x", "y", "z"]
  let stmt ← (afterKey "statement" text).elim (throw "缺 statement") pure
  let lhsStmt ← strValue "lhs" (String.ofList stmt.toList)
  let rhsStmt ← strValue "rhs" (String.ofList stmt.toList)
  if lhsStmt.toList.contains '/' || rhsStmt.toList.contains '/' then
    throw "锚点不覆盖含除法的语句"
  -- `certificate` 在 `counterexample` 之前，整份文本里前两个 lhs/rhs 就是它的。
  let certLhs ← intText "lhs" text
  let certRhs ← intText "rhs" text
  let cex ← (afterKey "counterexample" text).elim (throw "缺 counterexample") pure
  let lhsValue ← intText "lhs" (String.ofList cex.toList)
  let rhsValue ← intText "rhs" (String.ofList cex.toList)
  -- 证书对象与反例对象是同一件事的两份记录，必须逐字一致。
  if certLhs ≠ lhsValue || certRhs ≠ rhsValue then
    throw s!"证书与反例记录不一致：{certLhs}/{certRhs} vs {lhsValue}/{rhsValue}"
  pure { point := (px.toNat, py.toNat, pz.toNat), vars, lhsStmt, rhsStmt, lhsValue, rhsValue }

/-- 复核：代入重算，两个值都要与记录一致，且确实不相等。 -/
def verify (c : WitnessCert) : Except String (Nat × Nat × Nat × Int × Int) := do
  let lhs ← parseStatement c.vars c.lhsStmt
  let rhs ← parseStatement c.vars c.rhsStmt
  let l := evalAt c.point lhs
  let r := evalAt c.point rhs
  unless l == c.lhsValue do
    throw s!"左侧值不一致：重算 {l} / 证书 {c.lhsValue}"
  unless r == c.rhsValue do
    throw s!"右侧值不一致：重算 {r} / 证书 {c.rhsValue}"
  if l == r then
    throw s!"证书声称反例，但代入后两侧都等于 {l}"
  pure (c.point.1, c.point.2.1, c.point.2.2, l, r)
end WitnessCert
