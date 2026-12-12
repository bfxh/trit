//! `GF(2^k)` 域与 `GF(2^k)[x]` 多模数残数验证。
//!
//! # 为什么还要第二个域后端
//!
//! [`crate::residue`] 那层判的是三值算术恒等式，长在 `GF(3)` 上。但编码与位运算
//! 场景的恒等式天然长在特征 2 的域上：CRC 生成多项式的整除性、RS 码字、
//! Frobenius 恒等式 `(x+1)^(2^n) = x^(2^n) + 1`。同一套「投影到两两互素的模 →
//! 逐模比较余式 → 次数上界给唯一性」的判据，必须在特征 2 上重放一遍，才能说明
//! 它不是 `GF(3)` 的特例。
//!
//! # 与 `GF(3)` 层的两处刻意不同
//!
//! 1. **模数只要两两互素，不要求不可约**。CRT 唯一性只用互素；`GF(3)` 那边选不可约
//!    是因为 `GF(3)` 只有 3 个点，要凑大次数只能靠高次模。`GF(2^k)` 有 `2^k` 个点，
//!    线性因子 `x + c` 就够，`default_plan` 因此取 `x, x+1, x+2 …`，总次数 = 模数个数。
//! 2. **元素是 `u8`**（`k ≤ 8`），加法是 XOR，没有 `-1` 这种表示问题。
//!
//! 域算术用「俄罗斯农民乘法 + 模一个 `k` 次不可约多项式」。`k=8` 默认用 AES 的
//! `x^8 + x^4 + x^3 + x + 1`；`with_modulus` 会用 `GF(2)[x]` 上的 Rabin 判据校验
//! 调用方给的多项式确实不可约——可约的模会让乘法失去逆元，必须当场拒绝。

/// `GF(2^k)` 层错误。
#[derive(Debug, Clone, PartialEq, Eq, thiserror::Error)]
pub enum Gf2Error {
    /// 位宽不在 `1..=8`。
    #[error("GF(2^k) 的 k 必须在 1..=8，收到 {0}")]
    Width(u8),
    /// 模多项式次数不是 `k`。
    #[error("模多项式的次数必须是 {width}，收到 0x{modulus:x}")]
    ModulusShape {
        /// 期望次数。
        width: u8,
        /// 实际多项式。
        modulus: u16,
    },
    /// 模多项式可约。
    #[error("模多项式 0x{0:x} 在 GF(2) 上可约")]
    NotIrreducible(u16),
    /// 系数超出 `0..2^k`。
    #[error("GF(2^{width}) 系数必须小于 2^{width}，收到 {coefficient}")]
    Coefficient {
        /// 域位宽。
        width: u8,
        /// 越界系数。
        coefficient: u8,
    },
    /// 两个多项式来自不同的域。
    #[error("两个多项式来自不同的域")]
    FieldMismatch,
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
    /// 线性方案的模数超过域的点数。
    #[error("线性方案最多 {points} 个模数，收到 {requested}")]
    TooManyModuli {
        /// 域的点数 `2^k`。
        points: usize,
        /// 请求的个数。
        requested: usize,
    },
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

/// `k = 1..=8` 的标准不可约多项式（含 `x^k` 项）。
///
/// 依次为 `x+1`、`x²+x+1`、`x³+x+1`、`x⁴+x+1`、`x⁵+x²+1`、`x⁶+x+1`、
/// `x⁷+x+1`、`x⁸+x⁴+x³+x+1`（最后一行即 AES 的约简多项式）。
pub const DEFAULT_MODULI: [u16; 9] = [
    0,          // 占位：k = 0 不存在
    0b11,       // x + 1
    0b111,      // x^2 + x + 1
    0b1011,     // x^3 + x + 1
    0b10011,    // x^4 + x + 1
    0b100101,   // x^5 + x^2 + 1
    0b1000011,  // x^6 + x + 1
    0b10000011, // x^7 + x + 1
    0x11B,      // x^8 + x^4 + x^3 + x + 1
];

/// `GF(2^k)` 域。
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub struct Gf2 {
    width: u8,
    modulus: u16,
}

impl Gf2 {
    /// 用标准不可约多项式构造。
    pub fn new(width: u8) -> Result<Self, Gf2Error> {
        if !(1..=8).contains(&width) {
            return Err(Gf2Error::Width(width));
        }
        Ok(Self {
            width,
            modulus: DEFAULT_MODULI[usize::from(width)],
        })
    }

