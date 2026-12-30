//! 展开成本估计：项数只决定结果表多大，真正吃时间的是乘法两侧的项两两配对。
//!
//! `terms_upper()` 给的是**最终那张表**的规模，用它当预算代理会漏掉中间态：
//! `(x+y+z)^500` 的最终表只有 125751 项，但快速幂一路上要做约 `1e9` 次配对。
//! 这里沿表达式树累加每一步的 `|lhs| * |rhs|`，并用组合上界把每一步的项数压住。

use super::ast::PExpr;
use trit_mdd::VAR_COUNT;
impl PExpr {
    /// 把它展开成最简式要做的项配对次数上界。release 实测约 `1e7` 次/秒。
    pub(crate) fn pairings_upper(&self) -> u128 {
        let mut found = [false; VAR_COUNT];
        self.collect_vars(&mut found);
        let vars = found.iter().filter(|&&seen| seen).count();
        self.pairings_rec(vars).3
    }

    /// `(项数上界, 次数, 是否齐次, 配对数上界)`。
    pub(crate) fn pairings_rec(&self, vars: usize) -> (u128, usize, bool, u128) {
        match self {
            Self::Const(_) => (1, 0, true, 0),
            Self::Var(_) => (1, 1, true, 0),
            Self::Neg(a) => a.pairings_rec(vars),
            // 除法在自动流水线里已被 `has_division` 拦下，这里按加减的宽口径处理。
            Self::Add(a, b) | Self::Sub(a, b) | Self::Div(a, b) => {
                let (ta, da, ha, wa) = a.pairings_rec(vars);
                let (tb, db, hb, wb) = b.pairings_rec(vars);
                (
                    ta.saturating_add(tb),
                    da.max(db),
                    ha && hb && da == db,
                    wa.saturating_add(wb),
                )
            }
            Self::Mul(a, b) => {
                let (ta, da, ha, wa) = a.pairings_rec(vars);
                let (tb, db, hb, wb) = b.pairings_rec(vars);
                let work = ta.saturating_mul(tb);
                let deg = da.saturating_add(db);
                (
                    cap(work, deg, ha && hb, vars),
                    deg,
                    ha && hb,
                    wa.saturating_add(wb).saturating_add(work),
                )
            }
            Self::Pow(base, exp) => {
                let (tb, db, hb, wb) = base.pairings_rec(vars);
                let mut terms: u128 = 1;
                let mut deg: usize = 0;
                let mut homo = true;
                let mut work: u128 = 0;
                let bits = u32::BITS - exp.leading_zeros();
                for i in (0..bits).rev() {
                    let sq = terms.saturating_mul(terms);
                    work = work.saturating_add(sq);
                    deg = deg.saturating_mul(2);
                    terms = cap(sq, deg, homo, vars);
                    if (exp >> i) & 1 == 1 {
                        let cross = terms.saturating_mul(tb);
                        work = work.saturating_add(cross);
                        deg = deg.saturating_add(db);
                        homo = homo && hb;
                        terms = cap(cross, deg, homo, vars);
                    }
                }
                (terms, deg, homo, wb.saturating_add(work))
            }
        }
    }
}

/// 用组合上界压住项数：齐次 `C(deg+v-1, v-1)`，非齐次 `C(deg+v, v)`。
fn cap(work: u128, deg: usize, homo: bool, vars: usize) -> u128 {
    if vars == 0 {
        return work.min(1);
    }
    let bound = if homo {
        binomial(deg + vars - 1, vars - 1)
    } else {
        binomial(deg + vars, vars)
    };
    work.min(bound)
}

/// `C(n, k)`，`k` 只可能是 0..=3。饱和到 `u128::MAX`。
fn binomial(n: usize, k: usize) -> u128 {
    let mut product: u128 = 1;
    for step in 0..k {
        product = product.saturating_mul((n - step) as u128);
        product /= step as u128 + 1;
    }
    product
}

#[cfg(test)]
mod tests {
    use super::*;
    use trit_mdd::Var;

    fn sum3() -> PExpr {
        PExpr::Add(
            Box::new(PExpr::Add(
                Box::new(PExpr::Var(Var::X)),
                Box::new(PExpr::Var(Var::Y)),
            )),
            Box::new(PExpr::Var(Var::Z)),
        )
    }

    #[test]
    fn pairings_grow_faster_than_the_final_table() {
        // 最终表规模与配对量不是一回事，后者才是耗时；两者都随 n 增长，但前者是二次、
        // 后者基本是四次量级（每次平方要做 |r|^2 次配对）。
        let small = PExpr::Pow(Box::new(sum3()), 20);
        let big = PExpr::Pow(Box::new(sum3()), 40);
        assert!(big.pairings_upper() > small.pairings_upper() * 10);
        assert!(big.terms_upper() > small.terms_upper());
    }

    #[test]
    fn pairings_match_the_measured_release_numbers() {
        let n200 = PExpr::Pow(Box::new(sum3()), 200);
        let n500 = PExpr::Pow(Box::new(sum3()), 500);
        // 实测：^200 2.97 s，^500 >120 s。按 1e7 次/秒折算，分别是 ~3e7 和 ~1e9 以上。
        let p200 = n200.pairings_upper();
        assert!(
            p200 > 1e7 as u128 && p200 < 1e8 as u128,
            "^200 配对量 {p200}"
        );
        assert!(n500.pairings_upper() > 1e9 as u128);
    }
}
