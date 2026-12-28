//! 平衡三进制有符号整数（小端 digit 串；digit ∈ {-1, 0, +1}）。
//!
//! 这一层只做**精确整数运算**：加、减、乘都在三进制 digit 上完成，不经过浮点。
//! 小整数（最多 `INLINE` 个 trit）直接存在栈上，超过后才落到 `Vec`，以减少分配；
//! 与 `trit-codec::balanced` 的文本编码在 i64 边界上互相校验。

use crate::exact_int::ExactInt;
use std::cmp::Ordering;
use std::fmt;

/// 栈上内联 digit 数；48 个 trit 覆盖 i64 以及多数求解中间值。
const INLINE: usize = 24;

/// 平衡三进制逐位和 `s ∈ [-3, 3]` 的查表：`s = digit + 3 * carry_out`。
const SUM_DIGIT: [i8; 7] = [0, 1, -1, 0, 1, -1, 0];
const SUM_CARRY: [i8; 7] = [-1, -1, 0, 0, 0, 1, 1];

#[inline]
fn sum_step(s: i8) -> (i8, i8) {
    let idx = (s + 3) as usize;
    (SUM_DIGIT[idx], SUM_CARRY[idx])
}

/// 乘法/标量乘归一化时 `s` 可能超出 [-3,3]，用一张小表覆盖常见范围；
/// 表外退回 `div_euclid(3)`。表存 `(balanced_digit, carry)`，
/// 满足 `s = digit + 3 * carry`。
const WIDE_LUT_LIMIT: i32 = 256;
const WIDE_LUT_LEN: usize = 513;

const fn build_balanced_digit_lut() -> [i8; WIDE_LUT_LEN] {
    let mut lut = [0i8; WIDE_LUT_LEN];
    let mut s = -WIDE_LUT_LIMIT;
    while s <= WIDE_LUT_LIMIT {
        let q = (s + 1).div_euclid(3);
        lut[(s + WIDE_LUT_LIMIT) as usize] = (s - 3 * q) as i8;
        s += 1;
    }
    lut
}

const fn build_balanced_carry_lut() -> [i16; WIDE_LUT_LEN] {
    let mut lut = [0i16; WIDE_LUT_LEN];
    let mut s = -WIDE_LUT_LIMIT;
    while s <= WIDE_LUT_LIMIT {
        let q = (s + 1).div_euclid(3);
        lut[(s + WIDE_LUT_LIMIT) as usize] = q as i16;
        s += 1;
    }
    lut
}

const WIDE_DIGIT_LUT: [i8; WIDE_LUT_LEN] = build_balanced_digit_lut();
const WIDE_CARRY_LUT: [i16; WIDE_LUT_LEN] = build_balanced_carry_lut();

#[inline]
fn wide_step(s: i32) -> (i8, i32) {
    if (-WIDE_LUT_LIMIT..=WIDE_LUT_LIMIT).contains(&s) {
        let idx = (s + WIDE_LUT_LIMIT) as usize;
        (WIDE_DIGIT_LUT[idx], i32::from(WIDE_CARRY_LUT[idx]))
    } else {
        let q = (s + 1).div_euclid(3);
        ((s - 3 * q) as i8, q)
    }
}

#[derive(Clone, Debug, PartialEq, Eq, Hash)]
enum TritRepr {
    Inline { len: u8, digits: [i8; INLINE] },
    Heap(Vec<i8>),
}

#[derive(Clone, Debug, PartialEq, Eq, Hash)]
pub struct TritInt {
    repr: TritRepr,
}

impl Default for TritInt {
    fn default() -> Self {
        Self::zero()
    }
}

/// 无 unsafe 的小缓冲区构造器：结果 <= INLINE 时全程栈上，溢出后才分配 Vec。
struct TritBuilder {
    buf: [i8; INLINE],
    len: usize,
    overflow: Option<Vec<i8>>,
}

impl TritBuilder {
    #[inline]
    fn with_hint(hint: usize) -> Self {
        if hint > INLINE {
            Self {
                buf: [0i8; INLINE],
                len: 0,
                overflow: Some(Vec::with_capacity(hint)),
            }
        } else {
            Self {
                buf: [0i8; INLINE],
                len: 0,
                overflow: None,
            }
        }
    }

