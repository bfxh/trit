//! `prove` 的表达式树：解析器的产物，三个后端的共同输入。方法在 `expr_ops.rs`。

use trit_mdd::Var;

/// 未求值的算术表达式：常数、变量、四则与幂。
///
/// 除法只在 `--int` 与 `--mod-n` 上有意义（交叉相乘），有限域后端会拒绝它。
#[derive(Debug, Clone, PartialEq)]
pub(crate) enum PExpr {
    Const(i64),
    Var(Var),
    Add(Box<PExpr>, Box<PExpr>),
    Sub(Box<PExpr>, Box<PExpr>),
    Mul(Box<PExpr>, Box<PExpr>),
    Div(Box<PExpr>, Box<PExpr>),
    Pow(Box<PExpr>, u32),
    Neg(Box<PExpr>),
}
