//! MCP 合同测试：参数校验、引用、验证策略、指标与并发 stdio。

use std::io::{self, Write};
use std::sync::{Arc, Mutex};

use serde_json::{Value, json};
use trit_wspace::Layer;
use trit_wspace::Net;
use trit_wspace::mcp::{Mcp, serve_concurrent};
use trit_wspace::to_wsp;

fn xor_net() -> Net {
    Net::new(vec![
        Layer::new(2, 2, &[-1, -1, -1, -1], &[-1, 1]).expect("l0"),
        Layer::new(1, 2, &[-1, 1], &[-1]).expect("l1"),
    ])
    .expect("xor")
}

fn xor_oracle() -> Value {
    json!({"domain": "boolean", "vars": 2, "table": "0110"})
}

fn call(server: &Mcp, name: &str, args: Value) -> Value {
    let request = json!({
        "jsonrpc": "2.0", "id": 1, "method": "tools/call",
        "params": {"name": name, "arguments": args},
    });
    server.dispatch(&request).expect("response")["result"].clone()
}

fn payload(result: &Value) -> Value {
    let text = result["content"][0]["text"].as_str().expect("text");
    serde_json::from_str(text).expect("json payload")
}

fn error_code(result: &Value) -> String {
    payload(result)["error"]["code"]
        .as_str()
        .unwrap_or_default()
        .to_string()
}

#[test]
fn schema_rejects_unknown_and_conflicting_arguments() {
    let server = Mcp::new();
    let unknown = call(
        &server,
        "wsp_read",
        json!({"artifact": to_wsp(&xor_net()), "bogus": 1}),
    );
    assert_eq!(unknown["isError"], true);
    assert_eq!(error_code(&unknown), "invalid_arguments");
    let details = &payload(&unknown)["error"]["details"]["violations"];
    assert_eq!(details[0]["path"], "bogus");

    let both = call(
        &server,
        "wsp_read",
        json!({"artifact": to_wsp(&xor_net()), "path": "some.wsp"}),
    );
    assert_eq!(both["isError"], true);
    assert_eq!(error_code(&both), "invalid_arguments");

    let bad_depth = call(
        &server,
        "wsp_propose",
        json!({"artifact": to_wsp(&xor_net()), "oracle": xor_oracle(), "depth": 4}),
    );
    assert_eq!(bad_depth["isError"], true);
    assert_eq!(error_code(&bad_depth), "invalid_arguments");

    let both_oracle = call(
        &server,
        "wsp_verify",
        json!({
            "artifact": to_wsp(&xor_net()),
            "oracle": xor_oracle(),
            "oracle_ref": "o:00000000000000000000",
        }),
    );
    assert_eq!(both_oracle["isError"], true);
    assert_eq!(error_code(&both_oracle), "invalid_arguments");

    let long_ref = call(
        &server,
        "wsp_verify",
        json!({
            "artifact": to_wsp(&xor_net()),
            "oracle_ref": "o:000000000000000000000000000000",
        }),
    );
    assert_eq!(long_ref["isError"], true);
    assert_eq!(error_code(&long_ref), "invalid_arguments");
}

#[test]
fn artifact_ref_roundtrips_and_stats_count_cache() {
    let server = Mcp::new();
    let read = call(&server, "wsp_read", json!({"artifact": to_wsp(&xor_net())}));
    assert_eq!(read["isError"], false);
    let value = payload(&read);
    let reference = value["artifact_ref"].as_str().expect("ref");
    assert!(reference.starts_with("w:"), "ref={reference}");

    let again = call(&server, "wsp_read", json!({"artifact": reference}));
    assert_eq!(again["isError"], false);
    let second = payload(&again);
    assert_eq!(second["summary"]["state"], value["summary"]["state"]);

    let stats = payload(&call(&server, "wsp_stats", json!({})));
    assert!(stats["cache"]["hits"].as_u64().unwrap_or(0) >= 1);
    assert_eq!(stats["tools"], 22);
}

