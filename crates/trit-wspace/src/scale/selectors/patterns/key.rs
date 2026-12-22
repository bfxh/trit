//! 模式去重用的规范化键：只保留 Any / Ranges 的数值区间，不携带 λ。

use crate::scale::UnitPart;

pub(super) fn pattern_key(parts: &[UnitPart]) -> Vec<Vec<(usize, usize)>> {
    parts
        .iter()
        .map(|part| match part {
            UnitPart::Any => Vec::new(),
            UnitPart::Ranges(ranges) => ranges
                .iter()
                .map(|range| (*range.start(), *range.end()))
                .collect(),
        })
        .collect()
}
