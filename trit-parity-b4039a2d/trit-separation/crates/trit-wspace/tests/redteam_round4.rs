//! 第四轮红队回归：检查点状态绑定、oracle 预分配校验、gauge 递归深度、位宽 panic、CLI 非 UTF-8 与权重形状。

use serde_json::{Value, json};
use trit_wspace::audit::GENESIS;
use trit_wspace::gauge::{GaugeRule, normalize, normalize_rule};
use trit_wspace::gptq::quantize_grouped_bits;
use trit_wspace::mcp::Mcp;
use trit_wspace::safetensors::Weights;
use trit_wspace::shard::ShardReplay;
use trit_wspace::{AuditLog, Edit, Layer, Net, Patch, Trit, to_wsp, wire};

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
fn r19_checkpoint_state_must_match_shard_prefix() {
    let (base, shard) = one_shard();
    let mut replay = ShardReplay::new(&base);
    replay.push(&shard).expect("push");
    let checkpoint = replay.checkpoint();
    let mut server = Mcp::new();
    let ok = call(
        &mut server,
        "wsp_audit_shards",
        json!({"shards": [shard], "checkpoint": wire::checkpoint_to_value(&checkpoint)}),
    );
    assert_eq!(payload(&ok)["valid"], true, "{ok}");

    let mut tampered_net = wire::checkpoint_to_value(&checkpoint);
    tampered_net["artifact"] = json!(to_wsp(&base));
    let bad = call(
        &mut server,
        "wsp_audit_shards",
        json!({"shards": [shard], "checkpoint": tampered_net}),
    );
    assert_eq!(payload(&bad)["valid"], false, "tampered artifact accepted");

    let mut tampered_oracles = wire::checkpoint_to_value(&checkpoint);
    tampered_oracles["oracles"] = json!([{"inputs": [["+"]], "outputs": [["+"]]}]);
    let bad = call(
        &mut server,
        "wsp_audit_shards",
        json!({"shards": [shard], "checkpoint": tampered_oracles}),
    );
    assert_eq!(payload(&bad)["valid"], false, "tampered oracles accepted");

    let mut tampered_counters = wire::checkpoint_to_value(&checkpoint);
    tampered_counters["applied"] = json!(0);
    tampered_counters["skipped"] = json!(1);
    let bad = call(
        &mut server,
        "wsp_audit_shards",
        json!({"shards": [shard], "checkpoint": tampered_counters}),
    );
    assert_eq!(payload(&bad)["valid"], false, "tampered counters accepted");

    let zero = json!({
        "version": 1, "shard": 0, "entries": 0, "head": format!("{GENESIS:016x}"),
        "applied": 0, "rolled_back": 0, "skipped": 0, "behavior_checked": 0,
        "oracles": [{"inputs": [["+"]], "outputs": [["+"]]}], "artifact": to_wsp(&base),
    });
    let bad = call(
        &mut server,
        "wsp_audit_shards",
        json!({"shards": [shard], "checkpoint": zero}),
    );
    assert_eq!(payload(&bad)["valid"], false, "zero-shard oracles accepted");
}

#[test]
fn r20_domain_oracle_validates_table_before_expansion() {
    let tiny = json!({"domain": "boolean", "vars": 20, "table": ""});
    let error = wire::oracle_from_value(&tiny).unwrap_err();
    assert!(error.to_string().contains("表长度"), "{error}");
    let tiny3 = json!({"domain": "ternary", "vars": 10, "table": "+"});
    let error = wire::oracle_from_value(&tiny3).unwrap_err();
    assert!(error.to_string().contains("表长度"), "{error}");
    let oracle = wire::oracle_from_value(&json!({"domain": "boolean", "vars": 2, "table": "01x1"}))
        .expect("valid table");
    assert_eq!(oracle.inputs()[0], vec![Trit::Neg, Trit::Neg]);
    assert_eq!(oracle.inputs()[1], vec![Trit::Neg, Trit::Pos]);
    assert_eq!(oracle.inputs()[2], vec![Trit::Pos, Trit::Neg]);
    assert_eq!(oracle.outputs()[2], vec![Trit::Zero]);
    let bad = json!({"domain": "boolean", "vars": 2, "table": "01!0"});
    assert!(wire::oracle_from_value(&bad).is_err());
}

