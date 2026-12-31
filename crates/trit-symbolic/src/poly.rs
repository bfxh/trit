//! 一元有理系数多项式：求值、合成除法、有理根定理、因式分解（低次数）。
//! 系数按升幂存放（`coeffs[i]` 是 `x^i` 的系数），全部是精确 [`Rat`]。
//! 默认整数进制是平衡三进制；类型参数也可以换成四进制 [`crate::QuatInt`] 做交叉审核。

use crate::exact_int::ExactInt;
use crate::rational::Rat;
use crate::trit_int::TritInt;

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Poly<I: ExactInt = TritInt> {
    coeffs: Vec<Rat<I>>,
}

impl<I: ExactInt> Poly<I> {
    pub fn zero() -> Self {
        Self { coeffs: Vec::new() }
    }

    pub fn from_i64s(coeffs: &[i64]) -> Self {
        let mut p = Self {
            coeffs: coeffs.iter().map(|&c| Rat::<I>::from_i64(c)).collect(),
        };
        p.trim();
        p
    }

    fn trim(&mut self) {
        while self.coeffs.last().is_some_and(|c| c.is_zero()) {
            self.coeffs.pop();
        }
    }

    pub fn is_zero(&self) -> bool {
        self.coeffs.is_empty()
    }

    pub fn degree(&self) -> Option<usize> {
        self.coeffs.len().checked_sub(1)
    }

    pub fn coeffs(&self) -> &[Rat<I>] {
        &self.coeffs
    }

    /// Horner 求值，全程有理数。
    pub fn eval(&self, x: &Rat<I>) -> Rat<I> {
        let mut coeffs = self.coeffs.iter().rev();
        let Some(first) = coeffs.next() else {
            return Rat::zero();
        };
        let mut acc = first.clone();
        for c in coeffs {
            acc = acc.mul(x).add(c);
        }
        acc
    }

    /// 用 `(x - root)` 做合成除法；整除时返回商，否则返回 `None`。
    pub fn div_by_linear(&self, root: &Rat<I>) -> Option<Self> {
        let n = self.degree()?;
        if n == 0 {
            return None;
        }
        let mut q = vec![Rat::<I>::zero(); n];
        q[n - 1] = self.coeffs[n].clone();
        for k in (1..n).rev() {
            q[k - 1] = self.coeffs[k].add(&root.mul(&q[k]));
        }
        let rem = self.coeffs[0].add(&root.mul(&q[0]));
        if rem.is_zero() {
            let mut out = Self { coeffs: q };
            out.trim();
            Some(out)
        } else {
            None
        }
    }

    /// 通分后的整数系数（i128）；分母 lcm 溢出时返回 `None`。
    fn integer_coeffs(&self) -> Option<Vec<i128>> {
        let mut lcm: i128 = 1;
        for c in &self.coeffs {
            let d = c.den().to_i128()?.abs();
            if d == 0 {
                return None;
            }
            let g = crate::rational::gcd128(lcm, d);
            lcm = lcm.checked_div(g)?.checked_mul(d)?;
        }
        self.coeffs
            .iter()
            .map(|c| {
                c.num()
                    .to_i128()?
                    .checked_mul(lcm / c.den().to_i128()?.abs())
            })
            .collect()
    }

    /// 有理根定理：候选 `±p/q`，`p | a0`、`q | an`（`a0 = 0` 时只含 0）。
    pub fn rational_roots(&self) -> Vec<Rat<I>> {
        let mut roots = Vec::new();
        let Some(ints) = self.integer_coeffs() else {
            return roots;
        };
        let Some(&a0) = ints.first() else {
            return roots;
        };
        let an = *ints.last().unwrap_or(&0);
        if an == 0 {
            return roots;
        }
        if a0 == 0 {
            roots.push(Rat::<I>::zero());
            return roots;
        }
        let ps = divisors(a0.abs());
        let qs = divisors(an.abs());
        for p in ps {
            for &q in &qs {
                for sign in [-1i128, 1] {
                    let r = Rat::new(I::from_i128(sign * p), I::from_i128(q));
                    let Some(r) = r else {
                        continue;
                    };
                    if !roots.contains(&r) && self.eval(&r).is_zero() {
                        roots.push(r);
                    }
                }
            }
        }
        roots
    }

