//! 位模式比较与"这一层是否已被 `SetBias` 清空"的判定。

use crate::edit::{Edit, Patch};
use crate::error::{Error, Result};
use crate::net::Layer;

/// 位模式比较：`==` 会让 `-0.0` 与 `0.0` 相等，规范键（`to_bits()`）不认这种相等。
pub(super) fn same_bits(a: &[f32], b: &[f32]) -> bool {
    a.len() == b.len() && a.iter().zip(b).all(|(x, y)| x.to_bits() == y.to_bits())
}

/// 补丁里是否已有这一层的 `SetBias`（它会清空整层幅度）。
pub(super) fn clears(patch: &Patch, layer: usize) -> bool {
    patch
        .edits
        .iter()
        .any(|e| matches!(e, Edit::SetBias { layer: l, .. } if *l == layer))
}

/// 目标层没有幅度：补一条"把现值写回去"的编辑，三值偏置不动、幅度归空。
/// 偏置本来就要改时，`diff` 已经给了 `SetBias`。
pub(super) fn ensure_clear(p: &mut Patch, layer: usize, from: &Layer, to: &Layer) -> Result<()> {
    if (0..from.rows()).any(|row| from.bias_trit(row) != to.bias_trit(row)) {
        return Ok(());
    }
    let keep = to.bias_trit(0).ok_or(Error::EmptyLayer {
        rows: from.rows(),
        cols: from.cols(),
    })?;
    p.push(Edit::SetBias {
        layer,
        row: 0,
        to: keep,
    });
    Ok(())
}
