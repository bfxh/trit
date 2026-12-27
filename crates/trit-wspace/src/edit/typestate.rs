//! WSP 编辑路径的类型状态：`CheckedPatch`（形状已校验）与 `BoundJournal`（借用绑定撤销）。
use crate::codec;
use crate::error::{Error, Result};
use crate::net::Net;

pub use super::journal::Journal;
use super::{Patch, ops, undo};

/// 类型状态：已按某个网络架构校验过的补丁（校验只依赖形状与补丁本身）。
#[derive(Clone, Debug)]
pub struct CheckedPatch<'a> {
    patch: &'a Patch,
    arch: Vec<usize>,
}

impl<'a> CheckedPatch<'a> {
    /// 校验时绑定的网络架构。
    #[must_use]
    pub fn arch(&self) -> &[usize] {
        &self.arch
    }

    /// 应用到同架构网络；不再逐条重跑 `validate_one`。
    pub fn apply(&self, net: &mut Net) -> Result<Journal> {
        if net.arch() != self.arch {
            return Err(Error::ArchMismatch);
        }
        let mut entries = Vec::with_capacity(self.patch.edits.len());
        for edit in &self.patch.edits {
            entries.push(ops::apply_one(net, edit));
        }
        Ok(Journal::capture(self.arch.clone(), net, entries))
    }

    /// 应用到同架构网络并返回借用绑定的撤销 guard。
    pub fn apply_bound<'b>(&self, net: &'b mut Net) -> Result<BoundJournal<'b>> {
        if net.arch() != self.arch {
            return Err(Error::ArchMismatch);
        }
        let mut entries = Vec::with_capacity(self.patch.edits.len());
        for edit in &self.patch.edits {
            entries.push(ops::apply_one(net, edit));
        }
        let journal = Journal::capture(self.arch.clone(), net, entries);
        Ok(BoundJournal::new(journal, net))
    }
}

impl Patch {
    /// 类型状态迁移：对 `net` 的架构完成一次整体校验，得到可复用的 [`CheckedPatch`]。
    ///
    /// 校验只依赖网络形状与补丁内容，不依赖权重值；同一架构的多个候选网络可复用
    /// 同一张 `CheckedPatch`，应用时不再逐条 `validate_one`，只做一次 O(层数) 的架构比对。
    pub fn checked<'a>(&'a self, net: &Net) -> Result<CheckedPatch<'a>> {
        self.validate(net)?;
        Ok(CheckedPatch {
            patch: self,
            arch: net.arch().to_vec(),
        })
    }

    /// 校验并应用，返回持有 `&mut Net` 的 [`BoundJournal`]：撤销时由借用检查器保证
    /// 网络没有被改过，不再重算校验和。
    pub fn apply_bound<'a>(&self, net: &'a mut Net) -> Result<BoundJournal<'a>> {
        self.checked(net)?.apply_bound(net)
    }
}

/// 类型状态：`Journal` 已绑定到它要撤销的那个网络；`&mut Net` 独占借用期间网络
/// 不可能被别的补丁改动，所以 `undo` 可以跳过运行时架构与校验和复查。
pub struct BoundJournal<'a> {
    journal: Journal,
    net: &'a mut Net,
}

impl<'a> BoundJournal<'a> {
    fn new(journal: Journal, net: &'a mut Net) -> Self {
        Self { journal, net }
    }

    /// 当前网络只读视图（撤销前可检查状态）。
    #[must_use]
    pub fn net(&self) -> &Net {
        self.net
    }

    /// 日志快照（架构 / apply 后校验和）。
    #[must_use]
    pub fn journal(&self) -> &Journal {
        &self.journal
    }

    /// 提交当前状态：丢弃撤销日志并交还网络独占借用。
    #[must_use]
    pub fn into_net(self) -> &'a mut Net {
        self.net
    }

    /// 直接逆序写回；架构/校验和已由构造该 guard 的状态迁移验证过。
    pub fn undo(self) {
        let BoundJournal { journal, net } = self;
        undo::run(journal, net);
    }
}

impl Journal {
    /// 类型状态迁移：校验架构与内容校验和后，把日志绑定到 `&mut Net`。
    ///
    /// 绑定后的 [`BoundJournal`] 在 `undo` 时不再做任何运行时状态复查——独占借用
    /// 已经在编译期保证网络没有在中途被别的补丁改过。
    pub fn bind(self, net: &mut Net) -> Result<BoundJournal<'_>> {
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
        Ok(BoundJournal::new(self, net))
    }
}