    /// 提取所有有理根 `(根, 重数)`，剩下无有理根的部分。
    pub fn factor_over_q(&self) -> (Vec<(Rat<I>, usize)>, Poly<I>) {
        let mut rest = self.clone();
        let mut factors: Vec<(Rat<I>, usize)> = Vec::new();
        loop {
            if rest.degree().is_none_or(|d| d == 0) {
                break;
            }
            let Some(root) = rest.rational_roots().into_iter().next() else {
                break;
            };
            let Some(quotient) = rest.div_by_linear(&root) else {
                break;
            };
            if let Some((_, count)) = factors.iter_mut().find(|(r, _)| *r == root) {
                *count += 1;
            } else {
                factors.push((root, 1));
            }
            rest = quotient;
        }
        (factors, rest)
    }

    /// 多项式乘法（系数精确有理数）。
    pub fn mul(&self, other: &Self) -> Self {
        if self.is_zero() || other.is_zero() {
            return Self::zero();
        }
        let mut coeffs = vec![Rat::<I>::zero(); self.coeffs.len() + other.coeffs.len() - 1];
        for (i, a) in self.coeffs.iter().enumerate() {
            if a.is_zero() {
                continue;
            }
            for (j, b) in other.coeffs.iter().enumerate() {
                if b.is_zero() {
                    continue;
                }
                coeffs[i + j] = coeffs[i + j].add(&a.mul(b));
            }
        }
        let mut out = Self { coeffs };
        out.trim();
        out
    }

    /// 形式导数。
    pub fn derivative(&self) -> Self {
        if self.coeffs.len() <= 1 {
            return Self::zero();
        }
        let mut coeffs = Vec::with_capacity(self.coeffs.len() - 1);
        for (i, c) in self.coeffs.iter().enumerate().skip(1) {
            coeffs.push(c.mul(&Rat::<I>::from_i64(i as i64)));
        }
        let mut out = Self { coeffs };
        out.trim();
        out
    }

    /// 形式积分（常数项取 0）。
    pub fn integral(&self) -> Self {
        if self.is_zero() {
            return Self::zero();
        }
        let mut coeffs = vec![Rat::<I>::zero()];
        for (i, c) in self.coeffs.iter().enumerate() {
            let denom = Rat::<I>::from_i64((i + 1) as i64);
            coeffs.push(c.div(&denom).expect("整数分母不为零"));
        }
        Self { coeffs }
    }

    /// 人读多项式（升幂系数，`x^2 + 2·x + 1`）。
    pub fn format(&self) -> String {
        if self.is_zero() {
            return "0".to_string();
        }
        let mut out = String::new();
        for i in (0..self.coeffs.len()).rev() {
            let c = &self.coeffs[i];
            if c.is_zero() {
                continue;
            }
            let neg = c.is_negative();
            let abs = c.abs();
            let body = if i == 0 {
                format!("{abs}")
            } else if i == 1 {
                if abs.is_one() {
                    "x".to_string()
                } else {
                    format!("{abs}·x")
                }
            } else if abs.is_one() {
                format!("x^{i}")
            } else {
                format!("{abs}·x^{i}")
            };
            if out.is_empty() {
                if neg {
                    out.push('-');
                }
                out.push_str(&body);
            } else if neg {
                out.push_str(" - ");
                out.push_str(&body);
            } else {
                out.push_str(" + ");
                out.push_str(&body);
            }
        }
        out
    }

