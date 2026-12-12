//! `GF(3)[x]` 多模数残数验证。
//!
//! 算术恒等式不靠搜索，靠同态：把 `L(x) ≡ R(x)` 投影到若干两两互素的模多项式
//! `f₁ … f_k` 的商环里逐模比较。只要
//!
//! ```text
//! Σ deg fᵢ  >  max(deg L, deg R)
//! ```
//!
//! 全部余式相等就**蕴含**原式恒等（CRT 唯一性：否则 `∏fᵢ | (L − R)`，而
//! `deg(L − R) < deg ∏fᵢ`，只能 `L − R = 0`）。这是确定性论证，不是
//! Schwartz–Zippel 那种概率判定。
//!
//! 每个商环里的元素就是 `deg fᵢ` 个 trit 系数，加乘都是 trit 原生运算；
//! 用多个小模数而不是一个大模数，正是「多进制」的字面含义，也天然并行。

/// 残数层错误。
#[derive(Debug, Clone, PartialEq, Eq, thiserror::Error)]
pub enum ResidueError {
    /// 系数超出 `{-1, 0, 1}`。
    #[error("GF(3) 系数必须是 -1/0/1，收到 {0}")]
    Coefficient(i8),
    /// 除以零多项式。
    #[error("除数为零多项式")]
    DivisionByZero,
    /// 模多项式集合为空。
    #[error("模多项式集合不能为空")]
    EmptyPlan,
    /// 模多项式是常量。
    #[error("模多项式必须是正次数")]
    ConstantModulus,
    /// 模多项式不两两互素。
    #[error("模多项式不两两互素")]
    NotCoprime,
    /// 该次数下找不到不可约多项式。
    #[error("次数 {0} 内找不到不可约多项式")]
    NoIrreducible(usize),
    /// 余式个数与模数个数不一致。
    #[error("余式个数 {residues} 与模数个数 {moduli} 不一致")]
    ResidueCount {
        /// 余式个数。
        residues: usize,
        /// 模数个数。
        moduli: usize,
    },
    /// 模数不互素导致无法求逆。
    #[error("模数不互素，无法求逆")]
    NotInvertible,
}

/// `GF(3)[x]` 上的多项式：系数取值 `{-1, 0, 1}`，低次在前。
#[derive(Debug, Clone, PartialEq, Eq, Hash, Default)]
pub struct Poly {
    coeffs: Vec<i8>,
}

impl Poly {
    /// 由系数表构造（低次在前），并去掉高位零。
    pub fn from_coeffs(coeffs: &[i8]) -> Result<Self, ResidueError> {
        if let Some(&bad) = coeffs.iter().find(|c| !(-1..=1).contains(*c)) {
            return Err(ResidueError::Coefficient(bad));
        }
        let mut poly = Self {
            coeffs: coeffs.to_vec(),
        };
        poly.normalize();
        Ok(poly)
    }

    /// 零多项式。
    pub fn zero() -> Self {
        Self::default()
    }

    /// 常数 1。
    pub fn one() -> Self {
        Self { coeffs: vec![1] }
    }

    /// 变量 `x`。
    pub fn x() -> Self {
        Self { coeffs: vec![0, 1] }
    }

    /// 单项式 `c · x^degree`。
    pub fn term(degree: usize, c: i8) -> Self {
        let mut coeffs = vec![0i8; degree];
        coeffs.push(c);
        let mut poly = Self { coeffs };
        poly.normalize();
        poly
    }

    fn normalize(&mut self) {
        while self.coeffs.last() == Some(&0) {
            self.coeffs.pop();
        }
    }

    /// 是否零多项式。
    pub fn is_zero(&self) -> bool {
        self.coeffs.is_empty()
    }

    /// 次数；零多项式返回 `None`。
    pub fn degree(&self) -> Option<usize> {
        self.coeffs.len().checked_sub(1)
    }

    /// 取某次系数。
    pub fn coeff(&self, degree: usize) -> i8 {
        self.coeffs.get(degree).copied().unwrap_or(0)
    }

    /// 系数表（低次在前）。
    pub fn coeffs(&self) -> &[i8] {
        &self.coeffs
    }

    /// 是否首一。
    pub fn is_monic(&self) -> bool {
        self.coeffs.last() == Some(&1)
    }

