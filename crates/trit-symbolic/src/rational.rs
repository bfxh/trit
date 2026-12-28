//! 精确有理数：分子/分母是同一进制的精确整数（默认 [`TritInt`]，也可换 [`QuatInt`]）。
//! 约分用 i128 gcd 完成；状态本身留在对应进制的 digit 串里。

use crate::exact_int::ExactInt;
use crate::quat_int::QuatInt;
use crate::trit_int::TritInt;
use std::fmt;

#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Rat<I: ExactInt = TritInt> {
    num: I,
    den: I,
}

pub(crate) fn gcd128(mut a: i128, mut b: i128) -> i128 {
    a = a.abs();
    b = b.abs();
    while b != 0 {
        let t = a % b;
        a = b;
        b = t;
    }
    a
}

impl<I: ExactInt> Rat<I> {
    pub fn zero() -> Self {
        Self {
            num: I::zero(),
            den: I::one(),
        }
    }

    pub fn from_i64(n: i64) -> Self {
        Self {
            num: I::from_i64(n),
            den: I::one(),
        }
    }

    /// 构造并约分；分母为零返回 `None`。
    pub fn new(num: I, den: I) -> Option<Self> {
        if den.is_zero() {
            return None;
        }
        Some(Self::normalized(num, den))
    }

    fn normalized(mut num: I, mut den: I) -> Self {
        if num.is_zero() {
            return Self::zero();
        }
        if den.is_negative() {
            num = num.neg();
            den = den.neg();
        }
        // 分母为 1 或分子为 ±1 时已经不可约，免去 to_i128/Re-encoding 往返。
        if den.is_one() || num.is_one() {
            return Self { num, den };
        }
        let (Some(n), Some(d)) = (num.to_i128(), den.to_i128()) else {
            return Self { num, den };
        };
        let g = gcd128(n, d);
        if g > 1 {
            Self {
                num: I::from_i128(n / g),
                den: I::from_i128(d / g),
            }
        } else {
            Self { num, den }
        }
    }

    pub fn num(&self) -> &I {
        &self.num
    }

    pub fn den(&self) -> &I {
        &self.den
    }

    pub fn is_zero(&self) -> bool {
        self.num.is_zero()
    }

    pub fn is_negative(&self) -> bool {
        self.num.is_negative()
    }

    pub fn is_one(&self) -> bool {
        self.num.is_one() && self.den.is_one()
    }

    pub fn neg(&self) -> Self {
        Self {
            num: self.num.neg(),
            den: self.den.clone(),
        }
    }

    pub fn abs(&self) -> Self {
        if self.is_negative() {
            self.neg()
        } else {
            self.clone()
        }
    }

    pub fn add(&self, other: &Self) -> Self {
        if self.is_zero() {
            return other.clone();
        }
        if other.is_zero() {
            return self.clone();
        }
        if self.den == other.den {
            return Self::new(self.num.add(&other.num), self.den.clone())
                .expect("非零分母相加不为零");
        }
        if self.den.is_one() {
            let num = self.num.mul(&other.den).add(&other.num);
            return Self::new(num, other.den.clone()).expect("非零分母相加不为零");
        }
        if other.den.is_one() {
            let num = other.num.mul(&self.den).add(&self.num);
            return Self::new(num, self.den.clone()).expect("非零分母相加不为零");
        }
        let num = self.num.mul(&other.den).add(&other.num.mul(&self.den));
        let den = self.den.mul(&other.den);
        Self::new(num, den).expect("非零分母相乘不为零")
    }

    pub fn sub(&self, other: &Self) -> Self {
        if other.is_zero() {
            return self.clone();
        }
        if self.is_zero() {
            return other.neg();
        }
        if self.den == other.den {
            return Self::new(self.num.sub(&other.num), self.den.clone())
                .expect("非零分母相减不为零");
        }
        if self.den.is_one() {
            let num = self.num.mul(&other.den).sub(&other.num);
            return Self::new(num, other.den.clone()).expect("非零分母相减不为零");
        }
        if other.den.is_one() {
            let num = self.num.sub(&other.num.mul(&self.den));
            return Self::new(num, self.den.clone()).expect("非零分母相减不为零");
        }
        let num = self.num.mul(&other.den).sub(&other.num.mul(&self.den));
        let den = self.den.mul(&other.den);
        Self::new(num, den).expect("非零分母相减不为零")
    }

