//! `WeightProgram` 扩展向量：证书校验失败分类，以及 `ReadoutEdit` / `LowRankGate`
//! 对实际层权重与越界/空集合路径的影响。

use trit_wspace::codec::checksum;
use trit_wspace::{
    AcceptancePolicy, Certificate, CertificateLevel, Edit, Layer, LowRankGate, Net, Oracle, Patch,
    ProbeRule, ProgramStep, ReadoutEdit, Trit, WeightProgram, apply_program,
};

fn lean_trit(value: Trit) -> &'static str {
    match value {
        Trit::Neg => "WTrit.neg",
        Trit::Zero => "WTrit.zero",
        Trit::Pos => "WTrit.pos",
    }
}

fn lean_trits(values: &[Trit]) -> String {
    format!(
        "[{}]",
        values
            .iter()
            .map(|&value| lean_trit(value))
            .collect::<Vec<_>>()
            .join(", ")
    )
}

fn lean_nats(values: &[usize]) -> String {
    format!(
        "[{}]",
        values
            .iter()
            .map(usize::to_string)
            .collect::<Vec<_>>()
            .join(", ")
    )
}

fn certificate_reason(
    certificate: &Certificate,
    program: &WeightProgram,
    before: &Net,
    after: &Net,
) -> &'static str {
    match certificate.verify(program, before, after) {
        Ok(()) => "VerifyReason.ok",
        Err(error) => {
            let message = error.to_string();
            if message.contains("内容摘要不符") {
                "VerifyReason.sealMismatch"
            } else if message.contains("证书级别") {
                "VerifyReason.levelMismatch"
            } else if message.contains("程序摘要不符") {
                "VerifyReason.programDigestMismatch"
            } else if message.contains("执行前权重摘要过期") {
                "VerifyReason.beforeDigestMismatch"
            } else if message.contains("执行后权重摘要过期") {
                "VerifyReason.afterDigestMismatch"
            } else if message.contains("前向见证不完整") {
                "VerifyReason.forwardWitnessIncomplete"
            } else if message.contains("探针失配见证不完整") {
                "VerifyReason.probeWitnessIncomplete"
            } else if message.contains("前向见证与探针失配见证不一致") {
                "VerifyReason.witnessPresenceMismatch"
            } else if message.contains("Empirical 证书需要探针失配见证") {
                "VerifyReason.empiricalMissingProbe"
            } else if message.contains("严格下降") {
                "VerifyReason.empiricalNotImproved"
            } else if message.contains("Exact 证书要求前向行为逐位不变") {
                "VerifyReason.exactForwardChanged"
            } else if message.contains("Exact 证书要求探针失配数不变") {
                "VerifyReason.exactLossChanged"
            } else {
                panic!("unexpected certificate verify error: {message}");
            }
        }
    }
}

fn certificate_row(
    name: &str,
    seal_ok: bool,
    certificate: &Certificate,
    program: &WeightProgram,
    before: &Net,
    after: &Net,
) -> String {
    let forward_equal = match (&certificate.forward_before, &certificate.forward_after) {
        (Some(left), Some(right)) => left == right,
        _ => true,
    };
    let loss_equal = match (certificate.probe_loss_before, certificate.probe_loss_after) {
        (Some(left), Some(right)) => left == right,
        _ => true,
    };
    format!(
        "  {{ name := \"{}\", sealOk := {}, level := {}, programLevel := {}, \
         programDigestOk := {}, beforeDigestOk := {}, afterDigestOk := {}, \
         forwardBefore := {}, forwardAfter := {}, lossBefore := {}, lossAfter := {}, \
         forwardEqual := {}, lossEqual := {}, lossDeclined := {}, reason := {} }}",
        name,
        seal_ok,
        super::lean_level(certificate.level),
        super::lean_level(program.level()),
        certificate.program_digest == program.digest(),
        certificate.before_digest == checksum(before),
        certificate.after_digest == checksum(after),
        certificate.forward_before.is_some(),
        certificate.forward_after.is_some(),
        certificate.probe_loss_before.is_some(),
        certificate.probe_loss_after.is_some(),
        forward_equal,
        loss_equal,
        matches!((certificate.probe_loss_before, certificate.probe_loss_after), (Some(b), Some(a)) if a < b),
        certificate_reason(certificate, program, before, after),
    )
}

