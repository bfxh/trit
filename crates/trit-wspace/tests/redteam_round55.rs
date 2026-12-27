//! 第五十五轮红队 R222–R226：证书/检查点校验先于克隆、行为行数上限、MCP 写工具参数前置与检查点状态预检。
use super::redteam_round53::measure;
use serde_json::{Value, json};
use trit_wspace::certify::apply_and_certify;
use trit_wspace::mcp::Mcp;
use trit_wspace::shard::{Checkpoint, ShardReplay};
use trit_wspace::wire::{self, behavior_from_value};
use trit_wspace::{Edit, Net, Oracle, Patch, Trit, to_wsp};

fn call(server: &Mcp, name: &str, args: Value) -> Value {
    let request = json!({
        "jsonrpc": "2.0", "id": 55, "method": "tools/call",
        "params": {"name": name, "arguments": args},
    });
    server.dispatch(&request).expect("response")["result"].clone()
}

fn text(result: &Value) -> String {
    result["content"][0]["text"]
        .as_str()
        .expect("text content")
        .to_string()
}

fn big_artifact() -> String {
    let net = Net::zeros(&[512, 512]).expect("large net");
    let text = to_wsp(&net);
    assert!(text.len() > 128 * 1024, "构造的验证工件应足够大");
    text
}

fn dispatch(name: &str, arguments: Value) -> Value {
    json!({
        "jsonrpc": "2.0", "id": 55, "method": "tools/call",
        "params": {"name": name, "arguments": arguments},
    })
}

#[test]
fn r222_apply_and_certify_validates_patch_before_cloning_net() {
    let base = Net::zeros(&[2000, 2000]).expect("large base");
    let patch = Patch::new(vec![Edit::SetTrit {
        layer: 99,
        row: 0,
        col: 0,
        to: Trit::Pos,
    }]);
    let keep = Oracle::new(vec![vec![Trit::Zero]], vec![vec![Trit::Zero]]).expect("keep oracle");
    let (result, bytes) = measure(|| {
        apply_and_certify(&base, &patch, &keep, None, &Default::default())
    });
    let error = result.expect_err("越界补丁应在克隆网络前拒绝");
    assert!(error.to_string().contains("编辑目标越界"), "{error}");
    assert!(
        bytes < 64 * 1024,
        "补丁校验失败前不应克隆整网，实际分配 {bytes} 字节"
    );
}

#[test]
fn r223_try_resume_validates_checkpoint_before_cloning_net_or_oracles() {
    let net = Net::zeros(&[2000, 2000]).expect("large net");
    let bad_counts = Checkpoint {
        shard: 1,
        entries: 1,
        head: 0,
        net: net.clone(),
        applied: 2,
        rolled_back: 0,
        skipped: 0,
        behavior_checked: 0,
        oracles: Vec::new(),
    };
    let (result, bytes) = measure(|| ShardReplay::try_resume(&bad_counts));
    let error = match result {
        Ok(_) => panic!("计数不一致的检查点应拒绝"),
        Err(error) => error,
    };
    assert!(error.to_string().contains("检查点计数"), "{error}");
    assert!(
        bytes < 64 * 1024,
        "计数校验前不应克隆整网，实际分配 {bytes} 字节"
    );

    let bad_oracle = Checkpoint {
        shard: 1,
        entries: 1,
        head: 0,
        net: Net::zeros(&[1, 1]).expect("net"),
        applied: 1,
        rolled_back: 0,
        skipped: 0,
        behavior_checked: 0,
        oracles: vec![json!({
            "inputs": [],
            "outputs": [],
            "blob": "x".repeat(2_000_000),
        })],
    };
    let (result, bytes) = measure(|| ShardReplay::try_resume(&bad_oracle));
    let error = match result {
        Ok(_) => panic!("畸形 oracle 表应拒绝"),
        Err(error) => error,
    };
    assert!(error.to_string().contains("验证集"), "{error}");
    assert!(
        bytes < 64 * 1024,
        "oracle 表校验前不应克隆 JSON 值，实际分配 {bytes} 字节"
    );
}

#[test]
fn r224_behavior_from_value_caps_output_rows() {
    let boundary = json!({"outputs": vec!["+"; 65_536]});
    let behavior = behavior_from_value(&boundary).expect("上限边界应接受");
    assert_eq!(behavior.outputs().len(), 65_536);
    let over = json!({"outputs": vec!["+"; 65_537]});
    let (result, bytes) = measure(|| behavior_from_value(&over));
    let error = result.expect_err("超限行为行数应拒绝");
    let message = error.to_string();
    assert!(
        message.contains("behavior outputs 行数 65537 超过上限 65536"),
        "{message}"
    );
    assert!(
        bytes < 64 * 1024,
        "超限 outputs 不应逐行物化 trit 行，实际分配 {bytes} 字节"
    );
}

