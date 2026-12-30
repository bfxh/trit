//! `Z[x, y, z]` 上的多项式表达式与恒等式判定。
//!
//! 这一层的判定是**精确**的：`Z` 上两个多项式相等，就是每项系数都相等。
//! 它同时也是最贵的——必须展开。所以它被放在需要「整数级结论」时才走的路径上，
//! 而不是默认路径。
//!
//! 判定结果只有三种：证成（附带展开式，本身就是证书）、证伪（附带首个不同的
//! 项与两侧系数）、判不了（系数越过 `i128` 或指数越过 `u16`）。第三种不是失败，
//! 是「这个后端回答不了」，由上层提示换后端或缩小规模。

use crate::multipoly::{IntOverflow, MultiPoly};
use crate::term::{Term, VAR_COUNT, Var};

/// `Z[x, y, z]` 上的多项式表达式（未展开）。
#[derive(Debug, Clone, PartialEq, Eq, Hash)]
pub enum IntExpr {
    /// 整数常数。
    Const(i128),
    /// 变量。
    Var(Var),
    /// 两项之和。
    Add(Box<Self>, Box<Self>),
    /// 取负。
    Neg(Box<Self>),
    /// 两项之积。
    Mul(Box<Self>, Box<Self>),
    /// 非负整数次幂。
    Pow(Box<Self>, usize),
}

impl IntExpr {
    /// 常数项。
    pub fn constant(value: i128) -> Self {
        Self::Const(value)
    }

    /// 和。
    pub fn plus(lhs: Self, rhs: Self) -> Self {
        Self::Add(Box::new(lhs), Box::new(rhs))
    }
    /// 差。
    pub fn minus(lhs: Self, rhs: Self) -> Self {
        Self::Add(Box::new(lhs), Box::new(Self::Neg(Box::new(rhs))))
    }

    /// 积。
    pub fn times(lhs: Self, rhs: Self) -> Self {
        Self::Mul(Box::new(lhs), Box::new(rhs))
    }

    /// 幂。
    pub fn pow(base: Self, exp: usize) -> Self {
        Self::Pow(Box::new(base), exp)
    }

    /// 结构性总次数上界：不展开，按运算规则累加。
    ///
    /// 只用于「展开会有多大」的预估与报错文案；判定本身以展开结果为准。
    pub fn degree_bound(&self) -> usize {
        match self {
            Self::Const(_) => 0,
            Self::Var(_) => 1,
            Self::Add(lhs, rhs) => lhs.degree_bound().max(rhs.degree_bound()),
            Self::Neg(inner) => inner.degree_bound(),
            Self::Mul(lhs, rhs) => lhs.degree_bound().saturating_add(rhs.degree_bound()),
            Self::Pow(base, exp) => base.degree_bound().saturating_mul(*exp),
        }
    }

    /// 展开成整数多项式。系数或指数溢出时报 `IntOverflow`。
    pub fn eval(&self) -> Result<MultiPoly, IntOverflow> {
        match self {
            Self::Const(value) => Ok(MultiPoly::constant(*value)),
            Self::Var(var) => Ok(MultiPoly::var(*var)),
            Self::Add(lhs, rhs) => lhs.eval()?.add(&rhs.eval()?),
            Self::Neg(inner) => inner.eval()?.neg(),
            Self::Mul(lhs, rhs) => lhs.eval()?.mul(&rhs.eval()?),
            Self::Pow(base, exp) => base.eval()?.pow(*exp),
        }
    }
}

/// 表达式里出现的变量（按 `Var` 下标顺序去重）。
///
/// 是自由函数而不是方法：变量收集是「读一遍表达式」，与构造无关，
/// 放外面也能让 `IntExpr` 的公开面小一点。
pub fn variables(expr: &IntExpr) -> Vec<Var> {
    let mut found = [false; VAR_COUNT];
    walk(expr, &mut found);
    (0..VAR_COUNT as u8)
        .filter(|&index| found[usize::from(index)])
        .map(Var)
        .collect()
}

fn walk(expr: &IntExpr, found: &mut [bool; VAR_COUNT]) {
    match expr {
        IntExpr::Const(_) => {}
        IntExpr::Var(var) => {
            if let Some(slot) = found.get_mut(usize::from(var.0)) {
                *slot = true;
            }
        }
        IntExpr::Add(lhs, rhs) | IntExpr::Mul(lhs, rhs) => {
            walk(lhs, found);
            walk(rhs, found);
        }
        IntExpr::Neg(inner) | IntExpr::Pow(inner, _) => walk(inner, found),
    }
}

/// `Z[x, y, z]` 恒等式的判定结果。
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum IntVerdict {
    /// 两侧展开后逐项相等。展开式本身就是证书。
    Proven { expanded: MultiPoly },
    /// 首个系数不同的项与两侧的值。
    Refuted { term: Term, lhs: i128, rhs: i128 },
    /// 展开时溢出，这个后端给不出结论。
    Unknown { reason: IntOverflow },
}

/// 判定 `lhs ≡ rhs` 在 `Z[x, y, z]` 上是否成立。
///
/// 两侧都必须能完整展开；只要一侧溢出就报 `Unknown`，不会因为「另一边算完了」
/// 就给出半个结论。
pub fn prove_int_identity(lhs: &IntExpr, rhs: &IntExpr) -> IntVerdict {
    let left = match lhs.eval() {
        Ok(poly) => poly,
        Err(reason) => return IntVerdict::Unknown { reason },
    };
    let right = match rhs.eval() {
        Ok(poly) => poly,
        Err(reason) => return IntVerdict::Unknown { reason },
    };
    match left.first_difference(&right) {
        None => IntVerdict::Proven { expanded: left },
        Some((term, l, r)) => IntVerdict::Refuted {
            term,
            lhs: l,
            rhs: r,
        },
    }
}
