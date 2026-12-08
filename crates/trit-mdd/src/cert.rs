//! 证书与独立检查器。
//!
//! 三条不变量：
//!
//! 1. `Proven` 一定带证书，[`verify_equiv`] / [`verify_identity`] 能**从头复算**，
//!    不依赖产生结论时的任何引擎状态；
//! 2. `Refuted` 的反例一定被重新求值确认过（引擎自己先复核一遍，检查器再复核一遍）；
//! 3. 复算不上就报 [`UnknownReason`]，绝不把"没查出来"说成"证成了"。

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::value::Ternary;
use trit_eval::{Assignment, decode_assignment, eval};

use crate::expr::PolyExpr;
use crate::residue::{ModulusPlan, Poly, ResidueError};

/// 判定结论。
#[derive(Debug, Clone, PartialEq)]
pub enum Verdict {
    /// 证成，附可复核证书。
    Proven(Certificate),
    /// 证伪，附可复核反例。
    Refuted(Refutation),
    /// 没结论（预算不足或证书通道覆盖不到）。
    Unknown(UnknownReason),
}

impl Verdict {
    /// 是否证成。
    pub fn is_proven(&self) -> bool {
        matches!(self, Self::Proven(_))
    }

    /// 是否证伪。
    pub fn is_refuted(&self) -> bool {
        matches!(self, Self::Refuted(_))
    }
}

/// `Unknown` 的原因。
#[derive(Debug, Clone, PartialEq, Eq, thiserror::Error)]
pub enum UnknownReason {
    /// 变量数超出预算。
    #[error("变量数 {vars} 超过上限 {limit}")]
    TooManyVariables {
        /// 实际变量数。
        vars: usize,
        /// 上限。
        limit: usize,
    },
    /// 节点数超出预算。
    #[error("MDD 节点数超过上限 {limit}")]
    NodeBudget {
        /// 上限。
        limit: usize,
    },
    /// 可复核点数超出预算（证书通道覆盖不到）。
    #[error("可复核点数 {points} 超过上限 {limit}")]
    CertificateBudget {
        /// 点数。
        points: u64,
        /// 上限。
        limit: u64,
    },
    /// 模数总次数不足以唯一确定该次数的多项式。
    #[error("模数总次数 {have} 不足以覆盖次数上界 {need}")]
    DegreeBound {
        /// 需要的最小总次数。
        need: usize,
        /// 现有总次数。
        have: usize,
    },
    /// 后端错误（打包/图构造）。
    #[error("引擎内部失败：{0}")]
    Backend(String),
}

/// 可复核的证明。
#[derive(Debug, Clone, PartialEq)]
pub enum Certificate {
    /// 小变量域上的穷举表：逐点重算即为完整证明。
    Table(TableCert),
    /// 多模数残数：CRT 唯一性 + 次数上界。
    Residue(ResidueCert),
    /// 两个多项式逐系数相同（结构性相等）。
    Identical(IdenticalCert),
}

impl Certificate {
    /// 证书种类。
    pub fn kind(&self) -> &'static str {
        match self {
            Self::Table(_) => "table",
            Self::Residue(_) => "residue",
            Self::Identical(_) => "identical",
        }
    }
}

/// 穷举表证书：变量、语义、两侧表达式与点数。
#[derive(Debug, Clone, PartialEq)]
pub struct TableCert {
    /// 变量顺序。
    pub vars: Vec<String>,
    /// 代数语义。
    pub alg: Algebra,
    /// 左侧表达式。
    pub lhs: Expr,
    /// 右侧表达式。
    pub rhs: Expr,
    /// 点数（必须等于 `3^vars.len()`）。
    pub points: u64,
}

/// 残数证书：两侧表达式、模数表与各自的余式。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ResidueCert {
    /// 左侧表达式。
    pub lhs: PolyExpr,
    /// 右侧表达式。
    pub rhs: PolyExpr,
    /// 模多项式（两两互素）。
    pub moduli: Vec<Poly>,
    /// 左侧逐模余式。
    pub lhs_res: Vec<Poly>,
    /// 右侧逐模余式。
    pub rhs_res: Vec<Poly>,
}

/// 结构性相等证书。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct IdenticalCert {
    /// 左侧表达式。
    pub lhs: PolyExpr,
    /// 右侧表达式。
    pub rhs: PolyExpr,
}