#[test]
fn r225_mcp_write_tools_validate_arguments_before_loading_artifact() {
    let server = Mcp::new();
    let _warm = call(&server, "wsp_stats", json!({}));
    let artifact = big_artifact();
    let patch_request = dispatch(
        "wsp_patch",
        json!({
            "artifact": artifact,
            "patch": {
                "version": 1,
                "edits": [{"op": "set_trit", "layer": 0, "row": 0, "col": 0, "to": "x"}],
            },
        }),
    );
    let (response, bytes) = measure(|| server.dispatch(&patch_request).expect("response"));
    let result = response["result"].clone();
    assert_eq!(result["isError"], json!(true));
    let message = text(&result);
    assert!(message.contains("三值") || message.contains("trit"), "{message}");
    assert!(
        bytes < 64 * 1024,
        "wsp_patch 补丁解析失败前不应装载大工件，实际分配 {bytes} 字节"
    );

    let base = big_artifact();
    let merge_request = dispatch(
        "wsp_task_merge",
        json!({
            "base": base,
            "tasks": ["w:missing"],
            "weights": [1.0, 2.0],
        }),
    );
    let (response, bytes) = measure(|| server.dispatch(&merge_request).expect("response"));
    let result = response["result"].clone();
    assert_eq!(result["isError"], json!(true));
    let message = text(&result);
    assert!(
        message.contains("weights 数量 2 与 tasks 数量 1 不一致"),
        "{message}"
    );
    assert!(
        bytes < 64 * 1024,
        "wsp_task_merge 权重长度检查前不应装载 base，实际分配 {bytes} 字节"
    );

    let checkpoint_artifact = big_artifact();
    let checkpoint = json!({
        "version": 1,
        "shard": 1,
        "entries": 1,
        "head": "0000000000000000",
        "applied": 1,
        "rolled_back": 0,
        "skipped": 0,
        "behavior_checked": 0,
        "oracles": [],
        "artifact": checkpoint_artifact,
    });
    let conflict_request = dispatch(
        "wsp_audit_shards",
        json!({
            "shards": ["bad-shard"],
            "manifest": {},
            "checkpoint": checkpoint,
        }),
    );
    let (response, bytes) = measure(|| server.dispatch(&conflict_request).expect("response"));
    let result = response["result"].clone();
    assert_eq!(result["isError"], json!(true));
    let message = text(&result);
    assert!(message.contains("manifest 与 checkpoint 不能同时用"), "{message}");
    assert!(
        bytes < 64 * 1024,
        "互斥参数检查前不应解析 checkpoint 工件，实际分配 {bytes} 字节"
    );

    let missing = call(
        &server,
        "wsp_patch",
        json!({"artifact": "w:00000000000000000000", "patch": {"version": 1, "edits": []}}),
    );
    assert_eq!(missing["isError"], json!(true));
    let message = text(&missing);
    assert!(message.contains("artifact_ref 失效或不存在"), "{message}");
}

#[test]
fn r226_checkpoint_from_value_rejects_bad_state_before_oracle_parse() {
    let huge_input = "-".repeat(2_000_000);
    let value = json!({
        "version": 1,
        "shard": 2,
        "entries": 1,
        "head": "0000000000000000",
        "applied": 1,
        "rolled_back": 0,
        "skipped": 0,
        "behavior_checked": 0,
        "oracles": [{"inputs": [huge_input], "outputs": ["+"]}],
        "artifact": to_wsp(&Net::zeros(&[1, 1]).expect("small")),
    });
    let (result, bytes) = measure(|| wire::checkpoint_from_value(&value));
    let error = result.expect_err("分片数超过记录数应拒绝");
    let message = error.to_string();
    assert!(
        message.contains("checkpoint shard=2 超过 entries=1"),
        "{message}"
    );
    assert!(
        bytes < 64 * 1024,
        "状态不自洽时不应解析或克隆 oracle 表，实际分配 {bytes} 字节"
    );

    let shard_zero = json!({
        "version": 1,
        "shard": 0,
        "entries": 0,
        "head": "0000000000000000",
        "oracles": [{"inputs": ["-".repeat(2_000_000)], "outputs": ["+"]}],
        "artifact": to_wsp(&Net::zeros(&[1, 1]).expect("small")),
    });
    let (result, bytes) = measure(|| wire::checkpoint_from_value(&shard_zero));
    let error = result.expect_err("shard=0 不应带 oracle 表");
    assert!(error.to_string().contains("shard=0"), "{error}");
    assert!(
        bytes < 64 * 1024,
        "shard=0 带表应在解析 oracle 前拒绝，实际分配 {bytes} 字节"
    );
}
