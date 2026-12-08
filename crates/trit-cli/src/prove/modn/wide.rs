//! 256 位无符号整数，外加沿着表达式树算系数界的 `l1`。
//!
//! 界的上界 `2·3^n` 在 84 次就超出 `u128`（`3^81` 已经顶不住），而三个 `2^61` 素数
//! 的乘积约 `2^183`——两个量都要在 128 位之外比较。这里不做除法，只要加、乘、乘方
//! 和比较；表示不了的乘积一律返回 `None`，界就诚实地证不了什么。

use crate::prove::PExpr;

mod order;

/// 小端序四段：`0` 是最低位。溢出当 `None`，当上界用时只会更保守。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub(crate) struct Wide([u64; 4]);

impl Wide {
    pub(crate) const ONE: Wide = Wide([1, 0, 0, 0]);

    pub(crate) fn from_u128(value: u128) -> Wide {
        Wide([value as u64, (value >> 64) as u64, 0, 0])
    }

    pub(crate) fn checked_add(self, other: Wide) -> Option<Wide> {
        let mut out = [0u64; 4];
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
        // 任意一对 limbs 的乘积落在第 4 段之外，结果就超过 256 位。这一关必须先过：
        // 只靠下文的进位判断会漏掉「高位 limbs 相乘」——那一项根本不进 `out`。
        for (i, &left) in self.0.iter().enumerate() {
            for (j, &right) in other.0.iter().enumerate() {
                if i + j >= 4 && left != 0 && right != 0 {
                    return None;
                }
            }
        }
        let mut out = [0u64; 4];
        for (i, &left) in self.0.iter().enumerate() {
            let mut carry = 0u128;
            for (j, &right) in other.0.iter().take(4 - i).enumerate() {
                let sum = u128::from(out[i + j]) + u128::from(left) * u128::from(right) + carry;
                out[i + j] = sum as u64;
                carry = sum >> 64;
            }
            // 这一段乘完还留着进位，说明结果已经越过 256 位。
            if carry != 0 {
                return None;
            }
        }
        Some(Wide(out))
    }

    /// 乘一个 `u64`：多模数累乘乘积时只走这一条，不用做整段乘法。
    pub(crate) fn checked_mul_u64(self, factor: u64) -> Option<Wide> {
        let mut out = [0u64; 4];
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
        if self.0[2] != 0 || self.0[3] != 0 {
            return None;
        }
        Some(u128::from(self.0[1]) << 64 | u128::from(self.0[0]))
    }

    fn bits(self) -> u32 {
        for (index, &limb) in self.0.iter().enumerate().rev() {
            if limb != 0 {
                return index as u32 * 64 + (64 - limb.leading_zeros());
            }
        }
        0
    }

    /// 只用于显示的浮点近似：比较永远在整段上做，这里错了也只是数字不好看。
    /// 必须从**最高**非零段读起——低位段先撞上就把 `1e55` 说成 `1e19`。
    fn approx(self) -> f64 {
        for (index, &limb) in self.0.iter().enumerate().rev() {
            if limb != 0 {
                return limb as f64 * 2f64.powi(64 * (index as i32));
            }
        }
        0.0
    }
}

/// 系数 1-范数的上界：`Add` 相加、`Mul` 相乘、`Pow` 乘方，`Div` 按乘算（宁可估松，
/// 只丢升级机会，不会放过错）。256 位也装不下就返回 `None`，那表示「太大，证不了」。
pub(super) fn l1(expr: &PExpr) -> Option<Wide> {
    match expr {
        PExpr::Const(value) => Some(Wide::from_u128(u128::from(value.unsigned_abs()))),
        PExpr::Var(_) => Some(Wide::ONE),
        PExpr::Add(a, b) | PExpr::Sub(a, b) => l1(a)?.checked_add(l1(b)?),
        PExpr::Mul(a, b) => l1(a)?.checked_mul(l1(b)?),
        PExpr::Neg(inner) => l1(inner),
        PExpr::Pow(base, exp) => l1(base)?.checked_pow(*exp),
        PExpr::Div(a, b) => l1(a)?.checked_mul(l1(b)?),
    }
}

#[cfg(test)]
#[path = "wide_tests.rs"]
mod tests;

#[cfg(test)]
#[path = "wide_l1_tests.rs"]
mod l1_tests;
