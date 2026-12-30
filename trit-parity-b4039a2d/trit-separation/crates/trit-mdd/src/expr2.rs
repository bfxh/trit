//! `GF(2^k)[x]` 上的未展开表达式、残数判定与可复核证书。
//!
//! 与 [`crate::expr`] 的分工完全一致：表达式保持**未展开**，求值走同态
//! （`eval_mod` 直接进商环），因为「展开后再比系数」对 `(x+1)^1024` 这类
//! Frobenius 恒等式没有意义——展开有 1025 项，而投影只需要几个小模数。
//!
//! 判据与 `GF(3)` 层相同：若 `Σ deg fᵢ > max(deg L, deg R)` 且逐模余式全相等，
//! 则 `L = R`（CRT 唯一性，确定性论证）。次数上界走结构性估计，只高估不低估。

use crate::gf2::{Gf2, Gf2Error, Plan2, Poly2};

/// 未展开的 `GF(2^k)[x]` 多项式表达式。
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Poly2Expr {
    /// 常数（必须落在 `0..2^k`）。
    Const(u8),
    /// 变量 `x`。
    X,
    /// 加法（= 减法）。
    Plus(Box<Self>, Box<Self>),
    /// 乘法。
    Times(Box<Self>, Box<Self>),
    /// 非负整数次幂。
    Pow(Box<Self>, u32),
}

impl Poly2Expr {
    /// 常数。
    pub fn constant(value: u8) -> Self {
        Self::Const(value)
    }

    /// 两个表达式相加。
    pub fn plus(self, other: Self) -> Self {
        Self::Plus(Box::new(self), Box::new(other))
    }

    /// 两个表达式相乘。
    pub fn times(self, other: Self) -> Self {
        Self::Times(Box::new(self), Box::new(other))
    }

    /// 取幂。
    pub fn pow(self, exp: u32) -> Self {
        Self::Pow(Box::new(self), exp)
    }

    /// 结构性次数上界（只高估，不低估）。
    pub fn degree_bound(&self) -> usize {
        match self {
            Self::Const(_) => 0,
            Self::X => 1,
            Self::Plus(a, b) => a.degree_bound().max(b.degree_bound()),
            Self::Times(a, b) => a.degree_bound().saturating_add(b.degree_bound()),
            Self::Pow(base, exp) => base
                .degree_bound()
                .saturating_mul(usize::try_from(*exp).unwrap_or(usize::MAX)),
        }
    }

    /// 完整展开求值（只用于小规模自检）。
    pub fn eval(&self, field: Gf2) -> Result<Poly2, Gf2Error> {
        match self {
            Self::Const(value) => Poly2::from_coeffs(field, &[*value]),
            Self::X => Ok(Poly2::x(field)),
            Self::Plus(a, b) => a.eval(field)?.add(&b.eval(field)?),
            Self::Times(a, b) => a.eval(field)?.mul(&b.eval(field)?),
            Self::Pow(base, exp) => {
                let mut acc = Poly2::one(field);
                let mut cur = base.eval(field)?;
                let mut e = *exp;
                while e > 0 {
                    if e & 1 == 1 {
                        acc = acc.mul(&cur)?;
                    }
                    cur = cur.mul(&cur)?;
                    e >>= 1;
                }
                Ok(acc)
            }
        }
    }

    /// 在商环 `GF(2^k)[x]/(modulus)` 里求值，**不展开**。
    pub fn eval_mod(&self, field: Gf2, modulus: &Poly2) -> Result<Poly2, Gf2Error> {
        match self {
            Self::Const(value) => Poly2::from_coeffs(field, &[*value])?.rem(modulus),
            Self::X => Ok(Poly2::x(field).rem(modulus)?),
            Self::Plus(a, b) => Ok(a
                .eval_mod(field, modulus)?
                .add(&b.eval_mod(field, modulus)?)?
                .rem(modulus)?),
            Self::Times(a, b) => a
                .eval_mod(field, modulus)?
                .mul_mod(&b.eval_mod(field, modulus)?, modulus),
            Self::Pow(base, exp) => base
                .eval_mod(field, modulus)?
                .pow_mod(u64::from(*exp), modulus),
        }
    }
}

/// 次数上界：两侧结构性上界的较大者 `+ 1`。
pub fn degree_bound(lhs: &Poly2Expr, rhs: &Poly2Expr) -> usize {
    lhs.degree_bound().max(rhs.degree_bound()).saturating_add(1)
}

