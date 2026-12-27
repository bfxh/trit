//! `wsp_task_scale` 的块大小前置校验：存在块选择器时要求正整数 `usize`。

use serde_json::Value;

pub(super) fn check(args: &Value, required: bool) -> Result<Option<usize>, String> {
    if !required {
        return Ok(None);
    }
    let raw = args
        .get("block_size")
        .and_then(Value::as_u64)
        .ok_or("block_size 需要正整数")?;
    let block = usize::try_from(raw).map_err(|_| "block_size 超出 usize 上限".to_string())?;
    crate::dare::check_block(block).map_err(|error| error.to_string())?;
    Ok(Some(block))
}

#[cfg(test)]
mod tests {
    use super::check;
    use serde_json::json;

    #[test]
    fn validates_required_block_size() {
        assert_eq!(check(&json!({}), false).unwrap(), None);
        assert_eq!(check(&json!({"block_size": 4}), true).unwrap(), Some(4));
        assert!(
            check(&json!({}), true)
                .unwrap_err()
                .contains("block_size 需要正整数")
        );
        assert!(
            check(&json!({"block_size": 0}), true)
                .unwrap_err()
                .contains("DARE 块大小 0")
        );
        assert!(
            check(&json!({"block_size": 1.5}), true)
                .unwrap_err()
                .contains("block_size 需要正整数")
        );
    }
}
