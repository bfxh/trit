//! 第三十七轮红队回归 R155–R158：检查点可选计数错类型、模式段数、任务缩放选择器重复坐标，
//! 以及 safetensors 有限大权重三值化溢出与非有限前置校验。

use serde_json::{Value, json};
use trit_wspace::mcp::Mcp;
use trit_wspace::safetensors::Weights;
use trit_wspace::shard::Checkpoint;
use trit_wspace::{
    Error, Net, TaskVector, Trit, UnitPart, UnitPattern, scale_task_blocks_patterns,
    scale_task_rows_patterns, to_wsp, wire,
};

fn call(server: &Mcp, name: &str, args: Value) -> Value {
    let request = json!({
        "jsonrpc": "2.0", "id": 37, "method": "tools/call",
        "params": {"name": name, "arguments": args},
    });
    let response = server.dispatch(&request).expect("response");
    response["result"].clone()
}

fn text(result: &Value) -> String {
    result["content"][0]["text"]
        .as_str()
        .expect("text content")
        .to_string()
}

#[test]
fn r155_checkpoint_optional_counts_reject_wrong_types() {
    let base = wire::checkpoint_to_value(&Checkpoint {
        shard: 0,
        entries: 0,
        head: 0,
        net: Net::zeros(&[1, 1]).expect("net"),
        applied: 0,
        rolled_back: 0,
        skipped: 0,
        behavior_checked: 0,
        oracles: Vec::new(),
    });
    for (name, bad) in [
        ("applied", json!("坏")),
        ("rolled_back", json!(-1)),
        ("skipped", json!(true)),
        ("behavior_checked", json!(1.5)),
    ] {
        let mut value = base.clone();
        value[name] = bad;
        let error = wire::checkpoint_from_value(&value).expect_err("可选计数错类型应拒绝");
        assert!(matches!(error, Error::Wire(_)), "{name}: {error}");
        assert!(error.to_string().contains(name), "{name}: {error}");
        assert!(error.to_string().contains("非负整数"), "{name}: {error}");
    }
    let mut legacy = base;
    for name in ["applied", "rolled_back", "skipped", "behavior_checked"] {
        legacy.as_object_mut().expect("object").remove(name);
    }
    let parsed = wire::checkpoint_from_value(&legacy).expect("缺失可选计数仍兼容按 0");
    assert_eq!((parsed.applied, parsed.rolled_back, parsed.skipped, parsed.behavior_checked), (0, 0, 0, 0));
}

#[test]
fn r156_pattern_arity_rejected_for_direct_api() {
    let base = Net::zeros(&[2, 2]).expect("base");
    let vector = TaskVector::between(&base, &base).expect("empty vector");
    let row = UnitPattern {
        parts: vec![UnitPart::Any],
        lambda: 1.0,
    };
    let error = scale_task_rows_patterns(&vector, &[row]).expect_err("行模式缺段应拒绝");
    assert!(matches!(error, Error::Wire(_)), "{error}");
    assert!(error.to_string().contains("需要 2 段"), "{error}");
    assert!(error.to_string().contains("得到 1 段"), "{error}");

    let block = UnitPattern {
        parts: vec![UnitPart::Any, UnitPart::Any],
        lambda: 1.0,
    };
    let error = scale_task_blocks_patterns(&vector, &[block], 1).expect_err("块模式缺段应拒绝");
    assert!(matches!(error, Error::Wire(_)), "{error}");
    assert!(error.to_string().contains("需要 3 段"), "{error}");
    assert!(error.to_string().contains("得到 2 段"), "{error}");

    let legal = UnitPattern {
        parts: vec![UnitPart::Any, UnitPart::Any],
        lambda: 1.0,
    };
    assert!(scale_task_rows_patterns(&vector, &[legal]).is_ok());
}

#[test]
fn r157_task_scale_rejects_duplicate_normalized_selectors() {
    let base = Net::zeros(&[1, 2]).expect("base");
    let tuned = Net::zeros(&[1, 2]).expect("tuned");
    let server = Mcp::new();
    let artifact = to_wsp(&base);
    let cases = [
        (
            "同一坐标",
            json!({"base": artifact.clone(), "tuned": to_wsp(&tuned), "row_lambdas_map": {"0:0": 0.0, "00:0": 1.0}}),
        ),
        (
            "同一坐标",
            json!({"base": artifact.clone(), "tuned": to_wsp(&tuned), "block_lambdas_map": {"0:0:0": 0.0, "00:0:0": 1.0}, "block_size": 1}),
        ),
        (
            "重复",
            json!({"base": artifact.clone(), "tuned": to_wsp(&tuned), "row_lambdas_patterns": {"0:0": 0.0, "00:0": 1.0}}),
        ),
    ];
    for (needle, args) in cases {
        let result = call(&server, "wsp_task_scale", args.clone());
        assert_eq!(result["isError"], json!(true), "{args} -> {result}");
        assert!(text(&result).contains(needle), "{result}");
    }
    let ok = call(
        &server,
        "wsp_task_scale",
        json!({"base": artifact, "tuned": to_wsp(&tuned), "row_lambdas_map": {"0:0": 0.0}}),
    );
    assert_eq!(ok["isError"], json!(false), "{ok}");
}

#[test]
fn r158_weights_to_layer_handles_large_finite_and_rejects_nonfinite() {
    let huge = Weights {
        rows: 1,
        cols: 2,
        values: vec![f32::MAX, f32::MAX],
    };
    let layer = huge.to_layer().expect("有限大权重应能三值化");
    assert_eq!(layer.scale(0), Some(f32::MAX));
    assert_eq!(layer.trit(0, 0), Some(Trit::Pos));

    for bad in [f32::NAN, f32::INFINITY, f32::NEG_INFINITY] {
        let weights = Weights {
            rows: 1,
            cols: 2,
            values: vec![bad, 1.0],
        };
        let error = weights.to_layer().expect_err("非有限权重应拒绝");
        assert!(matches!(error, Error::Wire(_)), "{bad}: {error}");
        assert!(error.to_string().contains("非有限"), "{bad}: {error}");
    }
    let finite = Weights {
        rows: 1,
        cols: 2,
        values: vec![1.0, -1.0],
    };
    for bad in [f32::NAN, f32::INFINITY] {
        let error = finite
            .to_layer_with_bias(Some(&[bad]))
            .expect_err("非有限偏置应拒绝");
        assert!(matches!(error, Error::Wire(_)), "{bad}: {error}");
        assert!(error.to_string().contains("bias"), "{bad}: {error}");
        assert!(error.to_string().contains("非有限"), "{bad}: {error}");
    }
}