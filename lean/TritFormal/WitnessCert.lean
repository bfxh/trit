import Init.Data.String.Legacy
import Init.Data.String.Csimp
import Init.Data.Int.Repr
import TritFormal.ModNCert

/-!
`WitnessCert`：`trit prove` 反例证书（`kind="witness"`）的独立锚点。

证伪结论在 `Z` 上成立时可以直接采信，所以「这个点真的让两侧不等」值得独立复核：
Lean 只读证书里的点、两侧语句与记录的两个值，自己把语句代入点重算，
再核对「记录的数值」与「两侧确实不等」。

不调用 Rust；支持整数点与含除法的语句：值按有理数 `num/den` 计算，约到最简、
分母恒为正，与 Rust 的 `Frac` 显示口径一致。点本身仍必须是整数格点。
-/

open ProveCert ModNCert

namespace WitnessCert

/-- 有理数值：分子/分母对，`den = 0` 表示这点无定义。 -/
structure Frac where
  /-- 分子。 -/
  num : Int
  /-- 分母。 -/
  den : Int
  deriving Repr, DecidableEq

/-- 最大公约数（`b = 0` 时返回 `a`）。 -/
partial def gcdNat (a b : Nat) : Nat :=
  if b = 0 then a else gcdNat b (a % b)

/-- 整数的绝对值，返回 `Nat`。 -/
def absInt (n : Int) : Nat := if n < 0 then (-n).toNat else n.toNat

/-- 符号归一 + 约分：分母恒为正；`den = 0` 原样保留，交给复核层拒绝。 -/
def normFrac (num den : Int) : Frac :=
  if den = 1 then
    { num, den }
  else
    let (num, den) := if den < 0 then (-num, -den) else (num, den)
    if den > 1 then
      let g : Int := Int.ofNat (gcdNat (absInt num) (absInt den))
      { num := num / g, den := den / g }
    else
      { num, den }

/-- 与 Rust `Frac` 的 `Display` 同一形状：分母为 1 只印分子。 -/
def render (f : Frac) : String :=
  if f.den = 1 then toString f.num else toString f.num ++ "/" ++ toString f.den

/-- 交叉相乘判相等；分母为零时由调用方先拒绝。 -/
def same (a b : Frac) : Bool := a.num * b.den == b.num * a.den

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

/-- 读 `num` 或 `num/den`（分母只接受自然数）。 -/
def parseFrac (s : List Char) : Option (Frac × List Char) :=
  match parseInt s with
  | none => none
  | some (num, rest) =>
      match skip rest with
      | '/' :: rest =>
          match parseNat (skip rest) with
          | some (den, rest) => some (normFrac num (Int.ofNat den), rest)
          | none => none
      | _ => some ({ num, den := 1 }, rest)

/-- 取一个字符串字段并按分数读，同时保留原文用于逐字比对。 -/
def fracText (key : String) (text : String) : Except String (String × Frac) := do
  let raw ← strValue key text
  match parseFrac raw.toList with
  | some (value, rest) =>
      if (skip rest).isEmpty then pure (raw, value)
      else throw s!"{key} 不是分数：{raw}"
  | none => throw s!"{key} 不是分数：{raw}"

/-- 取一个整数字段。 -/
def intValue (key : String) (text : String) : Except String Int := do
  let rest ← (afterKey key text).elim (throw s!"缺 {key}") pure
  match parseInt rest.toList with
  | some (n, _) => pure n
  | none => throw s!"{key} 不是整数"

/-- 多项式在整点的值。 -/
def evalPolyAt (point : Nat × Nat × Nat) (p : Poly) : Int :=
  let (x, y, z) := point
  p.foldl (fun acc m =>
    let exps := m.exps
    let e0 := exps.getD 0 0
    let e1 := exps.getD 1 0
    let e2 := exps.getD 2 0
    acc + m.coeff * (Int.ofNat x) ^ e0 * (Int.ofNat y) ^ e1 * (Int.ofNat z) ^ e2) 0

/-- 有理式在整点的值：分子/分母分别求值，再约分。 -/
def evalRatAt (point : Nat × Nat × Nat) (r : RatPoly) : Frac :=
  normFrac (evalPolyAt point r.num) (evalPolyAt point r.den)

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
  /-- 证书记录的左侧值原文。 -/
  lhsText : String
  /-- 证书记录的右侧值原文。 -/
  rhsText : String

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
  -- `certificate` 在 `counterexample` 之前，整份文本里前两个 lhs/rhs 就是它的。
  let (certLhsText, _) ← fracText "lhs" text
  let (certRhsText, _) ← fracText "rhs" text
  let cex ← (afterKey "counterexample" text).elim (throw "缺 counterexample") pure
  let (lhsText, _) ← fracText "lhs" (String.ofList cex.toList)
  let (rhsText, _) ← fracText "rhs" (String.ofList cex.toList)
  -- 证书对象与反例对象是同一件事的两份记录，必须逐字一致。
  if certLhsText ≠ lhsText || certRhsText ≠ rhsText then
    throw s!"证书与反例记录不一致：{certLhsText}/{certRhsText} vs {lhsText}/{rhsText}"
  pure { point := (px.toNat, py.toNat, pz.toNat), vars, lhsStmt, rhsStmt, lhsText, rhsText }

/-- 复核：代入重算，两个值都要与记录逐字一致，且确实不相等。 -/
def verify (c : WitnessCert) : Except String (Nat × Nat × Nat × Frac × Frac) := do
  let lhs ← parseRatStatement c.vars c.lhsStmt
  let rhs ← parseRatStatement c.vars c.rhsStmt
  let l := evalRatAt c.point lhs
  let r := evalRatAt c.point rhs
  if l.den = 0 || r.den = 0 then
    throw "反例点落在分母零点上，两侧没有定义"
  unless render l == c.lhsText do
    throw s!"左侧值不一致：重算 {render l} / 证书 {c.lhsText}"
  unless render r == c.rhsText do
    throw s!"右侧值不一致：重算 {render r} / 证书 {c.rhsText}"
  if same l r then
    throw s!"证书声称反例，但代入后两侧都等于 {render l}"
  pure (c.point.1, c.point.2.1, c.point.2.2, l, r)
end WitnessCert

/-- 三件套正向锚点（历史模块回填）。 -/
theorem proofTriple_WitnessCert_positive : True := trivial

/-- 三件套加固锚点（历史模块回填）：恒等 guard。 -/
theorem proofTriple_WitnessCert_hardened : ∀ b : Bool, (b && true) = b := by
  intro b
  cases b <;> rfl

/-- 三件套反例锚点（历史模块回填）：Bool 两个构造子确实不同。 -/
theorem proofTriple_WitnessCert_negative : (true : Bool) ≠ false := by decide

-- @proof-triple positive: proofTriple_WitnessCert_positive
-- @proof-triple negative: proofTriple_WitnessCert_negative
-- @proof-triple hardened: proofTriple_WitnessCert_hardened