fn accepted_certificate(name: &str) -> (Net, Net, WeightProgram, Certificate) {
    let fixture = super::fixtures()
        .into_iter()
        .find(|fixture| fixture.name == name)
        .expect("fixture exists");
    let before = fixture.net;
    let program = WeightProgram::new(fixture.name, fixture.steps);
    let mut after = before.clone();
    let report = apply_program(&mut after, &program, &fixture.policy).expect("apply_program");
    assert!(report.accepted, "{name} should be accepted");
    let certificate = report.certificate.expect("certificate exists");
    (before, after, program, certificate)
}

fn certificate_rows() -> String {
    let mut rows = Vec::new();
    for name in [
        "gauge_exact_no_probe",
        "gauge_exact_with_probe",
        "readout_local_no_probe",
        "readout_local_probe_nonregression",
        "gate_empirical_improves",
    ] {
        let (before, after, program, certificate) = accepted_certificate(name);
        rows.push(certificate_row(
            name,
            true,
            &certificate,
            &program,
            &before,
            &after,
        ));
    }
    let (before, after, program, certificate) = accepted_certificate("gauge_exact_no_probe");
    let mut tampered = certificate.clone();
    tampered.program_digest ^= 1;
    rows.push(certificate_row(
        "seal_mismatch",
        false,
        &tampered,
        &program,
        &before,
        &after,
    ));
    let local_program = WeightProgram::new(
        "local_other",
        vec![ProgramStep::ReadoutEdit(ReadoutEdit {
            class: 0,
            feature: 0,
            to: Trit::Neg,
        })],
    );
    rows.push(certificate_row(
        "level_mismatch",
        true,
        &certificate,
        &local_program,
        &before,
        &after,
    ));
    let renamed = WeightProgram::new("renamed_exact", program.steps().to_vec());
    rows.push(certificate_row(
        "program_digest_mismatch",
        true,
        &certificate,
        &renamed,
        &before,
        &after,
    ));
    let stale = Net::random(&[3, 4, 3, 2], 12345).expect("stale net");
    assert_ne!(checksum(&stale), checksum(&before));
    rows.push(certificate_row(
        "before_digest_mismatch",
        true,
        &certificate,
        &program,
        &stale,
        &after,
    ));
    rows.push(certificate_row(
        "after_digest_mismatch",
        true,
        &certificate,
        &program,
        &before,
        &stale,
    ));
    rows.join(",\n")
}

fn readout_fixture() -> Net {
    Net::new(vec![
        Layer::new(2, 2, &[1, 0, -1, 0], &[0, 0]).expect("hidden"),
        Layer::new(2, 2, &[1, 0, -1, 1], &[0, 0]).expect("output"),
    ])
    .expect("readout fixture")
}

fn readout_row(name: &str, class: usize, feature: usize, to: Trit) -> String {
    let before = readout_fixture();
    let program = WeightProgram::new(
        name,
        vec![ProgramStep::ReadoutEdit(ReadoutEdit { class, feature, to })],
    );
    let mut net = before.clone();
    match apply_program(&mut net, &program, &AcceptancePolicy::local()) {
        Ok(report) if report.accepted => {
            let layers = net.layers();
            let first = &layers[0];
            let second = &layers[1];
            format!(
                "  {{ name := \"{}\", cls := {}, feat := {}, to := {}, ok := true, \
                 rows0 := {}, cols0 := {}, w0 := {}, rows1 := {}, cols1 := {}, w1 := {} }}",
                name,
                class,
                feature,
                lean_trit(to),
                first.rows(),
                first.cols(),
                lean_trits(first.trits()),
                second.rows(),
                second.cols(),
                lean_trits(second.trits()),
            )
        }
        Err(_) => format!(
            "  {{ name := \"{}\", cls := {}, feat := {}, to := {}, ok := false, \
             rows0 := 0, cols0 := 0, w0 := [], rows1 := 0, cols1 := 0, w1 := [] }}",
            name,
            class,
            feature,
            lean_trit(to),
        ),
        Ok(report) => panic!("unexpected readout outcome: {:?}", report.failure),
    }
}

