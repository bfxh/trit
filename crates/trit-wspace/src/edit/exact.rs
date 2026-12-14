//! 精确差集：`Patch::diff` 只覆盖三值视图，这里补上"要么到位、要么拒绝"的入口。
//!
//! `Patch::diff` 逐点比 trits / bias / scale，**不看** `bias_f32` 与 `resid`：只差幅度的两个网
//! `diff` 出空补丁；目标层带幅度又需改 bias 时 `SetBias` 会清空它，同样到不了目标。
//!
//! Lean 侧 `TritFormal.WSP.DiffExact` 给出可达判据：幅度要么保持原值、要么被清空，且"清空"
//! 确实可达（一条不改三值的 `SetBias`），所以这里做到"可达 ⇔ 出补丁"。
//!
//! 幅度按**位模式**比：`-0.0` 与 `0.0` 数值相等，规范键（`canonical.rs` 存 `to_bits()`）却是两个键。
//! `resid` 不是可编辑字段，差它一律拒绝。

use crate::error::{Error, Result};
use crate::net::Net;

use super::Patch;

mod mag;

impl Patch {
    /// 精确差集：施加后逐字段等于 `to`，做不到就报错（不返回"半对"的补丁）。
    /// 幅度门在 `mag::reconcile`：位模式相同且补丁里没有同层 `SetBias` 才不动、目标为空补一条
    /// 清空编辑、其余拒绝。`resid` 不同也拒绝（跳连开关不是编辑字段）。
    pub fn diff_exact(from: &Net, to: &Net) -> Result<Self> {
        let mut patch = Self::diff(from, to)?;
        for (index, (a, b)) in from.layers().iter().zip(to.layers()).enumerate() {
            if a.is_residual() != b.is_residual() {
                return Err(Error::Wire(format!(
                    "diff_exact: 第 {index} 层 resid 不同，逐点编辑不表达跳连开关"
                )));
            }
            mag::reconcile(&mut patch, index, a, b)?;
        }
        Ok(patch)
    }
}
