//! `Certificate::verify` 内部见证分支的单元测试（封签重算后仍应拒绝）。

use crate::codec::checksum;
use crate::gauge::GaugeRule;
use crate::net::Net;
use crate::oracle::Behavior;
use crate::trit::Trit;
use crate::weight_program::{LowRankGate, ProgramStep, ReadoutEdit, WeightProgram};

use super::{Certificate, CertificateLevel};

fn forged(
    level: CertificateLevel,
    program: &WeightProgram,
    before: &Net,
    after: &Net,
    forward: (Option<Behavior>, Option<Behavior>),
    loss: (Option<usize>, Option<usize>),
) -> Certificate {
    let mut certificate = Certificate {
        level,
        program_digest: program.digest(),
        before_digest: checksum(before),
        after_digest: checksum(after),
        forward_before: forward.0,
        forward_after: forward.1,
        probe_loss_before: loss.0,
        probe_loss_after: loss.1,
        seal: 0,
    };
    certificate.seal = certificate.compute_seal();
    certificate
}

fn reason(certificate: &Certificate, program: &WeightProgram, before: &Net, after: &Net) -> String {
    certificate
        .verify(program, before, after)
        .expect_err("verify should reject")
        .to_string()
}

#[test]
fn verify_rejects_forged_witness_combinations() {
    let before = Net::random(&[2, 2, 2], 7).expect("net");
    let after = before.clone();
    let exact = WeightProgram::new("exact", vec![ProgramStep::Gauge(GaugeRule::Nop)]);
    let local = WeightProgram::new(
        "local",
        vec![ProgramStep::ReadoutEdit(ReadoutEdit {
            class: 0,
            feature: 0,
            to: Trit::Pos,
        })],
    );
    let empirical = WeightProgram::new(
        "empirical",
        vec![ProgramStep::LowRankGate(LowRankGate {
            layer: 0,
            rows: vec![0],
            cols: vec![0],
            to: Trit::Pos,
        })],
    );
    let position = Behavior::from_outputs(vec![vec![Trit::Pos]]);
    let negative = Behavior::from_outputs(vec![vec![Trit::Neg]]);

    let forward_incomplete = forged(
        CertificateLevel::Local,
        &local,
        &before,
        &after,
        (Some(position.clone()), None),
        (Some(0), Some(0)),
    );
    assert!(reason(&forward_incomplete, &local, &before, &after).contains("前向见证不完整"));
    let probe_incomplete = forged(
        CertificateLevel::Local,
        &local,
        &before,
        &after,
        (Some(position.clone()), Some(position.clone())),
        (Some(0), None),
    );
    assert!(reason(&probe_incomplete, &local, &before, &after).contains("探针失配见证不完整"));
    let presence_mismatch = forged(
        CertificateLevel::Local,
        &local,
        &before,
        &after,
        (None, None),
        (Some(0), Some(0)),
    );
    assert!(reason(&presence_mismatch, &local, &before, &after).contains("见证不一致"));

    let empirical_missing = forged(
        CertificateLevel::Empirical,
        &empirical,
        &before,
        &after,
        (None, None),
        (None, None),
    );
    assert!(reason(&empirical_missing, &empirical, &before, &after).contains("需要探针失配见证"));
    #[rustfmt::skip] let empirical_equal = forged(CertificateLevel::Empirical, &empirical, &before, &after, (Some(position.clone()), Some(position.clone())), (Some(2), Some(2)));
    assert!(reason(&empirical_equal, &empirical, &before, &after).contains("严格下降"));

    let forward_changed = forged(
        CertificateLevel::Exact,
        &exact,
        &before,
        &after,
        (Some(position.clone()), Some(negative.clone())),
        (Some(0), Some(0)),
    );
    assert!(reason(&forward_changed, &exact, &before, &after).contains("前向行为逐位不变"));

    let loss_changed = forged(
        CertificateLevel::Exact,
        &exact,
        &before,
        &after,
        (
            Some(position),
            Some(Behavior::from_outputs(vec![vec![Trit::Pos]])),
        ),
        (Some(0), Some(1)),
    );
    assert!(reason(&loss_changed, &exact, &before, &after).contains("探针失配数不变"));
}
