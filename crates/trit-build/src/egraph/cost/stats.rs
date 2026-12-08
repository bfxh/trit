//! 表达式按代价模型回算，用于报告与提取结果交叉核对。

use trit_core::Expr;

use super::super::Op;
use super::CostModel;

pub(crate) fn expr_stats(expr: &Expr, model: CostModel) -> (u64, u64) {
    match expr {
        Expr::Const(_) | Expr::Var(_) => (model.leaf(), 1),
        Expr::Not(inner) => {
            let (cost, nodes) = expr_stats(inner, model);
            (model.with_not(cost), nodes + 1)
        }
        Expr::And(left, right)
        | Expr::Or(left, right)
        | Expr::Xor(left, right)
        | Expr::Implies(left, right)
        | Expr::Equiv(left, right) => {
            let op = match expr {
                Expr::And(..) => Op::And,
                Expr::Or(..) => Op::Or,
                Expr::Xor(..) => Op::Xor,
                Expr::Implies(..) => Op::Implies,
                _ => Op::Equiv,
            };
            let (left_cost, left_nodes) = expr_stats(left, model);
            let (right_cost, right_nodes) = expr_stats(right, model);
            (
                model.with_bin(op, left_cost, right_cost),
                left_nodes + right_nodes + 1,
            )
        }
    }
}