/// 残数证书：模数表 + 两侧在每个模数下的余式。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ResidueCert2 {
    /// 模多项式（两两互素）。
    pub moduli: Vec<Poly2>,
    /// 左侧逐模余式。
    pub lhs_res: Vec<Poly2>,
    /// 右侧逐模余式。
    pub rhs_res: Vec<Poly2>,
}

/// 判定结果。
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Verdict2 {
    /// 恒等，附可复核证书。
    Proven {
        /// 模数总次数（`> max(deg L, deg R)`）。
        total_degree: usize,
        /// 证书。
        certificate: ResidueCert2,
    },
    /// 不等，给出第一个不等的模数。
    Refuted {
        /// 第几个模数。
        index: usize,
        /// 该模数。
        modulus: Poly2,
        /// 左侧余式。
        lhs: Poly2,
        /// 右侧余式。
        rhs: Poly2,
    },
    /// 证据不足（总次数不够）。
    Unknown(Unknown2),
}

/// 判不了的原因。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Unknown2 {
    /// 模数总次数小于次数上界。
    DegreeBound {
        /// 需要的最小总次数。
        need: usize,
        /// 方案实际总次数。
        have: usize,
    },
}

/// 判定两个表达式在 `GF(2^k)[x]` 上是否恒等。
pub fn prove_poly2_identity(
    field: Gf2,
    lhs: &Poly2Expr,
    rhs: &Poly2Expr,
    plan: &Plan2,
) -> Result<Verdict2, Gf2Error> {
    let need = degree_bound(lhs, rhs);
    let have = plan.total_degree();
    if have < need {
        return Ok(Verdict2::Unknown(Unknown2::DegreeBound { need, have }));
    }

    let lhs_res: Vec<Poly2> = plan
        .moduli()
        .iter()
        .map(|modulus| lhs.eval_mod(field, modulus))
        .collect::<Result<_, _>>()?;
    let rhs_res: Vec<Poly2> = plan
        .moduli()
        .iter()
        .map(|modulus| rhs.eval_mod(field, modulus))
        .collect::<Result<_, _>>()?;

    if let Some(index) = (0..lhs_res.len()).find(|&i| lhs_res[i] != rhs_res[i]) {
        return Ok(Verdict2::Refuted {
            index,
            modulus: plan.moduli()[index].clone(),
            lhs: lhs_res[index].clone(),
            rhs: rhs_res[index].clone(),
        });
    }

    Ok(Verdict2::Proven {
        total_degree: have,
        certificate: ResidueCert2 {
            moduli: plan.moduli().to_vec(),
            lhs_res,
            rhs_res,
        },
    })
}

/// 残数证书的独立检查器：不信任判定器，自己重建方案并复算。
#[derive(Debug, Clone, PartialEq, Eq, thiserror::Error)]
pub enum Cert2Error {
    /// 底层域/多项式错误。
    #[error(transparent)]
    Field(#[from] Gf2Error),
    /// 模数总次数不足。
    #[error("模数总次数不足：需要 {need}，方案只有 {have}")]
    DegreeBound {
        /// 需要的最小总次数。
        need: usize,
        /// 方案实际总次数。
        have: usize,
    },
    /// 证书里的余式表与复算结果不一致。
    #[error("证书里的余式表与复算结果不一致")]
    ResidueTableMismatch,
    /// 某个模数下两侧余式不等。
    #[error("第 {index} 个模数下两侧余式不等")]
    ResidueMismatch {
        /// 第几个模数。
        index: usize,
    },
}

/// 复核一份残数证书。
pub fn verify_residue_cert2(
    cert: &ResidueCert2,
    field: Gf2,
    lhs: &Poly2Expr,
    rhs: &Poly2Expr,
) -> Result<(), Cert2Error> {
    let plan = Plan2::new(field, cert.moduli.clone())?;
    let need = degree_bound(lhs, rhs);
    let have = plan.total_degree();
    if have < need {
        return Err(Cert2Error::DegreeBound { need, have });
    }

    let lhs_res: Vec<Poly2> = plan
        .moduli()
        .iter()
        .map(|modulus| lhs.eval_mod(field, modulus))
        .collect::<Result<_, _>>()?;
    let rhs_res: Vec<Poly2> = plan
        .moduli()
        .iter()
        .map(|modulus| rhs.eval_mod(field, modulus))
        .collect::<Result<_, _>>()?;
    if lhs_res != cert.lhs_res || rhs_res != cert.rhs_res {
        return Err(Cert2Error::ResidueTableMismatch);
    }
    if let Some(index) = (0..lhs_res.len()).find(|&i| lhs_res[i] != rhs_res[i]) {
        return Err(Cert2Error::ResidueMismatch { index });
    }
    Ok(())
}
