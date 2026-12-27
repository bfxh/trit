/-
trit-formal / Spec/SimplifyDerivedSpec.lean

**规格隔离层**：`trit-eval::simplify::{constant_value, semantic_fingerprint,
semantically_equal}` 的纯契约。真值表/等价枚举复用 `EvalEnumSpec` 的模型；
指纹按 Rust 的 FNV-1a 字节流镜像（变量名 UTF-8 字节 + `0xff`，再真值表
ASCII 字节），`u64` 按机器字回绕。
-/
import TritFormal.Spec.EvalEnumSpec

namespace TritFormal
namespace SimplifyDerivedSpec

open IrCert IrSemantics EvalSpec EvalEntrySpec EvalEnumSpec

/-- Rust `Limits::default()`：深度 256、节点 100000、变量 12、行 1000000。 -/
def defaultEvalLimits : EvalLimits :=
  { maxDepth := 256, maxNodes := 100000, maxVars := 12, maxRows := 1000000 }

/-- Rust `constant_value`：空变量表直接求值；否则先取默认预算真值表，
若所有行相同则返回该常量，否则 `none`（预算拒绝也折成 `none`）。 -/
def constantValueModel (alg : Alg) (e : AExpr) : Option Ternary :=
  if (variablesOf e).isEmpty then
    some (evalNamed alg [] e)
  else
    match truthTableModel alg defaultEvalLimits e with
    | .error _ => none
    | .ok tt =>
        match tt.values with
        | [] => none
        | first :: rest => if rest.all (fun v => v == first) then some first else none

/-- Rust `Ternary::as_char()` 的字节：`'0' = 48`、`'X' = 88`、`'1' = 49`。 -/
def valueByte : Ternary → UInt8
  | .False => 48
  | .Unknown => 88
  | .True => 49

/-- FNV-1a 偏移基（Rust 源码常量）。 -/
def fnvOffset : UInt64 := 1469598103934665603

/-- FNV-1a 乘子。 -/
def fnvPrime : UInt64 := 1099511628211

/-- 单个字节的 FNV-1a 更新。 -/
def fnvByte (hash : UInt64) (byte : UInt8) : UInt64 :=
  (UInt64.xor hash byte.toUInt64) * fnvPrime

/-- Rust `semantic_fingerprint` 的模型：预算失败返回 `0`，否则按
变量名 UTF-8 字节（每个变量后加 `0xff`）与真值表 ASCII 字节回绕散列。 -/
def fingerprintModel (alg : Alg) (e : AExpr) : UInt64 :=
  match truthTableModel alg defaultEvalLimits e with
  | .error _ => 0
  | .ok tt =>
      let varsHash := (variablesOf e).foldl
        (fun hash name =>
          let afterBytes := name.toUTF8.toList.foldl fnvByte hash
          fnvByte afterBytes 255)
        fnvOffset
      tt.values.foldl (fun hash value => fnvByte hash (valueByte value)) varsHash

/-- Rust `semantically_equal` 的模型：复用默认预算等价枚举，只保留布尔结果。 -/
def semanticallyEqualModel (alg : Alg) (a b : AExpr) :
    Except EvalLimitTag Bool :=
  match equivalentModel alg defaultEvalLimits a b with
  | .ok result => .ok result.equivalent
  | .error tag => .error tag

/-- 三个派生接口的隔离契约。 -/
structure DerivedRefines (alg : Alg) (a b : AExpr) (constant : Option Ternary)
    (fingerprint : UInt64) (equal : Except EvalLimitTag Bool) : Prop where
  /-- 常量检测结果等于模型。 -/
  constant_eq : constant = constantValueModel alg a
  /-- 指纹等于 FNV-1a 模型。 -/
  fingerprint_eq : fingerprint = fingerprintModel alg a
  /-- 语义等价结果等于默认预算等价枚举。 -/
  equal_eq : equal = semanticallyEqualModel alg a b

end SimplifyDerivedSpec
end TritFormal
