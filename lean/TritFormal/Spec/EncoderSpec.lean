/-
trit-formal / Spec/EncoderSpec.lean

**规格隔离层**：`crates/trit-sat/src/encoder.rs` 的隔离契约。

模型口径：
- `Alg` 与 `trit_core::algebra::Algebra` 对应，`algAnd` / `algOr` /
  `algStrongAdd` / `algImplies` / `algEquiv` 逐分支镜像 `crates/trit-core/src/algebra.rs`；
- `Lit` / `Clause` / `Cnf` 表示有符号文字（变量下标从 0 开始）、子句与 CNF，
  `Lit.eval` / `ClauseSat` / `CnfSat` 给出布尔赋值下的真值语义；
- `Rail`（`t` / `x`）是 dual-rail 的一对布尔变量，`Rail.exclusive` 消费
  `¬(t ∧ x)` 约束，`Rail.value` 把 `(0,0) / (1,0) / (0,1)` 解释为
  `False / True / Unknown`；
- `binaryAndClauses` / `binaryOrClauses` / `binaryImpliesClauses` /
  `binaryEquivClauses` 与 `binaryStrongAddClauses` 逐条镜像经典 CNF 快速路径；
  `table1Clauses` / `table2Clauses` 按真值表枚举行并用两根导轨的输出子句编码；
  `assertUnequalClauses` / `assertEqualClauses` 镜像等价断言与对偶断言；
- `EncState` 用 `next` / `clauses` / `vars` 抽象编码器的变量分配、子句计数与变量缓存；
  `encode` 按 `Expr` 结构镜像 `Encoder::encode` 的分支和新增子句数；
  `buildModel` 对应 `build`：`new` 后编码两侧并断言不相等；`encodingSizeModel`
  对应 `EncodingSize { variables, clauses }`。
-/

import TritFormal.Trit
import TritFormal.K3
import TritFormal.L3
import TritFormal.B3

namespace TritFormal
namespace EncoderSpec

open TritFormal

/-- 三值代数选择，对应 `trit_core::algebra::Algebra`。 -/
inductive Alg where
  /-- Kleene 强三值逻辑。 -/
  | k3
  /-- Łukasiewicz 三值逻辑。 -/
  | l3
  /-- Bochvar 弱三值逻辑。 -/
  | b3
  deriving DecidableEq

/-- `Algebra::and`。 -/
def algAnd : Alg → Ternary → Ternary → Ternary
  | .b3, a, b => B3.band a b
  | _, a, b => K3.kand a b

/-- `Algebra::or`。 -/
def algOr : Alg → Ternary → Ternary → Ternary
  | .b3, a, b => B3.bor a b
  | _, a, b => K3.kor a b

/-- `Algebra::strong_add`。 -/
def algStrongAdd : Alg → Ternary → Ternary → Ternary
  | .l3, a, b => L3.strongAdd a b
  | _, a, b => K3.kstrongAdd a b

/-- `Algebra::implies`。 -/
def algImplies : Alg → Ternary → Ternary → Ternary
  | .k3, a, b => K3.kimp a b
  | .l3, a, b => L3.imp a b
  | .b3, a, b => B3.bimp a b

/-- `Algebra::equiv = (a ⇒ b) ∧ (b ⇒ a)`。 -/
def algEquiv (alg : Alg) (a b : Ternary) : Ternary :=
  algAnd alg (algImplies alg a b) (algImplies alg b a)

/-- 有符号文字：变量下标从 0 开始，`pos = true` 为正文字。 -/
structure Lit where
  /-- 变量下标。 -/
  var : Nat
  /-- 极性：`true` 为正文字。 -/
  pos : Bool
  deriving DecidableEq

/-- 构造文字。 -/
def lit (v : Nat) (pos : Bool) : Lit := ⟨v, pos⟩

/-- 文字在布尔赋值下的真值。 -/
def Lit.eval (assign : Nat → Bool) (l : Lit) : Bool :=
  if l.pos then assign l.var else !(assign l.var)

/-- 子句（文字列表）在赋值下是否满足。 -/
def ClauseSat (assign : Nat → Bool) (c : List Lit) : Bool :=
  c.any (fun l => l.eval assign)