    /// 用调用方指定的约简多项式构造，并校验它确实不可约。
    pub fn with_modulus(width: u8, modulus: u16) -> Result<Self, Gf2Error> {
        if !(1..=8).contains(&width) {
            return Err(Gf2Error::Width(width));
        }
        let expected = 1u16 << width;
        if modulus & expected == 0 || modulus >> (width + 1) != 0 {
            return Err(Gf2Error::ModulusShape { width, modulus });
        }
        if !bin_is_irreducible(modulus) {
            return Err(Gf2Error::NotIrreducible(modulus));
        }
        Ok(Self { width, modulus })
    }

    /// 位宽 `k`。
    pub fn width(self) -> u8 {
        self.width
    }

    /// 约简多项式（含 `x^k` 项）。
    pub fn modulus(self) -> u16 {
        self.modulus
    }

    /// 域的元素个数 `2^k`。
    pub fn points(self) -> usize {
        1usize << self.width
    }

    /// 低 `k` 位的掩码。
    pub fn mask(self) -> u8 {
        if self.width == 8 {
            0xFF
        } else {
            (1u8 << self.width) - 1
        }
    }

    /// 加法（= 减法 = XOR）。
    pub fn add(self, a: u8, b: u8) -> u8 {
        (a ^ b) & self.mask()
    }

    /// 加法逆元（特征 2 上等于自身）。
    pub fn neg(self, a: u8) -> u8 {
        a & self.mask()
    }

    /// 零元。
    pub fn zero(self) -> u8 {
        0
    }

    /// 单位元。
    pub fn one(self) -> u8 {
        1 & self.mask()
    }

    /// 乘法：俄罗斯农民乘法，每步按约简多项式回卷。
    pub fn mul(self, a: u8, b: u8) -> u8 {
        let mut left = a & self.mask();
        let mut right = b & self.mask();
        let high = 1u8 << (self.width - 1);
        let low_modulus = (self.modulus & 0xFF) as u8;
        let mut acc = 0u8;
        for _ in 0..self.width {
            if right & 1 != 0 {
                acc ^= left;
            }
            let carry = left & high != 0;
            left <<= 1;
            if carry {
                left ^= low_modulus;
            }
            right >>= 1;
        }
        acc & self.mask()
    }

    /// 快速幂。
    pub fn pow(self, base: u8, mut exp: u64) -> u8 {
        let mut acc = self.one();
        let mut cur = base & self.mask();
        while exp > 0 {
            if exp & 1 == 1 {
                acc = self.mul(acc, cur);
            }
            cur = self.mul(cur, cur);
            exp >>= 1;
        }
        acc
    }

