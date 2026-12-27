//! 第五十八轮红队 R241–R247：DARE/任务合并/任务缩放/CLI 参数与 oracle 前置。

use std::fs;
use std::path::PathBuf;
use std::process::{Command, Output};
use serde_json::{Value, json};
use trit_wspace::mcp::Mcp;
use trit_wspace::{Net, Script, to_wsp, wire};
use super::redteam_round53::measure;
fn dispatch(name: &str, arguments: Value) -> Value {
    json!({
        "jsonrpc": "2.0", "id": 58, "method": "tools/call",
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
        "trit-wspace-r58-{tag}-{}",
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
fn r241_mcp_dare_rejects_bad_rate_and_block_before_loading() {
    let server = Mcp::new();
    let _warm = call(&server, "wsp_stats", json!({}));
    let big = big_artifact();
    // 0.999999999 通过 JSON Schema 的 < 1，但转 f32 后舍入成 1.0。
    let args = json!({"artifact": big.clone(), "tuned": big.clone(), "rate": 0.999999999});
    let request = dispatch("wsp_dare_drop", args);
    let (response, bytes) = measure(|| server.dispatch(&request));
    let response = response.expect("response");
    let payload = text(&response["result"]);
    assert!(payload.contains("丢弃率 1"), "{payload}");
    assert!(
        bytes < 64 * 1024,
        "非法 DARE 参数不应先装载大工件，实际分配 {bytes} 字节"
    );
}
#[test]
fn r242_cli_task_scale_checks_oracle_and_lengths_before_tuned() {
    let dir = temp_dir("task-scale");
    let base = dir.join("base.wsp");
    let bad_oracle = dir.join("bad-oracle.json");
    let wrong_oracle = dir.join("wrong-oracle.json");
    fs::write(&base, to_wsp(&Net::zeros(&[2, 2]).expect("small"))).expect("write base");
    fs::write(&bad_oracle, r#"{"inputs":["x"],"outputs":["+"]}"#).expect("write oracle");
    fs::write(&wrong_oracle, r#"{"inputs":["++"],"outputs":["+"]}"#).expect("write oracle");
    let base = base.to_str().expect("base");
    let bad_oracle = bad_oracle.to_str().expect("oracle");
    let wrong_oracle = wrong_oracle.to_str().expect("oracle");
    let cases: Vec<(Vec<&str>, &str)> = vec![
        (
            vec!["task-scale", "missing-base-r58", "missing-tuned-r58", "--lambda", "1", "--oracle", bad_oracle],
            "三值",
        ),
        (
            vec!["task-scale", base, "missing-tuned-r58", "--layer-lambdas", "1,2"],
            "--layer-lambdas 需要 1 个",
        ),
        (
            vec!["task-scale", base, "missing-tuned-r58", "--lambda", "1", "--oracle", wrong_oracle],
            "output 长度 2，期望 1",
        ),
        (
            vec!["task-scale", base, "missing-tuned-r58", "--row-lambdas", "1"],
            "--row-lambdas 需要 2 个",
        ),
        (
            vec!["task-scale", base, "missing-tuned-r58", "--block-lambdas", "1,2", "--block-size", "1"],
            "--block-lambdas 需要 4 个",
        ),
    ];
    for (args, needle) in cases {
        let output = cli(&args);
        assert!(!output.status.success(), "args={args:?}");
        let stderr = stderr(&output);
        assert!(stderr.contains(needle), "args={args:?}: {stderr}");
        assert!(!stderr.contains("missing-tuned-r58"), "args={args:?}: {stderr}");
        assert!(!stderr.contains("missing-base-r58"), "args={args:?}: {stderr}");
    }
    let _ = fs::remove_dir_all(&dir);
}
#[test]
fn r243_mcp_task_scale_checks_lambda_lengths_before_tuned() {
    let server = Mcp::new();
    let _warm = call(&server, "wsp_stats", json!({}));
    let small = to_wsp(&Net::zeros(&[2, 2]).expect("small"));
    let big = big_artifact();
    for (args, needle) in [
        (
            json!({
                "base": small.clone(), "tuned": big.clone(),
                "layer_lambdas": [1.0, 2.0],
            }),
            "layer_lambdas 需要 1 个",
        ),
        (
            json!({
                "base": small.clone(), "tuned": big.clone(),
                "row_lambdas": [1.0],
            }),
            "row_lambdas 需要 2 个",
        ),
    ] {
        let request = dispatch("wsp_task_scale", args);
        let (response, bytes) = measure(|| server.dispatch(&request));
        let response = response.expect("response");
        let payload = text(&response["result"]);
        assert!(payload.contains(needle), "{payload}");
        assert!(
            bytes < 64 * 1024,
            "λ 长度不匹配不应先解析 tuned，实际分配 {bytes} 字节"
        );
    }
}
#[test]
fn r244_mcp_task_merge_rejects_bad_dare_rate_before_loading() {
    let server = Mcp::new();
    let _warm = call(&server, "wsp_stats", json!({}));
    let big = big_artifact();
    for (args, needle) in [
        (
            json!({"base": big.clone(), "tasks": ["w:missing"], "dare_rate": 0.999999999}),
            "丢弃率 1",
        ),
        (
            json!({
                "base": big.clone(), "tasks": ["w:missing"],
                "oracle": {"inputs": ["x"], "outputs": ["+"]},
                "tune_weights": true, "tune_with_dare": true, "dare_rate": 0.999999999,
            }),
            "丢弃率 1",
        ),
    ] {
        let request = dispatch("wsp_task_merge", args);
        let (response, bytes) = measure(|| server.dispatch(&request));
        let response = response.expect("response");
        let payload = text(&response["result"]);
        assert!(payload.contains(needle), "{payload}");
        assert!(
            bytes < 64 * 1024,
            "非法 DARE 丢弃率不应先装载基座，实际分配 {bytes} 字节"
        );
    }
}
#[test]
fn r245_cli_dare_drop_validates_options_and_oracle_before_loading() {
    let dir = temp_dir("dare");
    let bad_oracle = dir.join("bad-oracle.json");
    fs::write(&bad_oracle, r#"{"inputs":["x"],"outputs":["+"]}"#).expect("write oracle");
    let bad_oracle = bad_oracle.to_str().expect("path");
    let cases: Vec<(Vec<&str>, &str)> = vec![
        (
            vec!["dare-drop", "missing-a-r58.wsp", "--tuned", "missing-b-r58.wsp", "--rate", "1.5"],
            "丢弃率 1.5",
        ),
        (
            vec!["dare-drop", "missing-a-r58.wsp", "--tuned", "missing-b-r58.wsp", "--rate", "0.5", "--block", "0"],
            "DARE 块大小 0",
        ),
        (
            vec!["dare-drop", "missing-a-r58.wsp", "--tuned", "missing-b-r58.wsp", "--rate", "0.5", "--by-row", "--by-layer"],
            "只能给一个",
        ),
        (
            vec!["dare-drop", "missing-a-r58.wsp", "--tuned", "missing-b-r58.wsp", "--rate", "0.5", "--oracle", bad_oracle],
            "三值",
        ),
        (
            vec!["dare-drop", "missing-a-r58.wsp", "--tuned", "missing-b-r58.wsp", "--rate", "0.5", "--require-after"],
            "require_before/require_after 需要 oracle",
        ),
    ];
    for (args, needle) in cases {
        let output = cli(&args);
        assert!(!output.status.success(), "args={args:?}");
        let stderr = stderr(&output);
        assert!(stderr.contains(needle), "args={args:?}: {stderr}");
        assert!(!stderr.contains("missing-a-r58.wsp"), "args={args:?}: {stderr}");
    }
    let _ = fs::remove_dir_all(&dir);
}
#[test]
fn r246_cli_task_merge_validates_options_before_loading() {
    let dir = temp_dir("task-merge");
    let bad_oracle = dir.join("bad-oracle.json");
    fs::write(&bad_oracle, r#"{"inputs":["x"],"outputs":["+"]}"#).expect("write oracle");
    let bad_oracle = bad_oracle.to_str().expect("path");
    let cases: Vec<(Vec<&str>, &str)> = vec![
        (
            vec!["task-merge", "missing-a-r58", "missing-b-r58", "--dare-rate", "1.5"],
            "丢弃率 1.5",
        ),
        (
            vec!["task-merge", "missing-a-r58", "missing-b-r58", "--dare-rate", "0.5", "--dare-per-task", "0.5"],
            "只能给一个",
        ),
        (
            vec!["task-merge", "missing-a-r58", "missing-b-r58", "--tune-weights"],
            "--tune-weights 需要 --oracle",
        ),
        (
            vec!["task-merge", "missing-a-r58", "missing-b-r58", "--weight", "-1"],
            "权重",
        ),
        (
            vec!["task-merge", "missing-a-r58", "missing-b-r58", "--trim-margin", "-1"],
            "trim-margin",
        ),
        (
            vec!["task-merge", "missing-a-r58", "missing-b-r58", "--tune-weights", "--oracle", bad_oracle, "--tune-metric", "bogus"],
            "tune-metric",
        ),
        (
            vec!["task-merge", "missing-a-r58", "missing-b-r58", "--tune-weights", "--oracle", bad_oracle, "--tune-grid", "1,abc"],
            "tune-grid",
        ),
        (
            vec!["task-merge", "missing-a-r58", "missing-b-r58", "--tune-weights", "--oracle", bad_oracle],
            "三值",
        ),
    ];
    for (args, needle) in cases {
        let output = cli(&args);
        assert!(!output.status.success(), "args={args:?}");
        let stderr = stderr(&output);
        assert!(stderr.contains(needle), "args={args:?}: {stderr}");
        assert!(!stderr.contains("missing-a-r58"), "args={args:?}: {stderr}");
    }
    let _ = fs::remove_dir_all(&dir);
}
#[test]
fn r247_cli_payload_and_oracle_checks_precede_artifact_loads() {
    let dir = temp_dir("payload");
    let bad_patch = dir.join("bad-patch.json");
    let valid_patch = dir.join("valid-patch.json");
    let bad_script = dir.join("bad-script.json");
    let empty_script = dir.join("empty-script.json");
    let bad_oracle = dir.join("bad-oracle.json");
    fs::write(&bad_patch, r#"{"version":1,"edits":[{"type":"bogus"}]}"#).expect("write patch");
    fs::write(&valid_patch, r#"{"version":1,"edits":[]}"#).expect("write patch");
    fs::write(&bad_script, "{").expect("write script");
    fs::write(
        &empty_script,
        serde_json::to_string(&wire::script_to_value(&Script::sequence("empty", Vec::new()))).expect("script json"),
    )
    .expect("write script");
    fs::write(&bad_oracle, r#"{"inputs":["x"],"outputs":["+"]}"#).expect("write oracle");
    let p = |path: &std::path::Path| path.to_str().expect("path").to_string();
    let (bad_patch, valid_patch, bad_script, empty_script, bad_oracle) =
        (p(&bad_patch), p(&valid_patch), p(&bad_script), p(&empty_script), p(&bad_oracle));
    let cases: Vec<(Vec<String>, &str)> = vec![
        (
            vec!["script".into(), "missing-net-r58".into(), "--script".into(), bad_script, "--oracle".into(), bad_oracle.clone()],
            "bad-script",
        ),
        (
            vec!["script".into(), "missing-net-r58".into(), "--script".into(), empty_script, "--oracle".into(), bad_oracle.clone()],
            "三值",
        ),
        (
            vec!["patch".into(), "missing-net-r58".into(), "--patch".into(), bad_patch.clone(), "--oracle".into(), bad_oracle.clone()],
            "edit.op",
        ),
        (
            vec!["patch".into(), "missing-net-r58".into(), "--patch".into(), valid_patch.clone(), "--oracle".into(), bad_oracle.clone()],
            "三值",
        ),
        (
            vec!["patch".into(), "missing-net-r58".into(), "--patch".into(), valid_patch.clone(), "--require-before".into()],
            "--require-before/--require-after 需要 --oracle",
        ),
        (
            vec!["apply-candidate".into(), "missing-net-r58".into(), "--candidate".into(), bad_patch.clone()],
            "edit.op",
        ),
        (
            vec!["rebase".into(), "missing-target-r58".into(), "--base".into(), "missing-base-r58".into(), "--patch".into(), bad_patch, "--oracle".into(), bad_oracle.clone()],
            "edit.op",
        ),
        (
            vec!["transplant".into(), "missing-dest-r58".into(), "--from".into(), "missing-src-r58".into(), "--layer".into(), "0".into(), "--rows".into(), "0".into(), "--oracle".into(), bad_oracle.clone()],
            "三值",
        ),
        (
            vec!["explain".into(), "missing-net-r58".into(), "--oracle".into(), bad_oracle.clone(), "--sample".into(), "0".into()],
            "三值",
        ),
        (
            vec!["probe".into(), "missing-net-r58".into(), "--oracle".into(), bad_oracle.clone()],
            "三值",
        ),
        (
            vec!["localize".into(), "missing-net-r58".into(), "--oracle".into(), bad_oracle],
            "三值",
        ),
    ];
    for (args, needle) in cases {
        let refs: Vec<&str> = args.iter().map(String::as_str).collect();
        let output = cli(&refs);
        assert!(!output.status.success(), "args={args:?}");
        let stderr = stderr(&output);
        assert!(stderr.contains(needle), "args={args:?}: {stderr}");
        assert!(!stderr.contains("missing-net-r58"), "args={args:?}: {stderr}");
        assert!(!stderr.contains("missing-target-r58"), "args={args:?}: {stderr}");
        assert!(!stderr.contains("missing-dest-r58"), "args={args:?}: {stderr}");
    }
    let _ = fs::remove_dir_all(&dir);
}