    /// 有理因式分解的字符串形式：`(x - 1)·(x^2 + x + 1)`。
    pub fn factor_string(&self) -> String {
        if self.is_zero() {
            return "0".to_string();
        }
        let (factors, rest) = self.factor_over_q();
        let mut parts: Vec<String> = Vec::new();
        for (root, mult) in factors {
            for _ in 0..mult {
                if root.is_zero() {
                    parts.push("x".to_string());
                } else if root.is_negative() {
                    parts.push(format!("(x + {})", root.abs()));
                } else {
                    parts.push(format!("(x - {root})"));
                }
            }
        }
        if let Some(d) = rest.degree() {
            if d > 0 {
                parts.push(format!("({})", rest.format()));
            } else if d == 0 && !rest.coeffs[0].is_one() {
                // 非首一多项式：把被提取完因式后剩下的常数因子放回最前面。
                parts.insert(0, rest.coeffs[0].to_string());
            }
        }
        if parts.is_empty() {
            "1".to_string()
        } else {
            parts.join("·")
        }
    }
}

fn divisors(n: i128) -> Vec<i128> {
    if n <= 0 {
        return Vec::new();
    }
    let mut small = Vec::new();
    let mut large = Vec::new();
    let mut d: i128 = 1;
    while d * d <= n {
        if n % d == 0 {
            small.push(d);
            if d != n / d {
                large.push(n / d);
            }
        }
        d += 1;
    }
    large.reverse();
    small.extend(large);
    small
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::quat_int::QuatInt;

    #[test]
    fn evaluates_and_factors_x_cubed_minus_one() {
        let p = Poly::<TritInt>::from_i64s(&[-1, 0, 0, 1]);
        assert_eq!(p.eval(&Rat::from_i64(2)).to_string(), "7");
        assert_eq!(p.factor_string(), "(x - 1)·(x^2 + x + 1)");
        let (roots, rest) = p.factor_over_q();
        assert_eq!(roots.len(), 1);
        assert_eq!(roots[0].0.to_string(), "1");
        assert_eq!(rest.format(), "x^2 + x + 1");
    }

    #[test]
    fn quadratic_factor_and_roots() {
        let p = Poly::<TritInt>::from_i64s(&[6, -5, 1]);
        assert_eq!(p.format(), "x^2 - 5·x + 6");
        let mut roots = p.rational_roots();
        roots.sort_by(|a, b| a.to_f64().partial_cmp(&b.to_f64()).unwrap());
        assert_eq!(
            roots.iter().map(ToString::to_string).collect::<Vec<_>>(),
            vec!["2", "3"]
        );
        assert_eq!(
            Poly::<TritInt>::from_i64s(&[-4, 0, 1])
                .rational_roots()
                .len(),
            2
        );
    }

    #[test]
    fn synthetic_division_rejects_non_root() {
        let p = Poly::<TritInt>::from_i64s(&[-1, 0, 0, 1]);
        assert!(p.div_by_linear(&Rat::from_i64(2)).is_none());
        assert!(p.div_by_linear(&Rat::from_i64(1)).is_some());
    }

    #[test]
    fn expand_derivative_and_integral() {
        let x_plus_1 = Poly::<TritInt>::from_i64s(&[1, 1]);
        assert_eq!(x_plus_1.mul(&x_plus_1).format(), "x^2 + 2·x + 1");
        let p = Poly::<TritInt>::from_i64s(&[6, -5, 1]);
        assert_eq!(p.derivative().format(), "2·x - 5");
        assert_eq!(
            Poly::<TritInt>::from_i64s(&[0, 2]).integral().format(),
            "x^2"
        );
        assert_eq!(p.integral().derivative(), p);
    }

    #[test]
    fn quaternary_poly_matches_ternary() {
        for coeffs in [
            vec![-1, 0, 0, 1],
            vec![6, -5, 1],
            vec![1, -3, 2],
            vec![-5, 0, 1],
            vec![1, 1],
        ] {
            let t = Poly::<TritInt>::from_i64s(&coeffs);
            let q = Poly::<QuatInt>::from_i64s(&coeffs);
            assert_eq!(t.format(), q.format());
            assert_eq!(t.factor_string(), q.factor_string());
            assert_eq!(t.derivative().format(), q.derivative().format());
            assert_eq!(t.integral().format(), q.integral().format());
        }
        let t = Poly::<TritInt>::from_i64s(&[1, 1]);
        let q = Poly::<QuatInt>::from_i64s(&[1, 1]);
        assert_eq!(t.mul(&t).format(), q.mul(&q).format());
    }
}
