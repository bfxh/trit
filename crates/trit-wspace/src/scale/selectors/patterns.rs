//! 模式选择器解析：数量上限、规范化键哈希去重与段解析。
use serde_json::{Map, Value};
use std::collections::HashSet;

use crate::scale::{UnitPart, UnitPattern};

pub(crate) const MAX_UNIT_PATTERNS: usize = 4096;
/// 单个 `task_scale` 选择器所有模式的范围段总数上限：挡住用大量 `|` 段放大解析内存。
pub(crate) const MAX_PATTERN_RANGES: usize = 65_536;
mod key;
use key::pattern_key;

pub(crate) fn parse_unit_patterns(
    object: &Map<String, Value>,
    arity: usize,
) -> Result<Vec<UnitPattern>, String> {
    if object.len() > MAX_UNIT_PATTERNS {
        return Err(format!(
            "模式数 {} 超过上限 {MAX_UNIT_PATTERNS}",
            object.len()
        ));
    }
    let mut patterns = Vec::with_capacity(object.len());
    let mut seen = HashSet::with_capacity(object.len());
    let mut total_ranges = 0usize;
    for (key, value) in object {
        let label = super::label::text(key);
        let Some(parts) = super::label::segments(key, arity) else {
            return Err(format!("键 {label} 需要 {arity} 段"));
        };
        let mut parsed = Vec::with_capacity(arity);
        for part in parts {
            parsed.push(
                parse_pattern_part(part, &mut total_ranges)
                    .map_err(|error| format!("键 {label}: {error}"))?,
            );
        }
        let lambda = super::lambda::parse(&label, value)?;
        if !seen.insert(pattern_key(&parsed)) {
            return Err(format!("键 {label} 与已有模式重复"));
        }
        patterns.push(UnitPattern {
            parts: parsed,
            lambda,
        });
    }
    Ok(patterns)
}

fn parse_pattern_part(part: &str, total_ranges: &mut usize) -> Result<UnitPart, String> {
    if part == "*" {
        return Ok(UnitPart::Any);
    }
    let part_label = super::label::text(part);
    let mut ranges = Vec::new();
    for piece in part.split('|') {
        if *total_ranges >= MAX_PATTERN_RANGES {
            return Err(format!("模式范围段总数超过上限 {MAX_PATTERN_RANGES}"));
        }
        *total_ranges += 1;
        let piece = piece.trim();
        if piece.is_empty() {
            return Err(format!("{part_label} 有空段"));
        }
        if piece == "*" {
            return Err(format!("{part_label} 不能把 * 与数字混用"));
        }
        let piece_label = super::label::text(piece);
        if let Some((start, end)) = piece.split_once('-') {
            let start = start
                .parse::<usize>()
                .map_err(|_| format!("{piece_label} 的起点非法"))?;
            let end = end
                .parse::<usize>()
                .map_err(|_| format!("{piece_label} 的终点非法"))?;
            if start > end {
                return Err(format!("{piece_label} 的起点大于终点"));
            }
            ranges.push(start..=end);
        } else {
            let value = piece
                .parse::<usize>()
                .map_err(|_| format!("{piece_label} 非法"))?;
            ranges.push(value..=value);
        }
    }
    if ranges.is_empty() {
        return Err(format!("{part_label} 不能为空"));
    }
    Ok(UnitPart::Ranges(ranges))
}
