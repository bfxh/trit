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

mod gate;

pub use gate::LowRankGate;
