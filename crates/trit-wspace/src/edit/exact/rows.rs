//! 行级 gauge 搜索：`from` 的行表能否靠换位 / 整行取反对齐到 `to`。
//!
//! 一行要整体对上（三值权重、偏置、scale 位模式、幅度位模式），取反时四处一起翻
//! （scale 不动）；全表匹配成功才返回编辑序列，否则整体放弃交给 `reconcile` 拒绝。
//! Lean 依据 `TritFormal.WSP.DiffExactRowLayer`：行级编辑不清空幅度、不改写别层。

use crate::edit::{Edit, Patch, ops};
use crate::net::{Layer, Net};

use crate::trit::Trit;

/// 能对齐就整层发成行级编辑并作用到 `work` 上；对不齐就什么都不做。
pub(super) fn align(patch: &mut Patch, work: &mut Net, layer: usize, from: &Layer, to: &Layer) {
    if let Some(edits) = gauge_ops(from, to, layer) {
        for edit in edits {
            let _ = ops::apply_one(work, &edit);
            patch.push(edit);
        }
    }
}

/// 第 `row` 行（取反与否由 `flipped` 决定）是否逐位等于目标第 `target` 行。
fn row_matches(from: &Layer, row: usize, flipped: bool, to: &Layer, target: usize) -> bool {
    let sign = |t: Trit| if flipped { t.neg() } else { t };
    let (Some(a), Some(b)) = (from.row(row), to.row(target)) else {
        return false;
    };
    if a.len() != b.len() || a.iter().zip(b).any(|(x, y)| sign(*x) != *y) {
        return false;
    }
    let bias = |t: Trit| if flipped { t.neg() } else { t };
    if bias(from.bias_trit(row).unwrap_or(Trit::Zero)) != to.bias_trit(target).unwrap_or(Trit::Zero)
    {
        return false;
    }
    if from.scale(row).map(f32::to_bits) != to.scale(target).map(f32::to_bits) {
        return false;
    }
    signed_mag(
        from.bias_f32().get(row).copied(),
        to.bias_f32().get(target).copied(),
        flipped,
    )
}

/// 幅度的位模式比较：取反就是把符号翻过来（`0.0` / `-0.0` 因此可区分）。
fn signed_mag(a: Option<f32>, b: Option<f32>, flipped: bool) -> bool {
    match (a, b) {
        (Some(a), Some(b)) => (if flipped { -a } else { a }).to_bits() == b.to_bits(),
        (None, None) => true,
        _ => false,
    }
}

/// 把 `from` 的行表对齐到 `to`：逐位置挑一行（可直接对上或取反后对上），需要时先取反、
/// 再换到当前位置。任何位置找不到可用的行就返回 `None`。
pub(crate) fn gauge_ops(from: &Layer, to: &Layer, layer: usize) -> Option<Vec<Edit>> {
    let rows = from.rows();
    if to.rows() != rows || to.cols() != from.cols() {
        return None;
    }
    let mut order: Vec<usize> = (0..rows).collect();
    let mut flipped = vec![false; rows];
    let mut ops = Vec::new();
    for target in 0..rows {
        let mut hit = None;
        for (slot, &row) in order.iter().enumerate().skip(target) {
            if row_matches(from, row, flipped[row], to, target) {
                hit = Some((slot, false));
                break;
            }
            if row_matches(from, row, !flipped[row], to, target) {
                hit = Some((slot, true));
                break;
            }
        }
        let (slot, need_flip) = hit?;
        let row = order[slot];
        if need_flip {
            ops.push(Edit::NegateRow { layer, row: slot });
            flipped[row] = !flipped[row];
        }
        if slot != target {
            ops.push(Edit::SwapRows {
                layer,
                a: target,
                b: slot,
            });
            order.swap(target, slot);
        }
    }
    Some(ops)
}
