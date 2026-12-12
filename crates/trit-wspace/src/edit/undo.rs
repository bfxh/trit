//! `Journal::undo` 的逆序写回（从 `edit.rs` 拆出，控制单文件行数）。

use crate::net::Net;

use super::{ops::Undo, Journal};

/// 逆序播放撤销记录。
pub(crate) fn run(journal: Journal, net: &mut Net) {
    for undo in journal.entries.into_iter().rev() {
        apply(net, undo);
    }
}

/// 写回一条撤销记录。
fn apply(net: &mut Net, undo: Undo) {
    match undo {
        Undo::Trit {
            layer,
            row,
            col,
            old,
        } => net.layer_mut(layer).set_trit(row, col, old),
        Undo::Bias {
            layer,
            row,
            old,
            old_f32,
        } => {
            let target = net.layer_mut(layer);
            target.set_bias(row, old);
            target.restore_bias_f32(old_f32);
        }
        Undo::Scale { layer, row, old } => net.layer_mut(layer).set_scale(row, old),
        Undo::SwapRows { layer, a, b } => net.layer_mut(layer).swap_rows(a, b),
        Undo::NegateRow { layer, row } => net.layer_mut(layer).negate_row(row),
        Undo::Tile {
            layer,
            row_start,
            rows,
            col_start,
            cols,
            old,
        } => {
            let target = net.layer_mut(layer);
            for row in 0..rows {
                for col in 0..cols {
                    target.set_trit(
                        row_start + row,
                        col_start + col,
                        old[row * cols + col],
                    );
                }
            }
        }
    }
}