    /// 乘法逆元；零元返回 `None`（Fermat：`a^(2^k − 2)`）。
    pub fn inv(self, a: u8) -> Option<u8> {
        let value = a & self.mask();
        if value == 0 {
            return None;
        }
        Some(self.pow(value, (1u64 << self.width) - 2))
    }
}

// ---------------------------------------------------------------------------
// GF(2)[x] 上的位多项式小工具：只用于校验约简多项式是否不可约。
// ---------------------------------------------------------------------------

/// 次数（零多项式返回 `None`）。
fn bin_degree(poly: u16) -> Option<usize> {
    if poly == 0 {
        None
    } else {
        Some(15 - poly.leading_zeros() as usize)
    }
}

/// `GF(2)[x]` 乘法。
fn bin_mul(a: u16, b: u16) -> u32 {
    let mut left = u32::from(a);
    let mut right = b;
    let mut acc = 0u32;
    while right != 0 {
        if right & 1 != 0 {
            acc ^= left;
        }
        left <<= 1;
        right >>= 1;
    }
    acc
}

/// `GF(2)[x]` 取余。
fn bin_mod(a: u32, modulus: u16) -> u16 {
    let mut value = a;
    let modulus = u32::from(modulus);
    let modulus_degree = 31u32.saturating_sub(modulus.leading_zeros()) as usize;
    while value != 0 {
        let degree = 31u32.saturating_sub(value.leading_zeros()) as usize;
        if degree < modulus_degree {
            break;
        }
        value ^= modulus << (degree - modulus_degree);
    }
    value as u16
}

/// `GF(2)[x]` 最大公因式（首一）。
fn bin_gcd(mut a: u16, mut b: u16) -> u16 {
    while b != 0 {
        let remainder = bin_mod(u32::from(a), b);
        a = b;
        b = remainder;
    }
    a
}

/// `GF(2)[x]` 上的 Rabin 不可约判据。
fn bin_is_irreducible(poly: u16) -> bool {
    let Some(degree) = bin_degree(poly) else {
        return false;
    };
    if degree == 0 {
        return false;
    }
    if degree == 1 {
        return true;
    }
    if poly & 1 == 0 {
        return false; // 被 x 整除
    }
    let mut h = 2u16; // x
    if u32::from(h) >= u32::from(poly) {
        h = bin_mod(u32::from(h), poly);
    }
    for round in 1..=degree {
        let squared = bin_mul(h, h);
        h = bin_mod(squared, poly);
        if round <= degree / 2 && bin_gcd(h ^ 2, poly) != 1 {
            return false;
        }
    }
    h == 2
}

/// `GF(2^k)[x]` 上的多项式，系数 `u8`，低次在前。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Poly2 {
    field: Gf2,
    coeffs: Vec<u8>,
}

impl Poly2 {
    /// 由系数表构造（低次在前），并去掉高位零。
    pub fn from_coeffs(field: Gf2, coeffs: &[u8]) -> Result<Self, Gf2Error> {
        if let Some(&bad) = coeffs.iter().find(|c| **c & !field.mask() != 0) {
            return Err(Gf2Error::Coefficient {
                width: field.width(),
                coefficient: bad,
            });
        }
        let mut poly = Self {
            field,
            coeffs: coeffs.to_vec(),
        };
        poly.normalize();
        Ok(poly)
    }

    /// 零多项式。
    pub fn zero(field: Gf2) -> Self {
        Self {
            field,
            coeffs: Vec::new(),
        }
    }

    /// 常数 `c`。
    pub fn constant(field: Gf2, c: u8) -> Self {
        Self::from_coeffs(field, &[c]).unwrap_or_else(|_| Self::zero(field))
    }

    /// 常数 1。
    pub fn one(field: Gf2) -> Self {
        Self::constant(field, field.one())
    }

    /// 变量 `x`。
    pub fn x(field: Gf2) -> Self {
        Self {
            field,
            coeffs: vec![0, field.one()],
        }
    }

    /// 单项式 `c · x^degree`。
    pub fn term(field: Gf2, degree: usize, c: u8) -> Self {
        let mut coeffs = vec![0u8; degree];
        coeffs.push(c & field.mask());
        let mut poly = Self { field, coeffs };
        poly.normalize();
        poly
    }

    fn normalize(&mut self) {
        while self.coeffs.last() == Some(&0) {
            self.coeffs.pop();
        }
    }

