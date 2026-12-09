//! MCP 工具清单（运行时 schema 的唯一来源）。
//!
//! schema 在 `tools/list` 和执行前都被 `mcp::validate` 使用：`additionalProperties:false`，
//! 整数带下限，枚举写全。常见写侧参数（`verify` / `expect_state` / `oracle_ref` /
//! `inline_artifact`）在这里统一挂载，避免 22 份 schema 手抄漂移。

use serde_json::{Value, json};

mod catalog;

const MUTATING: [&str; 10] = [
    "wsp_patch",
    "wsp_apply_candidate",
    "wsp_repair",
    "wsp_rebase",
    "wsp_transplant",
    "wsp_dare_drop",
    "wsp_run_script",
    "wsp_task_merge",
    "wsp_task_scale",
    "wsp_task_combine",
];

const PRODUCERS: [&str; 12] = [
    "wsp_read",
    "wsp_patch",
    "wsp_apply_candidate",
    "wsp_repair",
    "wsp_rebase",
    "wsp_transplant",
    "wsp_dare_drop",
    "wsp_run_script",
    "wsp_task_merge",
    "wsp_task_scale",
    "wsp_task_combine",
    "wsp_merge",
];

pub(super) fn tool(
    name: &str,
    title: &str,
    description: &str,
    props: Value,
    required: &[&str],
    readonly: bool,
) -> Value {
    json!({
        "name": name,
        "title": title,
        "description": description,
        "annotations": {
            "readOnlyHint": readonly,
            "destructiveHint": false,
            "idempotentHint": readonly,
            "openWorldHint": false,
        },
        "inputSchema": {
            "type": "object",
            "properties": props,
            "required": required,
            "additionalProperties": false,
        },
    })
}

/// 二十二个工具（构建一次，进程内复用）。
#[must_use]
pub fn tools() -> Vec<Value> {
    built().clone()
}

/// 单个工具 schema；每次 tools/call 不再重建整张清单。
#[must_use]
pub fn tool_schema(name: &str) -> Option<Value> {
    built().iter().find(|tool| tool["name"] == name).cloned()
}

/// 工具数量（不克隆 schema）。
#[must_use]
pub fn tool_count() -> usize {
    built().len()
}

/// 预序列化的工具清单，供 `tools/list` 只算一次 usage。
#[must_use]
pub fn tools_json() -> &'static str {
    static CACHE: std::sync::OnceLock<String> = std::sync::OnceLock::new();
    CACHE.get_or_init(|| serde_json::to_string(built()).unwrap_or_default())
}

fn built() -> &'static Vec<Value> {
    static CACHE: std::sync::OnceLock<Vec<Value>> = std::sync::OnceLock::new();
    CACHE.get_or_init(build_tools)
}

fn build_tools() -> Vec<Value> {
    let mut list = catalog::tools();
    for item in &mut list {
        let Some(name) = item["name"].as_str() else {
            continue;
        };
        let name = name.to_string();
        let offers_oracle = item["inputSchema"]["properties"].get("oracle").is_some();
        if offers_oracle && let Some(required) = item["inputSchema"]["required"].as_array_mut() {
            required.retain(|item| item.as_str() != Some("oracle"));
        }
        let Some(properties) = item["inputSchema"]["properties"].as_object_mut() else {
            continue;
        };
        if offers_oracle {
            properties.insert(
                "oracle_ref".to_string(),
                json!({
                    "type": "string",
                    "minLength": 22,
                    "maxLength": 22,
                    "description": "先前响应里的 oracle_ref；给了它就不必重发整段 oracle",
                }),
            );
        }
        if PRODUCERS.contains(&name.as_str()) {
            properties.insert(
                "inline_artifact".to_string(),
                json!({"type": "boolean", "description": "是否内联返回整段工件，默认 true；超预算会自动省略并给 artifact_ref"}),
            );
        }
        if MUTATING.contains(&name.as_str()) {
            properties.insert(
                "verify".to_string(),
                json!({
                    "type": "string",
                    "enum": ["auto", "structural", "behavioral", "strict"],
                    "description": "验证策略：auto=有 oracle 就行为验证；structural=只结构验证；behavioral=强制要 oracle；strict=强制 exact",
                }),
            );
            properties.insert(
                "expect_state".to_string(),
                json!({"type": "string", "minLength": 16, "description": "补丁前 state（16 位十六进制）；不匹配就拒绝，防脏写"}),
            );
        }
    }
    list
}
