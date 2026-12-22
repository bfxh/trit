//! 第五十七轮红队 R234–R240：写工具 oracle/选择器/参数前置与任务 DARE 零丢弃克隆。

use super::redteam_round53::measure;
use serde_json::{Value, json};
use trit_wspace::mcp::Mcp;
use trit_wspace::{Edit, Net, Patch, Trit, task_merge, to_wsp};

fn dispatch(name: &str, arguments: Value) -> Value {
    json!({
        "jsonrpc": "2.0", "id": 57, "method": "tools/call",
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

#[test]
fn r234_write_tools_validate_oracle_before_loading_artifacts() {
    let server = Mcp::new();
    let _warm = call(&server, "wsp_stats", json!({}));
    let big = big_artifact();
    let bad_oracle = json!({"inputs": ["x"], "outputs": ["+"]});
    for (name, mut args) in [
        (
            "wsp_rebase",
            json!({
                "artifact": big.clone(), "base": big.clone(),
                "patch": {"version": 1, "edits": []},
            }),
        ),
        (
            "wsp_transplant",
            json!({
                "artifact": big.clone(), "source": big.clone(),
                "layer": 0, "rows": [0],
            }),
        ),
    ] {
        args["oracle"] = bad_oracle.clone();
        let request = dispatch(name, args);
        let (result, bytes) = measure(|| server.dispatch(&request));
        let response = result.expect("response");
        let payload = text(&response["result"]);
        assert!(
            payload.contains("验证集") || payload.contains("三值"),
            "{name}: {payload}"
        );
        assert!(
            bytes < 64 * 1024,
            "{name} 在解析 oracle 失败前不应装载大工件，实际分配 {bytes} 字节"
        );
    }
    let base = Net::zeros(&[2, 2]).expect("base");
    let mut target = base.clone();
    let conflict = Patch::new(vec![Edit::SetTrit {
        layer: 0,
        row: 0,
        col: 0,
        to: Trit::Neg,
    }]);
    Patch::new(vec![Edit::SetTrit {
        layer: 0,
        row: 0,
        col: 0,
        to: Trit::Pos,
    }])
    .apply(&mut target)
    .expect("target");
    for (extra, expect) in [
        (json!({"oracle": bad_oracle.clone()}), "三值"),
        (json!({"require_before": true}), "require_before/require_after 需要 oracle"),
    ] {
        let args = json!({
            "artifact": to_wsp(&target), "base": to_wsp(&base),
            "patch": trit_wspace::wire::patch_to_value(&conflict),
        });
        let mut args = args;
        for (key, value) in extra.as_object().expect("object") {
            args[key] = value.clone();
        }
        let result = call(&server, "wsp_rebase", args);
        let payload = text(&result);
        assert!(payload.contains(expect), "{payload}");
        assert!(!payload.contains("\"rejected\": true"), "{payload}");
    }
}

#[test]
fn r235_task_scale_validates_oracle_and_selectors_before_loading() {
    let server = Mcp::new();
    let _warm = call(&server, "wsp_stats", json!({}));
    let big = big_artifact();
    let bad_oracle = json!({"inputs": ["x"], "outputs": ["+"]});
    for (args, expect) in [
        (
            json!({
                "base": big.clone(), "tuned": big.clone(),
                "lambda": 1.0, "oracle": bad_oracle,
            }),
            "三值",
        ),
        (
            json!({
                "base": big.clone(), "tuned": big.clone(),
                "row_lambdas_map": {"bad": 1.0},
            }),
            "键 bad 需要 layer:row",
        ),
    ] {
        let request = dispatch("wsp_task_scale", args);
        let (result, bytes) = measure(|| server.dispatch(&request));
        let response = result.expect("response");
        let payload = text(&response["result"]);
        assert!(payload.contains(expect), "{payload}");
        assert!(
            bytes < 64 * 1024,
            "wsp_task_scale 在参数失败前不应装载大工件，实际分配 {bytes} 字节"
        );
    }
}

#[test]
fn r236_task_batch_count_cap_precedes_base_load() {
    let server = Mcp::new();
    let _warm = call(&server, "wsp_stats", json!({}));
    let big = big_artifact();
    let task_items = Value::Array(vec![json!("w:missing"); 1025]);
    for (name, args) in [
        (
            "wsp_task_merge",
            json!({"base": big.clone(), "tasks": task_items.clone()}),
        ),
        (
            "wsp_task_combine",
            json!({
                "base": big.clone(), "tasks": task_items.clone(),
                "lambdas": vec![1.0; 1025],
            }),
        ),
    ] {
        let request = dispatch(name, args);
        let (result, bytes) = measure(|| server.dispatch(&request));
        let response = result.expect("response");
        let payload = text(&response["result"]);
        assert!(payload.contains("tasks 数量 1025 超过上限 1024"), "{name}: {payload}");
        assert!(
            bytes < 64 * 1024,
            "{name} 在任务数超限前不应装载大工件，实际分配 {bytes} 字节"
        );
    }
}

#[test]
fn r237_task_numeric_arrays_reject_before_materializing_or_loading() {
    let server = Mcp::new();
    let _warm = call(&server, "wsp_stats", json!({}));
    let huge = Value::Array(vec![json!(1.0); 1_000_000]);
    for (name, args, expect) in [
        (
            "wsp_task_combine",
            json!({"base": "w:missing", "tasks": ["w:missing"], "lambdas": huge.clone()}),
            "lambdas 数量 1000000 与 tasks 数量 1 不一致",
        ),
        (
            "wsp_task_merge",
            json!({"base": "w:missing", "tasks": ["w:missing"], "weights": huge}),
            "weights 数量 1000000 与 tasks 数量 1 不一致",
        ),
    ] {
        let request = dispatch(name, args);
        let (result, bytes) = measure(|| server.dispatch(&request));
        let response = result.expect("response");
        let payload = text(&response["result"]);
        assert!(payload.contains(expect), "{name}: {payload}");
        assert!(
            bytes < 64 * 1024,
            "{name} 在长度不一致前不应把数组物化为 Vec<f32>，实际分配 {bytes} 字节"
        );
    }
    let request = dispatch(
        "wsp_task_merge",
        json!({
            "base": big_artifact(), "tasks": ["w:missing"], "weights": [1e308],
        }),
    );
    let (result, bytes) = measure(|| server.dispatch(&request));
    let response = result.expect("response");
    let payload = text(&response["result"]);
    assert!(payload.contains("有限非负数"), "{payload}");
    assert!(
        bytes < 64 * 1024,
        "权重 f32 溢出应在装载大工件前拒绝，实际分配 {bytes} 字节"
    );
}

#[test]
fn r238_audit_shards_mutex_precedes_cloning_shard_strings() {
    let server = Mcp::new();
    let _warm = call(&server, "wsp_stats", json!({}));
    let request = dispatch(
        "wsp_audit_shards",
        json!({
            "shards": ["x".repeat(1024 * 1024)],
            "manifest": {}, "checkpoint": {},
        }),
    );
    let (result, bytes) = measure(|| server.dispatch(&request));
    let response = result.expect("response");
    let payload = text(&response["result"]);
    assert!(payload.contains("manifest 与 checkpoint 不能同时用"), "{payload}");
    assert!(
        bytes < 64 * 1024,
        "互斥参数检查前不应克隆大分片文本，实际分配 {bytes} 字节"
    );
}

#[test]
fn r239_sparse_after_vote_zero_rate_consumes_combined() {
    let base = Net::zeros(&[200, 200]).expect("base");
    let mut tuned = base.clone();
    Patch::new(vec![Edit::SetTrit {
        layer: 0,
        row: 0,
        col: 0,
        to: Trit::Pos,
    }])
    .apply(&mut tuned)
    .expect("tuned");
    let task = trit_wspace::task::TaskVector::between(&base, &tuned).expect("task");
    let (result, bytes) = measure(|| {
        task_merge::merge_tasks_dare_report(&base, std::slice::from_ref(&task), 0.0, 7)
    });
    let (net, _) = result.expect("merge");
    let (expected, _) =
        task_merge::merge_tasks_weighted_report(&base, std::slice::from_ref(&task), &[1.0])
            .expect("expected");
    assert_eq!(net, expected);
    assert!(
        bytes < 500_000,
        "rate=0 不应额外克隆合并网络，实际分配 {bytes} 字节"
    );
}

#[test]
fn r240_task_merge_tune_options_reject_before_base_load() {
    let server = Mcp::new();
    let _warm = call(&server, "wsp_stats", json!({}));
    let big = big_artifact();
    let oracle = json!({"inputs": ["+"], "outputs": ["+"]});
    for (grid, expect) in [
        (json!([1e308]), "调权候选 inf 必须是有限非负数"),
        (json!([]), "grid 长度 0，期望 1"),
    ] {
        let request = dispatch(
            "wsp_task_merge",
            json!({
                "base": big.clone(), "tasks": ["w:missing"],
                "oracle": oracle.clone(), "tune_weights": true, "tune_grid": grid,
            }),
        );
        let (result, bytes) = measure(|| server.dispatch(&request));
        let response = result.expect("response");
        let payload = text(&response["result"]);
        assert!(payload.contains(expect), "{payload}");
        assert!(
            bytes < 64 * 1024,
            "调权参数失败前不应装载大工件或任务向量，实际分配 {bytes} 字节"
        );
    }
}
