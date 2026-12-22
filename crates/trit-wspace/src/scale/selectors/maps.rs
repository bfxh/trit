//! 行/块映射选择器解析：统一键数上限，避免大 JSON 映射先放大为 BTreeMap。

use std::collections::BTreeMap;

use serde_json::{Map, Value};

/// 行/块映射选择器的键数上限，与模式选择器上限保持一致。
pub(crate) const MAX_SELECTOR_ENTRIES: usize = 4096;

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
    check_entries(object)?;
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