#[test]
fn r21_gauge_rule_parse_rejects_deep_nesting() {
    let n = 300;
    let text = format!("{}nop{}", "seq (".repeat(n), ") (nop)".repeat(n));
    let error = GaugeRule::parse(&text).unwrap_err();
    assert!(error.to_string().contains("嵌套"), "{error}");
    assert!(GaugeRule::parse("seq (nop) (negate-row 0 0)").is_ok());
}

fn descending_net(rows: usize) -> Net {
    let mut trits = Vec::with_capacity(rows * 2);
    for index in 0..rows {
        let second = if index < rows / 3 {
            1
        } else if index < (2 * rows) / 3 {
            0
        } else {
            -1
        };
        trits.push(1);
        trits.push(second);
    }
    Net::new(vec![
        Layer::new(rows, 2, &trits, &vec![0; rows]).expect("l0"),
        Layer::new(1, rows, &vec![0; rows], &[0]).expect("l1"),
    ])
    .expect("descending net")
}

fn rule_depth(rule: &GaugeRule) -> usize {
    match rule {
        GaugeRule::Seq { first, second } => 1 + rule_depth(first).max(rule_depth(second)),
        _ => 0,
    }
}

#[test]
fn r22_normalize_rule_is_balanced_and_bounded() {
    let net = descending_net(100);
    let rule = normalize_rule(&net).expect("normalize rule");
    let depth = rule_depth(&rule);
    assert!(depth <= 32, "unbalanced rule depth {depth}");
    assert!(normalize(&net).is_ok());
    let huge = descending_net(500);
    let error = normalize_rule(&huge).unwrap_err();
    assert!(error.to_string().contains("上限"), "{error}");
}

#[test]
fn r23_gptq_grouped_bits_rejects_invalid_bits() {
    let weight = vec![1.0f32; 4];
    let hessian = vec![1.0f32, 0.0, 0.0, 1.0];
    for bits in [0, 1, 9, 32] {
        let error = quantize_grouped_bits(&weight, 2, 2, &hessian, 1, bits).unwrap_err();
        assert!(error.to_string().contains("位宽"), "{error}");
    }
    assert!(quantize_grouped_bits(&weight, 2, 2, &hessian, 1, 2).is_ok());
}

#[cfg(unix)]
#[test]
fn r24_cli_rejects_non_utf8_args_without_panic() {
    use std::os::unix::ffi::OsStringExt;
    use std::process::Command;
    let output = Command::new(env!("CARGO_BIN_EXE_trit-wspace"))
        .arg(std::ffi::OsString::from_vec(vec![0xff, 0xfe]))
        .output()
        .expect("run cli");
    assert_eq!(output.status.code(), Some(1));
    let stderr = String::from_utf8_lossy(&output.stderr);
    assert!(stderr.contains("UTF-8"), "{stderr}");
    assert!(!stderr.contains("panicked"), "{stderr}");
}

#[test]
fn r25_weights_to_layer_validates_shape_before_slicing() {
    let short = Weights {
        rows: 2,
        cols: 3,
        values: vec![1.0; 5],
    };
    assert!(short.to_layer().is_err());
    let huge = Weights {
        rows: usize::MAX,
        cols: 2,
        values: Vec::new(),
    };
    assert!(huge.to_layer().is_err());
    let zero = Weights {
        rows: 0,
        cols: 2,
        values: Vec::new(),
    };
    assert!(zero.to_layer().is_err());
    let ok = Weights {
        rows: 1,
        cols: 2,
        values: vec![1.0, -1.0],
    };
    assert!(ok.to_layer().is_ok());
}
