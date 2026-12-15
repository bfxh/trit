//! 残差层守卫：结构 gauge 规则只能在无跳连的相邻两层上发行。
//!
//! 跳连层的输出是 `sign(act(x) + x)`；`NegateRow` / `SwapAdjacent` 只改 `act`
//! 不动跳连通道 `x`，前向不再保持不变（Lean 侧对应
//! `TritFormal.WSP.SkipConn.skip_negate_row_breaks`，Rust 侧 2×2 反例在
//! `tests/resid_gauge.rs`）。`SetScale` 不碰三值前向，不走这里。

use crate::error::{Error, Result};
use crate::net::{Layer, Net};

/// 取第 `index` 层，要求它和第 `index - 1` 层都是普通层。
pub(super) fn plain_layer(net: &Net, index: usize) -> Result<&Layer> {
    let next = net.layer(index).ok_or(Error::OutOfBounds {
        layer: index,
        row: 0,
        col: 0,
    })?;
    if next.is_residual() || net.layer(index - 1).is_some_and(Layer::is_residual) {
        return Err(Error::Wire(format!(
            "结构 gauge 规则不支持残差层（第 {} 层）",
            index - 1
        )));
    }
    Ok(next)
}