    #[inline]
    fn push(&mut self, d: i8) {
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

    fn finish(self) -> TritInt {
        if let Some(v) = self.overflow {
            return TritInt::from_digits(v);
        }
        let mut len = self.len;
        while len > 0 && self.buf[len - 1] == 0 {
            len -= 1;
        }
        TritInt {
            repr: TritRepr::Inline {
                len: len as u8,
                digits: self.buf,
            },
        }
    }
}

#[derive(Clone, Debug, PartialEq, Eq)]
pub enum TritIntError {
    Empty,
    InvalidDigit(char),
}

impl TritInt {
    pub fn zero() -> Self {
        Self {
            repr: TritRepr::Inline {
                len: 0,
                digits: [0i8; INLINE],
            },
        }
    }

    pub fn one() -> Self {
        let mut digits = [0i8; INLINE];
        digits[0] = 1;
        Self {
            repr: TritRepr::Inline { len: 1, digits },
        }
    }

    #[inline]
    fn digits(&self) -> &[i8] {
        match &self.repr {
            TritRepr::Inline { len, digits } => &digits[..*len as usize],
            TritRepr::Heap(v) => v.as_slice(),
        }
    }

    fn from_digits(mut digits: Vec<i8>) -> Self {
        while digits.last() == Some(&0) {
            digits.pop();
        }
        if digits.len() <= INLINE {
            let mut buf = [0i8; INLINE];
            buf[..digits.len()].copy_from_slice(&digits);
            Self {
                repr: TritRepr::Inline {
                    len: digits.len() as u8,
                    digits: buf,
                },
            }
        } else {
            Self {
                repr: TritRepr::Heap(digits),
            }
        }
    }

    pub fn is_zero(&self) -> bool {
        self.digits().is_empty()
    }

    fn sign(&self) -> i8 {
        self.digits().last().copied().unwrap_or(0)
    }

    pub fn is_negative(&self) -> bool {
        self.sign() < 0
    }

    /// i64 范围直接走 digit 转换；测试里再与 `trit-codec::balanced` 逐字符互验。
    pub fn from_i64(n: i64) -> Self {
        if n == i64::MIN {
            return Self::from_i128_wide(i128::from(n));
        }
        let mut out = TritBuilder::with_hint(24);
        let mut n = n;
        while n != 0 {
            let r = n.rem_euclid(3);
            let d = if r == 2 { -1i8 } else { r as i8 };
            out.push(d);
            n = (n - i64::from(d)) / 3;
        }
        out.finish()
    }

    pub fn to_i64(&self) -> Option<i64> {
        i64::try_from(self.to_i128()?).ok()
    }

    pub fn from_i128(n: i128) -> Self {
        match i64::try_from(n) {
            Ok(v) => Self::from_i64(v),
            Err(_) => Self::from_i128_wide(n),
        }
    }

    fn from_i128_wide(mut n: i128) -> Self {
        let mut out = TritBuilder::with_hint(80);
        while n != 0 {
            let r = n.rem_euclid(3);
            let d = if r == 2 { -1i8 } else { r as i8 };
            out.push(d);
            n = (n - i128::from(d)) / 3;
        }
        out.finish()
    }

    pub fn to_i128(&self) -> Option<i128> {
        let mut acc: i128 = 0;
        for &d in self.digits().iter().rev() {
            acc = acc.checked_mul(3)?.checked_add(i128::from(d))?;
        }
        Some(acc)
    }

    /// 解析高位在前的三进制串（`+` = +1，`0` = 0，`-` = -1）。
    pub fn from_ternary_str(text: &str) -> Result<Self, TritIntError> {
        if text.is_empty() {
            return Err(TritIntError::Empty);
        }
        let mut out = TritBuilder::with_hint(text.len());
        for ch in text.chars().rev() {
            let d = match ch {
                '+' => 1i8,
                '0' => 0i8,
                '-' => -1i8,
                other => return Err(TritIntError::InvalidDigit(other)),
            };
            out.push(d);
        }
        Ok(out.finish())
    }

    /// 高位在前的三进制串；零写作 `"0"`。
    pub fn to_ternary_string(&self) -> String {
        let digits = self.digits();
        if digits.is_empty() {
            return "0".to_string();
        }
        let mut out = String::with_capacity(digits.len());
        for &d in digits.iter().rev() {
            out.push(match d {
                1 => '+',
                -1 => '-',
                _ => '0',
            });
        }
        out
    }

    pub fn neg(&self) -> Self {
        let digits = self.digits();
        if digits.is_empty() {
            return Self::zero();
        }
        let mut out = TritBuilder::with_hint(digits.len());
        for &d in digits {
            out.push(-d);
        }
        out.finish()
    }

