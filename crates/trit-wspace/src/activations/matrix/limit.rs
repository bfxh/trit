//! 带显式上限的矩阵读取（从 `matrix.rs` 拆出，守住行数预算）。
use std::path::Path;

use super::super::MAGIC;
use super::super::bounded::{open_head, read_payload};

/// 带显式上限的 `read_matrix`：全量语料（如 STS test 2758 句）会超过
/// `MAX_ELEMENTS`，调用方必须自己声明合法上限，默认护栏不放松。
pub fn read(path: impl AsRef<Path>, limit: usize) -> Result<(usize, usize, Vec<f32>), String> {
    let path = path.as_ref();
    let (mut file, head) = open_head(path)?;
    if head[..8] != MAGIC {
        return Err(format!("{} 不是 WSPACT1 格式", path.display()));
    }
    let rows = u32::from_le_bytes([head[8], head[9], head[10], head[11]]) as usize;
    let cols = u32::from_le_bytes([head[12], head[13], head[14], head[15]]) as usize;
    let elements = rows
        .checked_mul(cols)
        .ok_or_else(|| format!("{rows}×{cols} 溢出 usize"))?;
    if elements > limit {
        return Err(format!("矩阵过大：{rows}×{cols} 超过 {limit} 元素"));
    }
    let expected = 16usize
        .checked_add(elements.checked_mul(4).ok_or("字节数溢出")?)
        .ok_or("字节数溢出")?;
    let desc = format!("{rows}×{cols} f32");
    let bytes = read_payload(path, &mut file, expected, &desc)?;
    let values = bytes
        .as_chunks::<4>()
        .0
        .iter()
        .map(|chunk| f32::from_le_bytes(*chunk))
        .collect();
    Ok((rows, cols, values))
}
