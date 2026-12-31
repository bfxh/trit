//! 四进制整数（符号-绝对值表示；小端 digit ∈ `{0,1,2,3}`）。
//!
//! 这是独立于平衡三进制的第二套数制，用来交叉验证 `trit-symbolic` 的整数、
//! 有理数与多项式求解结果。四进制是 2 的幂，进位/取位可用位运算实现。
//! 最多 `INLINE` 个 digit 的小整数存在栈上，超过后才落到 `Vec`。

use crate::exact_int::ExactInt;
use std::cmp::Ordering;
use std::fmt;

/// 栈上内联 digit 数；24 个四进制 digit 覆盖 ±2^47，足以容纳常见求解中间值。
const INLINE: usize = 24;

#[derive(Clone, Debug, PartialEq, Eq, Hash)]
enum QuatRepr {
    Inline { len: u8, digits: [u8; INLINE] },
    Heap(Vec<u8>),
}

#[derive(Clone, Debug, PartialEq, Eq, Hash)]
pub struct QuatInt {
    negative: bool,
    repr: QuatRepr,
}

impl Default for QuatInt {
    fn default() -> Self {
        Self::zero()
    }
}

struct QuatBuilder {
    buf: [u8; INLINE],
    len: usize,
    overflow: Option<Vec<u8>>,
}

impl QuatBuilder {
    #[inline]
    fn with_hint(hint: usize) -> Self {
        if hint > INLINE {
            Self {
                buf: [0u8; INLINE],
                len: 0,
                overflow: Some(Vec::with_capacity(hint)),
            }
        } else {
            Self {
                buf: [0u8; INLINE],
                len: 0,
                overflow: None,
            }
        }
    }

    #[inline]
    fn push(&mut self, d: u8) {
        if let Some(v) = &mut self.overflow {
            v.push(d);
            return;
        }
        if self.len < INLINE {
            self.buf[self.len] = d;
            self.len += 1;
        } else {
            let mut v = Vec::with_capacity(INLINE * 2 + 8);
            v.extend_from_slice(&self.buf);
            v.push(d);
            self.overflow = Some(v);
        }
    }

    fn finish(self, negative: bool) -> QuatInt {
        if let Some(v) = self.overflow {
            return QuatInt::from_vec(v, negative);
        }
        let mut len = self.len;
        while len > 0 && self.buf[len - 1] == 0 {
            len -= 1;
        }
        QuatInt {
            negative: negative && len > 0,
            repr: QuatRepr::Inline {
                len: len as u8,
                digits: self.buf,
            },
        }
    }
}

impl QuatInt {
    pub fn zero() -> Self {
        Self {
            negative: false,
            repr: QuatRepr::Inline {
                len: 0,
                digits: [0u8; INLINE],
            },
        }
    }

    pub fn one() -> Self {
        let mut digits = [0u8; INLINE];
        digits[0] = 1;
        Self {
            negative: false,
            repr: QuatRepr::Inline { len: 1, digits },
        }
    }

    #[inline]
    fn digits(&self) -> &[u8] {
        match &self.repr {
            QuatRepr::Inline { len, digits } => &digits[..*len as usize],
            QuatRepr::Heap(v) => v.as_slice(),
        }
    }

    fn from_vec(mut digits: Vec<u8>, negative: bool) -> Self {
        while digits.last() == Some(&0) {
            digits.pop();
        }
        if digits.is_empty() {
            return Self::zero();
        }
        if digits.len() <= INLINE {
            let mut buf = [0u8; INLINE];
            buf[..digits.len()].copy_from_slice(&digits);
            Self {
                negative,
                repr: QuatRepr::Inline {
                    len: digits.len() as u8,
                    digits: buf,
                },
            }
        } else {
            Self {
                negative,
                repr: QuatRepr::Heap(digits),
            }
        }
    }

    pub fn from_i128(n: i128) -> Self {
        let negative = n < 0;
        let mut mag: u128 = n.unsigned_abs();
        let mut out = QuatBuilder::with_hint(0);
        while mag > 0 {
            out.push((mag & 3) as u8);
            mag >>= 2;
        }
        out.finish(negative)
    }

    pub fn from_i64(n: i64) -> Self {
        Self::from_i128(i128::from(n))
    }

    pub fn to_i128(&self) -> Option<i128> {
        let mut mag: u128 = 0;
        for &d in self.digits().iter().rev() {
            mag = mag.checked_mul(4)?.checked_add(u128::from(d))?;
        }
        if self.negative {
            if mag == (1u128 << 127) {
                Some(i128::MIN)
            } else if mag <= i128::MAX as u128 {
                Some(-(mag as i128))
            } else {
                None
            }
        } else if mag <= i128::MAX as u128 {
            Some(mag as i128)
        } else {
            None
        }
    }