#[test]
fn oracle_ref_reuses_parsed_oracle() {
    let server = Mcp::new();
    let artifact = payload(&call(
        &server,
        "wsp_read",
        json!({"artifact": to_wsp(&xor_net())}),
    ))["artifact_ref"]
        .as_str()
        .expect("artifact ref")
        .to_string();
    let first = call(
        &server,
        "wsp_verify",
        json!({"artifact": artifact.clone(), "oracle": xor_oracle()}),
    );
    assert_eq!(first["isError"], false);
    let value = payload(&first);
    assert_eq!(value["exact"], true);
    let reference = value["oracle_ref"].as_str().expect("oracle ref");
    assert!(reference.starts_with("o:"), "ref={reference}");

    let again = call(
        &server,
        "wsp_verify",
        json!({"artifact": artifact, "oracle_ref": reference}),
    );
    assert_eq!(again["isError"], false, "{:?}", payload(&again));

    let stats = payload(&call(&server, "wsp_stats", json!({})));
    assert!(stats["oracle_cache"]["hits"].as_u64().unwrap_or(0) >= 1);
}

#[test]
fn unknown_ref_is_actionable() {
    let server = Mcp::new();
    let result = call(
        &server,
        "wsp_read",
        json!({"artifact": "w:00000000000000000000"}),
    );
    assert_eq!(result["isError"], true);
    assert_eq!(error_code(&result), "unknown_ref");
}

#[test]
fn expect_state_blocks_stale_writes() {
    let server = Mcp::new();
    let artifact = to_wsp(&xor_net());
    let patch = json!({"version": 1, "edits": [{"op": "set_trit", "layer": 0, "row": 0, "col": 0, "to": "0"}]});
    let stale = call(
        &server,
        "wsp_patch",
        json!({"artifact": artifact, "patch": patch, "expect_state": "0000000000000000"}),
    );
    assert_eq!(stale["isError"], true);
    assert_eq!(error_code(&stale), "state_mismatch");
}

#[test]
fn strict_requires_oracle_and_structural_is_explicit() {
    let server = Mcp::new();
    let artifact = to_wsp(&xor_net());
    let patch = json!({"version": 1, "edits": [{"op": "set_trit", "layer": 0, "row": 0, "col": 0, "to": "0"}]});
    let strict = call(
        &server,
        "wsp_patch",
        json!({"artifact": artifact, "patch": patch, "verify": "strict"}),
    );
    assert_eq!(strict["isError"], true);
    assert_eq!(error_code(&strict), "missing_oracle");

    let structural = call(
        &server,
        "wsp_patch",
        json!({"artifact": artifact, "patch": patch}),
    );
    assert_eq!(structural["isError"], false);
    let value = payload(&structural);
    assert_eq!(value["verification"]["level"], "structural");
    assert_eq!(value["verification"]["ok"], true);
    assert!(
        value["verification"]["warnings"][0]
            .as_str()
            .unwrap_or_default()
            .contains("没有 oracle")
    );
}

#[test]
fn verification_reports_exact_with_oracle() {
    let server = Mcp::new();
    let artifact = to_wsp(&xor_net());
    let patch = json!({"version": 1, "edits": [{"op": "set_trit", "layer": 0, "row": 0, "col": 0, "to": "0"}]});
    let result = call(
        &server,
        "wsp_patch",
        json!({"artifact": artifact, "patch": patch, "oracle": xor_oracle(), "require_after": true}),
    );
    assert_eq!(result["isError"], false);
    let value = payload(&result);
    assert_eq!(value["verification"]["level"], "behavioral");
    assert_eq!(value["verify"]["exact"], true);
    assert!(
        value["verification"]["oracle"]["exhaustive"]
            .as_bool()
            .unwrap_or(false)
    );
}

