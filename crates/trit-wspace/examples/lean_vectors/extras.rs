//! 生成 `plan::types` 与 `solve_row` 搜索状态机的 Lean 对拍向量。
use trit_wspace::plan::{
    PlanFailure, PlanFailureReason, PlanOptions, RowConstraint, RowSolveOptions, RowSolveOutcome,
    solve_row,
};
use trit_wspace::{Layer, Trit};

fn lean_trit(value: Trit) -> &'static str {
    match value {
        Trit::Neg => ".False",
        Trit::Zero => ".Unknown",
        Trit::Pos => ".True",
    }
}

fn lean_trits(values: &[Trit]) -> String {
    let body = values
        .iter()
        .map(|&value| lean_trit(value))
        .collect::<Vec<_>>()
        .join(", ");
    format!("[{body}]")
}

fn lean_layer(layer: &Layer) -> String {
    let rows = (0..layer.rows())
        .map(|row| lean_trits(layer.row(row).expect("行在界内")))
        .collect::<Vec<_>>()
        .join(", ");
    format!(
        "{{ rows := {}, cols := {}, w := [{}], b := {}, resid := {} }}",
        layer.rows(),
        layer.cols(),
        rows,
        lean_trits(layer.bias()),
        layer.is_residual()
    )
}

fn lean_constraints(constraints: &[RowConstraint]) -> String {
    constraints
        .iter()
        .map(|constraint| {
            format!(
                "{{ input := {}, target := {} }}",
                lean_trits(&constraint.input),
                lean_trit(constraint.target)
            )
        })
        .collect::<Vec<_>>()
        .join(", ")
}

fn lean_outcome(outcome: &RowSolveOutcome) -> String {
    match outcome {
        RowSolveOutcome::Solved(solution) => format!(
            "RowSolveOutcome.solved {{ newW := {}, newB := {}, changed := {}, nodes := {} }}",
            lean_trits(&solution.new_weights),
            lean_trit(solution.new_bias),
            solution.changed,
            solution.nodes
        ),
        RowSolveOutcome::Infeasible { nodes } => format!("RowSolveOutcome.infeasible {nodes}"),
        RowSolveOutcome::BudgetExhausted { nodes } => {
            format!("RowSolveOutcome.budgetExhausted {nodes}")
        }
    }
}

fn lean_reason(reason: &PlanFailureReason) -> String {
    match reason {
        PlanFailureReason::EmptyNetwork => "PlanSearch.PlanFailureReason.emptyNetwork".to_owned(),
        PlanFailureReason::RowInfeasible {
            layer,
            row,
            max_changes,
        } => format!("PlanSearch.PlanFailureReason.rowInfeasible {layer} {row} {max_changes}"),
        PlanFailureReason::RowBudgetExhausted { layer, row } => {
            format!("PlanSearch.PlanFailureReason.rowBudgetExhausted {layer} {row}")
        }
        PlanFailureReason::TotalBudgetExhausted => {
            "PlanSearch.PlanFailureReason.totalBudgetExhausted".to_owned()
        }
        PlanFailureReason::NoHiddenCandidates => {
            "PlanSearch.PlanFailureReason.noHiddenCandidates".to_owned()
        }
        PlanFailureReason::HiddenCandidatesExhausted { tried, budget_hits } => {
            format!("PlanSearch.PlanFailureReason.hiddenCandidatesExhausted {tried} {budget_hits}")
        }
        PlanFailureReason::VerificationFailed => {
            "PlanSearch.PlanFailureReason.verificationFailed".to_owned()
        }
    }
}

fn lean_failure(failure: &PlanFailure) -> String {
    format!(
        "{{ reason := {}, nodes := {}, mismatches := {} }}",
        lean_reason(&failure.reason),
        failure.nodes,
        failure.mismatches
    )
}

