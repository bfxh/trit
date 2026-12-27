/-
trit-formal / Spec/EvalSpec.lean

**规格隔离层**：这里只放 `trit-eval` 位并行求值与标量求值的纯定义与契约，
不放任何 `theorem`、`lemma`、`axiom`、`partial` 或证明脚本。
`EvalRefines.lean` 负责证明 `evalBit`（镜像 Rust `eval_bitwise` 的逐 lane
`TriBit` 运算）在每个 lane 上的读出等于标量求值规格 `evalScalar`。

规格口径：
- `evalScalar` 是按 `Algebra` 分派的树形表达式标量语义；
- `evalBitOp` / `evalBit` 是逐 lane 位平面求值模型，与
  `crates/trit-eval/src/eval.rs::eval_bitwise` 的 `TriBit` 分派同形；
- `BitRefines` 是端到端契约：变量 lane 的读数与标量赋值一致，且整棵
  表达式的 lane 读数等于标量语义。
-/
import TritFormal.IrSemantics
import TritFormal.TriBit

namespace TritFormal
namespace EvalSpec

open IrCert IrSemantics

/-- 标量树形求值规格：按代数分派，叶子与 `IrCert.evalNode` 同口径。 -/
def evalScalar (alg : Alg) (assign : List Ternary) : Expr → Ternary
  | .const v => enc v
  | .var i => (nth? assign i).getD .Unknown
  | .not a => Ternary.knot (evalScalar alg assign a)
  | .bin op a b =>
      evalOp alg op (evalScalar alg assign a) (evalScalar alg assign b)

/-- 位平面逐 lane 与。 -/
def bitAnd (alg : Alg) (a b : TriBit.TriBit) : TriBit.TriBit :=
  match alg with
  | .k3 => TriBit.TriBit.andLattice a b
  | .l3 => TriBit.TriBit.andLattice a b
  | .b3 => TriBit.TriBit.poisonAnd a b

/-- 位平面逐 lane 或。 -/
def bitOr (alg : Alg) (a b : TriBit.TriBit) : TriBit.TriBit :=
  match alg with
  | .k3 => TriBit.TriBit.orLattice a b
  | .l3 => TriBit.TriBit.orLattice a b
  | .b3 => TriBit.TriBit.poisonOr a b

/-- 位平面逐 lane 强加法：Ł3 用 `strongAddLuk`，K3/B3 用 `strongAddKleene`。 -/
def bitXor (alg : Alg) (a b : TriBit.TriBit) : TriBit.TriBit :=
  match alg with
  | .k3 => TriBit.TriBit.strongAddKleene a b
  | .l3 => TriBit.TriBit.strongAddLuk a b
  | .b3 => TriBit.TriBit.strongAddKleene a b

/-- 位平面逐 lane 蕴含。 -/
def bitImplies (alg : Alg) (a b : TriBit.TriBit) : TriBit.TriBit :=
  match alg with
  | .k3 => TriBit.TriBit.impliesKleene a b
  | .l3 => TriBit.TriBit.impliesLuk a b
  | .b3 => TriBit.TriBit.impliesBochvar a b

/-- 位平面逐 lane 等价：`(a ⇒ b) ∧ (b ⇒ a)`，与 `bits.rs::equiv` 同形。 -/
def bitEquiv (alg : Alg) (a b : TriBit.TriBit) : TriBit.TriBit :=
  bitAnd alg (bitImplies alg a b) (bitImplies alg b a)

/-- 按算子分派的逐 lane 位平面运算。 -/
def evalBitOp (alg : Alg) (op : Op) (a b : TriBit.TriBit) : TriBit.TriBit :=
  match op with
  | .and => bitAnd alg a b
  | .or => bitOr alg a b
  | .xor => bitXor alg a b
  | .implies => bitImplies alg a b
  | .equiv => bitEquiv alg a b

/-- 位并行表达式求值：每个变量下标对应一条 lane 环境。 -/
def evalBit (alg : Alg) (env : Nat → TriBit.TriBit) : Expr → TriBit.TriBit
  | .const v => TriBit.TriBit.constant (enc v)
  | .var i => env i
  | .not a => TriBit.TriBit.not (evalBit alg env a)
  | .bin op a b => evalBitOp alg op (evalBit alg env a) (evalBit alg env b)

/-- `evalBit` 相对标量规格 `evalScalar` 的端到端 refinement 契约。 -/
structure BitRefines
    (alg : Alg) (assign : List Ternary) (env : Nat → TriBit.TriBit) (e : Expr) : Prop where
  /-- 每个变量 lane 的读数等于标量赋值（缺省为 `Unknown`）。 -/
  env_value : ∀ i, (env i).get = (nth? assign i).getD .Unknown
  /-- 整棵表达式在 lane 上的读数等于标量求值规格。 -/
  result_eq : (evalBit alg env e).get = evalScalar alg assign e

end EvalSpec
end TritFormal