    pub fn add(&self, other: &Self) -> Self {
        let a = self.digits();
        let b = other.digits();
        let common = a.len().min(b.len());
        let total = a.len().max(b.len());
        if total < INLINE {
            // 常见小整数快路径：结果必 <= INLINE，直接写栈数组，避免逐位检查溢出。
            let mut buf = [0i8; INLINE];
            let mut len = 0usize;
            let mut carry = 0i8;
            for i in 0..common {
                let (d, c) = sum_step(a[i] + b[i] + carry);
                buf[len] = d;
                len += 1;
                carry = c;
            }
            for &x in &a[common..] {
                let (d, c) = sum_step(x + carry);
                buf[len] = d;
                len += 1;
                carry = c;
            }
            for &x in &b[common..] {
                let (d, c) = sum_step(x + carry);
                buf[len] = d;
                len += 1;
                carry = c;
            }
            if carry != 0 {
                buf[len] = carry;
                len += 1;
            }
            while len > 0 && buf[len - 1] == 0 {
                len -= 1;
            }
            return TritInt {
                repr: TritRepr::Inline {
                    len: len as u8,
                    digits: buf,
                },
            };
        }
        let mut out = TritBuilder::with_hint(total + 1);
        let mut carry = 0i8;
        for i in 0..common {
            let (d, c) = sum_step(a[i] + b[i] + carry);
            out.push(d);
            carry = c;
        }
        for &x in &a[common..] {
            let (d, c) = sum_step(x + carry);
            out.push(d);
            carry = c;
        }
        for &x in &b[common..] {
            let (d, c) = sum_step(x + carry);
            out.push(d);
            carry = c;
        }
        if carry != 0 {
            out.push(carry);
        }
        out.finish()
    }

    pub fn sub(&self, other: &Self) -> Self {
        let a = self.digits();
        let b = other.digits();
        let common = a.len().min(b.len());
        let total = a.len().max(b.len());
        if total < INLINE {
            let mut buf = [0i8; INLINE];
            let mut len = 0usize;
            let mut carry = 0i8;
            for i in 0..common {
                let (d, c) = sum_step(a[i] - b[i] + carry);
                buf[len] = d;
                len += 1;
                carry = c;
            }
            if a.len() > common {
                for &x in &a[common..] {
                    let (d, c) = sum_step(x + carry);
                    buf[len] = d;
                    len += 1;
                    carry = c;
                }
            } else {
                for &x in &b[common..] {
                    let (d, c) = sum_step(-x + carry);
                    buf[len] = d;
                    len += 1;
                    carry = c;
                }
            }
            if carry != 0 {
                buf[len] = carry;
                len += 1;
            }
            while len > 0 && buf[len - 1] == 0 {
                len -= 1;
            }
            return TritInt {
                repr: TritRepr::Inline {
                    len: len as u8,
                    digits: buf,
                },
            };
        }
        let mut out = TritBuilder::with_hint(total + 1);
        let mut carry = 0i8;
        for i in 0..common {
            let (d, c) = sum_step(a[i] - b[i] + carry);
            out.push(d);
            carry = c;
        }
        if a.len() > common {
            for &x in &a[common..] {
                let (d, c) = sum_step(x + carry);
                out.push(d);
                carry = c;
            }
        } else {
            for &x in &b[common..] {
                let (d, c) = sum_step(-x + carry);
                out.push(d);
                carry = c;
            }
        }
        if carry != 0 {
            out.push(carry);
        }
        out.finish()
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
        let need = a.len() + b.len();
        if need <= INLINE * 2 {
            let mut acc = [0i32; INLINE * 2];
            for (i, &x) in a.iter().enumerate() {
                if x == 0 {
                    continue;
                }
                let x = i32::from(x);
                for (j, &y) in b.iter().enumerate() {
                    acc[i + j] += x * i32::from(y);
                }
            }
            Self::normalize_wide(&acc[..need])
        } else {
            let mut acc = vec![0i32; need];
            for (i, &x) in a.iter().enumerate() {
                if x == 0 {
                    continue;
                }
                let x = i32::from(x);
                for (j, &y) in b.iter().enumerate() {
                    acc[i + j] += x * i32::from(y);
                }
            }
            Self::normalize_wide(&acc)
        }
    }

