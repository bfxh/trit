//! 反例复核：把 MDD 差集取出的路径展开成全局赋值，再用原表达式重算一遍。
//!
//! 独立成模块的理由有两个：一是「反例必须能被独立复现」这条约束不该藏在
//! 判定流程里；二是 `lib.rs` 与 `mdd.rs` 都接近各自的模块预算，把这段
//! 跨层胶水放在这里，谁都不用变胖。

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::value::Ternary;
use trit_eval::{Assignment, eval};

use crate::cert::{AssignmentWitness, UnknownReason};
use crate::mdd::{Mdd, MddError, NodeId};

/// 把 MDD 层的失败翻译成「判不了」的原因。
pub(crate) fn backend_reason(error: &MddError) -> UnknownReason {
    match error {
        MddError::Budget { limit } => UnknownReason::NodeBudget { limit: *limit },
        other => UnknownReason::Backend(other.to_string()),
    }
}

/// 从差集图取一条到 `True` 的路径，展开成全局赋值，再用原表达式复核一遍。
///
/// 复核不通过（MDD 说不同、原表达式说相同）时宁可报 `Unknown` 也不发假反例。
pub(crate) fn refute_witness(
    mdd: &Mdd,
    diff: NodeId,
    lhs: &Expr,
    rhs: &Expr,
    alg: Algebra,
) -> Result<AssignmentWitness, UnknownReason> {
    let digits = mdd
        .witness_to(diff, Ternary::True)
        .ok_or_else(|| UnknownReason::Backend("差集取不到 True 路径".to_string()))?;
    let values = mdd
        .packing()
        .flatten(&digits)
        .map_err(|error| UnknownReason::Backend(error.to_string()))?;
    let vars = mdd.packing().vars().to_vec();
    let mut assignment = Assignment::new();
    for (name, value) in vars.iter().zip(&values) {
        assignment.set(name.clone(), *value);
    }
    let left = eval(lhs, &assignment, alg);
    let right = eval(rhs, &assignment, alg);
    if left == right {
        // MDD 说不同、原表达式说相同：宁可报 Unknown，也不发假反例。
        return Err(UnknownReason::Backend("反例复核不一致".to_string()));
    }
    Ok(AssignmentWitness {
        vars,
        values,
        lhs: left,
        rhs: right,
    })
}
