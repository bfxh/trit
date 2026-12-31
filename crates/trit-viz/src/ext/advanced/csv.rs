use std::fs;
use std::path::Path;

use crate::ext::DataError;

/// 读取并解析数值 CSV 文件为矩形矩阵。
pub fn read_csv_matrix(path: impl AsRef<Path>) -> Result<Vec<Vec<f64>>, DataError> {
    let path = path.as_ref();
    let text = fs::read_to_string(path)
        .map_err(|error| DataError::new(format!("cannot read {}: {error}", path.display())))?;
    parse_csv_matrix(&text)
}

/// 解析逗号分隔的数值矩阵。
///
/// 空白行和以 `#` 开头的注释行会被忽略；所有行必须拥有相同的列数，所有数值必须有限。
pub fn parse_csv_matrix(source: &str) -> Result<Vec<Vec<f64>>, DataError> {
    let mut rows = Vec::new();
    let mut expected_columns = None;
    for (line_index, raw) in source.lines().enumerate() {
        let line = raw.trim();
        if line.is_empty() || line.starts_with('#') {
            continue;
        }
        let mut row = Vec::new();
        for (column_index, field) in line.split(',').enumerate() {
            let field = field.trim();
            if field.is_empty() {
                return Err(DataError::new(format!(
                    "CSV line {} column {} is empty",
                    line_index + 1,
                    column_index + 1
                )));
            }
            let value: f64 = field.parse().map_err(|_| {
                DataError::new(format!(
                    "CSV line {} column {} is not numeric",
                    line_index + 1,
                    column_index + 1
                ))
            })?;
            if !value.is_finite() {
                return Err(DataError::new(format!(
                    "CSV line {} column {} is not finite",
                    line_index + 1,
                    column_index + 1
                )));
            }
            row.push(value);
        }
        if let Some(columns) = expected_columns {
            if row.len() != columns {
                return Err(DataError::new(format!(
                    "CSV line {} has {} columns, expected {columns}",
                    line_index + 1,
                    row.len()
                )));
            }
        } else {
            expected_columns = Some(row.len());
        }
        rows.push(row);
    }
    if rows.is_empty() {
        return Err(DataError::new("CSV contains no numeric rows"));
    }
    Ok(rows)
}
