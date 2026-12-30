//! 权重程序协议：canonicalize 程序 → Exact 证书 → 事务提交/回滚与证书绑定检查。

use trit_wspace::gauge::{GaugeRule, canonicalize_with_rules};
use trit_wspace::{
    AcceptancePolicy, Behavior, CertificateLevel, Net, Oracle, ProgramStep, WeightProgram,
    apply_program,
};

fn sample_net() -> Net {
    Net::random(&[3, 4, 3, 2], 0).expect("random net")
}

fn probe(net: &Net) -> Oracle {
    Oracle::sampled_behavior(net, net.input_dim(), 32, 7).expect("probe")
}

#[test]
fn canonicalize_program_emits_exact_certificate_and_preserves_forward_bit_for_bit() {
    let before = sample_net();
    let canonical = canonicalize_with_rules(&before).expect("canonicalize");
    let program = WeightProgram::from_canonicalization(&canonical);
    assert_eq!(
        program.steps(),
        &[ProgramStep::Gauge(canonical.rule.clone())]
    );

    let probe = probe(&before);
    let policy = AcceptancePolicy::exact().with_probe(probe.clone());
    let mut net = before.clone();
    let report = apply_program(&mut net, &program, &policy).expect("apply program");

    assert!(report.accepted && report.committed && !report.rolled_back);
    assert_eq!(net, canonical.net, "程序执行结果应逐位等于规范网");
    let certificate = report.certificate.expect("exact certificate");
    assert_eq!(certificate.level, CertificateLevel::Exact);
    assert_eq!(certificate.forward_before, certificate.forward_after);
    assert_eq!(
        Behavior::of(&before, &probe).expect("before behavior"),
        Behavior::of(&net, &probe).expect("after behavior"),
        "前向输出必须逐位不变"
    );
    certificate
        .verify(&program, &before, &net)
        .expect("valid certificate");
}

#[test]
fn tampered_certificate_is_rejected() {
    let before = sample_net();
    let canonical = canonicalize_with_rules(&before).expect("canonicalize");
    let program = WeightProgram::from_canonicalization(&canonical);
    let mut net = before.clone();
    let report = apply_program(&mut net, &program, &AcceptancePolicy::exact()).expect("apply");
    let mut certificate = report.certificate.expect("certificate");

    let mut digest_tampered = certificate.clone();
    digest_tampered.after_digest ^= 1;
    assert!(
        digest_tampered.verify(&program, &before, &net).is_err(),
        "证书摘要被改必须被拒绝"
    );
    certificate.level = CertificateLevel::Local;
    assert!(
        certificate.verify(&program, &before, &net).is_err(),
        "证书级别被改必须被拒绝"
    );
}

#[test]
fn stale_weight_digest_is_rejected() {
    let before = sample_net();
    let canonical = canonicalize_with_rules(&before).expect("canonicalize");
    let program = WeightProgram::from_canonicalization(&canonical);
    let mut net = before.clone();
    let report = apply_program(&mut net, &program, &AcceptancePolicy::exact()).expect("apply");
    let certificate = report.certificate.expect("certificate");

    let stale = Net::random(&[3, 4, 3, 2], 99).expect("stale net");
    assert!(
        certificate.verify(&program, &before, &stale).is_err(),
        "执行后权重摘要过期必须被拒绝"
    );
    assert!(
        certificate.verify(&program, &stale, &net).is_err(),
        "执行前权重摘要过期必须被拒绝"
    );
}

#[test]
fn middle_step_out_of_bounds_rolls_back_whole_program() {
    let before = sample_net();
    let mut net = before.clone();
    let program = WeightProgram::new(
        "bad-second-step",
        vec![
            ProgramStep::Gauge(GaugeRule::SwapAdjacentRow { layer: 0, row: 0 }),
            ProgramStep::Gauge(GaugeRule::NegateRow { layer: 99, row: 0 }),
        ],
    );

    let result = apply_program(&mut net, &program, &AcceptancePolicy::exact());
    assert!(result.is_err(), "中间步骤越界必须报错");
    assert_eq!(net, before, "任一步失败不能留下半改状态");
}