    /// 乘以 i64 标量：O(digits) 进位，不走 O(n·m) 卷积。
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
        if k.unsigned_abs() <= 128 {
            // factorial/组合等小标量：中间值 |s| <= 1.5*128+0.5 < 256，
            // 全走查表，不做除法。
            let kk = k as i32;
            let mut out = TritBuilder::with_hint(digits.len() + 8);
            let mut carry = 0i32;
            for &d in digits {
                let s = i32::from(d) * kk + carry;
                let idx = (s + WIDE_LUT_LIMIT) as usize;
                out.push(WIDE_DIGIT_LUT[idx]);
                carry = i32::from(WIDE_CARRY_LUT[idx]);
            }
            while carry != 0 {
                let idx = (carry + WIDE_LUT_LIMIT) as usize;
                out.push(WIDE_DIGIT_LUT[idx]);
                carry = i32::from(WIDE_CARRY_LUT[idx]);
            }
            return out.finish();
        }
        if k.unsigned_abs() <= 1_000_000_000 {
            // 中等标量走 i32，避免 i128 div_euclid；中间值绝对值 < 1.5e9。
            let kk = k as i32;
            let mut out = TritBuilder::with_hint(digits.len() + 8);
            let mut carry = 0i32;
            for &d in digits {
                let s = i32::from(d) * kk + carry;
                let q = (s + 1).div_euclid(3);
                out.push((s - 3 * q) as i8);
                carry = q;
            }
            while carry != 0 {
                let q = (carry + 1).div_euclid(3);
                out.push((carry - 3 * q) as i8);
                carry = q;
            }
            return out.finish();
        }
        let kk = i128::from(k);
        let mut out = TritBuilder::with_hint(digits.len() + 8);
        let mut carry = 0i128;
        for &d in digits {
            let s = i128::from(d) * kk + carry;
            let q = (s + 1).div_euclid(3);
            out.push((s - 3 * q) as i8);
            carry = q;
        }
        while carry != 0 {
            let q = (carry + 1).div_euclid(3);
            out.push((carry - 3 * q) as i8);
            carry = q;
        }
        out.finish()
    }

    fn normalize_wide(acc: &[i32]) -> Self {
        let mut out = TritBuilder::with_hint(acc.len() + 2);
        let mut carry: i32 = 0;
        for &v in acc {
            let (d, c) = wide_step(v + carry);
            out.push(d);
            carry = c;
        }
        while carry != 0 {
            let (d, c) = wide_step(carry);
            out.push(d);
            carry = c;
        }
        out.finish()
    }

    fn cmp_abs(&self, other: &Self) -> Ordering {
        // 不分配地比较绝对值：负数需把每个 digit 取反后再逐位比较，
        // 否则同长度负数会按 -1/0/+1 的原始顺序得出相反结果。
        let a = self.digits();
        let b = other.digits();
        match a.len().cmp(&b.len()) {
            Ordering::Equal => {
                let a_neg = self.is_negative();
                let b_neg = other.is_negative();
                for i in (0..a.len()).rev() {
                    let da = if a_neg { -a[i] } else { a[i] };
                    let db = if b_neg { -b[i] } else { b[i] };
                    let c = da.cmp(&db);
                    if c != Ordering::Equal {
                        return c;
                    }
                }
                Ordering::Equal
            }
            non_eq => non_eq,
        }
    }

    pub fn cmp_signed(&self, other: &Self) -> Ordering {
        let (sa, sb) = (self.sign(), other.sign());
        if sa != sb {
            return sa.cmp(&sb);
        }
        if sa >= 0 {
            self.cmp_abs(other)
        } else {
            other.cmp_abs(self)
        }
    }
}

impl ExactInt for TritInt {
    fn zero() -> Self {
        TritInt::zero()
    }
    fn one() -> Self {
        TritInt::one()
    }
    fn from_i64(n: i64) -> Self {
        TritInt::from_i64(n)
    }
    fn from_i128(n: i128) -> Self {
        TritInt::from_i128(n)
    }
    fn to_i128(&self) -> Option<i128> {
        TritInt::to_i128(self)
    }
    fn to_i64(&self) -> Option<i64> {
        TritInt::to_i64(self)
    }
    fn is_zero(&self) -> bool {
        TritInt::is_zero(self)
    }
    fn is_one(&self) -> bool {
        self.digits() == [1]
    }
    fn is_negative(&self) -> bool {
        TritInt::is_negative(self)
    }
    fn neg(&self) -> Self {
        TritInt::neg(self)
    }
    fn add(&self, other: &Self) -> Self {
        TritInt::add(self, other)
    }
    fn sub(&self, other: &Self) -> Self {
        TritInt::sub(self, other)
    }
    fn mul(&self, other: &Self) -> Self {
        TritInt::mul(self, other)
    }
    fn mul_i64(&self, k: i64) -> Self {
        TritInt::mul_i64(self, k)
    }
    fn cmp_signed(&self, other: &Self) -> Ordering {
        TritInt::cmp_signed(self, other)
    }
    fn to_base_string(&self) -> String {
        self.to_ternary_string()
    }
}

