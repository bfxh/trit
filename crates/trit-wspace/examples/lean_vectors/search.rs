//! 生成 `WspVectors.lean` 的 `PlanSearch` 段：真跑 Rust `plan_edits_detailed` /
//! `solve_row`，用脚本化行求解器（按层、行、约束与行预算查表）实例化 Lean
//! `WSPPlanSearch.planEditsDetailedModel`，对拍成功计划与失败分类 / 节点数 / 失配数。
use trit_wspace::plan::{
    PlanFailureReason, PlanOptions, PlanOutcome, PlanStep, RowConstraint, RowSolveOptions,
    RowSolveOutcome, lean_hidden_candidates, plan_edits_detailed, solve_row,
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

fn lean_row_outcome(outcome: &RowSolveOutcome) -> String {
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

fn layer_inputs(net: &Net, inputs: &[Vec<Trit>], layer_index: usize) -> Vec<Vec<Trit>> {
    if layer_index == 0 {
        return inputs.to_vec();
    }
    let prefix = Net::new(net.layers()[..layer_index].to_vec()).expect("前缀网络有效");
    inputs
        .iter()
        .map(|input| prefix.forward(input).expect("前缀前向可算"))
        .collect()
}

fn output_constraints(
    net: &Net,
    inputs: &[Vec<Trit>],
    outputs: &[Vec<Trit>],
    row: usize,
) -> Vec<RowConstraint> {
    let last = net.depth() - 1;
    layer_inputs(net, inputs, last)
        .iter()
        .zip(outputs)
        .map(|(input, output)| RowConstraint {
            input: input.clone(),
            target: output[row],
        })
        .collect()
}

struct RowScriptOwned {
    layer: Layer,
    row: usize,
    constraints: Vec<RowConstraint>,
    max_changes: usize,
    max_nodes: u64,
    outcome: RowSolveOutcome,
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

fn row_options(options: &PlanOptions, nodes: u64) -> RowSolveOptions {
    RowSolveOptions {
        max_changes: options.max_row_changes,
        max_nodes: options
            .max_row_nodes
            .min(options.max_total_nodes.saturating_sub(nodes)),
    }
}

fn single_output_scripts(fixture: &SearchFixture, initial_nodes: u64) -> Vec<RowScriptOwned> {
    let net = Net::new(fixture.layers.clone()).expect("夹具网络有效");
    let last = net.depth() - 1;
    let layer = net.layer(last).expect("输出层存在");
    let mut scripts = Vec::new();
    let mut nodes = initial_nodes;
    for row in 0..layer.rows() {
        let constraints = output_constraints(&net, &fixture.inputs, &fixture.outputs, row);
        let opts = row_options(&fixture.options, nodes);
        let outcome = solve_row(layer, row, &constraints, &opts).expect("solve_row 不报错");
        nodes = nodes.saturating_add(outcome.nodes());
        scripts.push(RowScriptOwned {
            layer: layer.clone(),
            row,
            constraints,
            max_changes: opts.max_changes,
            max_nodes: opts.max_nodes,
            outcome,
        });
    }
    scripts
}

fn hidden_candidate_scripts(fixture: &SearchFixture) -> (Vec<RowScriptOwned>, u64, usize) {
    let net = Net::new(fixture.layers.clone()).expect("夹具网络有效");
    let oracle =
        Oracle::new(fixture.inputs.clone(), fixture.outputs.clone()).expect("夹具 oracle 有效");
    let mut scripts = single_output_scripts(fixture, 0);
    let out_nodes = scripts
        .iter()
        .map(|script| script.outcome.nodes())
        .sum::<u64>();
    let candidates =
        lean_hidden_candidates(&net, &oracle, &fixture.options, &[]).expect("候选生成不报错");
    assert!(!candidates.is_empty(), "两层夹具应有隐藏候选");
    let mut nodes = out_nodes;
    for (layer_index, row, targets, _) in candidates {
        let layer = net.layer(layer_index).expect("候选层存在");
        let constraints: Vec<RowConstraint> = layer_inputs(&net, &fixture.inputs, layer_index)
            .into_iter()
            .zip(targets)
            .map(|(input, target)| RowConstraint { input, target })
            .collect();
        let opts = row_options(&fixture.options, nodes);
        let outcome = solve_row(layer, row, &constraints, &opts).expect("solve_row 不报错");
        nodes = nodes.saturating_add(outcome.nodes());
        scripts.push(RowScriptOwned {
            layer: layer.clone(),
            row,
            constraints,
            max_changes: opts.max_changes,
            max_nodes: opts.max_nodes,
            outcome,
        });
    }
    (scripts, nodes, 0)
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
    ]
}

fn expected_and_scripts(fixture: &SearchFixture) -> (PlanOutcome, Vec<RowScriptOwned>) {
    let net = Net::new(fixture.layers.clone()).expect("夹具网络有效");
    let oracle =
        Oracle::new(fixture.inputs.clone(), fixture.outputs.clone()).expect("夹具 oracle 有效");
    let outcome = plan_edits_detailed(&net, &oracle, &fixture.options).expect("计划不报错");
    if fixture.name == "search_two_layer_hidden_exhausted" {
        let (scripts, nodes, _) = hidden_candidate_scripts(fixture);
        let PlanOutcome::Failed(failure) = &outcome else {
            panic!("两层耗尽夹具应当失败");
        };
        assert_eq!(
            failure.reason,
            PlanFailureReason::HiddenCandidatesExhausted {
                tried: 1,
                budget_hits: 0
            }
        );
        assert_eq!(failure.nodes, nodes, "节点数应与两次 solve_row 之和一致");
        (outcome, scripts)
    } else if fixture.options.max_total_nodes == 0 {
        assert_eq!(
            outcome,
            PlanOutcome::Failed(trit_wspace::plan::PlanFailure {
                reason: PlanFailureReason::TotalBudgetExhausted,
                nodes: 0,
                mismatches: 1,
            })
        );
        (outcome, Vec::new())
    } else {
        let scripts = single_output_scripts(fixture, 0);
        if fixture.name == "search_row_budget_zero" {
            assert_eq!(
                outcome,
                PlanOutcome::Failed(trit_wspace::plan::PlanFailure {
                    reason: PlanFailureReason::RowBudgetExhausted { layer: 0, row: 0 },
                    nodes: 0,
                    mismatches: 1,
                })
            );
        }
        (outcome, scripts)
    }
}

fn render_script(script: &RowScriptOwned) -> String {
    format!(
        "{{ layer := {}, row := {}, constraints := [{}], maxChanges := {}, maxNodes := {}, outcome := {} }}",
        lean_layer(&script.layer),
        script.row,
        lean_constraints(&script.constraints),
        script.max_changes,
        script.max_nodes,
        lean_row_outcome(&script.outcome)
    )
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
            let (outcome, scripts) = expected_and_scripts(fixture);
            format!(
                "  {{ name := \"{}\", layers := [{}], samples := [{}], options := {}, \
                 scripts := [{}], expected := {} }}",
                fixture.name,
                fixture
                    .layers
                    .iter()
                    .map(lean_layer)
                    .collect::<Vec<_>>()
                    .join(", "),
                lean_samples(&fixture.inputs, &fixture.outputs),
                render_options(&fixture.options),
                scripts
                    .iter()
                    .map(render_script)
                    .collect::<Vec<_>>()
                    .join(", "),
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
         open TritFormal.WSP.PlanSearch\n\n\
         /-- 脚本化行求解器条目：按层、行、约束与行预算匹配 Rust `solve_row` 结果。 -/\n\
         structure RowScript where\n  layer : PlanLayerCase\n  row : Nat\n  constraints : List RowConstraintCase\n  maxChanges : Nat\n  maxNodes : Nat\n  outcome : RowSolveOutcome\n\n\
         /-- 查表行求解器；未命中时返回 `.infeasible 0`，向量应覆盖全部真实调用。 -/\n\
         def lookupRowScript (scripts : List RowScript)\n    \
         (L : PlanLayer) (rowIndex : Nat) (_oldW : List Trit) (_oldB : Trit)\n    \
         (constraints : List RowConstraint) (opts : RowSolveOptions) : RowSolveOutcome :=\n  \
         match scripts.find? (fun s =>\n    \
         let sc := s.constraints.map RowConstraintCase.toConstraint\n    \
         decide (s.layer.toLayer = L && s.row = rowIndex && sc = constraints &&\n      \
         s.maxChanges = opts.maxChanges && s.maxNodes = opts.maxNodes)) with\n  \
         | some s => s.outcome\n  \
         | none => .infeasible 0\n\n\
         /-- 期望诊断：成功计划步骤表或失败分类 + 节点数 + 失配数。 -/\n\
         inductive SearchVerdict where\n  \
         | solved (steps : List PlanStepCase) (nodes : Nat)\n  \
         | failed (reason : PlanFailureReason) (nodes : Nat) (mismatches : Nat)\n  \
         deriving DecidableEq\n\n\
         /-- 一次 `plan_edits_detailed` 搜索对拍用例。 -/\n\
         structure SearchCase where\n  name : String\n  layers : List PlanLayerCase\n  samples : List PlanSampleCase\n  options : PlanOptions\n  scripts : List RowScript\n  expected : SearchVerdict\n\n\
         def SearchCase.toNet (c : SearchCase) : PlanNet :=\n  {{ layers := c.layers.map PlanLayerCase.toLayer }}\n\n\
         def SearchCase.toSamples (c : SearchCase) : List Sample :=\n  c.samples.map PlanSampleCase.toSample\n\n\
         /-- Lean 搜索模型（含独立复核门）与 Rust 结果一致。 -/\n\
         def SearchCase.agree (c : SearchCase) : Bool :=\n  \
         let actual := planEditsDetailedModel (lookupRowScript c.scripts) c.toNet c.toSamples c.options\n  \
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
