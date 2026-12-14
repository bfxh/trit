//! 幅度（`bias_f32`）的可达性：目标为空可以清空，非空只认原位模式。
//!
//! `Layer::set_bias` 是唯一碰幅度的写点，动作是清空整层；因此从任意幅度出发，
//! 可达集合恰好是"原值"与"空"（`WSPDiffExact.feasible`）。`diff_exact` 按这条判：
//! 目标为空就补一条不改三值的 `SetBias` 把幅度清掉，目标非空且位模式不同才拒绝。

use crate::edit::{Edit, Patch};
use crate::error::{Error, Result};
use crate::net::Layer;

/// 位模式比较：`==` 会让 `-0.0` 与 `0.0` 相等，规范键（`to_bits()`）不认这种相等。
fn same_bits(a: &[f32], b: &[f32]) -> bool {
    a.len() == b.len() && a.iter().zip(b).all(|(x, y)| x.to_bits() == y.to_bits())
}

/// 把一层的幅度差异折进补丁：相同不动、目标为空补一条清空编辑、其余报错。
pub(super) fn reconcile(patch: &mut Patch, layer: usize, from: &Layer, to: &Layer) -> Result<()> {
    if same_bits(from.bias_f32(), to.bias_f32()) {
        return Ok(());
    }
    if !to.bias_f32().is_empty() {
        return Err(Error::Wire(format!(
            "diff_exact: 第 {layer} 层 bias_f32 位模式不同，逐点编辑无法重建 f32 幅度"
        )));
    }
    // 目标层没有幅度：`SetBias` 一律清空整层，所以补一条"把现值写回去"的编辑，
    // 三值偏置不动、幅度归空；偏置本来就要改时，`diff` 已经给了 `SetBias`。
    let bias_changed = (0..from.rows()).any(|row| from.bias_trit(row) != to.bias_trit(row));
    if bias_changed {
        return Ok(());
    }
    let keep = to.bias_trit(0).ok_or(Error::EmptyLayer {
        rows: from.rows(),
        cols: from.cols(),
    })?;
    patch.push(Edit::SetBias {
        layer,
        row: 0,
        to: keep,
    });
    Ok(())
}
