//! 有符号置换的层构造：把字典序排名得到的置换与取反掩码落到一份新的层上。
use crate::net::Layer;

pub(super) fn signed_permutation_layer(layer: &Layer, perm: &[usize], signs: &[bool]) -> Layer {
    let rows = perm.len();
    let mut candidate = layer.clone();
    let mut order: Vec<usize> = (0..rows).collect();

    for (target, &wanted) in perm.iter().enumerate() {
        let mut position = order
            .iter()
            .position(|&row| row == wanted)
            .expect("permutation 包含每个行号");
        while position > target {
            candidate.swap_rows(position - 1, position);
            order.swap(position - 1, position);
            position -= 1;
        }
    }
    for (row, &negate) in signs.iter().enumerate() {
        if negate {
            candidate.negate_row(row);
        }
    }
    candidate
}