fn failure_cases() -> Vec<(&'static str, PlanFailure)> {
    vec![
        (
            "failure_empty_network",
            PlanFailure {
                reason: PlanFailureReason::EmptyNetwork,
                nodes: 0,
                mismatches: 1,
            },
        ),
        (
            "failure_row_infeasible",
            PlanFailure {
                reason: PlanFailureReason::RowInfeasible {
                    layer: 1,
                    row: 2,
                    max_changes: 3,
                },
                nodes: 17,
                mismatches: 2,
            },
        ),
        (
            "failure_row_budget_exhausted",
            PlanFailure {
                reason: PlanFailureReason::RowBudgetExhausted { layer: 0, row: 4 },
                nodes: 200_000,
                mismatches: 3,
            },
        ),
        (
            "failure_total_budget_exhausted",
            PlanFailure {
                reason: PlanFailureReason::TotalBudgetExhausted,
                nodes: 2_000_000,
                mismatches: 1,
            },
        ),
        (
            "failure_no_hidden_candidates",
            PlanFailure {
                reason: PlanFailureReason::NoHiddenCandidates,
                nodes: 9,
                mismatches: 1,
            },
        ),
        (
            "failure_hidden_candidates_exhausted",
            PlanFailure {
                reason: PlanFailureReason::HiddenCandidatesExhausted {
                    tried: 4,
                    budget_hits: 2,
                },
                nodes: 512,
                mismatches: 5,
            },
        ),
        (
            "failure_verification_failed",
            PlanFailure {
                reason: PlanFailureReason::VerificationFailed,
                nodes: 33,
                mismatches: 0,
            },
        ),
    ]
}

fn constraint(input: &[Trit], target: Trit) -> RowConstraint {
    RowConstraint {
        input: input.to_vec(),
        target,
    }
}

struct RowSearchFixture {
    name: &'static str,
    layer: Layer,
    row: usize,
    constraints: Vec<RowConstraint>,
    max_changes: usize,
    max_nodes: u64,
}

fn row_fixtures() -> Vec<RowSearchFixture> {
    use Trit::{Neg, Pos, Zero};
    let residual = Layer::new(1, 1, &[1], &[0]).expect("残差层有效").residual();
    vec![
        RowSearchFixture {
            name: "row_search_two_flip",
            layer: Layer::new(1, 2, &[1, 1], &[0]).expect("层有效"),
            row: 0,
            constraints: vec![constraint(&[Pos, Pos], Neg)],
            max_changes: 3,
            max_nodes: 200_000,
        },
        RowSearchFixture {
            name: "row_search_infeasible",
            layer: Layer::new(1, 1, &[0], &[0]).expect("层有效"),
            row: 0,
            constraints: vec![constraint(&[Pos], Pos), constraint(&[Pos], Neg)],
            max_changes: 1,
            max_nodes: 10_000,
        },
        RowSearchFixture {
            name: "row_search_budget_one",
            layer: Layer::new(1, 2, &[1, 1], &[0]).expect("层有效"),
            row: 0,
            constraints: vec![constraint(&[Pos, Pos], Neg)],
            max_changes: 2,
            max_nodes: 1,
        },
        RowSearchFixture {
            name: "row_search_iterative",
            layer: Layer::new(1, 2, &[0, 0], &[0]).expect("层有效"),
            row: 0,
            constraints: vec![constraint(&[Pos, Pos], Pos), constraint(&[Neg, Neg], Neg)],
            max_changes: 2,
            max_nodes: 100_000,
        },
        RowSearchFixture {
            name: "row_search_residual",
            layer: residual,
            row: 0,
            constraints: vec![constraint(&[Pos], Zero), constraint(&[Neg], Zero)],
            max_changes: 2,
            max_nodes: 100_000,
        },
        RowSearchFixture {
            name: "row_search_satisfied_zero_changes",
            layer: Layer::new(1, 1, &[1], &[0]).expect("层有效"),
            row: 0,
            constraints: vec![constraint(&[Pos], Pos)],
            max_changes: 0,
            max_nodes: 100,
        },
        RowSearchFixture {
            name: "row_search_no_constraints",
            layer: Layer::new(1, 1, &[1], &[0]).expect("层有效"),
            row: 0,
            constraints: Vec::new(),
            max_changes: 0,
            max_nodes: 0,
        },
    ]
}

fn row_search_rows() -> String {
    row_fixtures()
        .iter()
        .map(|fixture| {
            let outcome = solve_row(
                &fixture.layer,
                fixture.row,
                &fixture.constraints,
                &RowSolveOptions {
                    max_changes: fixture.max_changes,
                    max_nodes: fixture.max_nodes,
                },
            )
            .expect("行搜索夹具合法");
            format!(
                "  {{ name := \"{}\", layer := {}, row := {}, constraints := [{}], \
                 maxChanges := {}, maxNodes := {}, expected := {} }}",
                fixture.name,
                lean_layer(&fixture.layer),
                fixture.row,
                lean_constraints(&fixture.constraints),
                fixture.max_changes,
                fixture.max_nodes,
                lean_outcome(&outcome)
            )
        })
        .collect::<Vec<_>>()
        .join(",\n")
}