impl fmt::Display for TritInt {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(&self.to_ternary_string())
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn small_values_match_trit_codec() {
        for n in [-13, -5, -1, 0, 1, 2, 3, 4, 5, 13, 1000, i64::MAX, i64::MIN] {
            let t = TritInt::from_i64(n);
            assert_eq!(t.to_i64(), Some(n));
            assert_eq!(t.to_ternary_string(), trit_codec::balanced::encode(n));
        }
    }

    #[test]
    fn arithmetic_is_exact_in_balanced_ternary() {
        let cases = [(-37i64, 12i64), (999, -1001), (0, -44), (123_456, 789_012)];
        for (a, b) in cases {
            let (ta, tb) = (TritInt::from_i64(a), TritInt::from_i64(b));
            assert_eq!(ta.add(&tb).to_i64(), Some(a + b), "{a}+{b}");
            assert_eq!(ta.sub(&tb).to_i64(), Some(a - b), "{a}-{b}");
            assert_eq!(ta.mul(&tb).to_i64(), Some(a * b), "{a}*{b}");
            assert_eq!(ta.mul_i64(b).to_i64(), Some(a * b), "{a}*i64({b})");
        }
    }

    #[test]
    fn signed_order_and_negation() {
        let a = TritInt::from_i64(-9);
        let b = TritInt::from_i64(-2);
        let z = TritInt::zero();
        assert_eq!(a.cmp_signed(&b), Ordering::Less);
        assert_eq!(z.cmp_signed(&b), Ordering::Greater);
        assert_eq!(a.neg().to_i64(), Some(9));
        assert_eq!(z.neg(), z);
    }

    #[test]
    fn signed_order_negative_same_digit_length() {
        // 审计发现的回归：同长度负数不能直接逐位比较（-4 的高位、低位都是 -1）。
        for (a, b) in [
            (-4i64, -2i64),
            (-13, -10),
            (-185_684, -170_196),
            (-100, -99),
        ] {
            assert_eq!(
                TritInt::from_i64(a).cmp_signed(&TritInt::from_i64(b)),
                a.cmp(&b),
                "{a} vs {b}"
            );
        }
    }

    #[test]
    fn mul_i64_matches_general_mul_across_paths() {
        let ks = [
            0i64,
            1,
            -1,
            2,
            -128,
            128,
            129,
            -129,
            1_000_000_000,
            -1_000_000_000,
            1_000_000_001,
            -1_000_000_001,
            i64::MAX,
            i64::MIN,
        ];
        let values = [0i64, 1, -1, 123_456_789, -987_654_321, i64::MAX, i64::MIN];
        for a in values {
            let ta = TritInt::from_i64(a);
            for k in ks {
                let direct = ta.mul_i64(k);
                assert_eq!(direct, ta.mul(&TritInt::from_i64(k)), "{a} * {k}");
                let want = i128::from(a).checked_mul(i128::from(k));
                assert_eq!(direct.to_i128(), want, "{a} * {k}");
            }
        }
    }

    #[test]
    fn inline_and_heap_boundary_roundtrip() {
        // 构造跨过 INLINE 边界的大数，验证 add/sub/mul/mul_i64 与 i128 一致。
        let big = TritInt::from_i128(1i128 << 90);
        assert!(big.to_ternary_string().len() > INLINE);
        let a = big.add(&TritInt::from_i64(12345));
        assert_eq!(a.sub(&TritInt::from_i64(12345)), big);
        let b = TritInt::from_i64(-999_999_999);
        let p = a.mul(&b);
        assert_eq!(p.to_i128(), Some((a.to_i128().unwrap()) * (-999_999_999)));
        assert_eq!(a.mul_i64(-999_999_999), p);
        let k = -2_000_000_000i64;
        let q = a.mul_i64(k);
        assert_eq!(
            q.to_i128(),
            a.to_i128().and_then(|v| v.checked_mul(i128::from(k)))
        );
        assert_eq!(TritInt::one().mul_i64(i64::MIN).to_i64(), Some(i64::MIN));
    }
}