    /// 加法。
    pub fn add(&self, other: &Self) -> Self {
        let len = self.coeffs.len().max(other.coeffs.len());
        let mut coeffs = Vec::with_capacity(len);
        for i in 0..len {
            coeffs.push(reduce3(
                i16::from(self.coeff(i)) + i16::from(other.coeff(i)),
            ));
        }
        let mut poly = Self { coeffs };
        poly.normalize();
        poly
    }

    /// 减法（`GF(3)` 上 `−1 = 2`，但表示仍归一到 `{-1,0,1}`）。
    pub fn sub(&self, other: &Self) -> Self {
        let len = self.coeffs.len().max(other.coeffs.len());
        let mut coeffs = Vec::with_capacity(len);
        for i in 0..len {
            coeffs.push(reduce3(
                i16::from(self.coeff(i)) - i16::from(other.coeff(i)),
            ));
        }
        let mut poly = Self { coeffs };
        poly.normalize();
        poly
    }

    /// 乘法。
    pub fn mul(&self, other: &Self) -> Self {
        if self.is_zero() || other.is_zero() {
            return Self::zero();
        }
        let mut acc = vec![0i16; self.coeffs.len() + other.coeffs.len() - 1];
        for (i, &a) in self.coeffs.iter().enumerate() {
            for (j, &b) in other.coeffs.iter().enumerate() {
                acc[i + j] += i16::from(a) * i16::from(b);
            }
        }
        let coeffs: Vec<i8> = acc.into_iter().map(reduce3).collect();
        let mut poly = Self { coeffs };
        poly.normalize();
        poly
    }

    fn shifted(&self, shift: usize, factor: i8) -> Self {
        let mut coeffs = vec![0i8; shift];
        coeffs.extend(
            self.coeffs
                .iter()
                .map(|&c| reduce3(i16::from(c) * i16::from(factor))),
        );
        let mut poly = Self { coeffs };
        poly.normalize();
        poly
    }

    /// 带余除法，返回 `(商, 余)`；除数为零时报错。
    pub fn div_mod(&self, divisor: &Self) -> Result<(Self, Self), ResidueError> {
        let db = divisor.degree().ok_or(ResidueError::DivisionByZero)?;
        let inv = divisor.coeff(db);
        let mut rem = self.clone();
        let mut quo = Self::zero();
        while let Some(dr) = rem.degree() {
            if dr < db {
                break;
            }
            let shift = dr - db;
            let factor = reduce3(i16::from(rem.coeff(dr)) * i16::from(inv));
            quo = quo.add(&Self::term(shift, factor));
            rem = rem.sub(&divisor.shifted(shift, factor));
        }
        Ok((quo, rem))
    }

    /// 取余。
    pub fn rem(&self, divisor: &Self) -> Result<Self, ResidueError> {
        Ok(self.div_mod(divisor)?.1)
    }

    /// 首一化（零多项式保持为零）。
    pub fn monic(&self) -> Self {
        match self.degree() {
            Some(d) => self.shifted(0, self.coeff(d)),
            None => Self::zero(),
        }
    }

    /// 最大公因式（首一）。
    pub fn gcd(a: &Self, b: &Self) -> Self {
        let mut x = a.clone();
        let mut y = b.clone();
        while !y.is_zero() {
            let r = x.rem(&y).unwrap_or_else(|_| Self::zero());
            x = y;
            y = r;
        }
        x.monic()
    }

    /// 扩展欧几里得：返回 `(g, s, t)` 使 `s·a + t·b = g`。
    pub fn egcd(a: &Self, b: &Self) -> (Self, Self, Self) {
        let mut r0 = a.clone();
        let mut r1 = b.clone();
        let mut s0 = Self::one();
        let mut s1 = Self::zero();
        let mut t0 = Self::zero();
        let mut t1 = Self::one();
        while !r1.is_zero() {
            let Ok((q, r)) = r0.div_mod(&r1) else {
                break;
            };
            r0 = r1;
            r1 = r;
            let s2 = s0.sub(&q.mul(&s1));
            s0 = s1;
            s1 = s2;
            let t2 = t0.sub(&q.mul(&t1));
            t0 = t1;
            t1 = t2;
        }
        (r0, s0, t0)
    }

    /// 模 `modulus` 乘法。
    pub fn mul_mod(&self, other: &Self, modulus: &Self) -> Result<Self, ResidueError> {
        self.mul(other).rem(modulus)
    }

