//! `PExpr` → `IntExpr`：模展开只接受整数多项式，除法必须先被交叉相乘消掉。

use anyhow::{Result, bail};
use trit_mdd::{IntExpr, expand};

use super::super::PExpr;

/// `PExpr` → `IntExpr`。除法不在这里出现：调用方已经交叉相乘过。
pub(super) fn to_expr(expr: &PExpr) -> Result<IntExpr> {
    match expr {
        PExpr::Const(value) => Ok(IntExpr::constant(i128::from(*value))),
        PExpr::Var(var) => Ok(IntExpr::Var(*var)),
        PExpr::Add(a, b) => Ok(IntExpr::plus(to_expr(a)?, to_expr(b)?)),
        PExpr::Sub(a, b) => Ok(IntExpr::minus(to_expr(a)?, to_expr(b)?)),
        PExpr::Mul(a, b) => Ok(IntExpr::times(to_expr(a)?, to_expr(b)?)),
        PExpr::Pow(base, exp) => Ok(IntExpr::pow(to_expr(base)?, *exp as usize)),
        PExpr::Neg(inner) => Ok(IntExpr::Neg(Box::new(to_expr(inner)?))),
        PExpr::Div(..) => bail!("内部错误：交叉相乘后仍有除法"),
    }
}

/// 判断一个式子在该模数下是不是恒为零。分母检查必须走这条，不能看系数非零。
pub(super) fn is_zero(expr: &PExpr, modulus: u64) -> Result<bool> {
    match expand(&to_expr(expr)?, modulus) {
        Ok(poly) => Ok(poly.term_count() == 0),
        Err(error) => bail!("检查分母时模展开失败：{error}"),
    }
}