#[test]
fn verification_refuses_to_call_mismatch_ok() {
    let server = Mcp::new();
    let result = call(
        &server,
        "wsp_verify",
        json!({
            "artifact": to_wsp(&xor_net()),
            "oracle": {"domain": "boolean", "vars": 2, "table": "0001"},
        }),
    );
    assert_eq!(result["isError"], false);
    let value = payload(&result);
    assert_eq!(value["exact"], false);
    assert_eq!(value["verification"]["ok"], false);
    let checks = value["verification"]["checks"].as_array().expect("checks");
    assert!(
        checks
            .iter()
            .any(|check| { check["name"] == "behavior_exact" && check["ok"] == false })
    );
}

#[test]
fn big_artifact_is_omitted_but_ref_is_returned() {
    let server = Mcp::new();
    let result = call(
        &server,
        "wsp_read",
        json!({"artifact": to_wsp(&xor_net()), "inline_artifact": false}),
    );
    assert_eq!(result["isError"], false);
    let value = payload(&result);
    assert!(value.get("wsp1").is_none());
    assert_eq!(value["artifact_omitted"], true);
    assert!(
        value["artifact_ref"]
            .as_str()
            .unwrap_or_default()
            .starts_with("w:")
    );
    let again = call(
        &server,
        "wsp_read",
        json!({"artifact": value["artifact_ref"].as_str().expect("ref")}),
    );
    assert_eq!(again["isError"], false);
}

#[test]
fn initialize_teaches_the_model_and_lists_annotations() {
    let server = Mcp::new();
    let init = server
        .dispatch(&json!({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {}}))
        .expect("init");
    let instructions = init["result"]["instructions"]
        .as_str()
        .expect("instructions");
    assert!(instructions.contains("artifact_ref"));
    assert!(init["result"]["serverInfo"]["title"].is_string());

    let list = server
        .dispatch(&json!({"jsonrpc": "2.0", "id": 2, "method": "tools/list"}))
        .expect("list");
    let tools = list["result"]["tools"].as_array().expect("tools");
    assert_eq!(list["result"]["_meta"]["count"], 22);
    for tool in tools {
        assert!(
            tool["annotations"]["openWorldHint"].is_boolean(),
            "annotations"
        );
        assert_eq!(tool["inputSchema"]["additionalProperties"], false);
    }
}

#[test]
fn parse_errors_are_json_rpc_errors() {
    let input = "{not json\n";
    let mut output = Vec::new();
    trit_wspace::mcp::serve(std::io::Cursor::new(input), &mut output).expect("serve");
    let response: Value = serde_json::from_slice(&output).expect("json");
    assert_eq!(response["error"]["code"], -32700);
}

#[derive(Clone, Default)]
struct SharedBuf(Arc<Mutex<Vec<u8>>>);

impl Write for SharedBuf {
    fn write(&mut self, bytes: &[u8]) -> io::Result<usize> {
        self.0.lock().expect("buf").write(bytes)
    }

    fn flush(&mut self) -> io::Result<()> {
        Ok(())
    }
}

#[test]
fn concurrent_stdio_answers_every_id() {
    let requests: Vec<String> = (0..16)
        .map(|id| json!({"jsonrpc": "2.0", "id": id, "method": "tools/list"}).to_string())
        .collect();
    let input = format!("{}\n", requests.join("\n"));
    let output = SharedBuf::default();
    serve_concurrent(std::io::Cursor::new(input), output.clone(), 4).expect("serve");

    let bytes = output.0.lock().expect("buf").clone();
    let lines: Vec<&[u8]> = bytes
        .split(|byte| *byte == b'\n')
        .filter(|line| !line.is_empty())
        .collect();
    assert_eq!(lines.len(), 16);
    let mut ids = std::collections::BTreeSet::new();
    for line in lines {
        let value: Value = serde_json::from_slice(line).expect("json");
        ids.insert(value["id"].as_u64().expect("id"));
        assert!(value["result"]["tools"].is_array());
    }
    assert_eq!(ids.len(), 16);
}
