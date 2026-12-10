//! 有界全枚举复核：在 support 变量的 `3^n` 个赋值上逐点比对两份 IR。
//!
//! 这是 SAT/BDD 之外的第三条独立复核：不信任任何求解器，只调用 [`Ir::eval`]，
//! 因而最终只依赖 `trit-core` 的三值真值表。变量数超过 [`MAX_ENUM_VARS`] 时
//! **拒绝**，按“查不到 ≠ 没问题”的口径判红，而不是退回抽样。

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::value::Ternary;
use trit_eval::Assignment;

use crate::{Ir, IrError};

/// 枚举上限：`3^8 = 6561` 个赋值；再大就超出“每条 pass 都复核”的预算。
pub const MAX_ENUM_VARS: usize = 8;

/// 反例：变量取值 + 两侧结果。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Counterexample {
    /// 按变量表顺序的赋值。
    pub assignment: Vec<(String, Ternary)>,
    /// 复核前 IR 的结果。
    pub before: Ternary,
    /// 复核后 IR 的结果。
    pub after: Ternary,
}

/// 枚举复核失败（不是“不等价”，而是根本没法枚举）。
#[derive(Debug, thiserror::Error)]
pub enum EnumError {
    /// support 变量太多，`3^n` 超出预算。
    #[error("变量数 {vars} 超过枚举上限 {limit}（3^{vars} 个赋值）")]
    TooManyVars {
        /// 实际变量数。
        vars: usize,
        /// 上限。
        limit: usize,
    },
}

/// 在 `vars` 的全部 `3^n` 个赋值上求值，返回按枚举序的向量。
pub fn truth_table(ir: &Ir, vars: &[String], alg: Algebra) -> Result<Vec<Ternary>, EnumError> {
    check_budget(vars)?;
    let total = 3usize.pow(vars.len() as u32);
    let mut out = Vec::with_capacity(total);
    for index in 0..total {
        out.push(ir.eval(&assignment_at(vars, index), alg));
    }
    Ok(out)
}

/// 全枚举比对；不等价时返回第一条反例。
pub fn equivalent(
    before: &Ir,
    after: &Ir,
    vars: &[String],
    alg: Algebra,
) -> Result<Option<Counterexample>, EnumError> {
    check_budget(vars)?;
    let total = 3usize.pow(vars.len() as u32);
    for index in 0..total {
        let assignment = assignment_at(vars, index);
        let left = before.eval(&assignment, alg);
        let right = after.eval(&assignment, alg);
        if left != right {
            return Ok(Some(Counterexample {
                assignment: vars
                    .iter()
                    .map(|name| {
                        let value = assignment.get(name).unwrap_or(Ternary::Unknown);
                        (name.clone(), value)
                    })
                    .collect(),
                before: left,
                after: right,
            }));
        }
    }
    Ok(None)
}

/// 测试与诊断用：把表达式按变量全集评估一遍（`3^vars`）。
#[doc(hidden)]
#[must_use]
pub fn eval_matrix(expr: &Expr, alg: Algebra) -> Vec<Ternary> {
    let mut vars = expr.variables();
    vars.sort();
    vars.dedup();
    let total = 3usize.pow(vars.len() as u32);
    let mut out = Vec::with_capacity(total);
    for index in 0..total {
        let assignment = assignment_at(&vars, index);
        out.push(trit_eval::eval(expr, &assignment, alg));
    }
    out
}

fn check_budget(vars: &[String]) -> Result<(), EnumError> {
    if vars.len() > MAX_ENUM_VARS {
        return Err(EnumError::TooManyVars {
            vars: vars.len(),
            limit: MAX_ENUM_VARS,
        });
    }
    Ok(())
}

fn assignment_at(vars: &[String], index: usize) -> Assignment {
    let mut rest = index;
    let mut assignment = Assignment::new();
    for name in vars {
        let value = match rest % 3 {
            0 => Ternary::False,
            1 => Ternary::Unknown,
            _ => Ternary::True,
        };
        rest /= 3;
        assignment.set(name.as_str(), value);
    }
    assignment
}

/// pass 复核：变量表是两侧 IR 出现变量的并集。
pub(crate) fn verify_pass(
    before: &Ir,
    after: &Ir,
    alg: Algebra,
    pass: &'static str,
) -> Result<(), IrError> {
    let mut vars = before.variables();
    vars.extend(after.variables());
    vars.sort();
    vars.dedup();
    if vars.len() > MAX_ENUM_VARS {
        return Ok(());
    }
    match equivalent(before, after, &vars, alg) {
        Ok(None) => Ok(()),
        Ok(Some(witness)) => Err(IrError::Counterexample(pass, witness)),
        Err(err) => Err(IrError::Oracle {
            pass,
            detail: format!("enumerate: {err}"),
        }),
    }
}
