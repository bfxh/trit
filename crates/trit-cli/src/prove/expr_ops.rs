//! `PExpr` 的方法：有理式归约、次数与项数估计、变量收集。
//!
//! 从 `ast.rs` 拆出来是为了模块预算：`ast.rs` 的台账上限是 21 行，只够放 enum。
//! `impl` 块放在哪个模块都不影响调用方，所以这边只管加方法。

use super::ast::PExpr;

fn add(lhs: PExpr, rhs: PExpr) -> PExpr {
    PExpr::Add(Box::new(lhs), Box::new(rhs))
}

fn mul(lhs: PExpr, rhs: PExpr) -> PExpr {
    PExpr::Mul(Box::new(lhs), Box::new(rhs))
}

fn one() -> PExpr {
    PExpr::Const(1)
}

impl PExpr {
    /// 递归收集出现的变量。
    pub(crate) fn collect_vars(&self, found: &mut [bool; 3]) {
        match self {
            Self::Const(_) => {}
            Self::Var(var) => {
                if let Some(slot) = found.get_mut(usize::from(var.0)) {
                    *slot = true;
                }
            }
            Self::Add(a, b) | Self::Sub(a, b) | Self::Mul(a, b) | Self::Div(a, b) => {
                a.collect_vars(found);
                b.collect_vars(found);
            }
            Self::Pow(a, _) | Self::Neg(a) => a.collect_vars(found),
        }
    }

    /// 总次数的上界。除法按分子分母的较大者算，不做约分。
    pub(crate) fn degree_bound(&self) -> usize {
        match self {
            Self::Const(_) => 0,
            Self::Var(_) => 1,
            Self::Add(a, b) | Self::Sub(a, b) | Self::Div(a, b) => {
                a.degree_bound().max(b.degree_bound())
            }
            Self::Mul(a, b) => a.degree_bound().saturating_add(b.degree_bound()),
            Self::Pow(a, exp) => a.degree_bound().saturating_mul(*exp as usize),
            Self::Neg(a) => a.degree_bound(),
        }
    }

    /// 展开后项数的**估计**。齐次式按 `C(d+v-1, v-1)` 算，非齐次按 `C(d+v, v)` 算；
    /// 后者是「次数不超过 d」的多项式上界，比实际宽，但对 `(x+1)^1000` 这种
    /// 非齐次但实际很窄的式子给的是 1001 而不是 2^1000。
    ///
    /// 用途是提前拒绝明显过大的式子，不是精确计数——真正的兜底在
    /// `trit_mdd` 里的项数上限。
    pub(crate) fn terms_upper(&self) -> usize {
        let mut found = [false; 3];
        self.collect_vars(&mut found);
        let vars = found.iter().filter(|&&seen| seen).count();
        let degree = self.degree_bound();
        match self.homogeneous_degree() {
            Some(_) if vars > 0 => binomial(degree + vars - 1, vars - 1),
            _ => binomial(degree + vars, vars),
        }
    }

    /// 齐次次数。`None` 表示不是齐次式（或零多项式，次数无意义）。
    pub(crate) fn homogeneous_degree(&self) -> Option<usize> {
        match self {
            Self::Const(0) => None,
            Self::Const(_) => Some(0),
            Self::Var(_) => Some(1),
            Self::Add(a, b) | Self::Sub(a, b) => {
                match (a.homogeneous_degree(), b.homogeneous_degree()) {
                    (Some(lhs), Some(rhs)) if lhs == rhs => Some(lhs),
                    _ => None,
                }
            }
            Self::Mul(a, b) => Some(
                a.homogeneous_degree()?
                    .saturating_add(b.homogeneous_degree()?),
            ),
            Self::Pow(a, exp) => Some(a.homogeneous_degree()?.saturating_mul(*exp as usize)),
            Self::Neg(a) => a.homogeneous_degree(),
            Self::Div(..) => None,
        }
    }
}

/// `C(n, k)`，`k` 只可能是 0..=3。饱和到 `usize::MAX`。
fn binomial(n: usize, k: usize) -> usize {
    let mut product: u128 = 1;
    for step in 0..k {
        product = product.saturating_mul((n - step) as u128);
        product /= step as u128 + 1;
    }
    usize::try_from(product).unwrap_or(usize::MAX)
}

/// 把表达式写成 `num / den`。不做约分，分母为零留给调用方检查。
///
/// 这是给「模 `n` 下判有理式」用的：`a/b ≡ c/d` 归约成 `a*d ≡ c*b`，
/// 证的是有理函数恒等，不保证两侧在分母为零的点上有定义。
pub(crate) fn to_fraction(expr: &PExpr) -> (PExpr, PExpr) {
    match expr {
        PExpr::Const(_) | PExpr::Var(_) => (expr.clone(), one()),
        PExpr::Neg(inner) => {
            let (num, den) = to_fraction(inner);
            (PExpr::Neg(Box::new(num)), den)
        }
        PExpr::Add(a, b) => {
            let (an, ad) = to_fraction(a);
            let (bn, bd) = to_fraction(b);
            (add(mul(an, bd.clone()), mul(bn, ad.clone())), mul(ad, bd))
        }
        PExpr::Sub(a, b) => {
            let (an, ad) = to_fraction(a);
            let (bn, bd) = to_fraction(b);
            (
                PExpr::Sub(Box::new(mul(an, bd.clone())), Box::new(mul(bn, ad.clone()))),
                mul(ad, bd),
            )
        }
        PExpr::Mul(a, b) => {
            let (an, ad) = to_fraction(a);
            let (bn, bd) = to_fraction(b);
            (mul(an, bn), mul(ad, bd))
        }
        PExpr::Div(a, b) => {
            let (an, ad) = to_fraction(a);
            let (bn, bd) = to_fraction(b);
            (mul(an, bd), mul(ad, bn))
        }
        PExpr::Pow(base, exp) => {
            let (num, den) = to_fraction(base);
            (
                PExpr::Pow(Box::new(num), *exp),
                PExpr::Pow(Box::new(den), *exp),
            )
        }
    }
}

/// 分母是不是常数 1。
pub(crate) fn is_one(expr: &PExpr) -> bool {
    matches!(expr, PExpr::Const(1))
}

#[cfg(test)]
mod tests {
    use super::*;
    use trit_mdd::Var;

    #[test]
    fn binomial_counts_terms_for_three_vars() {
        // (x+y+z)^40 是齐次式，项数是 C(42,2) = 861，不是 C(43,3)。
        assert_eq!(binomial(42, 2), 861);
        assert_eq!(binomial(1001, 1), 1001);
        assert_eq!(binomial(7, 0), 1);
    }

    #[test]
    fn to_fraction_moves_division_to_the_denominator() {
        // `(x+1)/2` 的分母是 `1*2`，不化简；只要不是 1 就说明除法被搬到了分母上。
        let expr = PExpr::Div(
            Box::new(add(PExpr::Var(Var::X), one())),
            Box::new(PExpr::Const(2)),
        );
        let (num, den) = to_fraction(&expr);
        assert!(!is_one(&den), "分母不应被压成 1");
        assert!(!is_one(&num));
    }

    #[test]
    fn terms_upper_estimates_expansion() {
        let base = PExpr::Add(Box::new(PExpr::Var(Var::X)), Box::new(PExpr::Const(1)));
        let expr = PExpr::Pow(Box::new(base), 1000);
        assert_eq!(expr.terms_upper(), 1001);
        assert_eq!(expr.degree_bound(), 1000);
    }
}
