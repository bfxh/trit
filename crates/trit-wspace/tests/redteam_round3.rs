//! 第三轮红队回归：分类矩阵放大、采样分配、manifest 计数溢出、MCP 分页溢出、检查点计数与前缀绕过。

use serde_json::{Value, json};
use trit_wspace::audit::GENESIS;
use trit_wspace::certify::behavior_set;
use trit_wspace::manifest::{ManifestShard, ShardManifest, text_digest};
use trit_wspace::mcp::Mcp;
use trit_wspace::{AuditLog, Edit, Layer, Net, Oracle, Patch, Trit, to_wsp, wire};

fn xor_net() -> Net {
    Net::new(vec![
        Layer::new(2, 2, &[-1, -1, -1, -1], &[-1, 1]).expect("l0"),
        Layer::new(1, 2, &[-1, 1], &[-1]).expect("l1"),
    ])
    .expect("xor net")
}

fn call(server: &mut Mcp, name: &str, args: Value) -> Value {
    let request = json!({
        "jsonrpc": "2.0", "id": 7, "method": "tools/call",
        "params": {"name": name, "arguments": args},
    });
    let response = server.dispatch(&request).expect("response");
    response["result"].clone()
}

#[rustfmt::skip] fn payload(result: &Value) -> Value {
    let raw = result["content"][0]["text"].as_str().expect("text").to_string();
    serde_json::from_str(&raw).unwrap_or_else(|error| panic!("payload: {error}; raw={raw}"))
}

#[rustfmt::skip] fn one_shard() -> (Net, String) {
    let base = xor_net();
    let patch = Patch::new(vec![Edit::SetTrit {
        layer: 0,
        row: 0,
        col: 0,
        to: Trit::Zero,
    }]);
    let mut after = base.clone();
    patch.apply(&mut after).expect("apply");
    let mut log = AuditLog::new();
    log.record("edit", &base, &after, patch, true, false).expect("record");
    let mut server = Mcp::new();
    let split = payload(&call(
        &mut server,
        "wsp_shard",
        json!({"log": log.to_jsonl(), "size": 1}),
    ));
    (base, split["shards"][0].as_str().expect("shard").to_string())
}

#[test]
fn r13_classification_rejects_quadratic_confusion_alloc() {
    let n = 1025;
    let layer = Layer::new(n, 1, &vec![-1; n], &vec![0; n]).expect("layer");
    let net = Net::new(vec![layer]).expect("net");
    let oracle = Oracle::new(vec![vec![Trit::Pos]], vec![vec![Trit::Pos; n]]).expect("oracle");
    assert!(trit_wspace::eval::evaluate(&net, &oracle).is_err());
    assert!(wire::classification_value(&net, &oracle).is_err());
}

#[test]
fn r14_sampled_behavior_rejects_unbounded_samples() {
    let net = xor_net();
    assert!(behavior_set(&net, usize::MAX, 7).is_err());
    assert!(Oracle::sampled_behavior(&net, 2, usize::MAX, 7).is_err());
}

#[test]
fn r15_manifest_text_count_overflow_returns_error() {
    let manifest = ShardManifest {
        version: 1,
        entries: usize::MAX,
        head: 0xfeed,
        shards: vec![
            ManifestShard {
                shard: 0,
                file: None,
                first_seq: 0,
                count: usize::MAX,
                head: 0xfeed,
                digest: text_digest("a"),
            },
            ManifestShard {
                shard: 1,
                file: None,
                first_seq: usize::MAX,
                count: 1,
                head: 0xfeed,
                digest: text_digest("b"),
            },
        ],
    };
    assert!(manifest.verify_texts(&["a".into(), "b".into()]).is_err());
    let mut server = Mcp::new();
    let result = call(
        &mut server,
        "wsp_audit_shards",
        json!({"shards": ["a", "b"], "manifest": manifest.to_value()}),
    );
    assert_eq!(payload(&result)["valid"], false);
}

#[test]
#[rustfmt::skip] fn r16_mcp_shard_start_limit_overflow() {
    let base = xor_net();
    let patch = Patch::new(vec![Edit::SetTrit {
        layer: 0,
        row: 0,
        col: 0,
        to: Trit::Zero,
    }]);
    let mut after = base.clone();
    patch.apply(&mut after).expect("apply");
    let mut log = AuditLog::new();
    log.record("edit", &base, &after, patch, true, false).expect("record");
    let mut server = Mcp::new();
    let result = call(
        &mut server,
        "wsp_shard",
        json!({"log": log.to_jsonl(), "size": 1, "start": 1, "limit": usize::MAX}),
    );
    assert_eq!(result["isError"], false, "{result}");
    let value = payload(&result);
    assert_eq!(value["valid"], true);
    assert!(value["shards"].as_array().expect("shards").is_empty());
}

#[test]
fn r17_checkpoint_counter_overflow_rejected() {
    let (base, shard) = one_shard();
    let checkpoint = json!({
        "version": 1, "shard": 0, "entries": 0,
        "head": format!("{GENESIS:016x}"),
        "applied": usize::MAX, "rolled_back": 0, "skipped": 0, "behavior_checked": 0,
        "oracles": [], "artifact": to_wsp(&base),
    });
    let mut server = Mcp::new();
    let result = call(
        &mut server,
        "wsp_audit_shards",
        json!({"shards": [shard], "checkpoint": checkpoint}),
    );
    assert_eq!(result["isError"], true, "{result}");
}

#[test]
fn r18_checkpoint_past_end_rejected() {
    let (base, shard) = one_shard();
    let checkpoint = json!({
        "version": 1, "shard": 99, "entries": 12345,
        "head": format!("{GENESIS:016x}"),
        "applied": 12345, "rolled_back": 0, "skipped": 0, "behavior_checked": 0,
        "oracles": [], "artifact": to_wsp(&base),
    });
    let mut server = Mcp::new();
    let result = call(
        &mut server,
        "wsp_audit_shards",
        json!({"shards": [shard], "checkpoint": checkpoint}),
    );
    let value = payload(&result);
    assert_eq!(value["valid"], false, "{value}");
}
