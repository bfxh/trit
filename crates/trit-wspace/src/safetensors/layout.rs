//! safetensors header 字段转换与数据区区间覆盖校验。

use serde_json::Value;

use super::fail;
use crate::error::Result;

pub(super) fn dim(value: &Value, name: &str) -> Result<usize> {
    let raw = value
        .as_u64()
        .ok_or_else(|| fail(&format!("张量 {name} 的 shape 含非整数")))?;
    usize::try_from(raw).map_err(|_| fail(&format!("张量 {name} 的 shape 超出 usize")))
}

pub(super) fn offset(value: &Value, name: &str, index: usize) -> Result<usize> {
    let raw = value
        .as_u64()
        .ok_or_else(|| fail(&format!("张量 {name} 的 data_offsets[{index}] 非法")))?;
    usize::try_from(raw)
        .map_err(|_| fail(&format!("张量 {name} 的 data_offsets[{index}] 超出 usize")))
}

pub(super) fn check_spans(spans: &mut [(usize, usize, &str)], data_len: usize) -> Result<()> {
    spans.sort_by_key(|(start, _, _)| *start);
    let mut cursor = 0usize;
    for (start, end, name) in spans.iter() {
        if *start < cursor {
            return Err(fail(&format!(
                "张量 `{name}` 的 data_offsets [{start}, {end}) 与前一张量重叠（期望起点 {cursor}）"
            )));
        }
        if *start > cursor {
            return Err(fail(&format!(
                "张量 `{name}` 的 data_offsets 前有未覆盖间隙（期望 {cursor}，实际 {start}）"
            )));
        }
        cursor = *end;
    }
    if cursor != data_len {
        return Err(fail(&format!(
            "safetensors 数据区尾部有 {} 字节未覆盖",
            data_len - cursor
        )));
    }
    Ok(())
}
