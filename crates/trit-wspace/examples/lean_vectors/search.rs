//! 生成 `WspVectors.lean` 的 `PlanSearch` 段：真跑 Rust `plan_edits_detailed`，
//! 用 Lean `solveRowModel` 实例化 `WSPPlanSearch.planEditsDetailedModel`，
//! 对拍成功计划与失败分类 / 节点数 / 失配数。
use trit_wspace::plan::{
    PlanFailureReason, PlanOptions, PlanOutcome, PlanStep, plan_edits_detailed,
};
use trit_wspace::{Layer, Net, Oracle, Trit};

fn layer(rows: usize, cols: usize, w: &[i8], b: &[i8]) -> Layer {
    Layer::new(rows, cols, w, b).expect("夹具层必须合法")
}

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

fn lean_samples(inputs: &[Vec<Trit>], outputs: &[Vec<Trit>]) -> String {
    inputs
        .iter()
        .zip(outputs)
        .map(|(input, output)| {
            format!(
                "{{ input := {}, output := {} }}",
                lean_trits(input),
                lean_trits(output)
            )
        })
        .collect::<Vec<_>>()
        .join(",\n    ")
}

fn lean_step(step: &PlanStep) -> String {
    let checks = step
        .checks
        .iter()
        .map(|check| {
            format!(
                "{{ input := {}, target := {}, preactivation := {} }}",
                lean_trits(&check.input),
                lean_trit(check.target),
                check.preactivation
            )
        })
        .collect::<Vec<_>>()
        .join(", ");
    format!(
        "{{ layer := {}, row := {}, beforeW := {}, beforeB := {}, afterW := {}, afterB := {}, changed := {}, checks := [{}] }}",
        step.layer,
        step.row,
        lean_trits(&step.before_weights),
        lean_trit(step.before_bias),
        lean_trits(&step.after_weights),
        lean_trit(step.after_bias),
        step.changed,
        checks
    )
}

fn lean_reason(reason: &PlanFailureReason) -> String {
    match reason {
        PlanFailureReason::EmptyNetwork => "PlanFailureReason.emptyNetwork".to_owned(),
        PlanFailureReason::RowInfeasible {
            layer,
            row,
            max_changes,
        } => format!("PlanFailureReason.rowInfeasible {layer} {row} {max_changes}"),
        PlanFailureReason::RowBudgetExhausted { layer, row } => {
            format!("PlanFailureReason.rowBudgetExhausted {layer} {row}")
        }
        PlanFailureReason::TotalBudgetExhausted => {
            "PlanFailureReason.totalBudgetExhausted".to_owned()
        }
        PlanFailureReason::NoHiddenCandidates => "PlanFailureReason.noHiddenCandidates".to_owned(),
        PlanFailureReason::HiddenCandidatesExhausted { tried, budget_hits } => {
            format!("PlanFailureReason.hiddenCandidatesExhausted {tried} {budget_hits}")
        }
        PlanFailureReason::VerificationFailed => "PlanFailureReason.verificationFailed".to_owned(),
    }
}

fn lean_verdict(outcome: &PlanOutcome) -> String {
    match outcome {
        PlanOutcome::Solved(plan) => format!(
            "SearchVerdict.solved [{}] {}",
            plan.steps
                .iter()
                .map(lean_step)
                .collect::<Vec<_>>()
                .join(", "),
            plan.nodes
        ),
        PlanOutcome::Failed(failure) => format!(
            "SearchVerdict.failed ({}) {} {}",
            lean_reason(&failure.reason),
            failure.nodes,
            failure.mismatches
        ),
    }
}

struct SearchFixture {
    name: &'static str,
    layers: Vec<Layer>,
    inputs: Vec<Vec<Trit>>,
    outputs: Vec<Vec<Trit>>,
    options: PlanOptions,
}

fn options_with(
    max_row_changes: usize,
    max_row_nodes: u64,
    max_total_nodes: u64,
    max_hidden_edits: usize,
    max_branch: usize,
) -> PlanOptions {
    PlanOptions {
        max_row_changes,
        max_row_nodes,
        max_total_nodes,
        max_hidden_edits,
        max_branch,
    }
}

