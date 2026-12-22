//! 模式选择器解析：数量上限、规范化键哈希去重与段解析。

use std::collections::HashSet;

use serde_json::{Map, Value};

use crate::scale::{UnitPart, UnitPattern};

pub(crate) const MAX_UNIT_PATTERNS: usize = 4096;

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
    for (key, value) in object {
        let parts: Vec<&str> = key.split(':').collect();
        if parts.len() != arity {
            return Err(format!("键 {key} 需要 {arity} 段"));
        }
        let mut parsed = Vec::with_capacity(arity);
        for part in parts {
            parsed.push(parse_pattern_part(part).map_err(|error| format!("键 {key}: {error}"))?);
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

fn pattern_key(parts: &[UnitPart]) -> Vec<Vec<(usize, usize)>> {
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

fn parse_pattern_part(part: &str) -> Result<UnitPart, String> {
    if part == "*" {
        return Ok(UnitPart::Any);
    }
    let mut ranges = Vec::new();
    for piece in part.split('|') {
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