/// 可复核的反例。
#[derive(Debug, Clone, PartialEq)]
pub enum Refutation {
    /// 一个具体赋值，两侧取值不同。
    Assignment(AssignmentWitness),
    /// 某个模数下两侧余式不同。
    ResidueMismatch(ResidueMismatch),
}

/// 赋值反例。
#[derive(Debug, Clone, PartialEq)]
pub struct AssignmentWitness {
    /// 变量顺序。
    pub vars: Vec<String>,
    /// 各变量取值。
    pub values: Vec<Ternary>,
    /// 左侧在该赋值下的值。
    pub lhs: Ternary,
    /// 右侧在该赋值下的值。
    pub rhs: Ternary,
}

/// 模数余式反例。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ResidueMismatch {
    /// 暴露差异的模多项式。
    pub modulus: Poly,
    /// 左侧余式。
    pub lhs: Poly,
    /// 右侧余式。
    pub rhs: Poly,
}

/// 检查器错误。
#[derive(Debug, Clone, PartialEq, Eq, thiserror::Error)]
pub enum CertError {
    /// 证书与待检命题不匹配。
    #[error("证书与待检命题不匹配")]
    StatementMismatch,
    /// 点数与变量数不一致。
    #[error("证书声称 {claimed} 点，实际应为 {actual} 点")]
    PointCountMismatch {
        /// 证书声称的点数。
        claimed: u64,
        /// 实际点数。
        actual: u64,
    },
    /// 超出复核点数预算。
    #[error("复核需要 {points} 点，超过上限 {limit}")]
    PointBudget {
        /// 需要的点数。
        points: u64,
        /// 上限。
        limit: u64,
    },
    /// 穷举发现某点两侧不等。
    #[error("第 {index} 个赋值处左侧 {lhs} 与右侧 {rhs} 不等")]
    TableMismatch {
        /// 赋值编号。
        index: u64,
        /// 左侧取值。
        lhs: Ternary,
        /// 右侧取值。
        rhs: Ternary,
    },
    /// 模数总次数不足以推出恒等。
    #[error("模数总次数 {have} 不足以覆盖次数上界 {need}")]
    DegreeBound {
        /// 需要的最小总次数。
        need: usize,
        /// 现有总次数。
        have: usize,
    },
    /// 证书里的余式表与复算结果不一致。
    #[error("证书里的余式表与复算结果不一致")]
    ResidueTableMismatch,
    /// 两侧在某模数下余式不同。
    #[error("第 {index} 个模数下两侧余式不同")]
    ResidueMismatch {
        /// 模数下标。
        index: usize,
    },
    /// 结构性相等证书被证伪。
    #[error("声称逐系数相等，但两侧多项式不同")]
    NotIdentical,
    /// 反例并未真正反例。
    #[error("反例复核失败：两侧取值相同（都是 {0}）")]
    WitnessNotRefuting(Ternary),
    /// 反例记录的取值与复算不一致。
    #[error("反例记录的左侧取值 {recorded} 与复算 {actual} 不一致")]
    WitnessValueMismatch {
        /// 记录值。
        recorded: Ternary,
        /// 复算值。
        actual: Ternary,
    },
    /// 残数层错误。
    #[error(transparent)]
    Residue(#[from] ResidueError),
}

/// 复核「表达式等价」类的结论。
pub fn verify_equiv(
    verdict: &Verdict,
    lhs: &Expr,
    rhs: &Expr,
    alg: Algebra,
    max_points: u64,
) -> Result<(), CertError> {
    match verdict {
        Verdict::Proven(Certificate::Table(cert)) => verify_table(cert, lhs, rhs, alg, max_points),
        Verdict::Proven(other) => {
            let _ = other;
            Err(CertError::StatementMismatch)
        }
        Verdict::Refuted(Refutation::Assignment(witness)) => verify_witness(witness, lhs, rhs, alg),
        Verdict::Refuted(_) => Err(CertError::StatementMismatch),
        Verdict::Unknown(_) => Err(CertError::StatementMismatch),
    }
}

/// 复核「多项式恒等」类的结论。
pub fn verify_identity(verdict: &Verdict, lhs: &PolyExpr, rhs: &PolyExpr) -> Result<(), CertError> {
    match verdict {
        Verdict::Proven(Certificate::Residue(cert)) => verify_residue(cert, lhs, rhs),
        Verdict::Proven(Certificate::Identical(cert)) => {
            if &cert.lhs != lhs || &cert.rhs != rhs {
                return Err(CertError::StatementMismatch);
            }
            if lhs != rhs {
                return Err(CertError::NotIdentical);
            }
            Ok(())
        }
        Verdict::Proven(_) => Err(CertError::StatementMismatch),
        Verdict::Refuted(Refutation::ResidueMismatch(mismatch)) => {
            if mismatch.lhs != lhs.eval_mod(&mismatch.modulus)? {
                return Err(CertError::ResidueTableMismatch);
            }
            if mismatch.rhs != rhs.eval_mod(&mismatch.modulus)? {
                return Err(CertError::ResidueTableMismatch);
            }
            if mismatch.lhs == mismatch.rhs {
                return Err(CertError::ResidueTableMismatch);
            }
            Ok(())
        }
        Verdict::Refuted(_) => Err(CertError::StatementMismatch),
        Verdict::Unknown(_) => Err(CertError::StatementMismatch),
    }
}

fn verify_table(
    cert: &TableCert,
    lhs: &Expr,
    rhs: &Expr,
    alg: Algebra,
    max_points: u64,
) -> Result<(), CertError> {
    if cert.alg != alg || &cert.lhs != lhs || &cert.rhs != rhs {
        return Err(CertError::StatementMismatch);
    }
    let actual = 3u64
        .checked_pow(
            u32::try_from(cert.vars.len()).map_err(|_| CertError::PointBudget {
                points: u64::MAX,
                limit: max_points,
            })?,
        )
        .ok_or(CertError::PointBudget {
            points: u64::MAX,
            limit: max_points,
        })?;
    if actual != cert.points {
        return Err(CertError::PointCountMismatch {
            claimed: cert.points,
            actual,
        });
    }
    if actual > max_points {
        return Err(CertError::PointBudget {
            points: actual,
            limit: max_points,
        });
    }
    for index in 0..actual {
        let assignment = decode_assignment(index, &cert.vars);
        let left = eval(lhs, &assignment, alg);
        let right = eval(rhs, &assignment, alg);
        if left != right {
            return Err(CertError::TableMismatch {
                index,
                lhs: left,
                rhs: right,
            });
        }
    }
    Ok(())
}

fn verify_witness(
    witness: &AssignmentWitness,
    lhs: &Expr,
    rhs: &Expr,
    alg: Algebra,
) -> Result<(), CertError> {
    if witness.values.len() != witness.vars.len() {
        return Err(CertError::StatementMismatch);
    }
    let mut assignment = Assignment::new();
    for (name, value) in witness.vars.iter().zip(&witness.values) {
        assignment.set(name.clone(), *value);
    }
    let left = eval(lhs, &assignment, alg);
    let right = eval(rhs, &assignment, alg);
    if left != witness.lhs {
        return Err(CertError::WitnessValueMismatch {
            recorded: witness.lhs,
            actual: left,
        });
    }
    if left == right {
        return Err(CertError::WitnessNotRefuting(left));
    }
    Ok(())
}

fn verify_residue(cert: &ResidueCert, lhs: &PolyExpr, rhs: &PolyExpr) -> Result<(), CertError> {
    if &cert.lhs != lhs || &cert.rhs != rhs {
        return Err(CertError::StatementMismatch);
    }
    let plan = ModulusPlan::new(cert.moduli.clone())?;
    let need = degree_bound(lhs, rhs);
    let have = plan.total_degree();
    if have < need {
        return Err(CertError::DegreeBound { need, have });
    }
    let lhs_res = plan.eval_residues(lhs)?;
    let rhs_res = plan.eval_residues(rhs)?;
    if lhs_res != cert.lhs_res || rhs_res != cert.rhs_res {
        return Err(CertError::ResidueTableMismatch);
    }
    if let Some(index) = (0..lhs_res.len()).find(|&i| lhs_res[i] != rhs_res[i]) {
        return Err(CertError::ResidueMismatch { index });
    }
    Ok(())
}

/// 次数上界：两侧结构性上界的较大者 `+ 1`。
pub fn degree_bound(lhs: &PolyExpr, rhs: &PolyExpr) -> usize {
    lhs.degree_bound().max(rhs.degree_bound()) + 1
}
