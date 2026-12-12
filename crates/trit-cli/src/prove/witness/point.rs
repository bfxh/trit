//! 赋值点：JSON 编解码与文本渲染。

use anyhow::{Context, Result, bail};
use serde_json::{Map, Value, json};
use trit_mdd::{VAR_COUNT, Var};

use super::{PExpr, Witness};

/// 赋值点写成 JSON：`x`/`y`/`z` 恒定在场，四维以上的变量只在非零时出现。
pub(super) fn point_json(point: &[i64; VAR_COUNT]) -> Value {
    let mut map = Map::new();
    for (axis, value) in point.iter().enumerate() {
        if axis < 3 || *value != 0 {
            map.insert(Var(axis as u8).name().to_string(), json!(value));
        }
    }
    Value::Object(map)
}

/// 从反例 JSON 读回赋值点；前三维缺失是错，高维缺失按 0。
pub(super) fn point_from_json(value: &Value) -> Result<[i64; VAR_COUNT]> {
    let mut point = [0i64; VAR_COUNT];
    for (axis, slot) in point.iter_mut().enumerate() {
        let name = Var(axis as u8).name();
        match value.get(name) {
            Some(item) => {
                *slot = item
                    .as_i64()
                    .with_context(|| format!("反例 point.{name} 应为整数"))?;
            }
            None if axis < 3 => bail!("反例缺少 point.{name}"),
            None => {}
        }
    }
    Ok(point)
}

/// 把赋值点印成 `x = 2, y = 1`，只列真正用到的变量。
pub(crate) fn render_point(found: &Witness, left: &PExpr, right: &PExpr) -> String {
    let mut used = [false; VAR_COUNT];
    left.collect_vars(&mut used);
    right.collect_vars(&mut used);
    let mut parts = Vec::new();
    for (axis, seen) in used.iter().enumerate() {
        if *seen {
            let name = Var(axis as u8).name();
            parts.push(format!("{name} = {}", found.point[axis]));
        }
    }
    if parts.is_empty() {
        "常数值".to_string()
    } else {
        parts.join(", ")
    }
}
