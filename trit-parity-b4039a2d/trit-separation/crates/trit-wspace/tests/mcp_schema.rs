//! MCP schema 合同：运行时实现的 JSON Schema 子集必须与 `tools/list` 对齐。

use serde_json::{Value, json};
use trit_wspace::Layer;
use trit_wspace::Net;
use trit_wspace::mcp::Mcp;
use trit_wspace::to_wsp;

fn xor_net() -> Net {
    Net::new(vec![
        Layer::new(2, 2, &[-1, -1, -1, -1], &[-1, 1]).expect("l0"),
        Layer::new(1, 2, &[-1, 1], &[-1]).expect("l1"),
    ])
    .expect("net")
}

fn call(server: &Mcp, name: &str, args: Value) -> Value {
    let request = json!({
        "jsonrpc": "2.0", "id": 1, "method": "tools/call",
        "params": {"name": name, "arguments": args},
    });
    server.dispatch(&request).expect("response")["result"].clone()
}

fn error_code(result: &Value) -> String {
    let text = result["content"][0]["text"].as_str().expect("text");
    serde_json::from_str::<Value>(text).expect("json")["error"]["code"]
        .as_str()
        .unwrap_or_default()
        .to_string()
}

#[test]
fn schemas_only_use_implemented_keywords() {
    let server = Mcp::new();
    let list = server
        .dispatch(&json!({"jsonrpc": "2.0", "id": 1, "method": "tools/list"}))
        .expect("list");
    let tools = list["result"]["tools"].as_array().expect("tools");
    for tool in tools {
        let schema = tool["inputSchema"].to_string();
        for keyword in [
            "oneOf",
            "anyOf",
            "allOf",
            "pattern",
            "format",
            "minProperties",
            "maxProperties",
            "contains",
            "propertyNames",
        ] {
            assert!(
                !schema.contains(&format!("\"{keyword}\"")),
                "工具 {} 用了运行时未实现的 schema 关键字 {keyword}；先扩 validate 或换写法",
                tool["name"]
            );
        }
    }
}

#[test]
fn catalog_min_items_is_enforced_at_runtime() {
    let server = Mcp::new();
    let response = call(
        &server,
        "wsp_task_merge",
        json!({"artifact": to_wsp(&xor_net()), "tasks": []}),
    );
    assert_eq!(response["isError"], true);
    assert_eq!(error_code(&response), "invalid_arguments");
    let text = response["content"][0]["text"].as_str().expect("text");
    assert!(text.contains("至少 1 项"), "{text}");
}
