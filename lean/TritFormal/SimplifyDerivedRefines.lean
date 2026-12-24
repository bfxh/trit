/-
trit-formal / SimplifyDerivedRefines.lean

`trit-eval::simplify::{constant_value, semantic_fingerprint, semantically_equal}`
的隔离 refinement 证明。模型把常量检测接到 `EvalEnumSpec` 真值表，把指纹
按字节 FNV-1a 展开，把等价判断接到默认预算 `equivalentModel`。
-/
import TritFormal.Spec.SimplifyDerivedSpec

namespace TritFormal
namespace SimplifyDerivedRefines

open IrCert IrSemantics EvalSpec EvalEntrySpec EvalEnumSpec SimplifyDerivedSpec

theorem defaultEvalLimits_shape :
    defaultEvalLimits.maxDepth = 256 ∧ defaultEvalLimits.maxNodes = 100000 ∧
      defaultEvalLimits.maxVars = 12 ∧ defaultEvalLimits.maxRows = 1000000 := by
  decide

theorem fnv_constants :
    fnvOffset = 1469598103934665603 ∧ fnvPrime = 1099511628211 := by
  decide

theorem valueByte_shape :
    valueByte .False = 48 ∧ valueByte .Unknown = 88 ∧ valueByte .True = 49 := by
  decide

theorem simplifyDerived_refines (alg : Alg) (a b : AExpr) :
    DerivedRefines alg a b (constantValueModel alg a) (fingerprintModel alg a)
      (semanticallyEqualModel alg a b) := by
  refine ⟨rfl, rfl, rfl⟩

theorem simplifyDerived_positive :
    constantValueModel .k3 (.bin .and (.var "a") (.const 0)) = some .False := by
  decide

theorem simplifyDerived_negative :
    constantValueModel .k3 (.var "a") ≠ some .True := by
  decide

-- @proof-triple positive: simplifyDerived_positive
-- @proof-triple negative: simplifyDerived_negative
-- @proof-triple hardened: simplifyDerived_refines

end SimplifyDerivedRefines
end TritFormal
