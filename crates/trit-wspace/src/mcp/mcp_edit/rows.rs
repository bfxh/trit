//! `wsp_transplant` 行索引解析：先按最小计算量上限挡住超大行数组，再物化 `usize`。

use serde_json::Value;

pub(super) fn parse(args: &Value) -> Result<Vec<usize>, String> {
    let raws = args
        .get("rows")
        .and_then(Value::as_array)
        .ok_or("需要 rows 数组")?;
    let max_rows = crate::transplant::guard::max_rows();
    if raws.len() > max_rows {
        return Err(format!("rows 数量 {} 超过上限 {max_rows}", raws.len()));
    }
    let mut rows = Vec::with_capacity(raws.len());
    for raw in raws {
        let row = raw.as_u64().ok_or("rows 必须是非负整数数组")?;
        rows.push(usize::try_from(row).map_err(|_| "row 超出 usize")?);
    }
    Ok(rows)
}
