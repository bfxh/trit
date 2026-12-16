//! `PlanLift` 的失败诊断夹具：把 Rust `plan_edits_detailed` 的失败原因、节点数与
//! 失配数变成 Lean `LiftFailedCase` 的对拍数据。

use super::{layer, lean_layer, lean_options, lean_samples, outcome_str};
use trit_wspace::plan::{
    PlanFailure, PlanFailureReason, PlanOptions, PlanOutcome, plan_edits, plan_edits_detailed,
};
use trit_wspace::{Layer, Net, Oracle, Trit};

struct FailedFixture {
    name: &'static str,
    layers: Vec<Layer>,
    inputs: Vec<Vec<Trit>>,
    outputs: Vec<Vec<Trit>>,
    options: PlanOptions,
    expected_reason: PlanFailureReason,
}

fn failed_fixtures() -> Vec<FailedFixture> {
    let identity = layer(2, 2, &[1, 0, 0, 1], &[0, 0]);
    let two_layer = vec![layer(1, 1, &[1], &[0]), layer(1, 1, &[1], &[0])];
    let two_layer_inputs = vec![vec![Trit::Pos]];
    let two_layer_outputs = vec![vec![Trit::Neg]];
    vec![
        FailedFixture {
            name: "lift_row_infeasible_output",
            layers: vec![layer(1, 2, &[1, 1], &[0])],
            inputs: vec![vec![Trit::Pos, Trit::Pos]],
            outputs: vec![vec![Trit::Neg]],
            options: PlanOptions {
                max_row_changes: 1,
                ..PlanOptions::default()
            },
            expected_reason: PlanFailureReason::RowInfeasible {
                layer: 0,
                row: 0,
                max_changes: 1,
            },
        },
        FailedFixture {
            name: "lift_row_budget_exhausted_output",
            layers: vec![layer(1, 1, &[1], &[0])],
            inputs: vec![vec![Trit::Pos]],
            outputs: vec![vec![Trit::Neg]],
            options: PlanOptions {
                max_row_nodes: 1,
                ..PlanOptions::default()
            },
            expected_reason: PlanFailureReason::RowBudgetExhausted { layer: 0, row: 0 },
        },
        FailedFixture {
            name: "lift_total_budget_zero",
            layers: vec![layer(1, 1, &[1], &[0])],
            inputs: vec![vec![Trit::Pos]],
            outputs: vec![vec![Trit::Neg]],
            options: PlanOptions {
                max_total_nodes: 0,
                ..PlanOptions::default()
            },
            expected_reason: PlanFailureReason::TotalBudgetExhausted,
        },
        FailedFixture {
            name: "lift_total_budget_between_rows",
            layers: vec![layer(2, 1, &[1, 1], &[0, 0])],
            inputs: vec![vec![Trit::Pos]],
            outputs: vec![vec![Trit::Pos, Trit::Neg]],
            options: PlanOptions {
                max_total_nodes: 1,
                ..PlanOptions::default()
            },
            expected_reason: PlanFailureReason::TotalBudgetExhausted,
        },
        FailedFixture {
            name: "lift_no_hidden_candidates",
            layers: two_layer.clone(),
            inputs: two_layer_inputs.clone(),
            outputs: two_layer_outputs.clone(),
            options: PlanOptions {
                max_row_changes: 0,
                max_branch: 0,
                ..PlanOptions::default()
            },
            expected_reason: PlanFailureReason::NoHiddenCandidates,
        },
        FailedFixture {
            name: "lift_hidden_candidates_exhausted",
            layers: two_layer.clone(),
            inputs: two_layer_inputs.clone(),
            outputs: two_layer_outputs.clone(),
            options: PlanOptions {
                max_row_changes: 0,
                ..PlanOptions::default()
            },
            expected_reason: PlanFailureReason::HiddenCandidatesExhausted {
                tried: 1,
                budget_hits: 0,
            },
        },
        FailedFixture {
            name: "lift_hidden_candidates_budget_hits",
            layers: two_layer,
            inputs: two_layer_inputs,
            outputs: two_layer_outputs,
            options: PlanOptions {
                max_row_nodes: 1,
                ..PlanOptions::default()
            },
            expected_reason: PlanFailureReason::HiddenCandidatesExhausted {
                tried: 1,
                budget_hits: 1,
            },
        },
        // 两层两行的隐藏候选截断夹具：用于覆盖候选生成、排序与 max_branch 截断。
        FailedFixture {
            name: "lift_hidden_branch_truncated",
            layers: vec![identity, layer(1, 2, &[1, 1], &[0])],
            inputs: vec![vec![Trit::Pos, Trit::Pos], vec![Trit::Pos, Trit::Neg]],
            outputs: vec![vec![Trit::Pos], vec![Trit::Neg]],
            options: PlanOptions {
                max_row_changes: 0,
                max_branch: 1,
                ..PlanOptions::default()
            },
            expected_reason: PlanFailureReason::HiddenCandidatesExhausted {
                tried: 1,
                budget_hits: 0,
            },
        },
    ]
}

