//! 第二批语义步骤：ReadoutEdit（Local）与 LowRankGate（Empirical）的验收协议。

use trit_wspace::{
    AcceptancePolicy, CertificateLevel, Layer, LowRankGate, Net, Oracle, ProgramStep, ReadoutEdit,
    Trit, WeightProgram, apply_program,
};

fn readout_net() -> Net {
    Net::new(vec![
        Layer::new(1, 1, &[1], &[0]).expect("hidden"),
        Layer::new(1, 1, &[1], &[0]).expect("readout"),
    ])
    .expect("net")
}

fn readout_program(to: Trit) -> WeightProgram {
    WeightProgram::new(
        "readout-edit",
        vec![ProgramStep::ReadoutEdit(ReadoutEdit {
            class: 0,
            feature: 0,
            to,
        })],
    )
}

#[test]
fn readout_edit_accepts_at_local_and_rejects_exact() {
    let before = readout_net();
    let program = readout_program(Trit::Neg);
    assert_eq!(program.level(), CertificateLevel::Local);

    let mut net = before.clone();
    let report = apply_program(&mut net, &program, &AcceptancePolicy::local()).expect("apply");
    assert!(report.accepted && report.committed && !report.rolled_back);
    let certificate = report.certificate.expect("local certificate");
    assert_eq!(certificate.level, CertificateLevel::Local);
    assert_eq!(certificate.forward_before, None);
    certificate
        .verify(&program, &before, &net)
        .expect("valid local certificate");
    assert_eq!(net.forward(&[Trit::Pos]).expect("forward"), vec![Trit::Neg]);

    let mut strict = before.clone();
    let rejected =
        apply_program(&mut strict, &program, &AcceptancePolicy::exact()).expect("evaluate");
    assert!(!rejected.accepted && !rejected.committed && rejected.rolled_back);
    assert_eq!(strict, before, "Exact 策略拒绝后网络必须原样回滚");
    assert_eq!(
        rejected.certificate.expect("certificate").level,
        CertificateLevel::Local
    );
}

#[test]
fn local_probe_rejects_regression_and_rolls_back() {
    let before = readout_net();
    let probe = Oracle::new(
        vec![vec![Trit::Neg], vec![Trit::Pos]],
        vec![vec![Trit::Neg], vec![Trit::Pos]],
    )
    .expect("oracle");
    let program = readout_program(Trit::Neg);
    let policy = AcceptancePolicy::local().with_probe(probe);

    let mut net = before.clone();
    let report = apply_program(&mut net, &program, &policy).expect("evaluate");
    assert!(!report.accepted && !report.committed && report.rolled_back);
    assert!(report.certificate.is_none());
    assert_eq!(net, before, "Local 探针退化拒绝后网络必须原样回滚");
}

#[test]
fn low_rank_gate_requires_empirical_improvement() {
    let hidden = Layer::new(2, 2, &[1, 0, 0, 1], &[0, 0]).expect("hidden");
    let before = Net::new(vec![
        hidden.clone(),
        Layer::new(1, 2, &[1, 0], &[0]).expect("readout before"),
    ])
    .expect("before");
    let target = Net::new(vec![
        hidden,
        Layer::new(1, 2, &[1, 1], &[0]).expect("readout target"),
    ])
    .expect("target");
    let inputs = vec![
        vec![Trit::Neg, Trit::Neg],
        vec![Trit::Neg, Trit::Pos],
        vec![Trit::Pos, Trit::Neg],
        vec![Trit::Pos, Trit::Pos],
    ];
    let outputs = inputs
        .iter()
        .map(|input| target.forward(input).expect("forward"))
        .collect();
    let oracle = Oracle::new(inputs, outputs).expect("oracle");

    let program = WeightProgram::new(
        "gate",
        vec![ProgramStep::LowRankGate(LowRankGate {
            layer: 1,
            rows: vec![0],
            cols: vec![1],
            to: Trit::Pos,
        })],
    );
    assert_eq!(program.level(), CertificateLevel::Empirical);

    let mut net = before.clone();
    let report = apply_program(
        &mut net,
        &program,
        &AcceptancePolicy::empirical(oracle.clone()),
    )
    .expect("apply");
    assert!(report.accepted && report.committed && !report.rolled_back);
    assert_eq!(net, target, "门控后应与目标网络逐位一致");
    let certificate = report.certificate.expect("empirical certificate");
    assert_eq!(certificate.level, CertificateLevel::Empirical);
    assert!(certificate.probe_loss_before.expect("before loss") > 0);
    assert_eq!(certificate.probe_loss_after, Some(0));
    certificate
        .verify(&program, &before, &net)
        .expect("valid empirical certificate");

    let mut unchanged = target.clone();
    let rejected = apply_program(
        &mut unchanged,
        &program,
        &AcceptancePolicy::empirical(oracle),
    )
    .expect("evaluate");
    assert!(!rejected.accepted && rejected.rolled_back && rejected.certificate.is_none());
    assert_eq!(unchanged, target, "无严格改善必须回滚");

    let mut no_probe = before.clone();
    let rejected =
        apply_program(&mut no_probe, &program, &AcceptancePolicy::local()).expect("evaluate");
    assert!(!rejected.accepted && rejected.rolled_back && rejected.certificate.is_none());
    assert_eq!(no_probe, before, "Empirical 程序没有探针必须拒绝");
}