    /// 所属的域。
    pub fn field(&self) -> Gf2 {
        self.field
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
    pub fn coeff(&self, degree: usize) -> u8 {
        self.coeffs.get(degree).copied().unwrap_or(0)
    }

    /// 系数表（低次在前）。
    pub fn coeffs(&self) -> &[u8] {
        &self.coeffs
    }

    /// 是否首一。
    pub fn is_monic(&self) -> bool {
        self.coeffs.last() == Some(&self.field.one())
    }

    /// 加法（特征 2 上同时是减法）。
    pub fn add(&self, other: &Self) -> Result<Self, Gf2Error> {
        if self.field != other.field {
            return Err(Gf2Error::FieldMismatch);
        }
        let len = self.coeffs.len().max(other.coeffs.len());
        let mut coeffs = Vec::with_capacity(len);
        for i in 0..len {
            coeffs.push(self.field.add(self.coeff(i), other.coeff(i)));
        }
        let mut poly = Self {
            field: self.field,
            coeffs,
        };
        poly.normalize();
        Ok(poly)
    }

    /// 乘法。
    pub fn mul(&self, other: &Self) -> Result<Self, Gf2Error> {
        if self.field != other.field {
            return Err(Gf2Error::FieldMismatch);
        }
        if self.is_zero() || other.is_zero() {
            return Ok(Self::zero(self.field));
        }
        let mut acc = vec![0u8; self.coeffs.len() + other.coeffs.len() - 1];
        for (i, &a) in self.coeffs.iter().enumerate() {
            if a == 0 {
                continue;
            }
            for (j, &b) in other.coeffs.iter().enumerate() {
                if b == 0 {
                    continue;
                }
                acc[i + j] ^= self.field.mul(a, b);
            }
        }
        let mut poly = Self {
            field: self.field,
            coeffs: acc,
        };
        poly.normalize();
        Ok(poly)
    }

    fn shifted(&self, shift: usize, factor: u8) -> Result<Self, Gf2Error> {
        let mut coeffs = vec![0u8; shift];
        for &c in &self.coeffs {
            coeffs.push(self.field.mul(c, factor));
        }
        let mut poly = Self {
            field: self.field,
            coeffs,
        };
        poly.normalize();
        Ok(poly)
    }

    /// 带余除法，返回 `(商, 余)`；除数为零时报错。
    pub fn div_mod(&self, divisor: &Self) -> Result<(Self, Self), Gf2Error> {
        if self.field != divisor.field {
            return Err(Gf2Error::FieldMismatch);
        }
        let db = divisor.degree().ok_or(Gf2Error::DivisionByZero)?;
        let lead = divisor.coeff(db);
        let lead_inv = self.field.inv(lead).ok_or(Gf2Error::NotInvertible)?;
        let mut rem = self.clone();
        let mut quo = Self::zero(self.field);
        while let Some(dr) = rem.degree() {
            if dr < db {
                break;
            }
            let shift = dr - db;
            let factor = self.field.mul(rem.coeff(dr), lead_inv);
            quo = quo.add(&Self::term(self.field, shift, factor))?;
            // 特征 2：减 = 加。
            rem = rem.add(&divisor.shifted(shift, factor)?)?;
        }
        Ok((quo, rem))
    }

    /// 取余。
    pub fn rem(&self, divisor: &Self) -> Result<Self, Gf2Error> {
        Ok(self.div_mod(divisor)?.1)
    }

    /// 首一化（零多项式保持为零）。
    pub fn monic(&self) -> Result<Self, Gf2Error> {
        match self.degree() {
            Some(d) => {
                let lead = self.coeff(d);
                let inv = self.field.inv(lead).ok_or(Gf2Error::NotInvertible)?;
                self.shifted(0, inv)
            }
            None => Ok(Self::zero(self.field)),
        }
    }

    /// 最大公因式（首一）。
    pub fn gcd(a: &Self, b: &Self) -> Result<Self, Gf2Error> {
        let mut x = a.clone();
        let mut y = b.clone();
        while !y.is_zero() {
            let r = x.rem(&y)?;
            x = y;
            y = r;
        }
        x.monic()
    }

    /// 扩展欧几里得：返回 `(g, s, t)` 使 `s·a + t·b = g`。
    pub fn egcd(a: &Self, b: &Self) -> Result<(Self, Self, Self), Gf2Error> {
        let mut r0 = a.clone();
        let mut r1 = b.clone();
        let mut s0 = Self::one(a.field);
        let mut s1 = Self::zero(a.field);
        let mut t0 = Self::zero(a.field);
        let mut t1 = Self::one(a.field);
        while !r1.is_zero() {
            let (q, r) = r0.div_mod(&r1)?;
            r0 = r1;
            r1 = r;
            let s2 = s0.add(&q.mul(&s1)?)?;
            s0 = s1;
            s1 = s2;
            let t2 = t0.add(&q.mul(&t1)?)?;
            t0 = t1;
            t1 = t2;
        }
        Ok((r0, s0, t0))
    }

    /// 模 `modulus` 乘法。
    pub fn mul_mod(&self, other: &Self, modulus: &Self) -> Result<Self, Gf2Error> {
        self.mul(other)?.rem(modulus)
    }

    /// 模 `modulus` 快速幂。
    pub fn pow_mod(&self, mut exp: u64, modulus: &Self) -> Result<Self, Gf2Error> {
        let mut base = self.rem(modulus)?;
        let mut acc = Self::one(self.field).rem(modulus)?;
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
        let (g, s, _) = Self::egcd(self, modulus).ok()?;
        if g.degree() != Some(0) {
            return None;
        }
        let inv_lead = self.field.inv(g.coeff(0))?;
        s.mul(&Self::constant(self.field, inv_lead))
            .ok()?
            .rem(modulus)
            .ok()
    }
}

/// 一组两两互素的模多项式。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Plan2 {
    field: Gf2,
    moduli: Vec<Poly2>,
}

