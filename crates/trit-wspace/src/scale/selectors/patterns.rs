//! 模式选择器解析：数量上限、规范化键哈希去重与段解析。

use std::collections::HashSet;

use serde_json::{Map, Value};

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
        let parts: Vec<&str> = key.split(':').collect();
        if parts.len() != arity {
            return Err(format!("键 {key} 需要 {arity} 段"));
        }
        let mut parsed = Vec::with_capacity(arity);
        for part in parts {
            parsed.push(
                parse_pattern_part(part, &mut total_ranges)
                    .map_err(|error| format!("键 {key}: {error}"))?,
            );
        }
        let lambda = value.as_f64().ok_or_else(|| format!("键 {key} 需要数字"))? as f32;
        if !seen.insert(pattern_key(&parsed)) {
            return Err(format!("键 {key} 与已有模式重复"));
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
    let mut ranges = Vec::new();
    for piece in part.split('|') {
        if *total_ranges >= MAX_PATTERN_RANGES {
            return Err(format!("模式范围段总数超过上限 {MAX_PATTERN_RANGES}"));
        }
        *total_ranges += 1;
        let piece = piece.trim();
        if piece.is_empty() {
            return Err(format!("{part} 有空段"));
        }
        if piece == "*" {
            return Err(format!("{part} 不能把 * 与数字混用"));
        }
        if let Some((start, end)) = piece.split_once('-') {
            let start = start
                .parse::<usize>()
                .map_err(|_| format!("{piece} 的起点非法"))?;
            let end = end
                .parse::<usize>()
                .map_err(|_| format!("{piece} 的终点非法"))?;
            if start > end {
                return Err(format!("{piece} 的起点大于终点"));
            }
            ranges.push(start..=end);
        } else {
            let value = piece
                .parse::<usize>()
                .map_err(|_| format!("{piece} 非法"))?;
            ranges.push(value..=value);
        }
    }
    if ranges.is_empty() {
        return Err(format!("{part} 不能为空"));
    }
    Ok(UnitPart::Ranges(ranges))
}
