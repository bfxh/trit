//! 多进制整数。文本和 Digits 都是高位在前，实例字的字段顺序见 pack_word。
use std::fmt::{self, Write};

/// 数字表示或位宽错误。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Error {
    /// 基数不受支持，或混合进制表为空。
    Radix,
    /// 字符串或序列为空。
    Empty,
    /// 数字符号、位值或相邻关系不合法。
    Digit,
    /// 该数制内含符号，不允许额外负号。
    Sign,
    /// 超过目标类型的表示范围。
    Overflow,
    /// 无法为转换预留缓冲区。
    Allocation,
    /// 字段表不匹配或解包后还有未消费的高位。
    Shape,
}

impl fmt::Display for Error {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(match self {
            Self::Radix => "invalid radix",
            Self::Empty => "empty numeral",
            Self::Digit => "invalid digit or sequence",
            Self::Sign => "unexpected sign",
            Self::Overflow => "numeric overflow",
            Self::Allocation => "cannot reserve conversion buffer",
            Self::Shape => "incompatible field layout or unused high bits",
        })
    }
}
impl std::error::Error for Error {}

/// 高位在前的数字序列。平衡三进制的数字可以为 -1。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Digits {
    /// 独立的负号，负进制与平衡三进制固定为 false。
    pub negative: bool,
    /// 非空，零的标准形式为单个 0（混合进制补齐表宽）。
    pub values: Vec<i64>,
}

/// 整数表示法。普通字符集为 0..9、A..Z，解析也接受小写。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum System<'a> {
    /// 2 到 36。
    Base(u32),
    /// 平衡三进制，符号为 -、0、+。
    Balanced,
    /// 任意小于 -1 的 i32，绝对值大于 36 时用冒号分隔十进制字段。
    Negative(i32),
    /// 例如 `&[24,60,60]`。左侧不足时补零，超长时重复最高位基数。
    Mixed(&'a [u32]),
    /// 低位起权重为 0!、1!、2! 等，最低位必须为零。
    Factoradic,
    /// 权重 1、2、3、5 等，禁止相邻的两个 1。
    Zeckendorf,
    /// 2 到 35，数字为 1 到 k。单独的 0 表示零。
    Bijective(u32),
}

impl System<'_> {
    fn validate(self) -> Result<(), Error> {
        match self {
            Self::Base(2..=36)
            | Self::Negative(..=-2)
            | Self::Bijective(2..=35)
            | Self::Balanced
            | Self::Factoradic
            | Self::Zeckendorf => Ok(()),
            Self::Mixed(b) if !b.is_empty() && b.iter().all(|&r| r >= 2) => Ok(()),
            _ => Err(Error::Radix),
        }
    }

    fn signed_digits(self) -> bool {
        matches!(self, Self::Balanced | Self::Negative(_))
    }

    fn separated(self) -> bool {
        matches!(self, Self::Mixed(_) | Self::Negative(..=-37))
    }

    // 从最低位数起，到下一位时除以的基数。
    fn radix(self, place: usize) -> i128 {
        match self {
            Self::Base(r) | Self::Bijective(r) => r.into(),
            Self::Negative(r) => r.into(),
            Self::Balanced => 3,
            Self::Factoradic => place as i128 + 1,
            Self::Mixed(b) => b[b.len().saturating_sub(place + 1)].into(),
            Self::Zeckendorf => unreachable!("non-positional"),
        }
    }

    /// 精确拆位，包含 i128::MIN。
    pub fn digits(self, mut n: i128) -> Result<Digits, Error> {
        self.validate()?;
        let negative = !self.signed_digits() && n < 0;
        let mut values = Vec::new();
        if self == Self::Zeckendorf {
            let mut left = n.unsigned_abs();
            let weights = fibonacci(left);
            for weight in weights.into_iter().rev() {
                let take = weight <= left;
                values.push(i64::from(take));
                if take {
                    left -= weight;
                }
            }
            return Ok(Digits { negative, values });
        }
        if self.signed_digits() {
            loop {
                let b = self.radix(values.len());
                let mut digit = n.rem_euclid(b);
                n = n.div_euclid(b);
                if self == Self::Balanced && digit == 2 {
                    digit = -1;
                    n += 1;
                }
                values.push(digit as i64);
                if n == 0 {
                    break;
                }
            }
        } else {
            let mut left = n.unsigned_abs();
            let min_places = if let Self::Mixed(b) = self {
                b.len()
            } else {
                1
            };
            while left > 0 || values.len() < min_places {
                let base = self.radix(values.len()) as u128;
                let offset = u128::from(matches!(self, Self::Bijective(_)) && left != 0);
                left -= offset;
                values.push((left % base + offset) as i64);
                left /= base;
            }
        }
        values.reverse();
        Ok(Digits { negative, values })
    }

    /// 校验数字域并求值。符号在每一步参与运算，避免先构造正的 2^127。
    pub fn from_digits(self, digits: &Digits) -> Result<i128, Error> {
        self.validate()?;
        let values = digits.values.as_slice();
        if values.is_empty() {
            return Err(Error::Empty);
        }
        if digits.negative && self.signed_digits() {
            return Err(Error::Sign);
        }
        if self == Self::Zeckendorf {
            return zeckendorf(digits);
        }
        if matches!(self, Self::Bijective(_)) && values == [0] {
            return Ok(0);
        }
        let mut acc = 0;
        for (i, &value) in values.iter().enumerate() {
            let place = values.len() - 1 - i;
            let b = self.radix(place);
            let d = i128::from(value);
            let valid = match self {
                Self::Balanced => (-1..=1).contains(&d),
                Self::Bijective(_) => (1..=b).contains(&d),
                _ => (0..b.abs()).contains(&d),
            };
            if !valid {
                return Err(Error::Digit);
            }
            acc = step(acc, b, if digits.negative { -d } else { d })?;
        }
        Ok(acc)
    }

    /// 转为唯一的标准文本。
    pub fn format(self, n: i128) -> Result<String, Error> {
        let digits = self.digits(n)?;
        let mut text = String::new();
        if digits.negative {
            text.push('-');
        }
        for (i, &d) in digits.values.iter().enumerate() {
            if self.separated() {
                if i > 0 {
                    text.push(':');
                }
                let width = if let Self::Mixed(_) = self {
                    (self.radix(digits.values.len() - 1 - i) - 1).ilog10() as usize + 1
                } else {
                    1
                };
                write!(text, "{d:0width$}").unwrap();
            } else if self == Self::Balanced {
                text.push(['-', '0', '+'][(d + 1) as usize]);
            } else {
                text.push(symbol(d as u32));
            }
        }
        Ok(text)
    }

    /// 解析文本；拒绝多余符号、空字段、越界数字和结果溢出。
    pub fn parse(self, text: &str) -> Result<i128, Error> {
        self.validate()?;
        let negative = !self.signed_digits() && text.starts_with('-');
        let body = &text[usize::from(negative)..];
        if body.is_empty() {
            return Err(Error::Empty);
        }
        let values = if self.separated() {
            body.split(':')
                .map(|field| {
                    if field.is_empty() || !field.bytes().all(|b| b.is_ascii_digit()) {
                        return Err(Error::Digit);
                    }
                    field.parse::<i64>().map_err(|_| Error::Overflow)
                })
                .collect::<Result<_, _>>()?
        } else if self == Self::Balanced {
            body.chars()
                .map(|c| match c {
                    '-' => Ok(-1),
                    '0' => Ok(0),
                    '+' => Ok(1),
                    _ => Err(Error::Digit),
                })
                .collect::<Result<_, _>>()?
        } else {
            body.chars()
                .map(|c| c.to_digit(36).map(i64::from).ok_or(Error::Digit))
                .collect::<Result<_, _>>()?
        };
        self.from_digits(&Digits { negative, values })
    }
}

