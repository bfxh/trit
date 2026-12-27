//! 第五十九轮红队 R248–R250：任务缩放 λ/选择器前置校验与 MCP HTTP 头边界。

use std::fs;
use std::path::PathBuf;
use std::process::{Command, Output};
use serde_json::{Value, json};
use trit_wspace::mcp::Mcp;
use trit_wspace::{Net, to_wsp};
use super::redteam_round53::measure;

fn dispatch(name: &str, arguments: Value) -> Value {
    json!({
        "jsonrpc": "2.0", "id": 59, "method": "tools/call",
        "params": {"name": name, "arguments": arguments},
    })
}

fn call(server: &Mcp, name: &str, args: Value) -> Value {
    server.dispatch(&dispatch(name, args)).expect("response")["result"].clone()
}

fn text(result: &Value) -> String {
    result["content"][0]["text"]
        .as_str()
        .expect("text content")
        .to_string()
}

fn big_artifact() -> String {
    let text = to_wsp(&Net::zeros(&[512, 512]).expect("large net"));
    assert!(text.len() > 128 * 1024, "验证工件应足够大");
    text
}

fn temp_dir(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!(
        "trit-wspace-r59-{tag}-{}",
        std::process::id()
    ));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).expect("create temp dir");
    dir
}

fn cli(args: &[&str]) -> Output {
    Command::new(env!("CARGO_BIN_EXE_trit-wspace"))
        .args(args)
        .output()
        .expect("run trit-wspace")
}

fn stderr(output: &Output) -> String {
    String::from_utf8_lossy(&output.stderr).to_string()
}

#[test]
fn r248_mcp_task_scale_rejects_nonfinite_lambda_values_before_loading() {
    let server = Mcp::new();
    let _warm = call(&server, "wsp_stats", json!({}));
    let big = big_artifact();
    let cases = [
        (
            json!({"base": big.clone(), "tuned": big.clone(), "layer_lambdas": [1e300]}),
            "layer_lambdas",
        ),
        (
            json!({"base": big.clone(), "tuned": big.clone(), "row_lambdas": [1e300]}),
            "row_lambdas",
        ),
        (
            json!({"base": big.clone(), "tuned": big.clone(), "block_lambdas": [1e300], "block_size": 1}),
            "block_lambdas",
        ),
        (
            json!({"base": big.clone(), "tuned": big.clone(), "row_lambdas_map": {"0:0": 1e300}}),
            "row_lambdas_map",
        ),
        (
            json!({"base": big.clone(), "tuned": big.clone(), "block_lambdas_map": {"0:0:0": 1e300}, "block_size": 1}),
            "block_lambdas_map",
        ),
        (
            json!({"base": big.clone(), "tuned": big.clone(), "row_lambdas_patterns": {"0:*": 1e300}}),
            "row_lambdas_patterns",
        ),
        (
            json!({"base": big.clone(), "tuned": big.clone(), "block_lambdas_patterns": {"0:0:0": 1e300}, "block_size": 1}),
            "block_lambdas_patterns",
        ),
    ];
    for (args, key) in cases {
        let request = dispatch("wsp_task_scale", args);
        let (response, bytes) = measure(|| server.dispatch(&request));
        let response = response.expect("response");
        let payload = text(&response["result"]);
        assert!(payload.contains("必须是有限数"), "{key}: {payload}");
        assert!(
            bytes < 64 * 1024,
            "{key}: 非有限 λ 不应先装载大工件，实际分配 {bytes} 字节"
        );
    }
}

#[test]
fn r249_cli_task_scale_and_combine_reject_nonfinite_lambdas_before_loading() {
    let dir = temp_dir("lambdas");
    let row_map = dir.join("row-map.json");
    let pattern_map = dir.join("pattern-map.json");
    fs::write(&row_map, r#"{"0:0": 1e300}"#).expect("write row map");
    fs::write(&pattern_map, r#"{"0:*": 1e300}"#).expect("write pattern map");
    let row_map = row_map.to_str().expect("path");
    let pattern_map = pattern_map.to_str().expect("path");
    let cases: Vec<(Vec<&str>, &str)> = vec![
        (
            vec!["task-scale", "missing-a-r59", "missing-b-r59", "--lambda", "NaN"],
            "必须是有限数",
        ),
        (
            vec!["task-scale", "missing-a-r59", "missing-b-r59", "--lambda", "1e39"],
            "必须是有限数",
        ),
        (
            vec!["task-scale", "missing-a-r59", "missing-b-r59", "--lambdas", "1,inf"],
            "必须是有限数",
        ),
        (
            vec!["task-scale", "missing-a-r59", "missing-b-r59", "--layer-lambdas", "1,NaN"],
            "必须是有限数",
        ),
        (
            vec!["task-scale", "missing-a-r59", "missing-b-r59", "--row-lambdas", "1,1e39"],
            "必须是有限数",
        ),
        (
            vec!["task-scale", "missing-a-r59", "missing-b-r59", "--block-lambdas", "1,inf", "--block-size", "1"],
            "必须是有限数",
        ),
        (
            vec!["task-scale", "missing-a-r59", "missing-b-r59", "--row-lambdas-file", row_map],
            "必须是有限数",
        ),
        (
            vec!["task-scale", "missing-a-r59", "missing-b-r59", "--row-lambdas-patterns", pattern_map],
            "必须是有限数",
        ),
        (
            vec!["task-combine", "missing-a-r59", "--tasks", "missing-b-r59", "--lambdas", "NaN"],
            "必须是有限数",
        ),
    ];
    for (args, needle) in cases {
        let output = cli(&args);
        assert!(!output.status.success(), "args={args:?}");
        let stderr = stderr(&output);
        assert!(stderr.contains(needle), "args={args:?}: {stderr}");
        assert!(!stderr.contains("missing-a-r59"), "args={args:?}: {stderr}");
        assert!(!stderr.contains("missing-b-r59"), "args={args:?}: {stderr}");
    }
    let _ = fs::remove_dir_all(&dir);
}