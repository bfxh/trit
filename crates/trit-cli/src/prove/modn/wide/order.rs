//! `Wide` 的比较和显示。比较是精确的（从高段往下逐段比），显示只报两位有效数字——
//! 读者要判断的是「界」和「乘积」谁大，不是确切值。

use std::cmp::Ordering;
use std::fmt;

use super::Wide;

impl Ord for Wide {
    fn cmp(&self, other: &Self) -> Ordering {
        for (left, right) in self.0.iter().zip(other.0.iter()).rev() {
            match left.cmp(right) {
                Ordering::Equal => continue,
                other => return other,
            }
        }
        Ordering::Equal
    }
}

impl PartialOrd for Wide {
    fn partial_cmp(&self, other: &Self) -> Option<Ordering> {
        Some(self.cmp(other))
    }
}

impl fmt::Display for Wide {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        if self.bits() == 0 {
            return write!(f, "0");
        }
        if let Some(small) = self.to_u128() {
            return write!(f, "{small}");
        }
        // 超过 128 位只报两位有效数字：它是个上界，堆满有效数字没有意义，
        // 但两位要够把「界」和「乘积」分开——这正是读者要判断的事。
        let log10 = self.approx().log10();
        let exponent = log10.floor();
        let mantissa = 10f64.powf(log10 - exponent);
        write!(f, "约 {mantissa:.1}e{exponent:.0}")
    }
}
