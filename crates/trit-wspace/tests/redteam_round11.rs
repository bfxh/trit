//! 第十一轮红队回归 R44–R47：残差标志在线格式、校验和、差集与 JSON 索引中的盲区。

use trit_wspace::gauge::GaugeRule;
use trit_wspace::weight_program::{AcceptancePolicy, WeightProgram, apply_program};
use trit_wspace::wsp2::BlockIndex;
use trit_wspace::{
    Error, Layer, Net, Patch, checksum, from_wsp, from_wsp2, to_wsp, to_wsp2,
};

fn layer(rows: usize, cols: usize, trits: &[i8], bias: &[i8]) -> Layer {
    Layer::new(rows, cols, trits, bias).expect("测试层合法")
}

fn negate_program() -> WeightProgram {
    WeightProgram::gauge(GaugeRule::NegateRow { layer: 0, row: 0 })
}

#[test]
fn r44_wsp1_and_checksum_bind_residual_flag() {
    let plain = Net::new(vec![
        layer(2, 2, &[1, 0, 0, 1], &[0, 1]),
        layer(2, 2, &[1, 0, 0, 1], &[0, 0]),
    ])
    .expect("普通两层网");
    let residual = Net::new(vec![
        layer(2, 2, &[1, 0, 0, 1], &[0, 1]).residual(),
        layer(2, 2, &[1, 0, 0, 1], &[0, 0]),
    ])
    .expect("残差两层网");
    assert_ne!(
        checksum(&plain),
        checksum(&residual),
        "校验和必须区分相同权重但不同 resid 拓扑"
    );
    let text = to_wsp(&residual);
    assert!(text.contains("layer 0 resid\nscale"), "{text}");
    let parsed = from_wsp(&text).expect("带 resid 的 WSP1 应可解析");
    assert_eq!(parsed, residual, "WSP1 往返不得丢失 resid");
    assert_eq!(parsed.state_hash(), residual.state_hash());

    let program = negate_program();
    let mut plain_before = plain.clone();
    let report = apply_program(&mut plain_before, &program, &AcceptancePolicy::exact())
        .expect("普通网上的 NegateRow 程序");
    let certificate = report.certificate.expect("验收通过应生成证书");
    let plain_after = plain_before;
    let residual_before = residual.clone();
    let residual_after = Net::new(vec![
        plain_after.layers()[0].clone().residual(),
        plain_after.layers()[1].clone(),
    ])
    .expect("残差后网");
    let error = certificate
        .verify(&program, &residual_before, &residual_after)
        .expect_err("残差网上的同权重证书不能通过校验");
    assert!(error.to_string().contains("摘要"), "{error}");
    certificate
        .verify(&program, &plain, &plain_after)
        .expect("原普通网证书仍有效");
}

#[test]
fn r45_to_wsp2_rejects_residual_instead_of_dropping_flag() {
    let residual = Net::new(vec![layer(2, 2, &[1, 0, 0, 1], &[0, 1]).residual()])
        .expect("单层残差网");
    let error = to_wsp2(&residual).expect_err("WSP2 无 resid 位，必须拒绝而不是静默丢弃");
    assert!(error.to_string().contains("residual"), "{error}");

    let plain = Net::new(vec![layer(2, 2, &[1, 0, 0, 1], &[0, 1])]).expect("普通网");
    let bytes = to_wsp2(&plain).expect("普通网仍可写 WSP2");
    assert_eq!(from_wsp2(&bytes).expect("普通 WSP2 仍可读"), plain);
}

#[test]
fn r46_patch_diff_rejects_residual_mismatch() {
    let plain = Net::new(vec![layer(2, 2, &[1, 0, 0, 1], &[0, 1])]).expect("普通网");
    let residual = Net::new(vec![layer(2, 2, &[1, 0, 0, 1], &[0, 1]).residual()])
        .expect("残差网");
    let error = Patch::diff(&plain, &residual).expect_err("残差拓扑不同不能返回空补丁");
    assert!(error.to_string().contains("resid"), "{error}");
    assert!(matches!(error, Error::Wire(_)), "{error}");
    assert!(Patch::diff(&plain, &plain).expect("同网").is_empty());
}

#[test]
fn r47_index_from_json_enforces_max_layers_before_parsing() {
    let layers = serde_json::Value::Array(vec![serde_json::json!({}); 4097]);
    let value = serde_json::json!({
        "magic": "WSP2-IDX",
        "version": 1,
        "source_bytes": 0,
        "source_checksum": 0,
        "block_rows": 64,
        "layers": layers,
    });
    let error = BlockIndex::from_json(&value).expect_err("JSON 索引也必须限制 4096 层");
    assert!(error.to_string().contains("4096"), "{error}");
}