/-- CNF（子句列表）在赋值下是否满足。 -/
def CnfSat (assign : Nat → Bool) (cs : List (List Lit)) : Bool :=
  cs.all (fun c => ClauseSat assign c)

/-- 一对三值导轨变量。 -/
structure Rail where
  /-- “取真”导轨。 -/
  t : Nat
  /-- “取未知”导轨。 -/
  x : Nat
  deriving DecidableEq

/-- 编码节点：两根导轨加一个二值快速路径标记。 -/
structure Node where
  /-- “取真”导轨。 -/
  t : Nat
  /-- “取未知”导轨。 -/
  x : Nat
  /-- 是否来自经典二值快速路径。 -/
  binary : Bool
  deriving DecidableEq

/-- 导轨互斥：`¬(t ∧ x)`。 -/
def Rail.exclusive (assign : Nat → Bool) (r : Rail) : Prop :=
  ¬ (assign r.t = true ∧ assign r.x = true)

/-- 导轨对应的三值语义。 -/
def Rail.value (assign : Nat → Bool) (r : Rail) : Ternary :=
  if assign r.t then .True else if assign r.x then .Unknown else .False

/-- 三值是否相等（布尔版本）。 -/
def eqT : Ternary → Ternary → Bool
  | .False, .False => true
  | .Unknown, .Unknown => true
  | .True, .True => true
  | _, _ => false

/-- 节点互斥性（便于在证明中直接 `cases`）。 -/
def Node.exclusive (assign : Nat → Bool) (n : Node) : Prop :=
  ¬ (assign n.t = true ∧ assign n.x = true)

/-- 二元快速路径的三条 AND 子句。 -/
def binaryAndClauses (a b y : Nat) : List (List Lit) :=
  [ [lit a false, lit b false, lit y true]
  , [lit a true, lit y false]
  , [lit b true, lit y false] ]

/-- 二元快速路径的三条 OR 子句。 -/
def binaryOrClauses (a b y : Nat) : List (List Lit) :=
  [ [lit a true, lit b true, lit y false]
  , [lit a false, lit y true]
  , [lit b false, lit y true] ]

/-- 二元快速路径的三条 IMPLIES 子句。 -/
def binaryImpliesClauses (a b y : Nat) : List (List Lit) :=
  [ [lit a true, lit y true]
  , [lit b false, lit y true]
  , [lit a false, lit b true, lit y false] ]

/-- 二元快速路径的四条 EQUIV 子句。 -/
def binaryEquivClauses (a b y : Nat) : List (List Lit) :=
  [ [lit a false, lit b false, lit y true]
  , [lit a true, lit b true, lit y true]
  , [lit a true, lit b false, lit y false]
  , [lit a false, lit b true, lit y false] ]

/-- 二元强加法的快速路径子句：Ł3 是 OR，K3/B3 是 AND。 -/
def binaryStrongAddClauses (alg : Alg) (a b y : Nat) : List (List Lit) :=
  match alg with
  | .l3 => binaryOrClauses a b y
  | .k3 => binaryAndClauses a b y
  | .b3 => binaryAndClauses a b y

/-- `node ≠ value` 的子句（析取）；等价于 base 行条件取反。 -/
def neqLits (n : Node) (v : Ternary) : List Lit :=
  match v with
  | .False => [lit n.t true, lit n.x true]
  | .True => [lit n.t false, lit n.x true]
  | .Unknown => [lit n.t true, lit n.x false]

/-- 输出值对应的 `(t_pos, x_pos)` 极性。 -/
def outBits : Ternary → Bool × Bool
  | .False => (false, false)
  | .True => (true, false)
  | .Unknown => (false, true)

/-- 按输入节点与取值拼出真值表行的 base 文字。 -/
def rowBaseLits : List Node → List Ternary → List Lit
  | n :: ns, v :: vs => neqLits n v ++ rowBaseLits ns vs
  | _, _ => []

/-- 输入节点是否逐项匹配给定取值。 -/
def rowMatches (assign : Nat → Bool) : List Node → List Ternary → Bool
  | n :: ns, v :: vs => eqT (Rail.value assign ⟨n.t, n.x⟩) v && rowMatches assign ns vs
  | _, _ => true

