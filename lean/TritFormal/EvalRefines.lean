/-
trit-formal / EvalRefines.lean

**`trit-eval` 位并行求值的 step-wise refinement**（对应
`crates/trit-eval/src/eval.rs::eval_bitwise` 与 `trit-core/src/bits.rs`）：

```
标量规格 evalScalar（IrCert.evalOp 分派）
  ▲
  │ 逐算子 get_*（TriBit.lean 已证每个 lane 公式 ↔ 标量代数）
evalBit / evalBitOp（TriBit lane 运算）
```

`EvalRefines.evalBit_get` 证明：任意代数、任意变量赋值、任意表达式树，
只要每个 lane 的 `get` 等于标量赋值，`evalBit` 的 `get` 就等于
`EvalSpec.evalScalar`。`evalBit_refines` 把它收束为隔离契约
`EvalSpec.BitRefines`。这把「位并行与标量求值一致」从单个算子推广到任意表达式。
-/
import TritFormal.Spec.EvalSpec
import TritFormal.TriBit

namespace TritFormal
namespace EvalRefines

open IrCert
open IrSemantics
open EvalSpec

/-- `bitAnd` 的 lane 读出等于标量 `and`。 -/
theorem get_bitAnd (alg : Alg) (a b : TriBit.TriBit) :
    (bitAnd alg a b).get = evalOp alg .and a.get b.get := by
  cases alg with
  | k3 =>
      simp only [bitAnd, evalOp, TriBit.TriBit.get_andLattice]
  | l3 =>
      simp only [bitAnd, evalOp, TriBit.TriBit.get_andLattice]
  | b3 =>
      simp only [bitAnd, evalOp, TriBit.TriBit.get_poisonAnd]

/-- `bitOr` 的 lane 读出等于标量 `or`。 -/
theorem get_bitOr (alg : Alg) (a b : TriBit.TriBit) :
    (bitOr alg a b).get = evalOp alg .or a.get b.get := by
  cases alg with
  | k3 =>
      simp only [bitOr, evalOp, TriBit.TriBit.get_orLattice]
  | l3 =>
      simp only [bitOr, evalOp, TriBit.TriBit.get_orLattice]
  | b3 =>
      simp only [bitOr, evalOp, TriBit.TriBit.get_poisonOr]

/-- `bitXor` 的 lane 读出等于标量 `xor`（Ł3 与 K3/B3 分支已分别对齐）。 -/
theorem get_bitXor (alg : Alg) (a b : TriBit.TriBit) :
    (bitXor alg a b).get = evalOp alg .xor a.get b.get := by
  cases alg with
  | k3 =>
      simp only [bitXor, evalOp, TriBit.TriBit.get_strongAddKleene]
  | l3 =>
      simp only [bitXor, evalOp, TriBit.TriBit.get_strongAddLuk]
  | b3 =>
      simp only [bitXor, evalOp, TriBit.TriBit.get_strongAddKleene]
      cases a.get <;> cases b.get <;> rfl

/-- `bitImplies` 的 lane 读出等于标量 `implies`。 -/
theorem get_bitImplies (alg : Alg) (a b : TriBit.TriBit) :
    (bitImplies alg a b).get = evalOp alg .implies a.get b.get := by
  cases alg with
  | k3 =>
      simp only [bitImplies, evalOp, TriBit.TriBit.get_impliesKleene]
  | l3 =>
      simp only [bitImplies, evalOp, TriBit.TriBit.get_impliesLuk]
  | b3 =>
      simp only [bitImplies, evalOp, TriBit.TriBit.get_impliesBochvar]

/-- `bitEquiv` 的 lane 读出等于标量 `equiv`（两层蕴含再合取）。 -/
theorem get_bitEquiv (alg : Alg) (a b : TriBit.TriBit) :
    (bitEquiv alg a b).get = evalOp alg .equiv a.get b.get := by
  rw [bitEquiv]
  cases alg with
  | k3 =>
      simp only [get_bitAnd, get_bitImplies, evalOp]
      cases a.get <;> cases b.get <;> rfl
  | l3 =>
      simp only [get_bitAnd, get_bitImplies, evalOp]
  | b3 =>
      simp only [get_bitAnd, get_bitImplies, evalOp]

/-- 任意表达式上的 lane 读出等于标量求值（对所有赋值、所有代数成立）。 -/
theorem evalBit_get (alg : Alg) (assign : List Ternary)
    (env : Nat → TriBit.TriBit) (e : Expr)
    (henv : ∀ i, (env i).get = (nth? assign i).getD .Unknown) :
    (evalBit alg env e).get = evalScalar alg assign e := by
  induction e with
  | const v =>
      simp only [evalBit, evalScalar]
      exact TriBit.TriBit.get_constant (enc v)
  | var i =>
      simp only [evalBit, evalScalar]
      exact henv i
  | not a ih =>
      simp only [evalBit, evalScalar]
      rw [TriBit.TriBit.get_not, ih]
  | bin op a b iha ihb =>
      cases op with
      | and =>
          simp only [evalBit, evalScalar, evalBitOp]
          rw [get_bitAnd, iha, ihb]
      | or =>
          simp only [evalBit, evalScalar, evalBitOp]
          rw [get_bitOr, iha, ihb]
      | xor =>
          simp only [evalBit, evalScalar, evalBitOp]
          rw [get_bitXor, iha, ihb]
      | implies =>
          simp only [evalBit, evalScalar, evalBitOp]
          rw [get_bitImplies, iha, ihb]
      | equiv =>
          simp only [evalBit, evalScalar, evalBitOp]
          rw [get_bitEquiv, iha, ihb]

/-- **端到端 refinement 主定理**：位并行求值满足隔离的标量契约。 -/
theorem evalBit_refines (alg : Alg) (assign : List Ternary)
    (env : Nat → TriBit.TriBit) (e : Expr)
    (henv : ∀ i, (env i).get = (nth? assign i).getD .Unknown) :
    BitRefines alg assign env e where
  env_value := henv
  result_eq := evalBit_get alg assign env e henv

/-- 反例锚点：K3 与 Ł3 在 `Unknown ⊕ Unknown` 上不同，说明代数分派不是摆设。 -/
theorem evalOp_k3_ne_l3_xor :
    evalOp .k3 .xor .Unknown .Unknown ≠ evalOp .l3 .xor .Unknown .Unknown := by
  decide

end EvalRefines
end TritFormal

-- @proof-triple positive: get_bitEquiv
-- @proof-triple negative: evalOp_k3_ne_l3_xor
-- @proof-triple hardened: evalBit_refines