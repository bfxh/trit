/-
trit-formal / WSPPlanSearchTypes.lean

`WSPPlanSearch` 的预算、失败原因与结果类型，从搜索控制流模块拆出；
供 `WSPPlanSearch` 与 `WSPPlanTypes` 复用。
-/

import TritFormal.WSPPlanVerify

set_option autoImplicit false

namespace TritFormal
namespace WSP
namespace PlanSearch

open PlanVerify


/-- 规划搜索选项（对应 Rust `PlanOptions`）。 -/
structure PlanOptions where
  /-- 单行允许的最大改动数。 -/
  maxRowChanges : Nat
  /-- 单行求解节点预算。 -/
  maxRowNodes : Nat
  /-- 整个搜索的节点总预算。 -/
  maxTotalNodes : Nat
  /-- 允许的隐藏层回推步数。 -/
  maxHiddenEdits : Nat
  /-- 每层候选截断数。 -/
  maxBranch : Nat
  deriving DecidableEq

/-- Rust `PlanOptions::default` 的默认值。 -/
def defaultPlanOptions : PlanOptions :=
  { maxRowChanges := 6
    maxRowNodes := 200000
    maxTotalNodes := 2000000
    maxHiddenEdits := 1
    maxBranch := 64 }

/-- 搜索失败原因（对应 Rust `PlanFailureReason`）。 -/
inductive PlanFailureReason where
  /-- 空网络且 oracle 不一致。 -/
  | emptyNetwork
  /-- 输出层某行在改动上限内无解。 -/
  | rowInfeasible (layer row maxChanges : Nat)
  /-- 输出层某行节点预算耗尽。 -/
  | rowBudgetExhausted (layer row : Nat)
  /-- 总节点预算耗尽。 -/
  | totalBudgetExhausted
  /-- 隐藏层没有可用候选。 -/
  | noHiddenCandidates
  /-- 隐藏候选全部尝试完仍失败。 -/
  | hiddenCandidatesExhausted (tried budgetHits : Nat)
  /-- 最终独立复核失败（Rust `verify_plan` 门或内部步骤构造失败）。 -/
  | verificationFailed
  deriving DecidableEq

/-- 输出层逐行求解的结果。 -/
inductive OutputSolve where
  /-- 输出层全部行完成，携带累计步骤与节点数。 -/
  | solved (steps : List PlanStep) (nodes : Nat)
  /-- 输出层求解失败，携带原因与节点数。 -/
  | failed (reason : PlanFailureReason) (nodes : Nat)

/-- 输出层结果的节点数投影。 -/
def OutputSolve.nodes : OutputSolve → Nat
  | .solved _ nodes => nodes
  | .failed _ nodes => nodes

/-- 单次搜索递归的结果，携带节点数。 -/
inductive SearchOutcome where
  /-- 找到候选步骤列表。 -/
  | solved (steps : List PlanStep) (nodes : Nat)
  /-- 搜索失败及原因。 -/
  | failed (reason : PlanFailureReason) (nodes : Nat)

/-- 搜索结果节点数投影。 -/
def SearchOutcome.nodes : SearchOutcome → Nat
  | .solved _ nodes => nodes
  | .failed _ nodes => nodes

/-- 失败结果（对应 Rust `PlanFailure`）。 -/
structure PlanFailureModel where
  /-- 失败原因。 -/
  reason : PlanFailureReason
  /-- 累计节点数。 -/
  nodes : Nat
  /-- 原始网络失配样本数。 -/
  mismatches : Nat
  deriving DecidableEq

/-- `plan_edits_detailed` 模型的结果。 -/
inductive DetailedOutcome where
  /-- 已通过复核的计划与节点数。 -/
  | solved (plan : Plan) (nodes : Nat)
  /-- 失败诊断。 -/
  | failed (failure : PlanFailureModel)
  deriving DecidableEq

/-- 输出层求解成功结果的节点数投影。 -/
theorem outputSolve_nodes_solved (steps : List PlanStep) (nodes : Nat) :
    (OutputSolve.solved steps nodes).nodes = nodes := rfl

/-- 成功与失败两种输出层结果不相等（不同构造子）。 -/
theorem outputSolve_solved_ne_failed (steps : List PlanStep) (nodes : Nat)
    (reason : PlanFailureReason) (nodes' : Nat) :
    OutputSolve.solved steps nodes ≠ OutputSolve.failed reason nodes' := by
  intro h
  cases h

/-- 默认规划选项的候选截断数与 Rust `PlanOptions::default` 一致。 -/
theorem defaultPlanOptions_maxBranch : defaultPlanOptions.maxBranch = 64 := rfl

end PlanSearch
end WSP
end TritFormal

-- @proof-triple positive: outputSolve_nodes_solved
-- @proof-triple negative: outputSolve_solved_ne_failed
-- @proof-triple hardened: defaultPlanOptions_maxBranch
