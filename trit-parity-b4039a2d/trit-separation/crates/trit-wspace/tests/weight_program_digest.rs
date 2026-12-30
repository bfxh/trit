//! WeightProgram 摘要、封签绑定与级别顺序测试。

use trit_wspace::{
    AcceptancePolicy, CERTIFICATE_LEVEL_ORDER, CertificateLevel, Layer, Net, Oracle, ProgramStep,
    ReadoutEdit, Trit, WeightProgram, apply_program,
};

fn readout_net() -> Net {
    Net::new(vec![
        Layer::new(1, 1, &[1], &[0]).expect("hidden"),
        Layer::new(1, 1, &[1], &[0]).expect("readout"),
    ])
    .expect("net")
}

fn readout_program(name: &str, class: usize, to: Trit) -> WeightProgram {
    WeightProgram::new(
        name,
        vec![ProgramStep::ReadoutEdit(ReadoutEdit {
            class,
            feature: 0,
            to,
        })],
    )
}

#[test]
fn certificate_level_order_is_strong_to_weak() {
    assert_eq!(
        CERTIFICATE_LEVEL_ORDER,
        [
            CertificateLevel::Exact,
            CertificateLevel::Local,
            CertificateLevel::Empirical,
        ]
    );
    assert!(CERTIFICATE_LEVEL_ORDER[0].satisfies(CERTIFICATE_LEVEL_ORDER[2]));
    assert!(!CERTIFICATE_LEVEL_ORDER[2].satisfies(CERTIFICATE_LEVEL_ORDER[0]));
}

#[test]
fn program_digest_commits_to_name_and_readout_fields() {
    let base = readout_program("alpha", 0, Trit::Pos);
    let renamed = readout_program("alphb", 0, Trit::Pos);
    assert_ne!(base.digest(), renamed.digest());
    let retargeted = readout_program("alpha", 0, Trit::Neg);
    assert_ne!(base.digest(), retargeted.digest());
    let moved = readout_program("alpha", 1, Trit::Pos);
    assert_ne!(base.digest(), moved.digest());
}

#[test]
fn certificate_seal_binds_probe_witnesses() {
    let before = readout_net();
    let probe = Oracle::new(vec![vec![Trit::Pos]], vec![vec![Trit::Neg]]).expect("oracle");
    let program = readout_program("alpha", 0, Trit::Neg);
    let policy = AcceptancePolicy::local().with_probe(probe);
    let mut net = before.clone();
    let report = apply_program(&mut net, &program, &policy).expect("apply");
    assert!(report.accepted && report.committed);
    let mut certificate = report.certificate.expect("certificate");
    assert_eq!(certificate.probe_loss_before, Some(1));
    assert_eq!(certificate.probe_loss_after, Some(0));
    certificate
        .verify(&program, &before, &net)
        .expect("valid local certificate");
    certificate.probe_loss_before = Some(0);
    assert!(
        certificate.verify(&program, &before, &net).is_err(),
        "篡改探针失配见证必须被证书封签拒绝"
    );
}
