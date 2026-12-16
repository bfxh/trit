//! 编辑日志（从 `edit.rs` 拆出，控制单文件行数）。
//!
//! [`Journal`] 记住 `apply` 时的架构与内容校验和；比对与逆序写回在
//! [`checked`] 里。没有这两道守卫时，形状不符会走到 `layer_mut` 的下标 panic，
//! 内容被改过则撤销会把旧值静默盖回去。

mod checked;

use super::ops::Undo;

/// 编辑日志；逆序播放即精确撤销。
#[derive(Clone, Debug)]
pub struct Journal {
    pub(super) arch: Vec<usize>,
    /// `apply` 之后的 [`checksum`](crate::codec::checksum)。
    pub(super) after: u64,
    pub(super) entries: Vec<Undo>,
}

impl Journal {
    /// 记下 `apply` 前后的快照：架构在应用前取，内容校验和在应用后取。
    pub(super) fn capture(arch: Vec<usize>, net: &crate::net::Net, entries: Vec<Undo>) -> Self {
        Self {
            arch,
            after: crate::codec::checksum(net),
            entries,
        }
    }

    /// 撤销记录对应的网络架构（`apply` 时的快照）。
    #[must_use]
    pub fn arch(&self) -> &[usize] {
        &self.arch
    }

    /// 撤销记录对应的内容校验和（`apply` 之后的快照）。
    #[must_use]
    pub fn after(&self) -> u64 {
        self.after
    }
}
