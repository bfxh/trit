//! 第五轮红队回归：权重程序语义步骤的重复索引分配放大、层面积溢出与手工深 `Seq` 递归守卫。

use trit_wspace::gauge::GaugeRule;
use trit_wspace::{
    AcceptancePolicy, CertificateLevel, Layer, LowRankGate, Net, Oracle, ProbeRule, ProgramStep,
    Trit, WeightProgram, apply_program,
};

fn tiny_net() -> Net {
    Net::new(vec![
        Layer::new(1, 1, &[0], &[0]).expect("hidden"),
        Layer::new(1, 1, &[0], &[0]).expect("readout"),
    ])
    .expect("net")
}

#[test]
fn r26_low_rank_gate_duplicate_rows_and_cols_are_deduplicated() {
    let before = tiny_net();
    let oracle = Oracle::new(vec![vec![Trit::Pos]], vec![vec![Trit::Zero]]).expect("oracle");
    let policy = AcceptancePolicy {
        require: CertificateLevel::Empirical,
        probe: Some(oracle),
        probe_rule: ProbeRule::NonRegression,
    };
    let program = WeightProgram::new(
        "dup-rows-cols",
        vec![ProgramStep::LowRankGate(LowRankGate {
            layer: 0,
            rows: vec![0; 1024],
            cols: vec![0; 1024],
            to: Trit::Zero,
        })],
    );
    let mut net = before.clone();
    let report = apply_program(&mut net, &program, &policy).expect("duplicate gate should apply");
    assert!(report.accepted && report.committed, "{report:?}");
    let unique = WeightProgram::new(
        "unique",
        vec![ProgramStep::LowRankGate(LowRankGate {
            layer: 0,
            rows: vec![0],
            cols: vec![0],
            to: Trit::Zero,
        })],
    );
    let mut expected = before.clone();
    let report = apply_program(&mut expected, &unique, &policy).expect("unique gate");
    assert!(report.accepted);
    assert_eq!(net, expected, "duplicate indices must be idempotent");
}

#[test]
fn r27_layer_area_checked_mul() {
    let overflow_rows = 2usize;
    let overflow_cols = usize::MAX / 2 + 1;
    let error = Layer::new(overflow_rows, overflow_cols, &[], &[0, 0])
        .expect_err("area overflow must be rejected");
    assert!(error.to_string().contains("面积溢出"), "{error}");
    let error = Layer::with_scales(usize::MAX, 2, &[], &[], Vec::new())
        .expect_err("area overflow must be rejected");
    assert!(error.to_string().contains("面积溢出"), "{error}");
    let error = Layer::zeros(usize::MAX, 2).expect_err("zeros area overflow must be rejected");
    assert!(error.to_string().contains("面积溢出"), "{error}");
}

#[test]
fn r28_manual_deep_seq_is_rejected_without_stack_recursion() {
    let mut rule = GaugeRule::Nop;
    for _ in 0..130 {
        rule = GaugeRule::Seq {
            first: Box::new(rule),
            second: Box::new(GaugeRule::Nop),
        };
    }
    let before = tiny_net();
    let error = rule
        .check(&before)
        .expect_err("deep manual rule must be rejected");
    assert!(error.to_string().contains("嵌套超过上限"), "{error}");
    let mut net = before.clone();
    let error = rule
        .apply(&mut net)
        .expect_err("deep manual rule must be rejected");
    assert!(error.to_string().contains("嵌套超过上限"), "{error}");
    assert_eq!(net, before);

    let program = WeightProgram::new("deep", vec![ProgramStep::Gauge(rule)]);
    let _digest = program.digest();
    let mut net = before.clone();
    let error = apply_program(&mut net, &program, &AcceptancePolicy::exact())
        .expect_err("deep manual rule must be rejected");
    assert!(error.to_string().contains("嵌套超过上限"), "{error}");
    assert_eq!(net, before);
}
