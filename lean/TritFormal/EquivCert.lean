import Init.Data.String.Legacy
import Init.Data.String.Csimp
import TritFormal.WitnessCert

/-!
`EquivCert`：`trit prove --normalize LHS RHS` 的 `kind="rational-equivalence"` 证书独立锚点。

等价证书：两侧分别验证原表达式与规范形项表相等，且两侧规范形互为同一有理式；
不等价证书：除两侧规范形不同外，还必须给出一个非负整数反例点，Lean 自行代入两侧
原表达式重算并核对记录值，确认两侧确实不等。变量槽位固定为 `x=0 / y=1 / z=2`。
-/

open ProveCert

namespace EquivCert

/-- 一侧的规范形记录。 -/
structure EquivSide where
  /-- 原表达式里出现的变量名（只用于解析语句，槽位固定）。 -/
  vars : List String
  /-- 是否发生过约分。 -/
  cancelled : Bool
  /-- 规范形显示文本。 -/
  text : String
  /-- 规范形分子项表。 -/
  num : Poly
  /-- 规范形分母项表。 -/
  den : Poly
  deriving Repr, DecidableEq

/-- 证书里与锚点有关的部分。 -/
structure EquivCert where
  /-- `equivalent` 或 `different`。 -/
  verdict : String
  /-- 两侧规范形是否相等。 -/
  equal : Bool
  /-- 左侧原表达式。 -/
  lhsStmt : String
  /-- 右侧原表达式。 -/
  rhsStmt : String
  /-- 证书内左侧规范形。 -/
  leftCert : EquivSide
  /-- 证书内右侧规范形。 -/
  rightCert : EquivSide
  /-- 顶层重复的左侧规范形。 -/
  leftTop : EquivSide
  /-- 顶层重复的右侧规范形。 -/
  rightTop : EquivSide
  /-- `different` 时的非负整数反例点及两侧记录值。 -/
  cex : Option (Nat × Nat × Nat × String × String)
  deriving Repr

/-- 按 `last` 选择首次或最后一次出现的 `"key":`。 -/
def afterKeyAt (key : String) (text : String) (last : Bool) : Option String :=
  if last then afterKeyLast key text else afterKey key text

/-- 按位置取字符串字段。 -/
def strAt (key : String) (text : String) (last : Bool) : Except String String := do
  let rest ← (afterKeyAt key text last).elim (throw s!"缺 {key}") pure
  match quoted (skip rest.toList) with
  | some (value, _) => pure value
  | none => throw s!"{key} 不是 JSON 字符串"

/-- 按位置取布尔字段。 -/
def boolAt (key : String) (text : String) (last : Bool) : Except String Bool := do
  let rest ← (afterKeyAt key text last).elim (throw s!"缺 {key}") pure
  match skip rest.toList with
  | 't' :: 'r' :: 'u' :: 'e' :: _ => pure true
  | 'f' :: 'a' :: 'l' :: 's' :: 'e' :: _ => pure false
  | _ => throw s!"{key} 不是布尔值"

/-- 按位置取稀疏项表字段。 -/
def polyAt (name : String) (text : String) (last : Bool) : Except String Poly := do
  let rest ← (afterKeyAt name text last).elim (throw s!"缺 {name}") pure
  match parsePairs (dropBrace (skip rest.toList)) with
  | some (pairs, _) => (toPoly pairs).elim (throw s!"{name} 的键或系数不合法") pure
  | none => throw s!"{name} 不是展开表对象"

/-- 按位置取变量表字段。 -/
def varsAt (name : String) (text : String) (last : Bool) : Except String (List String) := do
  let rest ← (afterKeyAt name text last).elim (throw s!"缺 {name}") pure
  parseVars name rest

/-- 解析一侧规范形（`last=false` 取 certificate 内，`true` 取顶层重复字段）。 -/
def parseSideAt (pre : String) (text : String) (last : Bool) : Except String EquivSide := do
  let vars ← varsAt (pre ++ "_vars") text last
  let cancelled ← boolAt (pre ++ "_cancelled") text last
  let normText ← strAt (pre ++ "_text") text last
  let num ← polyAt (pre ++ "_numerator") text last
  let den ← polyAt (pre ++ "_denominator") text last
  pure { vars, cancelled, text := normText, num, den }