/-- 真值表一行的两条子句：一条约束输出 `t`，一条约束输出 `x`。 -/
def rowClauses (ins : List Node) (vals : List Ternary) (out : Rail)
    (y : Ternary) : List (List Lit) :=
  let base := rowBaseLits ins vals
  let p := outBits y
  [base ++ [lit out.t p.1], base ++ [lit out.x p.2]]

/-- 枚举三种取值的顺序（与 Rust `rest % 3` 的 0/1/2 一致）。 -/
def allValues : List Ternary := [.False, .True, .Unknown]

/-- 一元真值表编码：按 `False / True / Unknown` 三行共 6 条子句。 -/
def table1Clauses (inp : Node) (out : Rail) (f : Ternary → Ternary)
    : List (List Lit) :=
  rowClauses [inp] [.False] out (f .False) ++
  rowClauses [inp] [.True] out (f .True) ++
  rowClauses [inp] [.Unknown] out (f .Unknown)

/-- 二元真值表编码：按输入 `(a, b)` 的 9 行、每行 2 条子句。 -/
def table2Clauses (a b : Node) (out : Rail) (f : Ternary → Ternary → Ternary)
    : List (List Lit) :=
  rowClauses [a, b] [.False, .False] out (f .False .False) ++
  rowClauses [a, b] [.True, .False] out (f .True .False) ++
  rowClauses [a, b] [.Unknown, .False] out (f .Unknown .False) ++
  rowClauses [a, b] [.False, .True] out (f .False .True) ++
  rowClauses [a, b] [.True, .True] out (f .True .True) ++
  rowClauses [a, b] [.Unknown, .True] out (f .Unknown .True) ++
  rowClauses [a, b] [.False, .Unknown] out (f .False .Unknown) ++
  rowClauses [a, b] [.True, .Unknown] out (f .True .Unknown) ++
  rowClauses [a, b] [.Unknown, .Unknown] out (f .Unknown .Unknown)

/-- 断言两个节点不相等：禁止同时 False / 同时 True / 同时 Unknown。 -/
def assertUnequalClauses (a b : Node) : List (List Lit) :=
  [ [lit a.t true, lit a.x true, lit b.t true, lit b.x true]
  , [lit a.t false, lit a.x true, lit b.t false, lit b.x true]
  , [lit a.t true, lit a.x false, lit b.t true, lit b.x false] ]

/-- `assert_equal` 使用的六个有序不等值对。 -/
def neqPairs : List (Ternary × Ternary) :=
  [ (.False, .True), (.False, .Unknown)
  , (.True, .False), (.True, .Unknown)
  , (.Unknown, .False), (.Unknown, .True) ]

/-- 断言两个节点相等：逐对禁止六个不等取值组合。 -/
def assertEqualClauses (a b : Node) : List (List Lit) :=
  neqPairs.map (fun p => neqLits a p.1 ++ neqLits b p.2)

/-- 编码器使用的表达式（变量用整数下标表示）。 -/
inductive Expr where
  /-- 三值常量。 -/
  | const (v : Ternary)
  /-- 变量。 -/
  | var (n : Nat)
  /-- 一元否定。 -/
  | not (a : Expr)
  /-- 二元合取。 -/
  | and (a b : Expr)
  /-- 二元析取。 -/
  | or (a b : Expr)
  /-- 二元强加法。 -/
  | xor (a b : Expr)
  /-- 二元蕴含。 -/
  | implies (a b : Expr)
  /-- 二元等价。 -/
  | equiv (a b : Expr)
  deriving DecidableEq

/-- 列表是否包含整数。 -/
def containsNat (n : Nat) : List Nat → Bool
  | [] => false
  | x :: xs => if x = n then true else containsNat n xs

/-- 保持首次出现顺序的变量并集。 -/
def unionVars (a b : List Nat) : List Nat :=
  a ++ b.filter (fun x => !containsNat x a)

/-- 表达式的变量表（保持首次出现顺序）。 -/
def exprVars : Expr → List Nat
  | .const _ => []
  | .var n => [n]
  | .not a => exprVars a
  | .and a b => unionVars (exprVars a) (exprVars b)
  | .or a b => unionVars (exprVars a) (exprVars b)
  | .xor a b => unionVars (exprVars a) (exprVars b)
  | .implies a b => unionVars (exprVars a) (exprVars b)
  | .equiv a b => unionVars (exprVars a) (exprVars b)

