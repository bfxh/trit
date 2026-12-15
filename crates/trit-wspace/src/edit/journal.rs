//! 编辑日志与撤销（从 `edit.rs` 拆出，控制单文件行数）。
//!
//! [`Journal`] 记住 `apply` 时的架构：撤销先比对形状，再逆序写回。没有这一层时，
//! 形状不符会走到 `layer_mut` 的下标 panic，或者更糟——行列对得上但层不同，
//! 于是**静默写到错位置**。

use crate::error::{Error, Result};
use crate::net::Net;

use super::ops::Undo;
use super::undo;

/// 编辑日志；逆序播放即精确撤销。
#[derive(Clone, Debug)]
pub struct Journal {
    pub(super) arch: Vec<usize>,
    pub(super) entries: Vec<Undo>,
}

impl Journal {
    /// 撤销记录对应的网络架构（`apply` 时的快照）。
    #[must_use]
    pub fn arch(&self) -> &[usize] {
        &self.arch
    }

    /// 逆序撤销，恢复到 [`Patch::apply`](crate::edit::Patch::apply) 之前的状态。
    ///
    /// # Panics
    ///
    /// `net` 的架构与 `apply` 时不同时 panic；要拿到错误而不是 panic，用
    /// [`Journal::try_undo`]。
    pub fn undo(self, net: &mut Net) {
        self.try_undo(net)
            .expect("Journal::undo: 网架构与 apply 时不同");
    }

    /// 校验架构后逆序撤销。
    ///
    /// # Errors
    ///
    /// `net.arch()` 与日志记录的不一致时返回 [`Error::ArchMismatch`]，且不改动 `net`。
    pub fn try_undo(self, net: &mut Net) -> Result<()> {
        if net.arch() != self.arch {
            return Err(Error::ArchMismatch);
        }
        undo::run(self, net);
        Ok(())
    }
}