impl Plan2 {
    /// 校验并构造：同域、每个模数正次数、两两互素。
    pub fn new(field: Gf2, moduli: Vec<Poly2>) -> Result<Self, Gf2Error> {
        if moduli.is_empty() {
            return Err(Gf2Error::EmptyPlan);
        }
        for (index, modulus) in moduli.iter().enumerate() {
            if modulus.field() != field {
                return Err(Gf2Error::FieldMismatch);
            }
            if modulus.degree().is_none_or(|d| d == 0) {
                return Err(Gf2Error::ConstantModulus);
            }
            for other in &moduli[..index] {
                if Poly2::gcd(modulus, other)?.degree() != Some(0) {
                    return Err(Gf2Error::NotCoprime);
                }
            }
        }
        Ok(Self { field, moduli })
    }

    /// 线性方案：`x, x+1, x+2 …`，个数不超过 `2^k`。
    ///
    /// 这些因子两两互素（不同的 `c` 给出不同的根），商环是域，总次数就是个数。
    /// 这是 `GF(2^k)` 相对 `GF(3)` 的便利：点数足够多时不需要高次模。
    pub fn linear(field: Gf2, count: usize) -> Result<Self, Gf2Error> {
        if count == 0 {
            return Err(Gf2Error::EmptyPlan);
        }
        let points = field.points();
        if count > points {
            return Err(Gf2Error::TooManyModuli {
                points,
                requested: count,
            });
        }
        let mut moduli = Vec::with_capacity(count);
        for c in 0..count {
            let c = u8::try_from(c).map_err(|_| Gf2Error::TooManyModuli {
                points,
                requested: count,
            })?;
            // x + c：常数项 = c，一次项 = 1。
            moduli.push(Poly2::from_coeffs(field, &[c & field.mask(), field.one()])?);
        }
        Self::new(field, moduli)
    }

    /// 模多项式。
    pub fn moduli(&self) -> &[Poly2] {
        &self.moduli
    }

    /// 总次数 `Σ deg fᵢ`（= 能唯一表示的多项式次数上界）。
    pub fn total_degree(&self) -> usize {
        self.moduli.iter().filter_map(Poly2::degree).sum()
    }

    /// 逐模取余。
    pub fn residues(&self, poly: &Poly2) -> Result<Vec<Poly2>, Gf2Error> {
        self.moduli.iter().map(|f| poly.rem(f)).collect()
    }

    /// CRT 重建：由各模余式还原唯一的多项式（次数 < `total_degree`）。
    pub fn crt_reconstruct(&self, residues: &[Poly2]) -> Result<Poly2, Gf2Error> {
        if residues.len() != self.moduli.len() {
            return Err(Gf2Error::ResidueCount {
                residues: residues.len(),
                moduli: self.moduli.len(),
            });
        }
        let mut out = residues[0].rem(&self.moduli[0])?;
        let mut product = self.moduli[0].clone();
        for (modulus, residue) in self.moduli.iter().zip(residues).skip(1) {
            let diff = residue.add(&out)?.rem(modulus)?;
            let product_mod = product.rem(modulus)?;
            let inverse = product_mod
                .inv_mod(modulus)
                .ok_or(Gf2Error::NotInvertible)?;
            let step = diff.mul_mod(&inverse, modulus)?;
            out = out.add(&product.mul(&step)?)?;
            product = product.mul(modulus)?;
        }
        Ok(out)
    }
}
