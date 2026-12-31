/-
trit-formal / Spec/SymbolicSpec.lean

**规格隔离层**：`crates/trit-sat/src/symbolic.rs` 的隔离契约。

模型口径：
- `decodeRail` 镜像 `minimal_counterexample` / `equivalent_symbolic_with` /
  `satisfiable` / `premise_counterexample` 共用的模型解码：先看 `t` 为真即
  `True`，否则 `x` 为真即 `Unknown`，否则 `False`；
- `satisfiableClauses` 镜像 `satisfiable` 追加的 `[t+]` 与 `[x-]` 两条约束；
  `premiseClauses` 镜像 `premise_counterexample` 追加的 `[p.t+]`、`[p.x-]`、
  `[a.t-]` 三条约束；
- `assumptionLitFor` / `assumptionLits` 镜像 `assumptions`：`True` 只固定 `t+`，
  `Unknown` 固定 `t- ∧ x+`，`False` 固定 `t- ∧ x-`，`keep = false` 跳过；
  `litsHold` 表示假设文字列表整体成立（每个文字都为真，等价于一组单位子句）；
- `greedyStep` / `greedyGo` / `greedyMinimize` 镜像 `minimal_counterexample`
  的对偶最小化循环：逐位设置 `keep[i] = false`，若谓词 `P` 仍可满足则恢复；
- `MonotoneDown` 刻画 SAT 谓词的向下单调性：去掉约束仍可满足；
- `symbolicResult` 把求解结果与反例解码结果映射为 `equivalent` / `counterexample`。
-/

import TritFormal.Spec.EncoderSpec

namespace TritFormal
namespace SymbolicSpec

open EncoderSpec

/-- 由 `t` / `x` 两个布尔值解码出三值。 -/
def decodeRail (tVal xVal : Bool) : Ternary :=
  if tVal then .True else if xVal then .Unknown else .False

/-- 按变量表逐个解码模型值。 -/
def decodeNodes (trues : Nat → Bool) (nodes : List Node) : List Ternary :=
  nodes.map (fun n => decodeRail (trues n.t) (trues n.x))

/-- `satisfiable` 在一个根节点上追加的两条约束。 -/
def satisfiableClauses (n : Node) : List (List Lit) :=
  [[lit n.t true], [lit n.x false]]

/-- `premise_counterexample` 追加的三条约束。 -/
def premiseClauses (p a : Node) : List (List Lit) :=
  [[lit p.t true], [lit p.x false], [lit a.t false]]

/-- 单个假设条目：按模型值固定一个导轨节点。 -/
def assumptionLitFor (n : Node) (v : Ternary) : List Lit :=
  match v with
  | .True => [lit n.t true]
  | .Unknown => [lit n.t false, lit n.x true]
  | .False => [lit n.t false, lit n.x false]

/-- 一组 `(node, value, keep)` 条目的假设文字表。 -/
def assumptionLits : List (Node × Ternary × Bool) → List Lit
  | [] => []
  | (n, v, keep) :: rest =>
      (if keep then assumptionLitFor n v else []) ++ assumptionLits rest

/-- 假设文字列表整体成立（每个文字都为真）。 -/
def litsHold (assign : Nat → Bool) (lits : List Lit) : Bool :=
  lits.all (fun l => Lit.eval assign l)

/-- 恒真谓词背景下的最小化，用于描述未触碰的变量。 -/
def allTrue : Nat → Bool := fun _ => true

/-- 纯函数式的 `keep[i] := v`。 -/
def setAt (keep : Nat → Bool) (i : Nat) (v : Bool) : Nat → Bool :=
  fun j => if j = i then v else keep j

/-- 最小化循环的一步：尝试删掉第 `i` 个变量，若仍可满足则恢复。 -/
def greedyStep (P : (Nat → Bool) → Bool) (i : Nat)
    (keep : Nat → Bool) : Nat → Bool :=
  let dropped := setAt keep i false
  if P dropped then setAt dropped i true else dropped

/-- 从下标 `i` 开始、还剩 `fuel` 步的最小化循环。 -/
def greedyGo (P : (Nat → Bool) → Bool) : Nat → Nat → (Nat → Bool) → (Nat → Bool)
  | 0, _, keep => keep
  | fuel + 1, i, keep => greedyGo P fuel (i + 1) (greedyStep P i keep)

/-- `minimal_counterexample` 的 `for i in 0..vars.len()` 最小化循环模型。 -/
def greedyMinimize (n : Nat) (P : (Nat → Bool) → Bool) : Nat → Bool :=
  greedyGo P n 0 allTrue

