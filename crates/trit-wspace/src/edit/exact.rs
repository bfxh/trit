//! 精确差集：`Patch::diff` 只覆盖三值视图，这里补上"要么到位、要么拒绝"的入口。
//!
//! `Patch::diff` 逐点比 trits / bias / scale，**不看** `bias_f32` 与 `resid`
//! （`Layer` 的另两个字段）。于是存在两个静默缺口：
//!
//! 1. 只差 `bias_f32` 的两个网，`diff` 返回空补丁，施加后达不到目标；
//! 2. 目标层带 `bias_f32`、又需要改 bias 时，补丁里的 `SetBias` 会把整层
//!    `bias_f32` 清空（`net.rs::set_bias`），结果同样到不了目标。
//!
//! Lean 侧 `TritFormal.WSP.DiffExact` 证的是这两条的**必要性**：任何编辑序列都把
//! `bias_f32` 变成"原值"或"空"，所以目标幅度既不是原值也不空时，不存在能到达的补丁。
//! 因此这里拒绝不是偷懒：拒绝等价于"没有逐点补丁"，而不是"我们没去找"。
//!
//! 边界：`resid` 不是可编辑字段，差它一律拒绝；bias 差异遇上非空 `bias_f32` 是**保守**
//! 拒绝（理论上 `SwapRows` / `NegateRow` 偶发能保住幅度，但逐点差集不去搜索这种解）。

use crate::error::{Error, Result};
use crate::net::Net;

use super::Patch;

impl Patch {
    /// 精确差集：施加后逐字段等于 `to`，做不到就报错（不返回"半对"的补丁）。
    ///
    /// 与 [`Patch::diff`] 的差别只在两处门：
    /// - `bias_f32` 不同的层直接拒绝（没有编辑能写 f32 幅度，只有 `SetBias` 会清空它）；
    /// - `resid` 不同的层直接拒绝（跳连开关不是编辑字段）。
    ///
    /// 两边 `bias_f32` 都为空时，`SetBias` 清空的也是空，不构成障碍。
    pub fn diff_exact(from: &Net, to: &Net) -> Result<Self> {
        let patch = Self::diff(from, to)?;
        for (index, (a, b)) in from.layers().iter().zip(to.layers()).enumerate() {
            if a.is_residual() != b.is_residual() {
                return Err(Error::Wire(format!(
                    "diff_exact: 第 {index} 层 resid 不同，逐点编辑不表达跳连开关"
                )));
            }
            if a.bias_f32() != b.bias_f32() {
                return Err(Error::Wire(format!(
                    "diff_exact: 第 {index} 层 bias_f32 不同，逐点编辑无法重建 f32 幅度"
                )));
            }
            // 幅度非空又必须改 bias：`SetBias` 会清空整层幅度，写回后与目标不等。
            let bias_changed = (0..a.rows()).any(|row| a.bias_trit(row) != b.bias_trit(row));
            if bias_changed && !b.bias_f32().is_empty() {
                return Err(Error::Wire(format!(
                    "diff_exact: 第 {index} 层要改 bias 但带 bias_f32，SetBias 会清空幅度"
                )));
            }
        }
        Ok(patch)
    }
}
