//! 全局赋值编号：`Packing` 的层结构之上的**混合基数**编号。
//!
//! 编号是**层 0 最低位**：第 `k` 层的层内序号占 `∏_{j<k} radix(j)` 位起的一段，
//! 层内再按槽位基数展开。槽位取值用 [`Ternary::index`]（`False = 0`、
//! `Unknown = 1`、`True = 2`），与 [`Level::encode`] / [`Level::decode`] 同一套编码。
//!
//! **为什么不用纯三进制编号**：纯三进制（[`trit_eval::assignment_index`]，它的
//! `Unknown = 2`）在二值槽位上会解出 `Unknown`——那是该位**装不进去**的取值；
//! 域大小也不是 `3^n` 而是 `2^b · 3^(n-b)`。这两条都曾是本模块的实际缺陷：
//! `assignment_count` 硬编码 `3^n`，`to_index` / `from_index` 直接走纯三进制
//! 编号、绕过了 `Level::encode` 的二值保护。
//!
//! 语义锚点：`lean/TritFormal/TritMDDPackRefines.lean`。

use trit_core::value::Ternary;

use super::Packing;

impl Packing {
    /// 全局取值 → **本打包方案的全局编号**。
    ///
    /// 编号是**层 0 最低位**的混合基数：第 `k` 层的层内序号占
    /// `∏_{j<k} radix(j)` 位起的一段，层内再按槽位基数展开。层内序号用
    /// [`Ternary::index`]（`False = 0`、`Unknown = 1`、`True = 2`），与
    /// [`super::Level::encode`] / [`super::Level::decode`] 同一套编码。
    ///
    /// **与 [`trit_eval::assignment_index`] 是两套不同的编码**：后者是纯三进制且
    /// `Unknown = 2`。两者在 `False` / `True` 上同号，在 `Unknown` 上差一——所以
    /// 这两个编号**不能混用**，本方法返回的是**本打包方案自己的**编号。
    ///
    /// 有二值槽位时它才是正确的那个：纯三进制编号在二值位上会解出 `Unknown`，
    /// 那是该位装不进去的取值。二值槽位收到 `Unknown` 时本方法返回 `None`。
    pub fn to_index(&self, values: &[Ternary]) -> Option<u64> {
        if values.len() != self.vars.len() {
            return None;
        }
        let mut index = 0u64;
        let mut stride = 1u64;
        for level_index in 0..self.levels.len() {
            let digit = self.digit_at(level_index, values).ok()?;
            index = index.checked_add(u64::from(digit).checked_mul(stride)?)?;
            stride = stride.checked_mul(u64::from(self.levels[level_index].radix()))?;
        }
        Some(index)
    }

    /// **本打包方案的全局编号** → 全局取值。
    ///
    /// 与 [`to_index`](Self::to_index) 互逆。编号超出本打包的域时多余高位被丢弃。
    ///
    /// 有二值槽位时产出的一定是合法取值：该位只可能是 `False` / `True`，
    /// 不会出现纯三进制解码会给出的 `Unknown`。
    pub fn from_index(&self, index: u64) -> Vec<Ternary> {
        let mut digits = Vec::with_capacity(self.levels.len());
        let mut rest = index;
        for level in &self.levels {
            let radix = u64::from(level.radix());
            digits.push(u32::try_from(rest % radix).unwrap_or(0));
            rest /= radix;
        }
        self.flatten(&digits).unwrap_or_default()
    }

    /// 整个变量域的赋值个数 = 各槽位基数之积（`2^b · 3^(n-b)`）。
    ///
    /// 全三值时就是 `3^n`；有二值槽位时**不是** `3^n`——二值位只有 2 个取值，
    /// 把它算成 3 会让「枚举了 `points` 个点」的证书声称覆盖了域外的赋值。
    /// 溢出 `u64` 时返回 `None`。
    pub fn assignment_count(&self) -> Option<u64> {
        let mut count = 1u64;
        for level in &self.levels {
            count = count.checked_mul(u64::from(level.radix()))?;
        }
        Some(count)
    }
}
