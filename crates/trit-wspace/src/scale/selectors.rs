//! 任务缩放选择器的共享解析：MCP 与 CLI 共用同一套键、数值、重复坐标与模式段规则。

use std::collections::BTreeMap;

use serde_json::{Map, Value};

use super::{UnitPart, UnitPattern};

pub(crate) fn parse_row_map(
    object: &Map<String, Value>,
) -> Result<BTreeMap<(usize, usize), f32>, String> {
    let mut map = BTreeMap::new();
    for (key, value) in object {
        let parts: Vec<&str> = key.split(':').collect();
        if parts.len() != 2 {
            return Err(format!("键 {key} 需要 layer:row"));
        }
        let layer = parts[0]
            .parse::<usize>()
            .map_err(|_| format!("键 {key} 的 layer 非法"))?;
        let row = parts[1]
            .parse::<usize>()
            .map_err(|_| format!("键 {key} 的 row 非法"))?;
        let lambda = value.as_f64().ok_or_else(|| format!("键 {key} 需要数字"))? as f32;
        let previous = map.insert((layer, row), lambda);
        if previous.is_some() {
            return Err(format!(
                "键 {key} 与已有键指向同一坐标 (layer={layer}, row={row})"
            ));
        }
    }
    Ok(map)
}

pub(crate) fn parse_block_map(
    object: &Map<String, Value>,
) -> Result<BTreeMap<(usize, usize, usize), f32>, String> {
    let mut map = BTreeMap::new();
    for (key, value) in object {
        let parts: Vec<&str> = key.split(':').collect();
        if parts.len() != 3 {
            return Err(format!("键 {key} 需要 layer:row:block"));
        }
        let layer = parts[0]
            .parse::<usize>()
            .map_err(|_| format!("键 {key} 的 layer 非法"))?;
        let row = parts[1]
            .parse::<usize>()
            .map_err(|_| format!("键 {key} 的 row 非法"))?;
        let unit = parts[2]
            .parse::<usize>()
            .map_err(|_| format!("键 {key} 的 block 非法"))?;
        let lambda = value.as_f64().ok_or_else(|| format!("键 {key} 需要数字"))? as f32;
        let previous = map.insert((layer, row, unit), lambda);
        if previous.is_some() {
            return Err(format!(
                "键 {key} 与已有键指向同一坐标 (layer={layer}, row={row}, block={unit})"
            ));
        }
    }
    Ok(map)
}

pub(crate) fn parse_unit_patterns(
    object: &Map<String, Value>,
    arity: usize,
) -> Result<Vec<UnitPattern>, String> {
    let mut patterns = Vec::new();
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
        if patterns
            .iter()
            .any(|pattern: &UnitPattern| pattern.parts == parsed)
        {
            return Err(format!("键 {key} 与已有模式重复"));
        }
        patterns.push(UnitPattern {
            parts: parsed,
            lambda,
        });
    }
    Ok(patterns)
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