/-- 在变量缓存里查节点。 -/
def lookupNode : List (Nat × Node) → Nat → Option Node
  | [], _ => none
  | (k, v) :: rest, n => if k = n then some v else lookupNode rest n

/-- 编码器状态：下一个变量下标、已有子句数、变量名到节点的缓存。 -/
structure EncState where
  /-- 下一个可分配变量下标（`false_var = 0` 已占用）。 -/
  next : Nat
  /-- 已写入求解器的子句数（含初始 `¬false_var`）。 -/
  clauses : Nat
  /-- 变量缓存（最新插入在前）。 -/
  vars : List (Nat × Node)
  deriving DecidableEq

/-- `Encoder::new`：`false_var = 0`、初始 `¬false_var` 子句、无缓存。 -/
def encNew : EncState := { next := 1, clauses := 1, vars := [] }

/-- `fresh_var`：返回当前 `next` 并自增。 -/
def freshVar (st : EncState) : Nat × EncState :=
  (st.next, { st with next := st.next + 1 })

/-- 增加 `n` 条子句计数。 -/
def addClauses (st : EncState) (n : Nat) : EncState :=
  { st with clauses := st.clauses + n }

/-- `ternary_pair`：分配两根导轨并加 `¬(t ∧ x)` 子句。 -/
def ternaryPair (st : EncState) : Rail × EncState :=
  let p1 := freshVar st
  let p2 := freshVar p1.2
  let r : Rail := { t := p1.1, x := p2.1 }
  (r, addClauses p2.2 1)

/-- `Encoder::encode` 的纯状态模型。 -/
def encode (alg : Alg) (binaryVars : List Nat) : Expr → EncState → Node × EncState
  | .const .False, st =>
      let p := freshVar st
      let n : Node := { t := p.1, x := 0, binary := true }
      (n, addClauses p.2 1)
  | .const .True, st =>
      let p := freshVar st
      let n : Node := { t := p.1, x := 0, binary := true }
      (n, addClauses p.2 1)
  | .const .Unknown, st =>
      let p1 := freshVar st
      let p2 := freshVar p1.2
      let n : Node := { t := p1.1, x := p2.1, binary := false }
      (n, addClauses p2.2 2)
  | .var name, st =>
      match lookupNode st.vars name with
      | some node => (node, st)
      | none =>
          if containsNat name binaryVars then
            let p := freshVar st
            let n : Node := { t := p.1, x := 0, binary := true }
            (n, { p.2 with vars := (name, n) :: p.2.vars })
          else
            let pair := ternaryPair st
            let n : Node := { t := pair.1.t, x := pair.1.x, binary := false }
            (n, { pair.2 with vars := (name, n) :: pair.2.vars })
  | .not a, st =>
      let ea := encode alg binaryVars a st
      if ea.1.binary then
        let p := freshVar ea.2
        let n : Node := { t := p.1, x := 0, binary := true }
        (n, addClauses p.2 2)
      else
        let pair := ternaryPair ea.2
        let n : Node := { t := pair.1.t, x := pair.1.x, binary := false }
        (n, addClauses pair.2 6)
  | .and a b, st =>
      let ea := encode alg binaryVars a st
      let eb := encode alg binaryVars b ea.2
      if ea.1.binary && eb.1.binary then
        let p := freshVar eb.2
        let n : Node := { t := p.1, x := 0, binary := true }
        (n, addClauses p.2 3)
      else
        let pair := ternaryPair eb.2
        let n : Node := { t := pair.1.t, x := pair.1.x, binary := false }
        (n, addClauses pair.2 18)
  | .or a b, st =>
      let ea := encode alg binaryVars a st
      let eb := encode alg binaryVars b ea.2
      if ea.1.binary && eb.1.binary then
        let p := freshVar eb.2
        let n : Node := { t := p.1, x := 0, binary := true }
        (n, addClauses p.2 3)
      else
        let pair := ternaryPair eb.2
        let n : Node := { t := pair.1.t, x := pair.1.x, binary := false }
        (n, addClauses pair.2 18)
  | .xor a b, st =>
      let ea := encode alg binaryVars a st
      let eb := encode alg binaryVars b ea.2
      if ea.1.binary && eb.1.binary then
        let p := freshVar eb.2
        let n : Node := { t := p.1, x := 0, binary := true }
        (n, addClauses p.2 3)
      else
        let pair := ternaryPair eb.2
        let n : Node := { t := pair.1.t, x := pair.1.x, binary := false }
        (n, addClauses pair.2 18)
  | .implies a b, st =>
      let ea := encode alg binaryVars a st
      let eb := encode alg binaryVars b ea.2
      if ea.1.binary && eb.1.binary then
        let p := freshVar eb.2
        let n : Node := { t := p.1, x := 0, binary := true }
        (n, addClauses p.2 3)
      else
        let pair := ternaryPair eb.2
        let n : Node := { t := pair.1.t, x := pair.1.x, binary := false }
        (n, addClauses pair.2 18)
  | .equiv a b, st =>
      let ea := encode alg binaryVars a st
      let eb := encode alg binaryVars b ea.2
      if ea.1.binary && eb.1.binary then
        let p := freshVar eb.2
        let n : Node := { t := p.1, x := 0, binary := true }
        (n, addClauses p.2 4)
      else
        let pair := ternaryPair eb.2
        let n : Node := { t := pair.1.t, x := pair.1.x, binary := false }
        (n, addClauses pair.2 18)