    pub fn to_i64(&self) -> Option<i64> {
        i64::try_from(self.to_i128()?).ok()
    }

    pub fn is_zero(&self) -> bool {
        self.digits().is_empty()
    }

    pub fn is_negative(&self) -> bool {
        self.negative
    }

    pub fn neg(&self) -> Self {
        if self.is_zero() {
            Self::zero()
        } else {
            Self {
                negative: !self.negative,
                repr: self.repr.clone(),
            }
        }
    }

    pub fn to_base4_string(&self) -> String {
        let digits = self.digits();
        if digits.is_empty() {
            return "0".to_string();
        }
        let mut out = String::with_capacity(digits.len() + 1);
        if self.negative {
            out.push('-');
        }
        for &d in digits.iter().rev() {
            out.push(char::from(b'0' + d));
        }
        out
    }

    /// 解析 `0-3` 组成的四进制串（可带前导 `-`）。
    pub fn from_base4_str(text: &str) -> Option<Self> {
        let (negative, body) = match text.strip_prefix('-') {
            Some(rest) => (true, rest),
            None => (false, text),
        };
        if body.is_empty() {
            return None;
        }
        let mut out = QuatBuilder::with_hint(0);
        for ch in body.chars().rev() {
            let d = match ch {
                '0'..='3' => ch as u8 - b'0',
                _ => return None,
            };
            out.push(d);
        }
        Some(out.finish(negative))
    }

    fn cmp_abs(&self, other: &Self) -> Ordering {
        let a = self.digits();
        let b = other.digits();
        a.len()
            .cmp(&b.len())
            .then_with(|| a.iter().rev().cmp(b.iter().rev()))
    }

    pub fn cmp_signed(&self, other: &Self) -> Ordering {
        match (self.negative, other.negative) {
            (true, false) => Ordering::Less,
            (false, true) => Ordering::Greater,
            (false, false) => self.cmp_abs(other),
            (true, true) => other.cmp_abs(self),
        }
    }

    /// 绝对值相加（返回非负 `QuatInt`）。
    fn mag_add(a: &[u8], b: &[u8]) -> Self {
        let common = a.len().min(b.len());
        let total = a.len().max(b.len());
        if total < INLINE {
            let mut buf = [0u8; INLINE];
            let mut len = 0usize;
            let mut carry = 0u8;
            for i in 0..common {
                let s = carry + a[i] + b[i];
                buf[len] = s & 3;
                len += 1;
                carry = s >> 2;
            }
            for &x in &a[common..] {
                let s = carry + x;
                buf[len] = s & 3;
                len += 1;
                carry = s >> 2;
            }
            for &x in &b[common..] {
                let s = carry + x;
                buf[len] = s & 3;
                len += 1;
                carry = s >> 2;
            }
            if carry != 0 {
                buf[len] = carry;
                len += 1;
            }
            return Self {
                negative: false,
                repr: QuatRepr::Inline {
                    len: len as u8,
                    digits: buf,
                },
            };
        }
        let mut out = QuatBuilder::with_hint(total + 1);
        let mut carry = 0u8;
        for i in 0..common {
            let s = carry + a[i] + b[i];
            out.push(s & 3);
            carry = s >> 2;
        }
        for &x in &a[common..] {
            let s = carry + x;
            out.push(s & 3);
            carry = s >> 2;
        }
        for &x in &b[common..] {
            let s = carry + x;
            out.push(s & 3);
            carry = s >> 2;
        }
        if carry != 0 {
            out.push(carry);
        }
        out.finish(false)
    }

    /// 绝对值相减，要求 `a >= b`（按绝对值）；返回非负 `QuatInt`。
    fn mag_sub(a: &[u8], b: &[u8]) -> Self {
        let n = a.len();
        if n < INLINE {
            let mut buf = [0u8; INLINE];
            let mut borrow = 0i16;
            let mut len = n;
            for i in 0..n {
                let mut diff = i16::from(a[i]) - borrow - i16::from(*b.get(i).unwrap_or(&0));
                if diff < 0 {
                    diff += 4;
                    borrow = 1;
                } else {
                    borrow = 0;
                }
                buf[i] = diff as u8;
            }
            debug_assert_eq!(borrow, 0, "mag_sub 要求 a >= b");
            while len > 0 && buf[len - 1] == 0 {
                len -= 1;
            }
            return Self {
                negative: false,
                repr: QuatRepr::Inline {
                    len: len as u8,
                    digits: buf,
                },
            };
        }
        let mut out = QuatBuilder::with_hint(n);
        let mut borrow = 0i16;
        for (i, &ai) in a.iter().enumerate().take(n) {
            let mut diff = i16::from(ai) - borrow - i16::from(*b.get(i).unwrap_or(&0));
            if diff < 0 {
                diff += 4;
                borrow = 1;
            } else {
                borrow = 0;
            }
            out.push(diff as u8);
        }
        debug_assert_eq!(borrow, 0, "mag_sub 要求 a >= b");
        out.finish(false)
    }

