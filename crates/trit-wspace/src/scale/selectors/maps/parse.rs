//! 行/块映射选择器实现：键先按 `:` 计数切段，不先收集可能超长的分段 Vec。

use std::collections::BTreeMap;

use serde_json::{Map, Value};

use super::super::label::{segments, text};
use super::super::lambda;
use super::MAX_SELECTOR_ENTRIES;

fn check_entries(object: &Map<String, Value>) -> Result<(), String> {
    if object.len() > MAX_SELECTOR_ENTRIES {
        return Err(format!(
            "映射键数 {} 超过上限 {MAX_SELECTOR_ENTRIES}",
            object.len()
        ));
    }
    Ok(())
}

pub(crate) fn parse_row_map(
    object: &Map<String, Value>,
) -> Result<BTreeMap<(usize, usize), f32>, String> {
    check_entries(object)?;
    let mut map = BTreeMap::new();
    for (key, value) in object {
        let label = text(key);
        let Some(parts) = segments(key, 2) else {
            return Err(format!("键 {label} 需要 layer:row"));
        };
        let layer = parts[0]
            .parse::<usize>()
            .map_err(|_| format!("键 {label} 的 layer 非法"))?;
        let row = parts[1]
            .parse::<usize>()
            .map_err(|_| format!("键 {label} 的 row 非法"))?;
        let lambda = lambda::parse(&label, value)?;
        let previous = map.insert((layer, row), lambda);
        if previous.is_some() {
            return Err(format!(
                "键 {label} 与已有键指向同一坐标 (layer={layer}, row={row})"
            ));
        }
    }
    Ok(map)
}

pub(crate) fn parse_block_map(
    object: &Map<String, Value>,
) -> Result<BTreeMap<(usize, usize, usize), f32>, String> {
    check_entries(object)?;
    let mut map = BTreeMap::new();
    for (key, value) in object {
        let label = text(key);
        let Some(parts) = segments(key, 3) else {
            return Err(format!("键 {label} 需要 layer:row:block"));
        };
        let layer = parts[0]
            .parse::<usize>()
            .map_err(|_| format!("键 {label} 的 layer 非法"))?;
        let row = parts[1]
            .parse::<usize>()
            .map_err(|_| format!("键 {label} 的 row 非法"))?;
        let unit = parts[2]
            .parse::<usize>()
            .map_err(|_| format!("键 {label} 的 block 非法"))?;
        let lambda = lambda::parse(&label, value)?;
        let previous = map.insert((layer, row, unit), lambda);
        if previous.is_some() {
            return Err(format!(
                "键 {label} 与已有键指向同一坐标 (layer={layer}, row={row}, block={unit})"
            ));
        }
    }
    Ok(map)
}
