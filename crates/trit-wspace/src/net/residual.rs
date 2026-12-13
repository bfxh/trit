//! 残差跳连的实现侧（语义锚点：`lean/TritFormal/WSPSkip.lean`）。
//!
//! 式子是 `y = sign(act(x) + x)`，与 [`crate::net`] 的「整数累加 + 符号判决」同一条约定：
//! 两个三值相加落在 `-2..=2`，再取符号——`act = 0` 时是恒等，`act` 与 `x` 反向且等幅时弃权。

use crate::error::{Error, Result};
use crate::trit::Trit;

impl super::Layer {
    /// 打开残差跳连。只在 `rows == cols` 时有意义；不满足时 [`super::Net::forward`] 报形状错。
    #[must_use]
    pub fn residual(mut self) -> Self {
        self.resid = true;
        self
    }

    /// 是否带残差跳连。
    #[must_use]
    pub fn is_residual(&self) -> bool {
        self.resid
    }
}

/// 把本层激活与上一层输出逐位相加后取符号。长度不等是形状错（残差要求 `rows == cols`）。
pub(crate) fn skip(next: &mut [Trit], prev: &[Trit]) -> Result<()> {
    if next.len() != prev.len() {
        return Err(Error::Shape {
            what: "residual",
            expected: next.len(),
            got: prev.len(),
        });
    }
    for (slot, &p) in next.iter_mut().zip(prev) {
        *slot = Trit::sign_of(i32::from(slot.to_i8()) + i32::from(p.to_i8()));
    }
    Ok(())
}