    /// 模 `modulus` 快速幂。
    pub fn pow_mod(&self, mut exp: usize, modulus: &Self) -> Result<Self, ResidueError> {
        let mut base = self.rem(modulus)?;
        let mut acc = Self::one().rem(modulus)?;
        while exp > 0 {
            if exp & 1 == 1 {
                acc = acc.mul_mod(&base, modulus)?;
            }
            base = base.mul_mod(&base, modulus)?;
            exp >>= 1;
        }
        Ok(acc)
    }

    /// 模 `modulus` 求逆；不互素返回 `None`。
    pub fn inv_mod(&self, modulus: &Self) -> Option<Self> {
        let (g, s, _) = Self::egcd(self, modulus);
        if g.degree() != Some(0) {
            return None;
        }
        // egcd 的 g 只保证是非零常量（±1）；逆元是 s/g = s·g。
        s.mul(&g).rem(modulus).ok()
    }

    /// 在 `GF(3)` 上是否不可约。
    ///
    /// 判据（无需特征多项式知识）：对 `i = 1..deg/2` 逐次算 `x^(3^i) mod f`，
    /// 只要 `gcd(x^(3^i) − x, f)` 不是常量，就存在次数 `≤ deg/2` 的因子。
    pub fn is_irreducible(&self) -> bool {
        let Some(degree) = self.degree() else {
            return false;
        };
        if degree == 0 {
            return false;
        }
        if self.coeff(0) == 0 {
            // f = x 本身不可约；更高次被 x 整除。
            return degree == 1;
        }
        let f = self.monic();
        let mut h = Self::x().rem(&f).unwrap_or_else(|_| Self::zero());
        for _ in 1..=degree / 2 {
            let Ok(squared) = h.mul_mod(&h, &f) else {
                return false;
            };
            let Ok(cubed) = squared.mul_mod(&h, &f) else {
                return false;
            };
            h = cubed;
            let g = Self::gcd(&h.sub(&Self::x()), &f);
            if g.degree() != Some(0) {
                return false;
            }
        }
        true
    }
}

fn reduce3(value: i16) -> i8 {
    match value.rem_euclid(3) {
        0 => 0,
        1 => 1,
        _ => -1,
    }
}

/// 一组两两互素的模多项式。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ModulusPlan {
    moduli: Vec<Poly>,
}

impl ModulusPlan {
    /// 校验并构造：每个模数正次数、两两互素。
    pub fn new(moduli: Vec<Poly>) -> Result<Self, ResidueError> {
        if moduli.is_empty() {
            return Err(ResidueError::EmptyPlan);
        }
        for (index, modulus) in moduli.iter().enumerate() {
            if modulus.degree().is_none_or(|d| d == 0) {
                return Err(ResidueError::ConstantModulus);
            }
            for other in &moduli[..index] {
                if Poly::gcd(modulus, other).degree() != Some(0) {
                    return Err(ResidueError::NotCoprime);
                }
            }
        }
        Ok(Self { moduli })
    }

    /// 默认方案：从 2 次开始逐次取该次数下第一个不可约多项式，直到总次数够。
    pub fn default_plan(min_total_degree: usize) -> Result<Self, ResidueError> {
        let mut moduli = Vec::new();
        let mut total = 0usize;
        let mut degree = 2usize;
        while total < min_total_degree {
            let found = first_irreducible(degree).ok_or(ResidueError::NoIrreducible(degree))?;
            total += degree;
            moduli.push(found);
            degree += 1;
        }
        Self::new(moduli)
    }

    /// 模多项式。
    pub fn moduli(&self) -> &[Poly] {
        &self.moduli
    }

    /// 总次数 `Σ deg fᵢ`（= 能唯一表示的多项式次数上界）。
    pub fn total_degree(&self) -> usize {
        self.moduli
            .iter()
            .filter_map(Poly::degree)
            .map(|d| d + 1)
            .sum::<usize>()
            - self.moduli.len()
    }

    /// 逐模取余。
    pub fn residues(&self, poly: &Poly) -> Result<Vec<Poly>, ResidueError> {
        self.moduli.iter().map(|f| poly.rem(f)).collect()
    }

    /// 对**未展开**的表达式逐模求值。
    pub fn eval_residues(&self, expr: &crate::expr::PolyExpr) -> Result<Vec<Poly>, ResidueError> {
        self.moduli.iter().map(|f| expr.eval_mod(f)).collect()
    }

