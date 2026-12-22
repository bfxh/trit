//! 第四十九轮红队 R197–R199：标量 λ 批处理规模护栏、模式解析数量与哈希去重、
//! 层缩放对仅含 f32 偏置的越界层补齐校验。

use std::fs;
use std::process::Command;

use serde_json::{Map, Value, json};
use trit_wspace::mcp::Mcp;
use trit_wspace::{
    Error, Layer, Net, ScaleUnit, TaskVector, scale_task_layers, scale_task_units, to_wsp,
};

fn call(server: &Mcp, name: &str, args: Value) -> Value {
    let request = json!({
        "jsonrpc": "2.0", "id": 49, "method": "tools/call",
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

fn pattern_map(count: usize) -> Map<String, Value> {
    let mut map = Map::new();
    for row in 0..count {
        map.insert(format!("0:{row}"), json!(1.0));
    }
    map
}

#[test]
fn r197_scalar_task_scale_batch_is_bounded() {
    let small = Net::zeros(&[2, 2]).expect("small net");
    let server = Mcp::new();
    let artifact = to_wsp(&small);
    let too_many = call(
        &server,
        "wsp_task_scale",
        json!({
            "base": artifact.clone(),
            "tuned": artifact.clone(),
            "lambdas": vec![1.0; 257],
        }),
    );
    assert_eq!(too_many["isError"], json!(true), "{too_many}");
    let message = text(&too_many);
    assert!(
        message.contains("λ 扫描数量 257 超过上限 256"),
        "{message}"
    );

    let big = Net::zeros(&[141, 141]).expect("141x141 net");
    assert_eq!(big.layers()[0].rows() * big.layers()[0].cols(), 19_881);
    let big_artifact = to_wsp(&big);
    let over_work = call(
        &server,
        "wsp_task_scale",
        json!({
            "base": big_artifact.clone(),
            "tuned": big_artifact.clone(),
            "lambdas": vec![1.0; 51],
        }),
    );
    assert_eq!(over_work["isError"], json!(true), "{over_work}");
    let message = text(&over_work);
    assert!(
        message.contains("λ 扫描估计工作量") && message.contains("超过上限 1000000"),
        "{message}"
    );

    let at_budget = call(
        &server,
        "wsp_task_scale",
        json!({
            "base": big_artifact.clone(),
            "tuned": big_artifact,
            "lambdas": vec![1.0; 50],
        }),
    );
    assert_eq!(at_budget["isError"], json!(false), "{at_budget}");

    let dir = std::env::temp_dir().join(format!("trit-r197-{}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).expect("temp dir");
    let path = dir.join("base.wsp");
    fs::write(&path, to_wsp(&small)).expect("write artifact");
    let lambdas = vec!["1"; 257].join(",");
    let output = Command::new(env!("CARGO_BIN_EXE_trit-wspace"))
        .args([
            "task-scale",
            path.to_str().expect("path"),
            path.to_str().expect("path"),
            "--lambdas",
            &lambdas,
        ])
        .output()
        .expect("run cli");
    assert!(!output.status.success(), "CLI 257 个 λ 必须被护栏拒绝");
    let stderr = String::from_utf8_lossy(&output.stderr);
    assert!(stderr.contains("λ 扫描数量 257 超过上限 256"), "{stderr}");
    assert!(!stderr.contains("panicked"), "{stderr}");
    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn r198_unit_pattern_parser_caps_count_and_dedups_linearly() {
    let base = Net::zeros(&[1, 2]).expect("base net");
    let artifact = to_wsp(&base);
    let server = Mcp::new();
    let at_cap = call(
        &server,
        "wsp_task_scale",
        json!({
            "base": artifact.clone(),
            "tuned": artifact.clone(),
            "row_lambdas_patterns": pattern_map(4096),
        }),
    );
    assert_eq!(at_cap["isError"], json!(false), "{}", text(&at_cap));

    let over = call(
        &server,
        "wsp_task_scale",
        json!({
            "base": artifact.clone(),
            "tuned": artifact.clone(),
            "row_lambdas_patterns": pattern_map(4097),
        }),
    );
    assert_eq!(over["isError"], json!(true), "{over}");
    let message = text(&over);
    assert!(
        message.contains("模式数 4097 超过上限 4096"),
        "{message}"
    );

    let duplicate = call(
        &server,
        "wsp_task_scale",
        json!({
            "base": artifact.clone(),
            "tuned": artifact,
            "row_lambdas_patterns": {"0:0": 1.0, "00:0": 2.0},
        }),
    );
    assert_eq!(duplicate["isError"], json!(true), "{duplicate}");
    assert!(text(&duplicate).contains("重复"), "{duplicate}");
}

fn two_layer_bias_net(second: f32) -> Net {
    Net::new(vec![
        Layer::with_scales(1, 1, &[0], &[0], vec![1.0])
            .expect("layer 0")
            .with_bias_f32(vec![0.25])
            .expect("bias 0"),
        Layer::with_scales(1, 1, &[0], &[0], vec![1.0])
            .expect("layer 1")
            .with_bias_f32(vec![second])
            .expect("bias 1"),
    ])
    .expect("two-layer net")
}

#[test]
fn r199_layer_scale_rejects_missing_lambda_for_bias_only_layer() {
    let vector = TaskVector::between(&two_layer_bias_net(0.25), &two_layer_bias_net(0.75))
        .expect("task vector");
    assert!(vector.edits().is_empty());
    assert!(vector.scales().is_empty());
    assert_eq!(vector.bias_f32().len(), 1);
    assert_eq!(vector.bias_f32()[0].0, 1, "差分只在第 1 层 f32 偏置");

    let error = scale_task_layers(&vector, &[1.0]).expect_err("层 1 超出 lambdas 长度必须报 Shape");
    assert!(matches!(error, Error::Shape { .. }), "{error}");

    let unit_error =
        scale_task_units(&vector, &[1.0], &[], ScaleUnit::Layer).expect_err("单位层同样必须报 Shape");
    assert!(matches!(unit_error, Error::Shape { .. }), "{unit_error}");

    let kept = scale_task_layers(&vector, &[1.0, 1.0]).expect("补齐层 λ");
    assert_eq!(kept.bias_f32(), vector.bias_f32());
    let dropped = scale_task_layers(&vector, &[1.0, 0.0]).expect("层 1 λ=0");
    assert!(dropped.bias_f32().is_empty());

    let units_kept =
        scale_task_units(&vector, &[1.0, 1.0], &[], ScaleUnit::Layer).expect("补齐单位层 λ");
    assert_eq!(units_kept.bias_f32(), vector.bias_f32());
    let units_dropped = scale_task_units(&vector, &[1.0, 0.0], &[], ScaleUnit::Layer).expect("层 1 λ=0");
    assert!(units_dropped.bias_f32().is_empty());
}