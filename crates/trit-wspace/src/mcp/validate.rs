//! MCP 参数校验：按 `tools/list` 公布的 JSON Schema 在调用前验一遍。
//!
//! 以前参数错了要等工具执行到一半才炸，错误还是自然语言；模型不知道是哪个字段。
//! 这里只实现 schema 子集（type / required / properties / additionalProperties /
//! items / enum / minimum / maximum / exclusiveMaximum / minLength / maxLength），足够覆盖
//! 本仓所有工具，并且**只信 schema**：schema 与运行时分叉会直接暴露在测试里。

use serde_json::{Value, json};

use super::error::ToolError;

/// 单条参数违规。
#[derive(Clone, Debug, PartialEq, Eq)]
pub(crate) struct Violation {
    /// 参数路径（如 `limit` / `tasks[2]`）。
    pub path: String,
    /// 期望的类型/取值。
    pub expected: String,
    /// 实际 JSON 类型或值。
    pub got: String,
    /// 给模型看的一句话。
    pub message: String,
}

impl Violation {
    fn new(
        path: impl Into<String>,
        expected: impl Into<String>,
        got: impl Into<String>,
        message: impl Into<String>,
    ) -> Self {
        Self {
            path: path.into(),
            expected: expected.into(),
            got: got.into(),
            message: message.into(),
        }
    }

    fn to_value(&self) -> Value {
        json!({
            "path": self.path,
            "expected": self.expected,
            "got": self.got,
            "message": self.message,
        })
    }
}

/// 按工具 schema 校验参数；返回可直接回给模型的违规列表。
pub(crate) fn validate(schema: &Value, args: &Value) -> Result<(), ToolError> {
    let mut violations = Vec::new();
    validate_value("", schema, args, &mut violations, 0);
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
        if let Some(artifact) = args.get("artifact").and_then(Value::as_str) {
            if artifact.trim().is_empty() {
                violations.push(Violation::new(
                    "artifact",
                    "非空字符串",
                    "空串",
                    "artifact 为空；传 WSP1 文本、文件路径或 artifact_ref",
                ));
            }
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

fn validate_value(
    path: &str,
    schema: &Value,
    value: &Value,
    violations: &mut Vec<Violation>,
    depth: usize,
) {
    if depth > 6 || violations.len() >= 32 {
        return;
    }
    if let Some(expected) = schema.get("type").and_then(Value::as_str) {
        if !matches_type(expected, value) {
            violations.push(Violation::new(
                display_path(path),
                expected,
                json_type(value),
                format!("需要 {expected}，实际是 {}", json_type(value)),
            ));
            return;
        }
    }
    if let Some(allowed) = schema.get("enum").and_then(Value::as_array) {
        if !allowed.iter().any(|item| item == value) {
            let expected = allowed.iter().map(compact).collect::<Vec<_>>().join(" | ");
            violations.push(Violation::new(
                display_path(path),
                expected,
                compact(value),
                "取值不在枚举内",
            ));
        }
    }
    if let Some(minimum) = schema.get("minimum").and_then(Value::as_f64) {
        if let Some(number) = value.as_f64() {
            if number < minimum {
                violations.push(Violation::new(
                    display_path(path),
                    format!(">= {minimum}"),
                    compact(value),
                    format!("小于下限 {minimum}"),
                ));
            }
        }
    }
    if let Some(maximum) = schema.get("maximum").and_then(Value::as_f64) {
        if let Some(number) = value.as_f64() {
            if number > maximum {
                violations.push(Violation::new(
                    display_path(path),
                    format!("<= {maximum}"),
                    compact(value),
                    format!("超过上限 {maximum}"),
                ));
            }
        }
    }
    if let Some(maximum) = schema.get("exclusiveMaximum").and_then(Value::as_f64) {
        if let Some(number) = value.as_f64() {
            if number >= maximum {
                violations.push(Violation::new(
                    display_path(path),
                    format!("< {maximum}"),
                    compact(value),
                    format!("必须严格小于 {maximum}"),
                ));
            }
        }
    }
    if let Some(minimum) = schema.get("minLength").and_then(Value::as_u64) {
        if let Some(text) = value.as_str() {
            if (text.chars().count() as u64) < minimum {
                violations.push(Violation::new(
                    display_path(path),
                    format!("长度 >= {minimum}"),
                    format!("长度 {}", text.chars().count()),
                    "字符串太短",
                ));
            }
        }
    }

    if let Some(maximum) = schema.get("maxLength").and_then(Value::as_u64) {
        if let Some(text) = value.as_str() {
            if (text.chars().count() as u64) > maximum {
                violations.push(Violation::new(
                    display_path(path),
                    format!("长度 <= {maximum}"),
                    format!("长度 {}", text.chars().count()),
                    "字符串太长；检查是否把整段文本当成了引用",
                ));
            }
        }
    }
    match value {
        Value::Object(map) => {
            let properties = schema.get("properties").and_then(Value::as_object);
            if let Some(required) = schema.get("required").and_then(Value::as_array) {
                for name in required.iter().filter_map(Value::as_str) {
                    if map.get(name).is_none_or(Value::is_null) {
                        violations.push(Violation::new(
                            display_path(&join(path, name)),
                            "必填",
                            "缺失",
                            format!("缺少必填参数 {name}"),
                        ));
                    }
                }
            }
            if let Some(properties) = properties {
                for (name, item) in map {
                    match properties.get(name) {
                        Some(property) => {
                            validate_value(&join(path, name), property, item, violations, depth + 1)
                        }
                        None => {
                            let closed = schema
                                .get("additionalProperties")
                                .and_then(Value::as_bool)
                                .is_some_and(|allowed| !allowed);
                            if closed {
                                violations.push(Violation::new(
                                    join(path, name),
                                    "已声明的参数",
                                    "未知字段",
                                    format!("未知参数 {name}；删掉或改用已声明字段"),
                                ));
                            }
                        }
                    }
                }
            }
        }
        Value::Array(items) => {
            if let Some(item_schema) = schema.get("items") {
                for (index, item) in items.iter().enumerate() {
                    validate_value(
                        &format!("{}[{index}]", display_path(path)),
                        item_schema,
                        item,
                        violations,
                        depth + 1,
                    );
                }
            }
        }
        _ => {}
    }
}

fn matches_type(expected: &str, value: &Value) -> bool {
    match expected {
        "string" => value.is_string(),
        "boolean" => value.is_boolean(),
        "object" => value.is_object(),
        "array" => value.is_array(),
        "integer" => value.as_i64().is_some() || value.as_u64().is_some(),
        "number" => value.is_number(),
        "null" => value.is_null(),
        _ => true,
    }
}

fn json_type(value: &Value) -> &'static str {
    match value {
        Value::Null => "null",
        Value::Bool(_) => "boolean",
        Value::Number(number) if number.is_i64() || number.is_u64() => "integer",
        Value::Number(_) => "number",
        Value::String(_) => "string",
        Value::Array(_) => "array",
        Value::Object(_) => "object",
    }
}

fn compact(value: &Value) -> String {
    let text = serde_json::to_string(value).unwrap_or_default();
    if text.chars().count() > 32 {
        let mut short: String = text.chars().take(30).collect();
        short.push('…');
        short
    } else {
        text
    }
}

fn join(path: &str, name: &str) -> String {
    if path.is_empty() {
        name.to_string()
    } else {
        format!("{path}.{name}")
    }
}

fn display_path(path: &str) -> String {
    if path.is_empty() {
        "arguments".to_string()
    } else {
        path.to_string()
    }
}
