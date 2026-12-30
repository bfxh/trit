//! `WeightProgram` 事务/报告向量：把 `apply_program` 的提交、回滚、证书字段与网络
//! 终态对齐到 Lean 的 `reportModel` / `finalState`。

use trit_wspace::{
    AcceptancePolicy, Behavior, Edit, Net, Patch, ProgramStep, WeightProgram, apply_program,
};

use super::{fixtures, lean_level, lean_opt, lean_rule};

fn apply_step(net: &mut Net, step: &ProgramStep) -> bool {
    match step {
        ProgramStep::Gauge(rule) => rule.apply(net).is_ok(),
        ProgramStep::ReadoutEdit(edit) => {
            let Some(layer) = net.layers().len().checked_sub(1) else {
                return false;
            };
            let Some(output) = net.layer(layer) else {
                return false;
            };
            if edit.class >= output.rows() || edit.feature >= output.cols() {
                return false;
            }
            Patch::new(vec![Edit::SetTrit {
                layer,
                row: edit.class,
                col: edit.feature,
                to: edit.to,
            }])
            .apply(net)
            .is_ok()
        }
        ProgramStep::LowRankGate(gate) => {
            let Some(layer) = net.layer(gate.layer) else {
                return false;
            };
            if gate.rows.is_empty() || gate.cols.is_empty() {
                return false;
            }
            if gate.rows.iter().any(|&row| row >= layer.rows())
                || gate.cols.iter().any(|&col| col >= layer.cols())
            {
                return false;
            }
            let mut edits = Vec::new();
            for &row in &gate.rows {
                for &col in &gate.cols {
                    edits.push(Edit::SetTrit {
                        layer: gate.layer,
                        row,
                        col,
                        to: gate.to,
                    });
                }
            }
            Patch::new(edits).apply(net).is_ok()
        }
    }
}

pub(super) fn observe(
    before: &Net,
    program: &WeightProgram,
    policy: &AcceptancePolicy,
) -> Option<(bool, Option<usize>, Option<usize>, bool)> {
    let mut candidate = before.clone();
    for step in program.steps() {
        if !apply_step(&mut candidate, step) {
            return None;
        }
    }
    let Some(probe) = policy.probe.as_ref() else {
        return Some((true, None, None, false));
    };
    let forward_before = Behavior::of(before, probe).ok()?;
    let forward_after = Behavior::of(&candidate, probe).ok()?;
    let loss_before = probe.loss(before).ok()?;
    let loss_after = probe.loss(&candidate).ok()?;
    Some((
        true,
        Some(loss_before),
        Some(loss_after),
        forward_before == forward_after,
    ))
}

fn candidate_of(before: &Net, program: &WeightProgram) -> Option<Net> {
    let mut candidate = before.clone();
    for step in program.steps() {
        if !apply_step(&mut candidate, step) {
            return None;
        }
    }
    Some(candidate)
}

fn report_rows() -> String {
    fixtures()
        .iter()
        .map(|fixture| {
            let program = WeightProgram::new(fixture.name, fixture.steps.clone());
            let before = fixture.net.clone();
            let candidate = candidate_of(&before, &program);
            let mut actual = before.clone();
            let result = apply_program(&mut actual, &program, &fixture.policy);
            let expected = match &result {
                Err(_) => "ProgramOutcome.error",
                Ok(report) if report.accepted => "ProgramOutcome.accepted",
                Ok(report) if report.certificate.is_some() => "ProgramOutcome.rejectedSome",
                Ok(_) => "ProgramOutcome.rejectedNone",
            };
            let (has_report, accepted, committed, rolled_back, has_certificate) = match &result {
                Err(_) => (false, false, false, false, false),
                Ok(report) => (
                    true,
                    report.accepted,
                    report.committed,
                    report.rolled_back,
                    report.certificate.is_some(),
                ),
            };
            let observation = observe(&before, &program, &fixture.policy);
            let (apply_ok, loss_before, loss_after, forward_equal) = match observation {
                Some((true, before, after, equal)) => (true, before, after, equal),
                _ => (false, None, None, false),
            };
            let final_equals_before = actual == before;
            let final_equals_candidate = candidate.as_ref().is_some_and(|net| actual == *net);
            format!(
                "  {{ name := \"{}\", applyOk := {}, level := {}, hasProbe := {}, \
                 rule := {}, forwardEqual := {}, lossBefore := {}, lossAfter := {}, \
                 require := {}, outcome := {}, hasReport := {}, accepted := {}, \
                 committed := {}, rolledBack := {}, hasCertificate := {}, \
                 finalEqualsBefore := {}, finalEqualsCandidate := {} }}",
                fixture.name,
                apply_ok,
                lean_level(program.level()),
                fixture.policy.probe.is_some(),
                lean_rule(fixture.policy.probe_rule),
                forward_equal,
                lean_opt(loss_before),
                lean_opt(loss_after),
                lean_level(fixture.policy.require),
                expected,
                has_report,
                accepted,
                committed,
                rolled_back,
                has_certificate,
                final_equals_before,
                final_equals_candidate,
            )
        })
        .collect::<Vec<_>>()
        .join(",\n")
}

/// 生成 `WeightProgram` 事务/报告向量段。
pub fn render() -> String {
    format!(
        "\nsection WeightProgramTxVectors\n\n\
         open TritFormal.WSP\n\
         open TritFormal.WSP.WeightProgram\n\n\
         structure ReportCase where\n  name : String\n  applyOk : Bool\n  level : CertificateLevel\n  hasProbe : Bool\n  rule : ProbeRule\n  forwardEqual : Bool\n  lossBefore : Option Nat\n  lossAfter : Option Nat\n  require : CertificateLevel\n  outcome : ProgramOutcome\n  hasReport : Bool\n  accepted : Bool\n  committed : Bool\n  rolledBack : Bool\n  hasCertificate : Bool\n  finalEqualsBefore : Bool\n  finalEqualsCandidate : Bool\n  deriving DecidableEq\n\n\
         def ReportCase.agree (c : ReportCase) : Bool :=\n  \
         let outcome := acceptanceModel c.applyOk c.level c.hasProbe c.rule c.forwardEqual\n    c.lossBefore c.lossAfter c.require\n  \
         let report := reportModel outcome\n  \
         let finalOk :=\n    match outcome with\n    | .accepted => c.finalEqualsCandidate\n    | _ => c.finalEqualsBefore\n  \
         decide (c.outcome = outcome) &&\n    \
         decide (c.hasReport = report.hasReport) &&\n    \
         decide (c.accepted = report.accepted) &&\n    \
         decide (c.committed = report.committed) &&\n    \
         decide (c.rolledBack = report.rolledBack) &&\n    \
         decide (c.hasCertificate = report.hasCertificate) &&\n    \
         finalOk\n\n\
         def reportCases : List ReportCase := [\n{}\n]\n\n\
         theorem report_agree : reportCases.all ReportCase.agree = true := by decide\n\n\
         end WeightProgramTxVectors\n",
        report_rows()
    )
}
