use serde_json::{Value, json};

/// 单条参数违规。
#[derive(Clone, Debug, PartialEq, Eq)]
pub(super) struct Violation {
    /// 参数路径（如 `limit` / `tasks[2]`）。
    pub(super) path: String,
    /// 期望的类型/取值。
    pub(super) expected: String,
    /// 实际 JSON 类型或值。
    pub(super) got: String,
    /// 给模型看的一句话。
    pub(super) message: String,
}

impl Violation {
    pub(super) fn new(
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

    pub(super) fn to_value(&self) -> Value {
        json!({
            "path": self.path,
            "expected": self.expected,
            "got": self.got,
            "message": self.message,
        })
    }
}

pub(super) fn validate_value(
    path: &str,
    schema: &Value,
    value: &Value,
    violations: &mut Vec<Violation>,
    depth: usize,
) {
    if depth > 6 || violations.len() >= 32 {
        return;
    }
    if let Some(expected) = schema.get("type").and_then(Value::as_str)
        && !matches_type(expected, value)
    {
        violations.push(Violation::new(
            display_path(path),
            expected,
            json_type(value),
            format!("需要 {expected}，实际是 {}", json_type(value)),
        ));
        return;
    }
    if let Some(allowed) = schema.get("enum").and_then(Value::as_array)
        && !allowed.iter().any(|item| item == value)
    {
        let expected = allowed.iter().map(compact).collect::<Vec<_>>().join(" | ");
        violations.push(Violation::new(
            display_path(path),
            expected,
            compact(value),
            "取值不在枚举内",
        ));
    }
    if let Some(minimum) = schema.get("minimum").and_then(Value::as_f64)
        && let Some(number) = value.as_f64()
        && number < minimum
    {
        violations.push(Violation::new(
            display_path(path),
            format!(">= {minimum}"),
            compact(value),
            format!("小于下限 {minimum}"),
        ));
    }
    if let Some(maximum) = schema.get("maximum").and_then(Value::as_f64)
        && let Some(number) = value.as_f64()
        && number > maximum
    {
        violations.push(Violation::new(
            display_path(path),
            format!("<= {maximum}"),
            compact(value),
            format!("超过上限 {maximum}"),
        ));
    }
    if let Some(maximum) = schema.get("exclusiveMaximum").and_then(Value::as_f64)
        && let Some(number) = value.as_f64()
        && number >= maximum
    {
        violations.push(Violation::new(
            display_path(path),
            format!("< {maximum}"),
            compact(value),
            format!("必须严格小于 {maximum}"),
        ));
    }
    if let Some(minimum) = schema.get("minLength").and_then(Value::as_u64)
        && let Some(text) = value.as_str()
        && (text.chars().count() as u64) < minimum
    {
        violations.push(Violation::new(
            display_path(path),
            format!("长度 >= {minimum}"),
            format!("长度 {}", text.chars().count()),
            "字符串太短",
        ));
    }
    if let Some(maximum) = schema.get("maxLength").and_then(Value::as_u64)
        && let Some(text) = value.as_str()
        && (text.chars().count() as u64) > maximum
    {
        violations.push(Violation::new(
            display_path(path),
            format!("长度 <= {maximum}"),
            format!("长度 {}", text.chars().count()),
            "字符串太长；检查是否把整段文本当成了引用",
        ));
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
            if let Some(minimum) = schema.get("minItems").and_then(Value::as_u64)
                && (items.len() as u64) < minimum
            {
                violations.push(Violation::new(
                    display_path(path),
                    format!("至少 {minimum} 项"),
                    format!("{} 项", items.len()),
                    format!("数组至少 {minimum} 项"),
                ));
            }
            if let Some(maximum) = schema.get("maxItems").and_then(Value::as_u64)
                && (items.len() as u64) > maximum
            {
                violations.push(Violation::new(
                    display_path(path),
                    format!("最多 {maximum} 项"),
                    format!("{} 项", items.len()),
                    format!("数组最多 {maximum} 项"),
                ));
            }
            if schema
                .get("uniqueItems")
                .and_then(Value::as_bool)
                .is_some_and(|unique| unique)
            {
                let mut duplicate = None;
                'scan: for (index, item) in items.iter().enumerate() {
                    for earlier in &items[..index] {
                        if item == earlier {
                            duplicate = Some(item);
                            break 'scan;
                        }
                    }
                }
                if let Some(item) = duplicate {
                    violations.push(Violation::new(
                        display_path(path),
                        "互不重复",
                        compact(item),
                        format!("数组元素重复：{}", compact(item)),
                    ));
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