/-- 谓词对“去掉约束”向下单调：`k'` 的 `true` 都蕴含 `k` 的 `true`。 -/
def MonotoneDown (P : (Nat → Bool) → Bool) : Prop :=
  ∀ k k', (∀ i, k' i = true → k i = true) →
    P k = true → P k' = true

/-- `equivalent_symbolic_with` / `satisfiable` / `premise_counterexample` 的结果形状。 -/
structure SymbolicResult where
  /-- 是否判为等价（对 `satisfiable` 表示根节点不可为真）。 -/
  equivalent : Bool
  /-- SAT 时解码出的模型值列表。 -/
  counterexample : Option (List Ternary)
  deriving DecidableEq

/-- 由“是否 SAT”和模型解码值得到结果形状。 -/
def symbolicResult (sat : Bool) (values : List Ternary) : SymbolicResult :=
  if sat then { equivalent := false, counterexample := some values }
  else { equivalent := true, counterexample := none }

/-- 模型解码契约。 -/
structure DecodeSpec : Prop where
  /-- 解码结果与导轨三值语义逐位一致。 -/
  decode_eq_value : ∀ assign r,
    decodeRail (assign r.t) (assign r.x) = Rail.value assign r
  /-- 列表解码逐项一致。 -/
  decode_nodes_eq : ∀ trues nodes,
    decodeNodes trues nodes =
      nodes.map (fun n => Rail.value trues ⟨n.t, n.x⟩)

/-- 追加约束文字的语义契约。 -/
structure ClauseSpec : Prop where
  /-- `[t+] ∧ [x-]` 在互斥节点上恰好强制值为 `True`。 -/
  satisfiable_exact : ∀ assign n,
    Node.exclusive assign n →
    (CnfSat assign (satisfiableClauses n) = true ↔
      Rail.value assign ⟨n.t, n.x⟩ = .True)
  /-- `[p.t+] ∧ [p.x-] ∧ [a.t-]` 恰好强制前提为 `True` 且断言不为 `True`。 -/
  premise_exact : ∀ assign p a,
    Node.exclusive assign p → Node.exclusive assign a →
    (CnfSat assign (premiseClauses p a) = true ↔
      Rail.value assign ⟨p.t, p.x⟩ = .True ∧
      Rail.value assign ⟨a.t, a.x⟩ ≠ .True)
  /-- 单条 `[t-]` 在互斥节点上恰好表示值不为 `True`。 -/
  not_true_exact : ∀ assign n,
    Node.exclusive assign n →
    (CnfSat assign [[lit n.t false]] = true ↔
      Rail.value assign ⟨n.t, n.x⟩ ≠ .True)

/-- `assumptions` 的语义契约。 -/
structure AssumptionSpec : Prop where
  /-- 假设文字恰好固定所有 `keep = true` 条目的模型值。 -/
  assumptions_exact : ∀ assign entries,
    (∀ e, List.Mem e entries → Node.exclusive assign e.1) →
    (litsHold assign (assumptionLits entries) = true ↔
      ∀ e, List.Mem e entries → e.2.2 = true →
        Rail.value assign ⟨e.1.t, e.1.x⟩ = e.2.1)

/-- 对偶最小化循环的语义契约。 -/
structure MinimizeSpec : Prop where
  /-- 初始约束已排除“相等”时，最小化后仍排除“相等”。 -/
  result_unsat : ∀ (n : Nat) (P : (Nat → Bool) → Bool),
    P allTrue = false →
    P (greedyMinimize n P) = false
  /-- 在向下单调谓词下，每个保留下来的变量删掉后都会重新可满足。 -/
  kept_necessary : ∀ (n : Nat) (P : (Nat → Bool) → Bool),
    MonotoneDown P → P allTrue = false →
    ∀ i, i < n → greedyMinimize n P i = true →
      P (setAt (greedyMinimize n P) i false) = true
  /-- `symbolicResult` 的 `equivalent` 标记恰好是求解结果的否定。 -/
  result_flag : ∀ sat values,
    (symbolicResult sat values).equivalent = true ↔ sat = false
  /-- SAT 时结果携带解码值作为反例。 -/
  result_counterexample : ∀ sat values,
    sat = true → (symbolicResult sat values).counterexample = some values

/-- `crates/trit-sat/src/symbolic.rs` 的整体隔离契约。 -/
structure SymbolicRefines : Prop where
  decode : DecodeSpec
  clauses : ClauseSpec
  assumptions : AssumptionSpec
  minimize : MinimizeSpec
  /-- 编码规模直接复用 `EncoderSpec.encodingSizeModel`。 -/
  size_model : ∀ a b alg binaryVars,
    encodingSizeModel a b alg binaryVars =
      { variables := (buildModel a b alg binaryVars).next,
        clauses := (buildModel a b alg binaryVars).clauses }

end SymbolicSpec
end TritFormal