fn fixtures() -> Vec<SearchFixture> {
    use Trit::{Neg, Pos, Zero};
    let identity = layer(2, 2, &[1, 0, 0, 1], &[0, 0]);
    vec![
        SearchFixture {
            name: "search_single_solved",
            layers: vec![layer(1, 1, &[1], &[-1])],
            inputs: vec![vec![Pos], vec![Neg], vec![Zero]],
            outputs: vec![vec![Neg], vec![Neg], vec![Neg]],
            options: PlanOptions::default(),
        },
        SearchFixture {
            name: "search_single_exact",
            layers: vec![layer(1, 1, &[1], &[0])],
            inputs: vec![vec![Pos], vec![Neg], vec![Zero]],
            outputs: vec![vec![Pos], vec![Neg], vec![Zero]],
            options: PlanOptions::default(),
        },
        SearchFixture {
            name: "search_single_infeasible",
            layers: vec![layer(1, 2, &[1, 1], &[0])],
            inputs: vec![vec![Pos, Pos]],
            outputs: vec![vec![Neg]],
            options: options_with(1, 200_000, 2_000_000, 1, 64),
        },
        SearchFixture {
            name: "search_row_budget_zero",
            layers: vec![layer(1, 1, &[1], &[0])],
            inputs: vec![vec![Pos]],
            outputs: vec![vec![Neg]],
            options: options_with(6, 0, 2_000_000, 1, 64),
        },
        SearchFixture {
            name: "search_total_budget_zero",
            layers: vec![layer(1, 1, &[1], &[0])],
            inputs: vec![vec![Pos]],
            outputs: vec![vec![Neg]],
            options: options_with(6, 200_000, 0, 1, 64),
        },
        SearchFixture {
            name: "search_two_layer_hidden_exhausted",
            layers: vec![identity, layer(1, 2, &[1, 1], &[0])],
            inputs: vec![vec![Pos, Pos]],
            outputs: vec![vec![Neg]],
            options: options_with(0, 200_000, 2_000_000, 1, 1),
        },
        SearchFixture {
            name: "search_residual_hidden_exhausted",
            layers: vec![
                layer(2, 2, &[1, 1, 1, -1], &[0, 0]).residual(),
                layer(1, 2, &[1, 1], &[0]),
            ],
            inputs: vec![
                vec![Pos, Pos],
                vec![Pos, Neg],
                vec![Neg, Pos],
                vec![Neg, Neg],
            ],
            outputs: vec![vec![Pos], vec![Neg], vec![Neg], vec![Pos]],
            options: PlanOptions::default(),
        },
        SearchFixture {
            name: "search_residual_hidden_solved",
            layers: vec![
                layer(2, 2, &[0, 0, 0, 0], &[0, 0]).residual(),
                layer(1, 2, &[0, 0], &[0]),
            ],
            inputs: vec![vec![Zero, Zero], vec![Zero, Pos]],
            outputs: vec![vec![Neg], vec![Pos]],
            options: PlanOptions::default(),
        },
    ]
}

fn expected(fixture: &SearchFixture) -> PlanOutcome {
    let net = Net::new(fixture.layers.clone()).expect("夹具网络有效");
    let oracle =
        Oracle::new(fixture.inputs.clone(), fixture.outputs.clone()).expect("夹具 oracle 有效");
    plan_edits_detailed(&net, &oracle, &fixture.options).expect("计划不报错")
}

fn render_options(options: &PlanOptions) -> String {
    format!(
        "{{ maxRowChanges := {}, maxRowNodes := {}, maxTotalNodes := {}, maxHiddenEdits := {}, maxBranch := {} }}",
        options.max_row_changes,
        options.max_row_nodes,
        options.max_total_nodes,
        options.max_hidden_edits,
        options.max_branch
    )
}

/// 生成 `WspVectors.lean` 的 `PlanSearch` 段。
pub fn render() -> String {
    let rows = fixtures()
        .iter()
        .map(|fixture| {
            let outcome = expected(fixture);
            format!(
                "  {{ name := \"{}\", layers := [{}], samples := [{}], options := {}, expected := {} }}",
                fixture.name,
                fixture
                    .layers
                    .iter()
                    .map(lean_layer)
                    .collect::<Vec<_>>()
                    .join(", "),
                lean_samples(&fixture.inputs, &fixture.outputs),
                render_options(&fixture.options),
                lean_verdict(&outcome)
            )
        })
        .collect::<Vec<_>>()
        .join(",\n");
    format!(
        "\nsection PlanSearch\n\n\
         open TritFormal.WSP\n\
         open TritFormal.WSP.PlanVerify\n\
         open TritFormal.WSP.PlanRow\n\
         open TritFormal.WSP.PlanRowSearch\n\
         open TritFormal.WSP.PlanSearch\n\n\
         /-- 期望诊断：成功计划步骤表或失败分类 + 节点数 + 失配数。 -/\n\
         inductive SearchVerdict where\n  \
         | solved (steps : List PlanStepCase) (nodes : Nat)\n  \
         | failed (reason : PlanFailureReason) (nodes : Nat) (mismatches : Nat)\n  \
         deriving DecidableEq\n\n\
         /-- 一次 `plan_edits_detailed` 搜索对拍用例。 -/\n\
         structure SearchCase where\n  name : String\n  layers : List PlanLayerCase\n  samples : List PlanSampleCase\n  options : PlanOptions\n  expected : SearchVerdict\n\n\
         def SearchCase.toNet (c : SearchCase) : PlanNet :=\n  {{ layers := c.layers.map PlanLayerCase.toLayer }}\n\n\
         def SearchCase.toSamples (c : SearchCase) : List Sample :=\n  c.samples.map PlanSampleCase.toSample\n\n\
         /-- Lean 搜索模型（含独立复核门）与 Rust 结果一致。 -/\n\
         def SearchCase.agree (c : SearchCase) : Bool :=\n  \
         let actual := planEditsDetailedModel solveRowModel c.toNet c.toSamples c.options\n  \
         match c.expected, actual with\n  \
         | .solved expectedSteps nodes, .solved plan actualNodes =>\n      \
         decide (plan.steps = expectedSteps.map PlanStepCase.toStep) &&\n      \
         decide (actualNodes = nodes) &&\n      \
         decide (verifyPlan c.toNet plan c.toSamples = true)\n  \
         | .failed expectedReason nodes mismatches, .failed failure =>\n      \
         decide (failure.reason = expectedReason) &&\n      \
         decide (failure.nodes = nodes) &&\n      \
         decide (failure.mismatches = mismatches)\n  \
         | _, _ => false\n\n\
         /-- Rust 侧真跑 `plan_edits_detailed` 得到的搜索对拍用例表。 -/\n\
         def searchCases : List SearchCase := [\n{rows}\n]\n\n\
         /-- 搜索控制流、失败分类与节点预算与 Lean 模型逐例一致。 -/\n\
         theorem search_agree : searchCases.all SearchCase.agree = true := by decide\n\n\
         end PlanSearch\n"
    )
}
