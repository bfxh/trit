//! 隐藏层秩 1 外积门控步骤。

use crate::error::{Error, Result};
use crate::net::Net;
use crate::trit::Trit;

mod guard;

/// 低秩（秩 1）外积门控：把第 `layer` 层中 `rows × cols` 外积区域的权重全部写成
/// `to`。修改位置集合是行集合与列集合的笛卡尔积（秩 1 的二值 mask）。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct LowRankGate {
    /// 层号。
    pub layer: usize,
    /// 被门控的行集合（非空；重复项按幂等集合语义处理）。
    pub rows: Vec<usize>,
    /// 被门控的列集合（非空；重复项按幂等集合语义处理）。
    pub cols: Vec<usize>,
    /// 目标三值。
    pub to: Trit,
}

impl LowRankGate {
    pub(crate) fn apply(&self, net: &mut Net) -> Result<()> {
        let layer = net.layer(self.layer).ok_or(Error::OutOfBounds {
            layer: self.layer,
            row: 0,
            col: 0,
        })?;
        if self.rows.is_empty() || self.cols.is_empty() {
            return Err(Error::EmptyLayer {
                rows: self.rows.len(),
                cols: self.cols.len(),
            });
        }
        let rows = guard::unique(&self.rows, layer.rows(), self.layer, true)?;
        let cols = guard::unique(&self.cols, layer.cols(), self.layer, false)?;
        guard::check_writes(rows.len(), cols.len())?;
        // 所有校验已在改动前完成；按去重后的坐标直接写入，重复索引不再放大 Edit 向量与写入量。
        let layer = net.layer_mut(self.layer);
        for &row in &rows {
            for &col in &cols {
                layer.set_trit(row, col, self.to);
            }
        }
        Ok(())
    }
}
