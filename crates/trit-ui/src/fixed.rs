//! 有符号 Q16.16 的文本转换，不借助浮点或大整数。
use crate::number::{Error, System, symbol};

/// 以 1/65536 为单位的有符号定点数。
#[derive(Default, Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord)]
pub struct Q16(pub i32);

const SCALE: u32 = 65536;

impl Q16 {
    /// 输出指定小数位数（最多 4096），就近舍入，中点远离零。
    /// 相对原值的绝对误差不超过 0.5 × base^(-places)。
    pub fn format(self, base: u32, places: usize) -> Result<String, Error> {
        if !(2..=36).contains(&base) {
            return Err(Error::Radix);
        }
        if places > 4096 {
            return Err(Error::Overflow);
        }
        let mut whole = self.0.unsigned_abs() / SCALE;
        let mut rem = self.0.unsigned_abs() % SCALE;
        let mut digits = Vec::new();
        digits
            .try_reserve_exact(places)
            .map_err(|_| Error::Allocation)?;
        for _ in 0..places {
            rem *= base;
            digits.push((rem / SCALE) as u8);
            rem %= SCALE;
        }
        let mut carry = rem * 2 >= SCALE;
        for d in digits.iter_mut().rev() {
            if !carry {
                break;
            }
            *d += 1;
            carry = u32::from(*d) == base;
            if carry {
                *d = 0;
            }
        }
        whole += u32::from(carry);
        let mut text = System::Base(base).format(i128::from(whole))?;
        if self.0 < 0 && (whole != 0 || digits.iter().any(|&d| d != 0)) {
            text.insert(0, '-');
        }
        if places > 0 {
            text.push('.');
            text.extend(digits.into_iter().map(|d| symbol(d.into())));
        }
        Ok(text)
    }

    /// 小数位不限。就近舍入到 1/65536，中点远离零，超出 i32 返回溢出错误。
    pub fn parse(base: u32, text: &str) -> Result<Self, Error> {
        if !(2..=36).contains(&base) {
            return Err(Error::Radix);
        }
        let negative = text.starts_with('-');
        let body = &text[usize::from(negative)..];
        let (whole, frac) = match body.split_once('.') {
            Some((_, "")) => return Err(Error::Empty),
            Some(parts) => parts,
            None => (body, ""),
        };
        if whole.is_empty() {
            return Err(Error::Empty);
        }
        let mut int = 0u32;
        for c in whole.chars() {
            let digit = c.to_digit(base).ok_or(Error::Digit)?;
            int = int
                .checked_mul(base)
                .and_then(|v| v.checked_add(digit))
                .ok_or(Error::Overflow)?;
            if int > 32768 {
                return Err(Error::Overflow);
            }
        }
        // 右向左长乘 2*65536，最终进位等于 floor(frac * 131072)。
        let mut carry = 0;
        for c in frac.chars().rev() {
            let digit = c.to_digit(base).ok_or(Error::Digit)?;
            carry = (digit * (2 * SCALE) + carry) / base;
        }
        let magnitude = i64::from(int * SCALE + carry.div_ceil(2));
        let raw = if negative { -magnitude } else { magnitude };
        i32::try_from(raw).map(Self).map_err(|_| Error::Overflow)
    }
}