    pub fn add(&self, other: &Self) -> Self {
        let a = self.digits();
        let b = other.digits();
        if a.is_empty() {
            return other.clone();
        }
        if b.is_empty() {
            return self.clone();
        }
        let (mut result, negative) = if self.negative == other.negative {
            (Self::mag_add(a, b), self.negative)
        } else {
            match self.cmp_abs(other) {
                Ordering::Equal => return Self::zero(),
                Ordering::Greater => (Self::mag_sub(a, b), self.negative),
                Ordering::Less => (Self::mag_sub(b, a), other.negative),
            }
        };
        if !result.is_zero() {
            result.negative = negative;
        }
        result
    }

    pub fn sub(&self, other: &Self) -> Self {
        let a = self.digits();
        let b = other.digits();
        if a.is_empty() {
            return other.neg();
        }
        if b.is_empty() {
            return self.clone();
        }
        let (mut result, negative) = if self.negative != other.negative {
            // 异号相减等于绝对值相加，符号跟 self。
            (Self::mag_add(a, b), self.negative)
        } else {
            match self.cmp_abs(other) {
                Ordering::Equal => return Self::zero(),
                Ordering::Greater => (Self::mag_sub(a, b), self.negative),
                Ordering::Less => (Self::mag_sub(b, a), !self.negative),
            }
        };
        if !result.is_zero() {
            result.negative = negative;
        }
        result
    }

    pub fn mul(&self, other: &Self) -> Self {
        let a = self.digits();
        let b = other.digits();
        if a.is_empty() || b.is_empty() {
            return Self::zero();
        }
        if self.is_one() {
            return other.clone();
        }
        if other.is_one() {
            return self.clone();
        }
        let negative = self.negative ^ other.negative;
        let need = a.len() + b.len();
        if need <= INLINE * 2 {
            let mut acc = [0u32; INLINE * 2];
            for (i, &x) in a.iter().enumerate() {
                let x = u32::from(x);
                for (j, &y) in b.iter().enumerate() {
                    acc[i + j] += x * u32::from(y);
                }
            }
            Self::normalize_acc(&acc[..need], negative)
        } else {
            let mut acc = vec![0u32; need];
            for (i, &x) in a.iter().enumerate() {
                let x = u32::from(x);
                for (j, &y) in b.iter().enumerate() {
                    acc[i + j] += x * u32::from(y);
                }
            }
            Self::normalize_acc(&acc, negative)
        }
    }

    fn normalize_acc(acc: &[u32], negative: bool) -> Self {
        let mut out = QuatBuilder::with_hint(acc.len() + 4);
        let mut carry = 0u32;
        for &v in acc {
            let s = v + carry;
            out.push((s & 3) as u8);
            carry = s >> 2;
        }
        while carry != 0 {
            out.push((carry & 3) as u8);
            carry >>= 2;
        }
        out.finish(negative)
    }

    /// 乘以 i64 标量：O(digits) 进位。
    pub fn mul_i64(&self, k: i64) -> Self {
        let digits = self.digits();
        if digits.is_empty() || k == 0 {
            return Self::zero();
        }
        if k == 1 {
            return self.clone();
        }
        if k == -1 {
            return self.neg();
        }
        let negative = self.negative ^ (k < 0);
        let mag = u128::from(k.unsigned_abs());
        let mut out = QuatBuilder::with_hint(digits.len() + 8);
        let mut carry = 0u128;
        for &d in digits {
            let s = u128::from(d) * mag + carry;
            out.push((s & 3) as u8);
            carry = s >> 2;
        }
        while carry != 0 {
            out.push((carry & 3) as u8);
            carry >>= 2;
        }
        out.finish(negative)
    }
}

impl fmt::Display for QuatInt {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(&self.to_base4_string())
    }
}

