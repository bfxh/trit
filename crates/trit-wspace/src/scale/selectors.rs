//! 任务缩放选择器的共享解析：MCP 与 CLI 共用同一套键、数值、重复坐标与模式段规则。

use std::collections::BTreeMap;

use serde_json::{Map, Value};

mod patterns;
pub(crate) use patterns::parse_unit_patterns;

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