    pub fn mul(&self, other: &Self) -> Self {
        if self.is_zero() || other.is_zero() {
            return Self::zero();
        }
        if self.den.is_one() && other.den.is_one() {
            return Self {
                num: self.num.mul(&other.num),
                den: I::one(),
            };
        }
        if self.den.is_one() {
            let num = self.num.mul(&other.num);
            return Self::new(num, other.den.clone()).expect("非零分母相乘不为零");
        }
        if other.den.is_one() {
            let num = self.num.mul(&other.num);
            return Self::new(num, self.den.clone()).expect("非零分母相乘不为零");
        }
        let num = self.num.mul(&other.num);
        let den = self.den.mul(&other.den);
        Self::new(num, den).expect("非零分母相乘不为零")
    }

    pub fn div(&self, other: &Self) -> Option<Self> {
        if other.is_zero() {
            return None;
        }
        if self.is_zero() {
            return Some(Self::zero());
        }
        if self.den.is_one() && other.den.is_one() {
            return Self::new(self.num.clone(), other.num.clone());
        }
        if other.den.is_one() {
            let den = self.den.mul(&other.num);
            return Self::new(self.num.clone(), den);
        }
        if self.den.is_one() {
            let num = self.num.mul(&other.den);
            return Self::new(num, other.num.clone());
        }
        let num = self.num.mul(&other.den);
        let den = self.den.mul(&other.num);
        Self::new(num, den)
    }

    pub fn to_f64(&self) -> Option<f64> {
        Some(self.num.to_i128()? as f64 / self.den.to_i128()? as f64)
    }
}

impl Rat<TritInt> {
    /// 平衡三进制形式（分子/分母都用 `+0-` 串）。
    pub fn to_ternary_string(&self) -> String {
        if self.den.is_one() {
            self.num.to_ternary_string()
        } else {
            format!(
                "{}/{}",
                self.num.to_ternary_string(),
                self.den.to_ternary_string()
            )
        }
    }
}

impl Rat<QuatInt> {
    /// 四进制形式（分子/分母都是 `0-3` 串）。
    #[cfg(test)]
    pub(crate) fn to_quaternary_string(&self) -> String {
        if self.den.is_one() {
            self.num.to_base4_string()
        } else {
            format!(
                "{}/{}",
                self.num.to_base4_string(),
                self.den.to_base4_string()
            )
        }
    }
}

impl<I: ExactInt> fmt::Display for Rat<I> {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        if self.den.is_one() {
            if let Some(n) = self.num.to_i64() {
                return write!(f, "{n}");
            }
            return write!(f, "{}", self.num);
        }
        if let (Some(n), Some(d)) = (self.num.to_i64(), self.den.to_i64()) {
            write!(f, "{n}/{d}")
        } else {
            write!(f, "{}/{}", self.num, self.den)
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn fractions_reduce_and_compute() {
        let a = Rat::new(TritInt::from_i64(2), TritInt::from_i64(4)).unwrap();
        assert_eq!(a.to_string(), "1/2");
        assert_eq!(a.to_ternary_string(), "+/+-");
        let b = Rat::from_i64(1);
        assert_eq!(a.add(&b).to_string(), "3/2");
        assert_eq!(a.mul(&b).to_string(), "1/2");
        assert_eq!(b.div(&Rat::from_i64(4)).unwrap().to_string(), "1/4");
        assert_eq!(a.sub(&a), Rat::zero());
    }

    #[test]
    fn quaternary_fractions_match_ternary() {
        let qa = Rat::new(QuatInt::from_i64(2), QuatInt::from_i64(4)).unwrap();
        assert_eq!(qa.to_string(), "1/2");
        assert_eq!(qa.to_quaternary_string(), "1/2");
        let ta = Rat::new(TritInt::from_i64(2), TritInt::from_i64(4)).unwrap();
        for (n, d) in [(1i64, 3i64), (-5, 7), (13, 4), (0, 9)] {
            let t = Rat::new(TritInt::from_i64(n), TritInt::from_i64(d)).unwrap();
            let q = Rat::new(QuatInt::from_i64(n), QuatInt::from_i64(d)).unwrap();
            assert_eq!(t.to_string(), q.to_string());
        }
        assert_eq!(
            qa.add(&Rat::from_i64(1)).to_string(),
            ta.add(&Rat::from_i64(1)).to_string()
        );
    }

    #[test]
    fn zero_denominator_is_rejected() {
        assert!(Rat::new(TritInt::one(), TritInt::zero()).is_none());
        assert!(
            Rat::<TritInt>::from_i64(3)
                .div(&Rat::<TritInt>::zero())
                .is_none()
        );
        assert!(Rat::new(QuatInt::one(), QuatInt::zero()).is_none());
    }
}