impl ExactInt for QuatInt {
    fn zero() -> Self {
        QuatInt::zero()
    }
    fn one() -> Self {
        QuatInt::one()
    }
    fn from_i64(n: i64) -> Self {
        QuatInt::from_i64(n)
    }
    fn from_i128(n: i128) -> Self {
        QuatInt::from_i128(n)
    }
    fn to_i128(&self) -> Option<i128> {
        QuatInt::to_i128(self)
    }
    fn to_i64(&self) -> Option<i64> {
        QuatInt::to_i64(self)
    }
    fn is_zero(&self) -> bool {
        QuatInt::is_zero(self)
    }
    fn is_one(&self) -> bool {
        !self.negative && self.digits() == [1]
    }
    fn is_negative(&self) -> bool {
        QuatInt::is_negative(self)
    }
    fn neg(&self) -> Self {
        QuatInt::neg(self)
    }
    fn add(&self, other: &Self) -> Self {
        QuatInt::add(self, other)
    }
    fn sub(&self, other: &Self) -> Self {
        QuatInt::sub(self, other)
    }
    fn mul(&self, other: &Self) -> Self {
        QuatInt::mul(self, other)
    }
    fn mul_i64(&self, k: i64) -> Self {
        QuatInt::mul_i64(self, k)
    }
    fn cmp_signed(&self, other: &Self) -> Ordering {
        QuatInt::cmp_signed(self, other)
    }
    fn to_base_string(&self) -> String {
        self.to_base4_string()
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn base4_string_roundtrip() {
        assert_eq!(QuatInt::zero().to_base4_string(), "0");
        assert_eq!(QuatInt::from_i64(13).to_base4_string(), "31");
        assert_eq!(QuatInt::from_i64(255).to_base4_string(), "3333");
        assert_eq!(QuatInt::from_i64(-13).to_base4_string(), "-31");
        for n in [
            0i128,
            1,
            -1,
            13,
            -13,
            255,
            123_456_789,
            i64::MAX as i128,
            i64::MIN as i128,
        ] {
            let q = QuatInt::from_i128(n);
            assert_eq!(q.to_i128(), Some(n));
            let parsed = QuatInt::from_base4_str(&q.to_base4_string()).unwrap();
            assert_eq!(parsed, q);
        }
        assert!(QuatInt::from_base4_str("").is_none());
        assert!(QuatInt::from_base4_str("12x").is_none());
    }

    #[test]
    fn arithmetic_matches_i128_and_trit_int() {
        use crate::trit_int::TritInt;
        let cases = [
            (0i64, 0i64),
            (1, -1),
            (13, -7),
            (-100, 25),
            (123_456, -789_012),
            (i64::MAX / 3, i64::MIN / 5),
            (-999_999, -1),
        ];
        let mut state = 0x9E37_79B9_7F4A_7C15u64;
        let mut pairs: Vec<(i64, i64)> = cases.to_vec();
        for _ in 0..500 {
            state = state
                .wrapping_mul(6364136223846793005)
                .wrapping_add(1442695040888963407);
            let a = (state >> 32) as i32 as i64;
            state = state
                .wrapping_mul(6364136223846793005)
                .wrapping_add(1442695040888963407);
            let b = (state >> 33) as i32 as i64;
            pairs.push((a, b));
        }
        for (a, b) in pairs {
            let (qa, qb) = (QuatInt::from_i64(a), QuatInt::from_i64(b));
            let (ta, tb) = (TritInt::from_i64(a), TritInt::from_i64(b));
            let want = |v: i128| i64::try_from(v).ok();
            assert_eq!(
                qa.add(&qb).to_i64(),
                want(i128::from(a) + i128::from(b)),
                "{a}+{b}"
            );
            assert_eq!(
                qa.sub(&qb).to_i64(),
                want(i128::from(a) - i128::from(b)),
                "{a}-{b}"
            );
            assert_eq!(
                qa.mul(&qb).to_i64(),
                want(i128::from(a) * i128::from(b)),
                "{a}*{b}"
            );
            assert_eq!(qa.add(&qb).to_i64(), ta.add(&tb).to_i64());
            assert_eq!(qa.sub(&qb).to_i64(), ta.sub(&tb).to_i64());
            assert_eq!(qa.mul(&qb).to_i64(), ta.mul(&tb).to_i64());
            assert_eq!(qa.cmp_signed(&qb), a.cmp(&b));
            if b != 0 {
                let m = qa.mul_i64(b);
                let want_m = i128::from(a).checked_mul(i128::from(b));
                assert_eq!(m.to_i128(), want_m, "{a}*i64({b})");
            }
        }
    }

    #[test]
    fn inline_and_heap_boundary_roundtrip() {
        let big = QuatInt::from_i128(1i128 << 90);
        assert!(big.to_base4_string().len() > INLINE);
        let a = big.add(&QuatInt::from_i64(12345));
        assert_eq!(a.sub(&QuatInt::from_i64(12345)), big);
        let b = QuatInt::from_i64(-999_999_999);
        let p = a.mul(&b);
        let want = a
            .to_i128()
            .and_then(|v| v.checked_mul(i128::from(-999_999_999)));
        assert_eq!(p.to_i128(), want);
        assert_eq!(a.mul_i64(-999_999_999), p);
        assert_eq!(QuatInt::one().mul_i64(i64::MIN).to_i64(), Some(i64::MIN));
    }
}
