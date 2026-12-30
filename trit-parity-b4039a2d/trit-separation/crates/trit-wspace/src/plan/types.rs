//! 编辑计划的公共数据类型与失败诊断。

use crate::edit::Patch;
use crate::trit::Trit;

use super::row::RowCheck;

/// 编辑计划中的一步：把某一层某一行替换为新权重与偏置。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct PlanStep {
    /// 层号。
    pub layer: usize,
    /// 行号。
    pub row: usize,
    /// 编辑前的整行权重。
    pub before_weights: Vec<Trit>,
    /// 编辑前的偏置。
    pub before_bias: Trit,
    /// 编辑后的整行权重。
    pub after_weights: Vec<Trit>,
    /// 编辑后的偏置。
    pub after_bias: Trit,
    /// 改动的三值位置数（权重与偏置一起计数）。
    pub changed: usize,
    /// 这一行在求解时满足的逐样本记录。
    pub checks: Vec<RowCheck>,
}

/// 编译后的编辑计划：步骤、事务补丁与求解节点数。
#[derive(Clone, Debug, PartialEq)]
pub struct EditPlan {
    /// 按执行顺序排列的行级步骤。
    pub steps: Vec<PlanStep>,
    /// 由步骤编译出的补丁；应用它得到最终网络。
    pub patch: Patch,
    /// 求解过程中搜索过的节点总数。
    pub nodes: u64,
}

/// 编辑计划的搜索预算。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct PlanOptions {
    /// 单行允许改动的三值位置数上限。
    pub max_row_changes: usize,
    /// 单次行求解的节点上限。
    pub max_row_nodes: u64,
    /// 整个计划的节点上限。
    pub max_total_nodes: u64,
    /// 最多允许回推修改多少个隐藏行。
    pub max_hidden_edits: usize,
    /// 每个回推节点尝试的隐藏行候选数上限。
    pub max_branch: usize,
}

impl Default for PlanOptions {
    fn default() -> Self {
        Self {
            max_row_changes: 6,
            max_row_nodes: 200_000,
            max_total_nodes: 2_000_000,
            max_hidden_edits: 1,
            max_branch: 64,
        }
    }
}

/// 编辑计划搜索的结果：成功计划或带诊断的失败。
#[derive(Clone, Debug, PartialEq)]
pub enum PlanOutcome {
    /// 找到并通过 [`super::verify_plan`] 复核的计划。
    Solved(EditPlan),
    /// 未找到完整计划，带失败原因、节点数与失配样本数。
    Failed(PlanFailure),
}

/// 未找到完整计划时的诊断信息。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct PlanFailure {
    /// 失败原因分类。
    pub reason: PlanFailureReason,
    /// 截止失败时累计搜索过的节点数。
    pub nodes: u64,
    /// 失败时 oracle 在待编辑网络上的失配样本数。
    pub mismatches: usize,
}

/// 编辑计划失败的原因分类。
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum PlanFailureReason {
    /// 空网本来就不满足 oracle，且没有可编辑的层。
    EmptyNetwork,
    /// 某一行在 `max_changes` 上限内穷尽搜索后无解。
    RowInfeasible {
        /// 层号。
        layer: usize,
        /// 行号。
        row: usize,
        /// 该行允许的最大三值改动数。
        max_changes: usize,
    },
    /// 某一行搜索耗尽节点预算，不能断言无解。
    RowBudgetExhausted {
        /// 层号。
        layer: usize,
        /// 行号。
        row: usize,
    },
    /// 全局节点预算耗尽。
    TotalBudgetExhausted,
    /// 输出层需要回推，但没有可用的隐藏层候选。
    NoHiddenCandidates,
    /// 尝试了全部隐藏层候选仍未找到完整计划。
    HiddenCandidatesExhausted {
        /// 实际尝试的隐藏候选数。
        tried: usize,
        /// 其中有多少次因行级节点预算耗尽而中断。
        budget_hits: usize,
    },
    /// 找到候选计划但独立复核拒绝（内部一致性错误）。
    VerificationFailed,
}
