//! `Journal` 的撤销入口：先比对架构与内容，再逆序写回。
//!
//! 放在 `journal/` 下而不是 `journal.rs`，是因为 `journal.rs` 只负责记快照，
//! 这里写的是“撤销之前凭什么敢写”。

use crate::codec;
use crate::error::{Error, Result};
use crate::net::Net;

use super::Journal;
use crate::edit::undo;

impl Journal {
    /// 逆序撤销，恢复到 [`Patch::apply`](crate::edit::Patch::apply) 之前的状态。
    ///
    /// # Panics
    ///
    /// `net` 的架构或内容与 `apply` 时不同时 panic；要拿到错误而不是 panic，用
    /// [`Journal::try_undo`]。
    pub fn undo(self, net: &mut Net) {
        self.try_undo(net)
            .expect("Journal::undo: 网与 apply 时不是同一个状态");
    }

    /// 校验架构与内容后逆序撤销。
    ///
    /// 内容比对用 [`codec::checksum`]，所以“同架构、但 `apply` 之后被别的补丁改过”
    /// 也会被拦下——那种情况下旧值会盖掉别人的编辑。嵌套用法仍然成立：先 `apply` A、
    /// 再 `apply` B，撤 B 之后网回到 A 之后的状态，A 的日志照样能撤。
    ///
    /// # Errors
    ///
    /// * 架构与日志记录的不一致 → [`Error::ArchMismatch`]；
    /// * 架构一致但内容校验和不同 → [`Error::Audit`]，消息带两端的校验和。
    ///
    /// 两种情况下 `net` 都不被改动。
    pub fn try_undo(self, net: &mut Net) -> Result<()> {
        if net.arch() != self.arch {
            return Err(Error::ArchMismatch);
        }
        let now = codec::checksum(net);
        if now != self.after {
            return Err(Error::Audit(format!(
                "undo: 网内容与 apply 时不同（现在 {now:016x}，apply 后 {:016x}）",
                self.after
            )));
        }
        undo::run(self, net);
        Ok(())
    }
}
