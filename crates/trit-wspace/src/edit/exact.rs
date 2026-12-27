//! 精确差集：`Patch::diff` 只覆盖三值视图，这里补上"要么到位、要么拒绝"的入口。
//! 行级 gauge 先对齐（`rows`），残余走 `Patch::diff`，幅度门 `mag::reconcile` 收尾。

use crate::edit::Patch;
use crate::error::{Error, Result};
use crate::net::Net;
mod mag;
mod rows;
impl Patch {
    /// 施加后逐字段等于 `to`，做不到就报错（不返回"半对"的补丁）。
    pub fn diff_exact(from: &Net, to: &Net) -> Result<Self> {
        if from.arch() != to.arch() {
            return Err(Error::ArchMismatch);
        }
        super::guard::check_exact(from)?;
        let mut work = from.clone();
        let mut patch = Self::new(Vec::new());
        for (index, (a, b)) in from.layers().iter().zip(to.layers()).enumerate() {
            if a.is_residual() != b.is_residual() {
                return Err(Error::Wire(format!(
                    "diff_exact: 第 {index} 层 resid 不同，逐点编辑不表达跳连开关"
                )));
            }
            rows::align(&mut patch, &mut work, index, a, b);
        }
        for edit in Self::diff(&work, to)?.edits() {
            patch.push(edit.clone());
        }
        for (index, (a, b)) in work.layers().iter().zip(to.layers()).enumerate() {
            mag::reconcile(&mut patch, index, a, b)?;
        }
        Ok(patch)
    }
}
