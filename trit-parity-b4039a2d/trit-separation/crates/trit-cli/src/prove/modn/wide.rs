//! 576 位无符号整数，外加沿着表达式树算系数界的 `l1`。
//!
//! 界 `2·3^n` 在 84 次就超出 `u128`，九个 `2^61` 量级模数的乘积是 550 位——两者都要在 128
//! 位之外比较。不做除法，只要加、乘、乘方和比较；表示不了的乘积返回 `None`，界就诚实证不了。

mod order;

/// 段数：9 段 = 576 位，装得下九模乘积（550 位）与 `2·3^345`（548 位）。
const LIMBS: usize = 9;

/// 小端序九段：`0` 是最低位。溢出当 `None`，当上界用时只会更保守。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) struct Wide([u64; LIMBS]);

impl Wide {
    pub(crate) const ONE: Wide = Wide([1, 0, 0, 0, 0, 0, 0, 0, 0]);

    pub(crate) fn from_u128(value: u128) -> Wide {
        let mut limbs = [0u64; LIMBS];
        limbs[..2].copy_from_slice(&[value as u64, (value >> 64) as u64]);
        Wide(limbs)
    }

    pub(crate) fn checked_add(self, other: Wide) -> Option<Wide> {
        let mut out = [0u64; LIMBS];
        let mut carry = 0u64;
        for (index, slot) in out.iter_mut().enumerate() {
            let (half, first) = self.0[index].overflowing_add(other.0[index]);
            let (sum, second) = half.overflowing_add(carry);
            *slot = sum;
            carry = u64::from(first) + u64::from(second);
        }
        (carry == 0).then_some(Wide(out))
    }

    pub(crate) fn checked_mul(self, other: Wide) -> Option<Wide> {
        // 任意一对 limbs 的乘积落在第 `LIMBS` 段之外，结果就超过 576 位。这一关必须先过：
        // 只靠下文的进位判断会漏掉「高位 limbs 相乘」——那一项根本不进 `out`。
        for (i, &left) in self.0.iter().enumerate() {
            for (j, &right) in other.0.iter().enumerate() {
                if i + j >= LIMBS && left != 0 && right != 0 {
                    return None;
                }
            }
        }
        let mut out = [0u64; LIMBS];
        for (i, &left) in self.0.iter().enumerate() {
            let mut carry = 0u128;
            for (j, &right) in other.0.iter().take(LIMBS - i).enumerate() {
                let sum = u128::from(out[i + j]) + u128::from(left) * u128::from(right) + carry;
                out[i + j] = sum as u64;
                carry = sum >> 64;
            }
            // 这一段乘完还留着进位，说明结果已经越过 576 位。
            if carry != 0 {
                return None;
            }
        }
        Some(Wide(out))
    }

    /// 乘一个 `u64`：多模数累乘乘积时只走这一条，不用做整段乘法。
    pub(crate) fn checked_mul_u64(self, factor: u64) -> Option<Wide> {
        let mut out = [0u64; LIMBS];
        let mut carry = 0u128;
        for (index, slot) in out.iter_mut().enumerate() {
            let product = u128::from(self.0[index]) * u128::from(factor) + carry;
            *slot = product as u64;
            carry = product >> 64;
        }
        (carry == 0).then_some(Wide(out))
    }

    pub(crate) fn checked_pow(self, exponent: u32) -> Option<Wide> {
        let mut base = self;
        let mut rest = exponent;
        let mut total = Wide::ONE;
        while rest > 0 {
            if rest & 1 == 1 {
                total = total.checked_mul(base)?;
            }
            rest >>= 1;
            if rest > 0 {
                base = base.checked_mul(base)?;
            }
        }
        Some(total)
    }

    pub(crate) fn to_u128(self) -> Option<u128> {
        if self.0[2..].iter().any(|&limb| limb != 0) {
            return None;
        }
        Some(u128::from(self.0[1]) << 64 | u128::from(self.0[0]))
    }

    /// 最高的非零段：`(位数, 浮点近似)`。两者都从最高段读——低位段先撞上就会把
    /// `1e55` 说成 `1e19`，而比较永远是整段做的，这里错了只是显示不好看。
    fn top(self) -> Option<(u32, f64)> {
        let index = (0..LIMBS).rev().find(|&axis| self.0[axis] != 0)?;
        let limb = self.0[index];
        let bits = index as u32 * 64 + (64 - limb.leading_zeros());
        let scale = 2f64.powi(64 * index as i32);
        Some((bits, limb as f64 * scale))
    }

    fn bits(self) -> u32 {
        self.top().map_or(0, |(bits, _)| bits)
    }

    fn approx(self) -> f64 {
        self.top().map_or(0.0, |(_, approx)| approx)
    }
}

mod l1;

pub(super) use l1::l1;

#[cfg(test)]
#[path = "wide_tests.rs"]
mod tests;

#[cfg(test)]
#[path = "wide_l1_tests.rs"]
mod wide_l1_tests;