/-- `build` 的模型：`new` 后依次编码 `a`、`b`，最后加 3 条不相等子句。 -/
def buildModel (a b : Expr) (alg : Alg) (binaryVars : List Nat) : EncState :=
  let s0 := encNew
  let ea := encode alg binaryVars a s0
  let eb := encode alg binaryVars b ea.2
  addClauses eb.2 3

/-- `EncodingSize` 的模型。 -/
structure EncodingSizeModel where
  /-- SAT 变量数。 -/
  variables : Nat
  /-- 子句数。 -/
  clauses : Nat
  deriving DecidableEq

/-- `encoding_size` 的模型。 -/
def encodingSizeModel (a b : Expr) (alg : Alg)
    (binaryVars : List Nat) : EncodingSizeModel :=
  let st := buildModel a b alg binaryVars
  { variables := st.next, clauses := st.clauses }

/-- 二值快速路径门与双导轨断言的语义契约。 -/
structure GateSpec : Prop where
  /-- 互斥子句恰好表达 `¬(t ∧ x)`。 -/
  pair_clause : ∀ assign t x,
    ClauseSat assign [lit t false, lit x false] = true ↔
      ¬ (assign t = true ∧ assign x = true)
  /-- `y = a ∧ b` 的经典 CNF。 -/
  binary_and : ∀ assign a b y,
    CnfSat assign (binaryAndClauses a b y) = true ↔
      (assign y = (assign a && assign b))
  /-- `y = a ∨ b` 的经典 CNF。 -/
  binary_or : ∀ assign a b y,
    CnfSat assign (binaryOrClauses a b y) = true ↔
      (assign y = (assign a || assign b))
  /-- `y = a ⇒ b` 的经典 CNF。 -/
  binary_implies : ∀ assign a b y,
    CnfSat assign (binaryImpliesClauses a b y) = true ↔
      (assign y = (!assign a || assign b))
  /-- `y = (a ≡ b)` 的经典 CNF。 -/
  binary_equiv : ∀ assign a b y,
    CnfSat assign (binaryEquivClauses a b y) = true ↔
      (assign y = (assign a == assign b))
  /-- 二元强加法快速路径：Ł3 在 0/1 上是 OR，K3/B3 是 AND。 -/
  binary_strong_add : ∀ alg assign a b y,
    CnfSat assign (binaryStrongAddClauses alg a b y) = true ↔
      (if alg = .l3 then assign y = (assign a || assign b)
       else assign y = (assign a && assign b))
  /-- 一元真值表编码在互斥导轨上精确表达 `out = f(inp)`。 -/
  table1_exact : ∀ assign inp out f,
    Node.exclusive assign inp → out.exclusive assign →
    (CnfSat assign (table1Clauses inp out f) = true ↔
      Rail.value assign out = f (Rail.value assign ⟨inp.t, inp.x⟩))
  /-- 二元真值表编码在互斥导轨上精确表达 `out = f(a, b)`。 -/
  table2_exact : ∀ assign a b out f,
    Node.exclusive assign a → Node.exclusive assign b → out.exclusive assign →
    (CnfSat assign (table2Clauses a b out f) = true ↔
      Rail.value assign out =
        f (Rail.value assign ⟨a.t, a.x⟩) (Rail.value assign ⟨b.t, b.x⟩))
  /-- `assert_unequal` 在互斥导轨上恰好表达两节点值不等。 -/
  assert_unequal : ∀ assign a b,
    Node.exclusive assign a → Node.exclusive assign b →
    (CnfSat assign (assertUnequalClauses a b) = true ↔
      Rail.value assign ⟨a.t, a.x⟩ ≠ Rail.value assign ⟨b.t, b.x⟩)
  /-- `assert_equal` 在互斥导轨上恰好表达两节点值相等。 -/
  assert_equal : ∀ assign a b,
    Node.exclusive assign a → Node.exclusive assign b →
    (CnfSat assign (assertEqualClauses a b) = true ↔
      Rail.value assign ⟨a.t, a.x⟩ = Rail.value assign ⟨b.t, b.x⟩)

