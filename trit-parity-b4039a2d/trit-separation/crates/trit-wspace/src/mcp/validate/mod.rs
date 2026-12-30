//! MCP 参数校验：按 `tools/list` 公布的 JSON Schema 在调用前验一遍。
//!
//! 以前参数错了要等工具执行到一半才炸，错误还是自然语言；模型不知道是哪个字段。
//! 这里只实现 schema 子集（type / required / properties / additionalProperties /
//! items / enum / minimum / maximum / exclusiveMaximum / minLength / maxLength /
//! minItems / maxItems / uniqueItems），足够覆盖本仓所有工具，并且**只信 schema**：
//! schema 与运行时分叉会直接暴露在测试里。
use super::error::ToolError;
use serde_json::{Value, json};

mod value;
use value::Violation;

/// 按工具 schema 校验参数；返回可直接回给模型的违规列表。
pub(crate) fn validate(schema: &Value, args: &Value) -> Result<(), ToolError> {
    let mut violations = Vec::new();
    value::validate_value("", schema, args, &mut violations, 0);
    if let Some(props) = schema.get("properties").and_then(Value::as_object) {
        // 跨字段：artifact 与 path 二选一。两者同时给会让“文本”和“文件”谁优先
        // 变成隐式约定，模型很容易两边都填。
        if props.contains_key("artifact") && props.contains_key("path") {
            let artifact = args.get("artifact").is_some_and(|value| !value.is_null());
            let path = args.get("path").is_some_and(|value| !value.is_null());
            if artifact && path {
                violations.push(Violation::new(
                    "artifact|path",
                    "二选一",
                    "两个都给",
                    "artifact 与 path 只能给一个；优先用 artifact_ref 或 WSP1 文本",
                ));
            }
        }
        if props.contains_key("oracle") && props.contains_key("oracle_ref") {
            let oracle = args.get("oracle").is_some_and(|value| !value.is_null());
            let reference = args.get("oracle_ref").is_some_and(|value| !value.is_null());
            if oracle && reference {
                violations.push(Violation::new(
                    "oracle|oracle_ref",
                    "二选一",
                    "两个都给",
                    "oracle 与 oracle_ref 只能给一个；ref 优先但显式拒绝更可预测",
                ));
            }
        }
        if let Some(artifact) = args.get("artifact").and_then(Value::as_str)
            && artifact.trim().is_empty()
        {
            violations.push(Violation::new(
                "artifact",
                "非空字符串",
                "空串",
                "artifact 为空；传 WSP1 文本、文件路径或 artifact_ref",
            ));
        }
    }
    if violations.is_empty() {
        return Ok(());
    }
    let count = violations.len();
    let details = json!({
        "violations": violations.iter().take(8).map(Violation::to_value).collect::<Vec<_>>(),
        "count": count,
    });
    Err(ToolError::new(
        "invalid_arguments",
        format!(
            "参数不合法：{}",
            violations
                .iter()
                .take(3)
                .map(|violation| format!("{}（{}）", violation.path, violation.message))
                .collect::<Vec<_>>()
                .join("；")
        ),
        "按 details.violations 逐项修正；required 字段必须有，未知字段删掉。",
        true,
    )
    .with_details(details))
}

#[cfg(test)]
mod tests {
    use super::validate;
    use crate::mcp::error::ToolError;
    use serde_json::{Value, json};

    fn schema_for(field: &str, rule: Value) -> Value {
        json!({
            "type": "object",
            "properties": {field: rule},
            "required": [field],
        })
    }

    fn first_path(error: &ToolError) -> String {
        error.details.as_ref().expect("details")["violations"][0]["path"]
            .as_str()
            .expect("path")
            .to_string()
    }

    #[test]
    fn min_items_rejects_empty_array() {
        let schema = schema_for(
            "tasks",
            json!({"type": "array", "items": {"type": "string"}, "minItems": 1}),
        );
        let error = validate(&schema, &json!({"tasks": []})).expect_err("must reject");
        assert_eq!(error.code, "invalid_arguments");
        assert_eq!(first_path(&error), "tasks");
        assert!(error.message.contains("至少 1 项"));
    }

    #[test]
    fn max_items_rejects_overlong_array() {
        let schema = schema_for(
            "tasks",
            json!({"type": "array", "items": {"type": "string"}, "maxItems": 2}),
        );
        let error = validate(&schema, &json!({"tasks": ["a", "b", "c"]})).expect_err("must reject");
        assert_eq!(first_path(&error), "tasks");
        assert!(error.message.contains("最多 2 项"));
    }

    #[test]
    fn unique_items_rejects_duplicate() {
        let schema = schema_for(
            "tasks",
            json!({"type": "array", "items": {"type": "string"}, "uniqueItems": true}),
        );
        let error = validate(&schema, &json!({"tasks": ["a", "a"]})).expect_err("must reject");
        assert_eq!(first_path(&error), "tasks");
        assert!(error.message.contains("重复"));
    }

    #[test]
    fn empty_object_is_fine_without_required_fields() {
        let schema = json!({"type": "object", "properties": {}});
        validate(&schema, &json!({})).expect("empty object is valid");
    }
}