/// 生成 `PlanTypes` 与 `PlanRowSearch` 向量段。
pub fn render() -> String {
    let defaults = PlanOptions::default();
    let failures = failure_cases();
    let failure_rows = failures
        .iter()
        .map(|(name, failure)| {
            format!(
                "  {{ name := \"{}\", reason := {}, nodes := {}, mismatches := {}, \
                 expected := {} }}",
                name,
                lean_reason(&failure.reason),
                failure.nodes,
                failure.mismatches,
                lean_failure(failure)
            )
        })
        .collect::<Vec<_>>()
        .join(",\n");
    format!(
        "\nsection PlanTypesVectors\n\n\
         open TritFormal.WSP\n\
         open TritFormal.WSP.PlanTypes\n\n\
         /-- `PlanOptions::default` 向量。 -/\n\
         structure PlanOptionCase where\n  name : String\n  maxRowChanges : Nat\n  maxRowNodes : Nat\n  maxTotalNodes : Nat\n  maxHiddenEdits : Nat\n  maxBranch : Nat\n  deriving DecidableEq\n\n\
         def PlanOptionCase.agree (c : PlanOptionCase) : Bool :=\n  \
         let o := defaultPlanOptions\n  \
         decide (o.maxRowChanges = c.maxRowChanges && o.maxRowNodes = c.maxRowNodes &&\n    \
         o.maxTotalNodes = c.maxTotalNodes && o.maxHiddenEdits = c.maxHiddenEdits &&\n    \
         o.maxBranch = c.maxBranch) &&\n  \
         decide (defaultPlanOptions = PlanSearch.defaultPlanOptions)\n\n\
         /-- `PlanFailure` 字段与原因分类向量。 -/\n\
         structure PlanFailureCase where\n  name : String\n  reason : PlanFailureReason\n  nodes : Nat\n  mismatches : Nat\n  expected : PlanFailure\n  deriving DecidableEq\n\n\
         def PlanFailureCase.agree (c : PlanFailureCase) : Bool :=\n  \
         decide (({{ reason := c.reason, nodes := c.nodes, mismatches := c.mismatches }} : PlanFailure) = c.expected)\n\n\
         def planOptionCases : List PlanOptionCase := [\n  \
         {{ name := \"plan_options_default\", maxRowChanges := {}, maxRowNodes := {}, maxTotalNodes := {}, maxHiddenEdits := {}, maxBranch := {} }}\n]\n\n\
         def planFailureCases : List PlanFailureCase := [\n{}\n]\n\n\
         theorem plan_options_agree : planOptionCases.all PlanOptionCase.agree = true := by decide\n\n\
         theorem plan_failure_agree : planFailureCases.all PlanFailureCase.agree = true := by decide\n\n\
         end PlanTypesVectors\n\n\
         section PlanRowSearchVectors\n\n\
         open TritFormal.WSP\n\
         open TritFormal.WSP.PlanVerify\n\
         open TritFormal.WSP.PlanRow\n\
         open TritFormal.WSP.PlanRowSearch\n\n\
         /-- `solve_row` 搜索状态机对拍用例（含精确节点数与预算分类）。 -/\n\
         structure RowSearchCase where\n  name : String\n  layer : PlanLayerCase\n  row : Nat\n  constraints : List RowConstraintCase\n  maxChanges : Nat\n  maxNodes : Nat\n  expected : RowSolveOutcome\n  deriving DecidableEq\n\n\
         def RowSearchCase.agree (c : RowSearchCase) : Bool :=\n  \
         let L := c.layer.toLayer\n  \
         let actual := solveRowModel L c.row (c.layer.w.getD c.row [])\n    \
         (c.layer.b.getD c.row .Unknown)\n    \
         (c.constraints.map RowConstraintCase.toConstraint)\n    \
         {{ maxChanges := c.maxChanges, maxNodes := c.maxNodes }}\n  \
         decide (actual = c.expected) && actual.budgetOk c.maxNodes\n\n\
         def rowSearchCases : List RowSearchCase := [\n{}\n]\n\n\
         theorem row_search_agree : rowSearchCases.all RowSearchCase.agree = true := by decide\n\n\
         end PlanRowSearchVectors\n",
        defaults.max_row_changes,
        defaults.max_row_nodes,
        defaults.max_total_nodes,
        defaults.max_hidden_edits,
        defaults.max_branch,
        failure_rows,
        row_search_rows()
    )
}
