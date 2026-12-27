//! 第二十三轮红队回归 R94–R98：差分溢出、残差移植、bias_f32 三方分类与 MCP 工件状态。

use serde_json::{Value, json};
use trit_wspace::delta;
use trit_wspace::mcp::Mcp;
use trit_wspace::rebase::rebase;
use trit_wspace::safetensors::Weights;
use trit_wspace::{Edit, Error, Layer, Net, Patch, Trit, to_wsp, transplant_units, wire};

fn call(server: &Mcp, name: &str, args: Value) -> Value {
    let request = json!({
        "jsonrpc": "2.0", "id": 7, "method": "tools/call",
        "params": {"name": name, "arguments": args},
    });
    server.dispatch(&request).expect("response")["result"].clone()
}

fn payload(result: &Value) -> Value {
    let raw = result["content"][0]["text"].as_str().expect("text");
    serde_json::from_str(raw).expect("payload")
}

fn one_layer(scale: f32) -> Net {
    Net::new(vec![
        Layer::with_scales(1, 1, &[1], &[0], vec![scale]).expect("one layer"),
    ])
    .expect("one-layer net")
}

#[test]
fn r94_diff_weights_keeps_overflowing_importance() {
    let base = Weights {
        rows: 1,
        cols: 4,
        values: vec![2.0e38, 0.0, 0.0, 0.0],
    };
    let tuned = Weights {
        rows: 1,
        cols: 4,
        values: vec![-2.0e38, 0.0, 0.0, 0.0],
    };
    let base_bias = [2.0e38];
    let tuned_bias = [-2.0e38];
    let (patch, mut net, stats) = delta::diff_weights(
        &base,
        &tuned,
        Some(&base_bias),
        Some(&tuned_bias),
        1.0,
    )
    .expect("diff");
    assert_eq!(stats.changed_trits, 1);
    assert_eq!(stats.changed_bias, 1);
    assert_eq!(stats.kept_trits, 1);
    assert_eq!(stats.kept_bias, 1);
    patch.apply(&mut net).expect("apply");
    let layer = net.layer(0).expect("layer");
    assert_eq!(layer.trit(0, 0), Some(Trit::Neg));
    assert_eq!(layer.bias_trit(0), Some(Trit::Neg));
}

#[test]
fn r95_transplant_rejects_residual_layer() {
    let source = Net::new(vec![
        Layer::new(2, 2, &[1, 0, 0, 1], &[0, 0])
            .expect("source hidden")
            .residual(),
        Layer::new(1, 2, &[1, 1], &[0]).expect("source out"),
    ])
    .expect("source");
    let dest = Net::new(vec![
        Layer::new(2, 2, &[1, 1, 1, 1], &[0, 0])
            .expect("dest hidden")
            .residual(),
        Layer::new(1, 2, &[1, 1], &[0]).expect("dest out"),
    ])
    .expect("dest");
    let error = transplant_units(&source, &dest, 0, &[0]).expect_err("残差层不能移植单元");
    assert!(matches!(error, Error::Wire(_)), "{error}");
}

#[test]
fn r96_rebase_row_and_bias_classification_tracks_bias_f32() {
    let base = Net::new(vec![
        Layer::new(2, 1, &[1, 1], &[0, 0])
            .expect("swap base")
            .with_bias_f32(vec![1.0, 2.0])
            .expect("swap base f32"),
    ])
    .expect("swap base net");
    let target = Net::new(vec![
        Layer::new(2, 1, &[1, 1], &[0, 0])
            .expect("swap target")
            .with_bias_f32(vec![9.0, 2.0])
            .expect("swap target f32"),
    ])
    .expect("swap target net");
    let swap = Patch::new(vec![Edit::SwapRows { layer: 0, a: 0, b: 1 }]);
    let report = rebase(&base, &target, &swap, false).expect("rebase swap");
    assert!(report.rejected);
    assert_eq!(report.conflicts.len(), 1);

    let base = Net::new(vec![
        Layer::new(1, 1, &[1], &[1])
            .expect("negate base")
            .with_bias_f32(vec![2.0])
            .expect("negate base f32"),
    ])
    .expect("negate base net");
    let target = Net::new(vec![
        Layer::new(1, 1, &[-1], &[-1])
            .expect("negate target")
            .with_bias_f32(vec![2.0])
            .expect("negate target f32"),
    ])
    .expect("negate target net");
    let negate = Patch::new(vec![Edit::NegateRow { layer: 0, row: 0 }]);
    let report = rebase(&base, &target, &negate, false).expect("rebase negate");
    assert!(report.rejected);
    assert_eq!(report.conflicts.len(), 1);

    let base = Net::new(vec![
        Layer::new(1, 1, &[1], &[0])
            .expect("bias base")
            .with_bias_f32(vec![3.0])
            .expect("bias base f32"),
    ])
    .expect("bias base net");
    let target = Net::new(vec![
        Layer::new(1, 1, &[1], &[0])
            .expect("bias target")
            .with_bias_f32(vec![4.0])
            .expect("bias target f32"),
    ])
    .expect("bias target net");
    let set_bias = Patch::new(vec![Edit::SetBias { layer: 0, row: 0, to: Trit::Pos }]);
    let report = rebase(&base, &target, &set_bias, false).expect("rebase bias");
    assert!(report.rejected);
    assert_eq!(report.conflicts.len(), 1);
}

#[test]
fn r97_scale_only_patch_passes_structural_verification() {
    let server = Mcp::new();
    let artifact = to_wsp(&one_layer(1.0));
    let patch = json!({"version": 1, "edits": [{"op": "set_scale", "layer": 0, "row": 0, "to": 2.0}]});
    let result = call(
        &server,
        "wsp_patch",
        json!({"artifact": artifact, "patch": patch}),
    );
    assert_eq!(result["isError"], false, "{result}");
    let value = payload(&result);
    assert_eq!(value["verification"]["ok"], true, "{}", value["verification"]);
    let structural = &value["verification"]["structural"];
    assert_eq!(structural["state_changed"], true);
    assert_ne!(structural["before_state"], structural["after_state"]);
    assert_eq!(
        structural["after_state"],
        json!(format!("{:016x}", trit_wspace::checksum(&one_layer(2.0))))
    );
    let summary = wire::net_summary(&one_layer(2.0));
    assert_eq!(value["summary"]["state"], summary["state"]);
    assert_eq!(summary["state"], summary["checksum"]);
    assert_eq!(
        summary["behavior_state"],
        json!(format!("{:016x}", one_layer(2.0).state_hash()))
    );
}

#[test]
fn r98_expect_state_detects_scale_only_stale_artifact() {
    let server = Mcp::new();
    let original = to_wsp(&one_layer(1.0));
    let read = payload(&call(&server, "wsp_read", json!({"artifact": original})));
    let state = read["summary"]["behavior_state"]
        .as_str()
        .expect("behavior_state")
        .to_string();
    assert_eq!(read["summary"]["checksum"], read["summary"]["state"]);
    assert_ne!(read["summary"]["state"], json!(state));
    let advanced = to_wsp(&one_layer(2.0));
    let patch = json!({"version": 1, "edits": [{"op": "set_trit", "layer": 0, "row": 0, "col": 0, "to": "0"}]});
    let result = call(
        &server,
        "wsp_patch",
        json!({"artifact": advanced, "patch": patch, "expect_state": state}),
    );
    assert_eq!(result["isError"], true, "过期 state 必须被拒绝：{result}");
    assert_eq!(payload(&result)["error"]["code"], "state_mismatch");
}