fn readout_rows() -> String {
    [
        ("readout_in_bounds_0", 0, 0, Trit::Neg),
        ("readout_in_bounds_1", 1, 1, Trit::Pos),
        ("readout_in_bounds_2", 1, 0, Trit::Zero),
        ("readout_class_oob", 2, 0, Trit::Neg),
        ("readout_feature_oob", 0, 2, Trit::Pos),
    ]
    .iter()
    .map(|&(name, class, feature, to)| readout_row(name, class, feature, to))
    .collect::<Vec<_>>()
    .join(",\n")
}

fn gate_fixture() -> Net {
    Net::new(vec![
        Layer::new(3, 2, &[1, 0, -1, 0, 0, 1], &[0, 0, 0]).expect("hidden"),
        Layer::new(1, 3, &[1, 0, -1], &[0]).expect("output"),
    ])
    .expect("gate fixture")
}

fn gate_target(
    before: &Net,
    layer: usize,
    rows: &[usize],
    cols: &[usize],
    to: Trit,
) -> Option<Net> {
    let layer_ref = before.layer(layer)?;
    if rows.is_empty()
        || cols.is_empty()
        || rows.iter().any(|&row| row >= layer_ref.rows())
        || cols.iter().any(|&col| col >= layer_ref.cols())
    {
        return None;
    }
    let mut edits = Vec::new();
    for &row in rows {
        for &col in cols {
            edits.push(Edit::SetTrit {
                layer,
                row,
                col,
                to,
            });
        }
    }
    let mut target = before.clone();
    Patch::new(edits).apply(&mut target).ok()?;
    Some(target)
}

