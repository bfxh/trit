//! IR 等价 oracle：SAT 判定必须附带独立 RUP/RAT 复算的 UNSAT 证书。
//!
//! `passes::verify` 与公开的 [`equivalent`] 都走这里；SAT 一侧只有证明
//! 通过 `trit_sat::cert` 的独立检查后才会返回“等价”。

use std::collections::HashSet;

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_eval::EquivalenceResult;

use trit_sat::cert::{CertifiedEquivalence, UnsatCertificate};

use crate::{Ir, IrError};

/// 带 UNSAT 证书的 IR 等价判定结果。
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum CertifiedIrEquivalence {
    /// 两边等价；证书可交给 `trit_sat::cert::verify_drat` 再次复核。
    Equivalent(UnsatCertificate),
    /// 两边不等价；附带反例。
    Different(EquivalenceResult),
}

impl CertifiedIrEquivalence {
    /// 是否判定为等价。
    pub fn is_equivalent(&self) -> bool {
        matches!(self, Self::Equivalent(_))
    }

    /// 等价时取出 UNSAT 证书。
    pub fn certificate(&self) -> Option<&UnsatCertificate> {
        match self {
            Self::Equivalent(cert) => Some(cert),
            Self::Different(_) => None,
        }
    }
}

/// 判断两个 IR 是否等价；等价结果附带已独立复算的 UNSAT 证书。
pub fn equivalent(a: &Ir, b: &Ir, alg: Algebra) -> Result<CertifiedIrEquivalence, IrError> {
    let left = a.to_expr()?;
    let right = b.to_expr()?;
    match decide(&left, &right, alg, "ir::equivalent")? {
        CertifiedEquivalence::Equivalent(cert) => Ok(CertifiedIrEquivalence::Equivalent(cert)),
        CertifiedEquivalence::Different(result) => Ok(CertifiedIrEquivalence::Different(result)),
    }
}

/// `passes::verify` 使用的 SAT 证书检查；与 `trit-bdd`、有界枚举组成三重复核。
pub(crate) fn verify_sat(
    left: &Expr,
    right: &Expr,
    alg: Algebra,
    pass: &'static str,
) -> Result<(), IrError> {
    if decide(left, right, alg, pass)?.is_equivalent() {
        Ok(())
    } else {
        Err(IrError::NotEquivalent {
            pass,
            oracle: "trit-sat+cert",
        })
    }
}

fn decide(
    left: &Expr,
    right: &Expr,
    alg: Algebra,
    pass: &'static str,
) -> Result<CertifiedEquivalence, IrError> {
    trit_sat::cert::equivalent_symbolic_certified(left, right, alg, &HashSet::new()).map_err(
        |err| IrError::Oracle {
            pass,
            detail: format!("trit-sat+cert: {err}"),
        },
    )
}