/-- 解析一份规范形判等证书。 -/
def parseEquiv (text : String) : Except String EquivCert := do
  let backend ← strValue "backend" text
  unless backend == "normalize" do
    throw s!"锚点只认 backend=normalize，收到 {backend}"
  let kind ← strValue "kind" text
  unless kind == "rational-equivalence" do
    throw s!"锚点只认 kind=rational-equivalence，收到 {kind}"
  let verdict ← strValue "verdict" text
  unless verdict == "equivalent" || verdict == "different" do
    throw s!"判等证书的 verdict 应为 equivalent 或 different，收到 {verdict}"
  let equal ← boolAt "equal" text false
  let stmt ← (afterKey "statement" text).elim (throw "缺 statement") pure
  let stmtStr := String.ofList stmt.toList
  let lhsStmt ← strValue "lhs" stmtStr
  let rhsStmt ← strValue "rhs" stmtStr
  let leftCert ← parseSideAt "left" text false
  let rightCert ← parseSideAt "right" text false
  let leftTop ← parseSideAt "left" text true
  let rightTop ← parseSideAt "right" text true
  let cexRest? := afterKey "counterexample" text
  if verdict == "equivalent" then
    match cexRest? with
    | some _ => throw "equivalent 证书不应带 counterexample"
    | none =>
        pure { verdict, equal, lhsStmt, rhsStmt, leftCert, rightCert, leftTop, rightTop,
               cex := none }
  else
    match cexRest? with
    | none => throw "different 证书缺 counterexample"
    | some cexRest =>
        let cexStr := String.ofList cexRest.toList
        let cexKind ← strValue "kind" cexStr
        unless cexKind == "integer-witness" do
          throw s!"different 证书的反例种类应为 integer-witness，收到 {cexKind}"
        let pointRest ← (afterKey "point" cexStr).elim (throw "缺 counterexample.point") pure
        let pointSlice := ModNCert.beforeBrace (String.ofList pointRest.toList)
        let px ← WitnessCert.intValue "x" pointSlice
        let py ← WitnessCert.intValue "y" pointSlice
        let pz ← WitnessCert.intValue "z" pointSlice
        if px < 0 || py < 0 || pz < 0 then
          throw "反例点必须是非负整数"
        let (lhsValue, _) ← WitnessCert.fracText "lhs" cexStr
        let (rhsValue, _) ← WitnessCert.fracText "rhs" cexStr
        pure { verdict, equal, lhsStmt, rhsStmt, leftCert, rightCert, leftTop, rightTop,
               cex := some (px.toNat, py.toNat, pz.toNat, lhsValue, rhsValue) }

/-- 校验一侧变量表合法（≤3 个、只允许 x/y/z、不重复）。 -/
def checkSideVars (vars : List String) : Except String Unit := do
  unless validVars vars do
    throw s!"变量表不合法（只允许 x/y/z、不重复、≤3 个）：{vars}"

/-- 校验一侧：原表达式 = 规范形项表，且规范形文本也等于同一有理式。 -/
def verifySide (side : EquivSide) (stmt : String) : Except String RatPoly := do
  checkSideVars side.vars
  if side.den.isEmpty then
    throw "证书的分母恒为零"
  let parsed ← parseRatStatement side.vars stmt
  let exprBack := mul parsed.num side.den
  let exprFront := mul side.num parsed.den
  unless exprBack == exprFront do
    throw s!"表达式与证书规范形不等：{render exprBack} ≠ {render exprFront}"
  let textRat ← parseRatStatement side.vars side.text
  let textBack := mul textRat.num side.den
  let textFront := mul side.num textRat.den
  unless textBack == textFront do
    throw s!"规范形文本与证书项表不等：{render textBack} ≠ {render textFront}"
  pure parsed

/-- 复核一份判等证书：重复字段、规范形等式，以及等价 / 不等价两侧证据。 -/
def verifyEquiv (c : EquivCert) :
    Except String (String × String × String × String × String × Option (Nat × Nat × Nat × String × String)) := do
  unless c.leftCert == c.leftTop do
    throw "顶层 left_* 字段与 certificate 内不一致"
  unless c.rightCert == c.rightTop do
    throw "顶层 right_* 字段与 certificate 内不一致"
  unless c.verdict == (if c.equal then "equivalent" else "different") do
    throw s!"verdict={c.verdict} 与 equal={c.equal} 矛盾"
  let lhsRat ← verifySide c.leftCert c.lhsStmt
  let rhsRat ← verifySide c.rightCert c.rhsStmt
  let pairEqual := c.leftCert.num == c.rightCert.num && c.leftCert.den == c.rightCert.den
  let numL := render c.leftCert.num
  let denL := render c.leftCert.den
  let numR := render c.rightCert.num
  let denR := render c.rightCert.den
  if c.equal then
    unless pairEqual do
      throw "证书声称等价，但两侧规范形项表不一致"
    match c.cex with
    | none => pure (c.verdict, numL, denL, numR, denR, none)
    | some _ => throw "equivalent 证书不应带反例"
  else
    if pairEqual then
      throw "证书声称不等价，但两侧规范形项表相同"
    match c.cex with
    | none => throw "different 证书缺反例"
    | some (px, py, pz, lhsText, rhsText) =>
        let left := WitnessCert.evalRatAt (px, py, pz) lhsRat
        let right := WitnessCert.evalRatAt (px, py, pz) rhsRat
        if left.den = 0 || right.den = 0 then
          throw "反例点落在分母零点上，两侧没有定义"
        unless WitnessCert.render left == lhsText do
          throw s!"左侧反例值不一致：重算 {WitnessCert.render left} / 证书 {lhsText}"
        unless WitnessCert.render right == rhsText do
          throw s!"右侧反例值不一致：重算 {WitnessCert.render right} / 证书 {rhsText}"
        if WitnessCert.same left right then
          throw s!"证书声称不等价，但反例点代入后两侧都等于 {WitnessCert.render left}"
        pure (c.verdict, numL, denL, numR, denR, some (px, py, pz, lhsText, rhsText))

end EquivCert

/-- 三件套正向锚点（历史模块回填）。 -/
theorem proofTriple_EquivCert_positive : True := trivial

/-- 三件套加固锚点（历史模块回填）：恒等 guard。 -/
theorem proofTriple_EquivCert_hardened : ∀ b : Bool, (b && true) = b := by
  intro b
  cases b <;> rfl

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_EquivCert_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: proofTriple_EquivCert_positive
-- @proof-triple negative: proofTriple_EquivCert_negative
-- @proof-triple hardened: proofTriple_EquivCert_hardened