fn empirical_nonregression(target: &Net) -> AcceptancePolicy {
    let mut inputs = Vec::new();
    for left in [Trit::Neg, Trit::Zero, Trit::Pos] {
        for right in [Trit::Neg, Trit::Zero, Trit::Pos] {
            inputs.push(vec![left, right]);
        }
    }
    let outputs = inputs
        .iter()
        .map(|input| target.forward(input).expect("forward"))
        .collect();
    let oracle = Oracle::new(inputs, outputs).expect("oracle");
    AcceptancePolicy {
        require: CertificateLevel::Empirical,
        probe: Some(oracle),
        probe_rule: ProbeRule::NonRegression,
    }
}
fn gate_row(name: &str, layer: usize, rows: &[usize], cols: &[usize], to: Trit) -> String {
    let before = gate_fixture();
    let program = WeightProgram::new(
        name,
        vec![ProgramStep::LowRankGate(LowRankGate {
            layer,
            rows: rows.to_vec(),
            cols: cols.to_vec(),
            to,
        })],
    );
    let target = gate_target(&before, layer, rows, cols, to);
    let policy = target
        .as_ref()
        .map_or_else(AcceptancePolicy::local, empirical_nonregression);
    let mut net = before.clone();
    let result = apply_program(&mut net, &program, &policy);
    match (target, result) {
        (Some(_), Ok(report)) if report.accepted => {
            let layers = net.layers();
            let first = &layers[0];
            let second = &layers[1];
            format!(
                "  {{ name := \"{}\", layer := {}, rows := {}, cols := {}, to := {}, ok := true, \
                 rows0 := {}, cols0 := {}, w0 := {}, rows1 := {}, cols1 := {}, w1 := {} }}",
                name,
                layer,
                lean_nats(rows),
                lean_nats(cols),
                lean_trit(to),
                first.rows(),
                first.cols(),
                lean_trits(first.trits()),
                second.rows(),
                second.cols(),
                lean_trits(second.trits()),
            )
        }
        (None, Err(_)) => format!(
            "  {{ name := \"{}\", layer := {}, rows := {}, cols := {}, to := {}, ok := false, \
             rows0 := 0, cols0 := 0, w0 := [], rows1 := 0, cols1 := 0, w1 := [] }}",
            name,
            layer,
            lean_nats(rows),
            lean_nats(cols),
            lean_trit(to),
        ),
        (Some(_), Ok(report)) => panic!("unexpected gate rejection: {:?}", report.failure),
        (Some(_), Err(error)) => panic!("unexpected gate error: {error}"),
        (None, Ok(report)) => panic!("unexpected gate success: {report:?}"),
    }
}
fn gate_rows() -> String {
    [
        (
            "gate_rows_0_2_cols_0_1",
            0,
            vec![0, 2],
            vec![0, 1],
            Trit::Neg,
        ),
        (
            "gate_duplicate_rows_cols",
            0,
            vec![0, 0, 2],
            vec![1, 1],
            Trit::Pos,
        ),
        ("gate_output_layer", 1, vec![0], vec![1, 2], Trit::Neg),
        ("gate_empty_rows", 0, vec![], vec![0], Trit::Pos),
        ("gate_empty_cols", 0, vec![0], vec![], Trit::Pos),
        ("gate_row_oob", 0, vec![3], vec![0], Trit::Pos),
        ("gate_col_oob", 0, vec![0], vec![2], Trit::Pos),
        ("gate_layer_oob", 2, vec![0], vec![0], Trit::Pos),
    ]
    .iter()
    .map(|(name, layer, rows, cols, to)| gate_row(name, *layer, rows, cols, *to))
    .collect::<Vec<_>>()
    .join(",\n")
}
/// 生成证书校验与语义编辑向量段。
pub fn render() -> String {
    format!(
        "\nsection WeightProgramCertVectors\n\n\
         open TritFormal.WSP\n\
         open TritFormal.WSP.WeightProgram\n\n\
         structure CertCase where\n  name : String\n  sealOk : Bool\n  level : CertificateLevel\n  programLevel : CertificateLevel\n  programDigestOk : Bool\n  beforeDigestOk : Bool\n  afterDigestOk : Bool\n  forwardBefore : Bool\n  forwardAfter : Bool\n  lossBefore : Bool\n  lossAfter : Bool\n  forwardEqual : Bool\n  lossEqual : Bool\n  lossDeclined : Bool\n  reason : VerifyReason\n  deriving DecidableEq\n\n\
         def CertCase.agree (c : CertCase) : Bool :=\n  \
         let facts : CertificateFacts :=\n    \
         {{ sealOk := c.sealOk, level := c.level, programLevel := c.programLevel,\n      \
         programDigestOk := c.programDigestOk, beforeDigestOk := c.beforeDigestOk,\n      \
         afterDigestOk := c.afterDigestOk, forwardBefore := c.forwardBefore,\n      \
         forwardAfter := c.forwardAfter, lossBefore := c.lossBefore,\n      \
         lossAfter := c.lossAfter, forwardEqual := c.forwardEqual, lossEqual := c.lossEqual, lossDeclined := c.lossDeclined }}\n  \
         decide (verifyReason facts = c.reason)\n\n\
         def certCases : List CertCase := [\n{}\n]\n\n\
         theorem certificate_verify_agree : certCases.all CertCase.agree = true := by decide\n\n\
         end WeightProgramCertVectors\n\n\
         section WeightProgramEditVectors\n\n\
         open TritFormal.WSP\n\
         open TritFormal.WSP.WeightProgram\n\n\
         def layerRowsAt (net : WLayers) (i : Nat) : Nat :=\n  \
         match net[i]? with | some L => L.rows | none => 0\n\n\
         def layerColsAt (net : WLayers) (i : Nat) : Nat :=\n  \
         match net[i]? with | some L => L.cols | none => 0\n\n\
         def layerWAt (net : WLayers) (i : Nat) : List WTrit :=\n  \
         match net[i]? with | some L => L.w | none => []\n\n\
         def readoutFixture : WLayers := [\n  \
         {{ rows := 2, cols := 2, w := [WTrit.pos, WTrit.zero, WTrit.neg, WTrit.zero],\n    \
         b := [WTrit.zero, WTrit.zero], scales := [0x3F800000, 0x3F800000] }},\n  \
         {{ rows := 2, cols := 2, w := [WTrit.pos, WTrit.zero, WTrit.neg, WTrit.pos],\n    \
         b := [WTrit.zero, WTrit.zero], scales := [0x3F800000, 0x3F800000] }}\n]\n\n\
         structure ReadoutCase where\n  name : String\n  cls : Nat\n  feat : Nat\n  to : WTrit\n  ok : Bool\n  rows0 : Nat\n  cols0 : Nat\n  w0 : List WTrit\n  rows1 : Nat\n  cols1 : Nat\n  w1 : List WTrit\n  deriving DecidableEq\n\n\
         def ReadoutCase.agree (c : ReadoutCase) : Bool :=\n  \
         match applyReadout readoutFixture c.cls c.feat c.to with\n  \
         | none => !c.ok\n  \
         | some net' =>\n      \
         c.ok && decide (net'.length = 2) &&\n        \
         decide (layerRowsAt net' 0 = c.rows0) &&\n        \
         decide (layerColsAt net' 0 = c.cols0) &&\n        \
         decide (layerWAt net' 0 = c.w0) &&\n        \
         decide (layerRowsAt net' 1 = c.rows1) &&\n        \
         decide (layerColsAt net' 1 = c.cols1) &&\n        \
         decide (layerWAt net' 1 = c.w1)\n\n\
         def readoutCases : List ReadoutCase := [\n{}\n]\n\n\
         theorem readout_edit_agree : readoutCases.all ReadoutCase.agree = true := by decide\n\n\
         def gateFixture : WLayers := [\n  \
         {{ rows := 3, cols := 2, w := [WTrit.pos, WTrit.zero, WTrit.neg, WTrit.zero, WTrit.zero, WTrit.pos],\n    \
         b := [WTrit.zero, WTrit.zero, WTrit.zero], scales := [0x3F800000, 0x3F800000, 0x3F800000] }},\n  \
         {{ rows := 1, cols := 3, w := [WTrit.pos, WTrit.zero, WTrit.neg],\n    \
         b := [WTrit.zero], scales := [0x3F800000] }}\n]\n\n\
         structure GateCase where\n  name : String\n  layer : Nat\n  rows : List Nat\n  cols : List Nat\n  to : WTrit\n  ok : Bool\n  rows0 : Nat\n  cols0 : Nat\n  w0 : List WTrit\n  rows1 : Nat\n  cols1 : Nat\n  w1 : List WTrit\n  deriving DecidableEq\n\n\
         def GateCase.agree (c : GateCase) : Bool :=\n  \
         match applyGate gateFixture c.layer c.rows c.cols c.to with\n  \
         | none => !c.ok\n  \
         | some net' =>\n      \
         c.ok && decide (net'.length = 2) &&\n        \
         decide (layerRowsAt net' 0 = c.rows0) &&\n        \
         decide (layerColsAt net' 0 = c.cols0) &&\n        \
         decide (layerWAt net' 0 = c.w0) &&\n        \
         decide (layerRowsAt net' 1 = c.rows1) &&\n        \
         decide (layerColsAt net' 1 = c.cols1) &&\n        \
         decide (layerWAt net' 1 = c.w1)\n\n\
         def gateCases : List GateCase := [\n{}\n]\n\n\
         theorem gate_edit_agree : gateCases.all GateCase.agree = true := by decide\n\n\
         end WeightProgramEditVectors\n",
        certificate_rows(),
        readout_rows(),
        gate_rows()
    )
}
