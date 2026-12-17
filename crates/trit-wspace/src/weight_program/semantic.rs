//! 语义编辑步骤：输出层 readout 单权重编辑与隐藏层秩 1 外积门控。

use crate::edit::{Edit, Patch};
use crate::error::{Error, Result};
use crate::net::Net;
use crate::trit::Trit;

/// 输出层 readout 的单权重编辑：把输出层第 `class` 行第 `feature` 列的三值连接
/// 改成 `to`。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ReadoutEdit {
    /// 输出类别（输出层行号）。
    pub class: usize,
    /// 输出层输入特征（输出层列号）。
    pub feature: usize,
    /// 目标三值。
    pub to: Trit,
}

impl ReadoutEdit {
    pub(super) fn apply(&self, net: &mut Net) -> Result<()> {
        let layer = net.layers().len().checked_sub(1).ok_or(Error::EmptySizes)?;
        let output = net.layer(layer).ok_or(Error::EmptySizes)?;
        if self.class >= output.rows() || self.feature >= output.cols() {
            return Err(Error::OutOfBounds {
                layer,
                row: self.class,
                col: self.feature,
            });
        }
        Patch::new(vec![Edit::SetTrit {
            layer,
            row: self.class,
            col: self.feature,
            to: self.to,
        }])
        .apply(net)
        .map(|_| ())
    }
}

/// 低秩（秩 1）外积门控：把第 `layer` 层中 `rows × cols` 外积区域的权重全部写成
/// `to`。修改位置集合是行集合与列集合的笛卡尔积（秩 1 的二值 mask）。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct LowRankGate {
    /// 层号。
    pub layer: usize,
    /// 被门控的行集合（非空，元素不重复）。
    pub rows: Vec<usize>,
    /// 被门控的列集合（非空，元素不重复）。
    pub cols: Vec<usize>,
    /// 目标三值。
    pub to: Trit,
}

impl LowRankGate {
    pub(super) fn apply(&self, net: &mut Net) -> Result<()> {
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
        for &row in &self.rows {
            if row >= layer.rows() {
                return Err(Error::OutOfBounds {
                    layer: self.layer,
                    row,
                    col: 0,
                });
            }
        }
        for &col in &self.cols {
            if col >= layer.cols() {
                return Err(Error::OutOfBounds {
                    layer: self.layer,
                    row: 0,
                    col,
                });
            }
        }
        let mut edits = Vec::with_capacity(self.rows.len().saturating_mul(self.cols.len()));
        for &row in &self.rows {
            for &col in &self.cols {
                edits.push(Edit::SetTrit {
                    layer: self.layer,
                    row,
                    col,
                    to: self.to,
                });
            }
        }
        Patch::new(edits).apply(net).map(|_| ())
    }
}