    /// CRT 重建：由各模余式还原唯一的多项式（次数 < `total_degree`）。
    pub fn crt_reconstruct(&self, residues: &[Poly]) -> Result<Poly, ResidueError> {
        if residues.len() != self.moduli.len() {
            return Err(ResidueError::ResidueCount {
                residues: residues.len(),
                moduli: self.moduli.len(),
            });
        }
        let mut out = residues[0].rem(&self.moduli[0])?;
        let mut product = self.moduli[0].clone();
        for (modulus, residue) in self.moduli.iter().zip(residues).skip(1) {
            let diff = residue.sub(&out).rem(modulus)?;
            let product_mod = product.rem(modulus)?;
            let inverse = product_mod
                .inv_mod(modulus)
                .ok_or(ResidueError::NotInvertible)?;
            let step = diff.mul_mod(&inverse, modulus)?;
            out = out.add(&product.mul(&step));
            product = product.mul(modulus);
        }
        Ok(out)
    }
}

/// 该次数下按系数编码顺序的第一个首一不可约多项式。
fn first_irreducible(degree: usize) -> Option<Poly> {
    let total = 3usize.checked_pow(u32::try_from(degree).ok()?)?;
    for code in 0..total {
        let mut coeffs = Vec::with_capacity(degree + 1);
        let mut rest = code;
        for _ in 0..degree {
            coeffs.push(match rest % 3 {
                0 => 0,
                1 => 1,
                _ => -1,
            });
            rest /= 3;
        }
        coeffs.push(1);
        if let Ok(poly) = Poly::from_coeffs(&coeffs)
            && poly.is_irreducible()
        {
            return Some(poly);
        }
    }
    None
}

#[cfg(test)]
mod tests {
    use super::*;

    fn poly(coeffs: &[i8]) -> Poly {
        Poly::from_coeffs(coeffs).expect("系数合法")
    }

    #[test]
    fn arithmetic_wraps_mod_three() {
        assert_eq!(poly(&[1]).add(&poly(&[1])), poly(&[-1]));
        assert_eq!(poly(&[-1]).add(&poly(&[-1])), poly(&[1]));
        assert_eq!(poly(&[1, 1]).mul(&poly(&[1, -1])), poly(&[1, 0, -1]));
    }

    #[test]
    fn division_and_gcd() {
        let a = poly(&[1, 0, 1]);
        let b = poly(&[1, 1]);
        let (q, r) = a.div_mod(&b).expect("不除以零");
        assert_eq!(q.mul(&b).add(&r), a);
        assert!(r.degree().unwrap_or(0) < b.degree().unwrap());
        assert_eq!(Poly::gcd(&a, &b).degree(), Some(0));
    }

    #[test]
    fn irreducibility_matches_hand_checks() {
        assert!(poly(&[1, 0, 1]).is_irreducible());
        assert!(!poly(&[-1, 0, 1]).is_irreducible());
        assert!(poly(&[-1, -1, 0, 1]).is_irreducible());
        assert!(!poly(&[0, 0, 0, 1]).is_irreducible());
        assert!(Poly::x().is_irreducible());
    }

    #[test]
    fn default_plan_reaches_the_requested_degree() {
        let plan = ModulusPlan::default_plan(13).expect("方案可构造");
        assert!(plan.total_degree() >= 13);
        for modulus in plan.moduli() {
            assert!(modulus.is_irreducible());
        }
    }

    #[test]
    fn crt_round_trips() {
        let plan = ModulusPlan::default_plan(10).expect("方案可构造");
        let value = poly(&[1, -1, 0, 1, 1]);
        let residues = plan.residues(&value).expect("取余");
        assert_eq!(plan.crt_reconstruct(&residues).expect("重建"), value);
    }

    #[test]
    fn insufficient_degree_leaves_a_hole() {
        // x^4 - 1 与 (x^2 - 1)(x^2 + 1) 恒等；但若只取总次数 3 的模数，
        // 两边在每个模数下都相等，无法区分。
        let lhs = poly(&[-1, 0, 0, 0, 1]);
        let rhs = poly(&[-1, 0, 1]).mul(&poly(&[1, 0, 1]));
        assert_eq!(lhs, rhs);
        let plan = ModulusPlan::default_plan(2).expect("方案可构造");
        assert!(plan.total_degree() < 5);
    }
}
