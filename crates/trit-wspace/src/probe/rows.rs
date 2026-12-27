//! 行坐标枚举：全量与固定步长抽样都不预先物化整张 `(layer, row)` 表。
//!
//! 均匀抽样按层前缀偏移直接跳到 `0, stride, 2·stride, ...`，
//! 线性扫描只在层边界发生，内存与 `probed_rows` 同阶。

use crate::net::Net;

pub(super) fn count(net: &Net) -> usize {
    net.layers()
        .iter()
        .fold(0usize, |sum, layer| sum.saturating_add(layer.rows()))
}

pub(super) fn all(net: &Net) -> Vec<(usize, usize)> {
    let mut out = Vec::new();
    for (layer, weights) in net.layers().iter().enumerate() {
        for row in 0..weights.rows() {
            out.push((layer, row));
        }
    }
    out
}

pub(super) fn uniform(net: &Net, rows: usize, stride: usize) -> Vec<(usize, usize)> {
    let mut out = Vec::new();
    let mut base = 0usize;
    let mut next = 0usize;
    for (layer, weights) in net.layers().iter().enumerate() {
        let end = base.saturating_add(weights.rows());
        while next < rows && next < end {
            out.push((layer, next - base));
            next = next.saturating_add(stride);
        }
        base = end;
        if next >= rows {
            break;
        }
    }
    out
}
