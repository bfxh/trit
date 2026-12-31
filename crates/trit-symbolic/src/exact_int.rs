//! 精确整数抽象：让同一套有理数/多项式/求解器代码可以同时跑在平衡三进制
//! [`crate::TritInt`] 与四进制 [`crate::QuatInt`] 上，用于跨进制交叉审核。

use std::cmp::Ordering;
use std::fmt;

pub trait ExactInt: Clone + fmt::Debug + fmt::Display + PartialEq + Eq + Sized + 'static {
    fn zero() -> Self;
    fn one() -> Self;
    fn from_i64(n: i64) -> Self;
    fn from_i128(n: i128) -> Self;
    fn to_i128(&self) -> Option<i128>;
    fn to_i64(&self) -> Option<i64> {
        let n = self.to_i128()?;
        i64::try_from(n).ok()
    }
    fn is_zero(&self) -> bool;
    fn is_one(&self) -> bool;
    fn is_negative(&self) -> bool;
    fn is_positive(&self) -> bool {
        !self.is_zero() && !self.is_negative()
    }
    fn neg(&self) -> Self;
    fn abs(&self) -> Self {
        if self.is_negative() {
            self.neg()
        } else {
            self.clone()
        }
    }
    fn add(&self, other: &Self) -> Self;
    fn sub(&self, other: &Self) -> Self;
    fn mul(&self, other: &Self) -> Self;
    /// 乘以 i64 标量；默认退化为通用乘法，具体进制可实现 O(digits) 快路径。
    fn mul_i64(&self, k: i64) -> Self {
        self.mul(&Self::from_i64(k))
    }
    fn cmp_signed(&self, other: &Self) -> Ordering;
    /// 该进制的字符串表示（不要求带前缀，便于测试输出）。
    fn to_base_string(&self) -> String;
}
