//! 精确差集：`Patch::diff` 只覆盖三值视图，这里补上"要么到位、要么拒绝"的入口。
//!
//! `Patch::diff` 逐点比 trits / bias / scale，**不看** `bias_f32` 与 `resid`：只差幅度的两个网
//! `diff` 出空补丁；目标层带幅度又需改 bias 时 `SetBias` 会清空它，同样到不了目标。
//!
//! Lean 侧 `TritFormal.WSP.F32Bits` 与 `WSP.DiffExact` 证的是必要性：任何编辑都把 `bias_f32`
//! 变成"原值"或"空"，所以目标幅度既不是原值也不空时不存在能到达的补丁。
//!
//! 幅度按**位模式**比：`-0.0` 与 `0.0` 数值相等，规范键（`canonical.rs` 存 `to_bits()`）却是两个键。
//! `resid` 不是可编辑字段，差它一律拒绝；bias 差异遇上非空幅度是**保守**拒绝（`SwapRows` /
//! `NegateRow` 偶发能保住幅度，但逐点差集不去搜索这种解）。

use crate::error::{Error, Result};
use crate::net::Net;

use super::Patch;

impl Patch {
    /// 精确差集：施加后逐字段等于 `to`，做不到就报错（不返回"半对"的补丁）。
    /// 两道门：`bias_f32` 位模式不同直接拒绝（只有 `SetBias` 会清空幅度，没有编辑写它）；
    /// `resid` 不同也拒绝（跳连开关不是编辑字段）。两边都空时 `SetBias` 清空的仍是空。
    pub fn diff_exact(from: &Net, to: &Net) -> Result<Self> {
        let patch = Self::diff(from, to)?;
        for (index, (a, b)) in from.layers().iter().zip(to.layers()).enumerate() {
            if a.is_residual() != b.is_residual() {
                return Err(Error::Wire(format!(
                    "diff_exact: 第 {index} 层 resid 不同，逐点编辑不表达跳连开关"
                )));
            }
            if !same_bits(a.bias_f32(), b.bias_f32()) {
                return Err(Error::Wire(format!(
                    "diff_exact: 第 {index} 层 bias_f32 位模式不同，逐点编辑无法重建 f32 幅度"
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

/// 位模式比较：`==` 会让 `-0.0` 与 `0.0` 相等，规范键不认这种相等。
fn same_bits(a: &[f32], b: &[f32]) -> bool {
    a.len() == b.len() && a.iter().zip(b).all(|(x, y)| x.to_bits() == y.to_bits())
}
