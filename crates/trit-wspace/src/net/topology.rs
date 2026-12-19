//! 网络拓扑一致性：形状之外还包含每层 residual 跳连标志；算法层入口统一复用。

use super::Net;
use crate::error::{Error, Result};

impl Net {
    /// 形状相同且逐层 residual 跳连标志一致；否则返回 `ArchMismatch` / `Wire`。
    pub(crate) fn check_same_topology(&self, other: &Net, what: &str) -> Result<()> {
        if self.arch() != other.arch() {
            return Err(Error::ArchMismatch);
        }
        if self
            .layers
            .iter()
            .zip(&other.layers)
            .any(|(left, right)| left.is_residual() != right.is_residual())
        {
            return Err(Error::Wire(format!(
                "{what}：两个网络的 residual 跳连不一致"
            )));
        }
        Ok(())
    }
}
