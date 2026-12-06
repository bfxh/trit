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

    /// 展开后项数的**估计**：沿表达式树累加（`a+b` 相加、`a*b` 相乘、`a^n` 用平方-乘
    /// 逐轮模拟），每一步再用组合上界压住——齐次 `C(d+v-1, v-1)`，非齐次 `C(d+v, v)`。
    ///
    /// 不能按整体次数直接套 `C(d+v, v)`：`(x+y+z)^10 + 1` 实际 67 项，那个口径给 286，
    /// 一个 `+1` 就让非齐次上界生效、多出来的项全是虚报。累加式只多算那一项。
    ///
    /// 用途是提前拒绝明显过大的式子，不是精确计数——真正的兜底在
    /// `trit_mdd` 里的项数上限。
    pub(crate) fn terms_upper(&self) -> usize {
        let mut found = [false; 3];
        self.collect_vars(&mut found);
        let vars = found.iter().filter(|&&seen| seen).count();
        usize::try_from(self.pairings_rec(vars).0).unwrap_or(usize::MAX)
    }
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
    }

    #[test]
    fn terms_upper_adds_up_instead_of_repricing_by_total_degree() {
        // (x+y+z)^10 有 C(12,2)=66 项；再加一个常数项就是 67。按整体次数套
        // C(d+v,v) 会给 286——多出来的 219 项只是因为表达式不再齐次。
        let sum3 = PExpr::Add(
            Box::new(PExpr::Add(
                Box::new(PExpr::Var(Var::X)),
                Box::new(PExpr::Var(Var::Y)),
            )),
            Box::new(PExpr::Var(Var::Z)),
        );
        let pow = PExpr::Pow(Box::new(sum3), 10);
        assert_eq!(pow.terms_upper(), 66);
        let shifted = PExpr::Add(Box::new(pow), Box::new(PExpr::Const(1)));
        assert_eq!(shifted.terms_upper(), 67);
    }
}