fn lean_reason(reason: &PlanFailureReason) -> String {
    match reason {
        PlanFailureReason::EmptyNetwork => "PlanFailureReason.emptyNetwork".to_string(),
        PlanFailureReason::RowInfeasible {
            layer,
            row,
            max_changes,
        } => format!("PlanFailureReason.rowInfeasible {layer} {row} {max_changes}"),
        PlanFailureReason::RowBudgetExhausted { layer, row } => {
            format!("PlanFailureReason.rowBudgetExhausted {layer} {row}")
        }
        PlanFailureReason::TotalBudgetExhausted => {
            "PlanFailureReason.totalBudgetExhausted".to_string()
        }
        PlanFailureReason::NoHiddenCandidates => "PlanFailureReason.noHiddenCandidates".to_string(),
        PlanFailureReason::HiddenCandidatesExhausted { tried, budget_hits } => {
            format!("PlanFailureReason.hiddenCandidatesExhausted {tried} {budget_hits}")
        }
        PlanFailureReason::VerificationFailed => "PlanFailureReason.verificationFailed".to_string(),
    }
}

fn assert_failed(fixture: &FailedFixture) -> PlanFailure {
    let net = Net::new(fixture.layers.clone()).expect("failed 夹具网络有效");
    let oracle = Oracle::new(fixture.inputs.clone(), fixture.outputs.clone())
        .expect("failed 夹具 oracle 有效");
    let outcome = plan_edits_detailed(&net, &oracle, &fixture.options).expect("计划不报错");
    let PlanOutcome::Failed(failure) = outcome else {
        panic!("用例 {} 应当失败: {}", fixture.name, outcome_str(&outcome));
    };
    assert_eq!(
        failure.reason, fixture.expected_reason,
        "用例 {} 的失败原因不符",
        fixture.name
    );
    assert_eq!(
        failure.mismatches,
        oracle.loss(&net).expect("可计算失配数"),
        "用例 {} 的失配样本数不符",
        fixture.name
    );
    assert!(
        plan_edits(&net, &oracle, &fixture.options)
            .expect("计划不报错")
            .is_none(),
        "用例 {} 的 plan_edits 应为 none",
        fixture.name
    );
    failure
}

/// 渲染 `liftFailedCases` 的全部表项。
pub(super) fn render_rows() -> String {
    failed_fixtures()
        .iter()
        .map(|fixture| {
            let failure = assert_failed(fixture);
            let layers = fixture
                .layers
                .iter()
                .map(lean_layer)
                .collect::<Vec<_>>()
                .join(", ");
            format!(
                "  {{ name := \"{}\", layers := [{}], samples := [{}], options := {}, \
                 expectedReason := {}, nodes := {}, mismatches := {} }}",
                fixture.name,
                layers,
                lean_samples(&fixture.inputs, &fixture.outputs),
                lean_options(&fixture.options),
                lean_reason(&failure.reason),
                failure.nodes,
                failure.mismatches
            )
        })
        .collect::<Vec<_>>()
        .join(",\n")
}