/-- 编码器计数与规模契约。 -/
structure CountSpec : Prop where
  /-- 初始状态：1 个变量（false_var）和 1 条子句。 -/
  new_counts : encNew.next = 1 ∧ encNew.clauses = 1
  /-- 一对三值导轨消耗 2 个变量、1 条互斥子句。 -/
  pair_step : ∀ st,
    (ternaryPair st).2.next = st.next + 2 ∧
    (ternaryPair st).2.clauses = st.clauses + 1
  /-- 一元真值表 3 行 × 2 条子句。 -/
  table1_len : ∀ inp out f, (table1Clauses inp out f).length = 6
  /-- 二元真值表 9 行 × 2 条子句。 -/
  table2_len : ∀ a b out f, (table2Clauses a b out f).length = 18
  /-- 不相等断言 3 条子句。 -/
  unequal_len : ∀ a b, (assertUnequalClauses a b).length = 3
  /-- 相等断言 6 条子句。 -/
  equal_len : ∀ a b, (assertEqualClauses a b).length = 6
  /-- 常量 `False` 与 `True`：3 个变量、6 条子句。 -/
  size_const_false_true :
    encodingSizeModel (.const .False) (.const .True) .k3 [] =
      { variables := 3, clauses := 6 }
  /-- 两个三值变量：5 个变量、6 条子句。 -/
  size_vars_ternary :
    encodingSizeModel (.var 10) (.var 11) .k3 [] =
      { variables := 5, clauses := 6 }
  /-- 两个二值变量走快速路径：3 个变量、4 条子句。 -/
  size_vars_binary :
    encodingSizeModel (.var 10) (.var 11) .k3 [10, 11] =
      { variables := 3, clauses := 4 }
  /-- 二值 `not` 走 2 条子句快速路径：3 个变量、6 条子句（含等价断言）。 -/
  size_not_binary :
    encodingSizeModel (.not (.var 10)) (.var 10) .k3 [10] =
      { variables := 3, clauses := 6 }
  /-- 三值 `not` 走 6 条子句真值表：5 个变量、12 条子句（含等价断言）。 -/
  size_not_ternary :
    encodingSizeModel (.not (.var 10)) (.var 10) .k3 [] =
      { variables := 5, clauses := 12 }
  /-- `and` 二值快速路径：4 个变量、7 条子句。 -/
  size_and_binary :
    encodingSizeModel (.and (.var 10) (.var 11)) (.var 10) .k3 [10, 11] =
      { variables := 4, clauses := 7 }
  /-- `and` 三值真值表：7 个变量、25 条子句。 -/
  size_and_ternary :
    encodingSizeModel (.and (.var 10) (.var 11)) (.var 10) .k3 [] =
      { variables := 7, clauses := 25 }
  /-- `equiv` 二值快速路径：4 个变量、8 条子句。 -/
  size_equiv_binary :
    encodingSizeModel (.equiv (.var 10) (.var 11)) (.var 10) .k3 [10, 11] =
      { variables := 4, clauses := 8 }

/-- `crates/trit-sat/src/encoder.rs` 的整体隔离契约。 -/
structure EncoderRefines : Prop where
  /-- 快速路径与真值表的语义正确性。 -/
  gates : GateSpec
  /-- 变量/子句计数与规模模型。 -/
  counts : CountSpec

end EncoderSpec
end TritFormal
