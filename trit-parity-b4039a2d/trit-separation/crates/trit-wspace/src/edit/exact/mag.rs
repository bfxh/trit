//! 幅度（`bias_f32`）的可达性：目标为空可以清空，非空只认原位模式。
//!
//! `Layer::set_bias` 是唯一碰幅度的写点，动作是清空整层，所以可达集合恰好是"原值"与"空"
//! （`WSPDiffExact.feasible` / `setBias_clears`）。目标幅度与源相同、但补丁里**已经**有同层
//! `SetBias` 时同样不可达：那条编辑会清空幅度，之后没有编辑能重建它。

use crate::edit::Patch;
use crate::error::{Error, Result};
use crate::net::Layer;

mod bits;
use bits::{clears, ensure_clear, same_bits};

/// 把一层的幅度差异折进补丁：相同不动、目标为空补一条清空编辑、其余报错。
pub(super) fn reconcile(patch: &mut Patch, layer: usize, from: &Layer, to: &Layer) -> Result<()> {
    let kept = to.bias_f32();
    if !same_bits(from.bias_f32(), kept) {
        if !kept.is_empty() {
            return Err(Error::Wire(format!(
                "diff_exact: 第 {layer} 层 bias_f32 逐点编辑无法重建"
            )));
        }
        return ensure_clear(patch, layer, from, to);
    }
    if kept.is_empty() || !clears(patch, layer) {
        return Ok(());
    }
    Err(Error::Wire(format!(
        "diff_exact: 第 {layer} 层 SetBias 已清空幅度，目标非空不可达"
    )))
}