pub(crate) fn symbol(d: u32) -> char {
    char::from_digit(d, 36).unwrap().to_ascii_uppercase()
}

// 若乘积刚好跨过 i128 边界，末位仍可能把结果拉回来。先从乘数取出一个单位。
fn step(a: i128, base: i128, digit: i128) -> Result<i128, Error> {
    let unit = a.signum();
    (a - unit)
        .checked_mul(base)
        .and_then(|v| v.checked_add(unit * base + digit))
        .ok_or(Error::Overflow)
}

fn fibonacci(limit: u128) -> Vec<u128> {
    let mut weights = vec![1u128];
    let mut next = 2;
    while next <= limit {
        let following = next.checked_add(*weights.last().unwrap());
        weights.push(next);
        let Some(n) = following else { break };
        next = n;
    }
    weights
}

fn zeckendorf(digits: &Digits) -> Result<i128, Error> {
    let values = &digits.values;
    if !values.iter().all(|v| matches!(v, 0 | 1)) || values.windows(2).any(|w| w == [1, 1]) {
        return Err(Error::Digit);
    }
    let weights = fibonacci(1u128 << 127);
    let mut n = 0;
    for (i, &v) in values.iter().rev().enumerate() {
        if v == 1 {
            let w = *weights.get(i).ok_or(Error::Overflow)? as i128;
            n = step(n, 1, if digits.negative { -w } else { w })?;
        }
    }
    Ok(n)
}

/// 低位在前的混合进制字。整张表的容量不得大于 2^32。
pub fn pack_word(fields: &[u32], radices: &[u32]) -> Result<u32, Error> {
    capacity(fields.len(), radices)?;
    let mut word = 0;
    for (&digit, &base) in fields.iter().zip(radices).rev() {
        if digit >= base {
            return Err(Error::Digit);
        }
        word = word * base + digit;
    }
    Ok(word)
}

/// 解包至调用者缓冲区；先校验，失败时不写入。
pub fn unpack_into(mut word: u32, radices: &[u32], fields: &mut [u32]) -> Result<(), Error> {
    if u64::from(word) >= capacity(fields.len(), radices)? {
        return Err(Error::Shape);
    }
    for (dst, &base) in fields.iter_mut().zip(radices) {
        *dst = word % base;
        word /= base;
    }
    Ok(())
}

/// 定长数组版解包。
pub fn unpack_word<const N: usize>(word: u32, radices: [u32; N]) -> Result<[u32; N], Error> {
    let mut fields = [0; N];
    unpack_into(word, &radices, &mut fields)?;
    Ok(fields)
}

fn capacity(len: usize, radices: &[u32]) -> Result<u64, Error> {
    if radices.len() != len {
        return Err(Error::Shape);
    }
    if len == 0 {
        return Err(Error::Empty);
    }
    let mut cap = 1u64;
    for &r in radices {
        if r < 2 {
            return Err(Error::Radix);
        }
        cap *= u64::from(r);
        if cap > 1u64 << 32 {
            return Err(Error::Overflow);
        }
    }
    Ok(cap)
}
