//! `WspVectors` 的 `PlanDeep` 段：深层残差 plan 搜索与 lift 复核向量（3 层残差成功、候选耗尽失败、逐步 `makeStep`）。

use trit_wspace::plan::{
    PlanFailureReason, PlanOptions, PlanOutcome, PlanStep, RowCheck, RowConstraint,
    RowSolveOptions, RowSolveOutcome, lean_hidden_candidates, plan_edits_detailed, solve_row,
    verify_plan,
};
use trit_wspace::{Layer, Net, Oracle, Trit};

pub(super) fn layer(rows: usize, cols: usize, w: &[i8], b: &[i8], residual: bool) -> Layer {
    let l = Layer::new(rows, cols, w, b).expect("深层夹具层必须合法");
    if residual { l.residual() } else { l }
}

fn lean_trit(value: Trit) -> &'static str {
    match value {
        Trit::Neg => ".False",
        Trit::Zero => ".Unknown",
        Trit::Pos => ".True",
    }
}

pub(super) fn lean_trits(values: &[Trit]) -> String {
    let body = values
        .iter()
        .map(|&value| lean_trit(value))
        .collect::<Vec<_>>()
        .join(", ");
    format!("[{body}]")
}

pub(super) fn lean_layer(layer: &Layer) -> String {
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

pub(super) fn lean_samples(inputs: &[Vec<Trit>], outputs: &[Vec<Trit>]) -> String {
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

fn lean_step_constraints(checks: &[RowCheck]) -> String {
    checks
        .iter()
        .map(|check| {
            format!(
                "{{ input := {}, target := {} }}",
                lean_trits(&check.input),
                lean_trit(check.target)
            )
        })
        .collect::<Vec<_>>()
        .join(", ")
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
        } => {
            format!("PlanFailureReason.rowInfeasible {layer} {row} {max_changes}")
        }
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

struct DeepFixture {
    name: &'static str,
    layers: Vec<Layer>,
    inputs: Vec<Vec<Trit>>,
    outputs: Vec<Vec<Trit>>,
    options: PlanOptions,
}

struct RowScriptOwned {
    layer: Layer,
    row: usize,
    constraints: Vec<RowConstraint>,
    max_changes: usize,
    max_nodes: u64,
    outcome: RowSolveOutcome,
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

fn row_options(options: &PlanOptions, nodes: u64) -> RowSolveOptions {
    RowSolveOptions {
        max_changes: options.max_row_changes,
        max_nodes: options
            .max_row_nodes
            .min(options.max_total_nodes.saturating_sub(nodes)),
    }
}

fn single_output_scripts(fixture: &DeepFixture) -> Vec<RowScriptOwned> {
    let net = Net::new(fixture.layers.clone()).expect("深层网络有效");
    let last = net.depth() - 1;
    let layer = net.layer(last).expect("输出层存在");
    let constraints = output_constraints(&net, &fixture.inputs, &fixture.outputs, 0);
    let opts = row_options(&fixture.options, 0);
    let outcome = solve_row(layer, 0, &constraints, &opts).expect("solve_row 不报错");
    vec![RowScriptOwned {
        layer: layer.clone(),
        row: 0,
        constraints,
        max_changes: opts.max_changes,
        max_nodes: opts.max_nodes,
        outcome,
    }]
}

fn hidden_candidate_scripts(fixture: &DeepFixture) -> (Vec<RowScriptOwned>, u64) {
    let net = Net::new(fixture.layers.clone()).expect("深层网络有效");
    let oracle = Oracle::new(fixture.inputs.clone(), fixture.outputs.clone()).expect("oracle");
    let mut scripts = single_output_scripts(fixture);
    let mut nodes: u64 = scripts.iter().map(|script| script.outcome.nodes()).sum();
    let candidates =
        lean_hidden_candidates(&net, &oracle, &fixture.options, &[]).expect("候选生成不报错");
    assert!(!candidates.is_empty(), "深层残差夹具应有隐藏候选");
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
    (scripts, nodes)
}

fn deep_fixtures() -> Vec<DeepFixture> {
    use Trit::{Neg, Pos};
    let id = layer(2, 2, &[1, 0, 0, 1], &[0, 0], true);
    let out = layer(1, 2, &[1, 1], &[0], false);
    let corners = vec![
        vec![Pos, Pos],
        vec![Pos, Neg],
        vec![Neg, Pos],
        vec![Neg, Neg],
    ];
    let exhausted = PlanOptions {
        max_row_changes: 0,
        max_branch: 1,
        max_hidden_edits: 1,
        ..Default::default()
    };
    vec![
        DeepFixture {
            name: "search_deep_residual_solved",
            layers: vec![id.clone(), id.clone(), out.clone()],
            inputs: corners,
            outputs: vec![vec![Pos], vec![Neg], vec![Neg], vec![Neg]],
            options: PlanOptions::default(),
        },
        DeepFixture {
            name: "search_deep_residual_hidden_exhausted",
            layers: vec![id.clone(), id.clone(), out.clone()],
            inputs: vec![vec![Pos, Pos]],
            outputs: vec![vec![Neg]],
            options: exhausted,
        },
    ]
}

fn lift_fixtures() -> Vec<DeepFixture> {
    use Trit::{Neg, Pos};
    let id = layer(2, 2, &[1, 0, 0, 1], &[0, 0], true);
    let out = layer(1, 2, &[1, 1], &[0], false);
    vec![DeepFixture {
        name: "lift_deep_residual_output",
        layers: vec![id.clone(), id.clone(), out],
        inputs: vec![
            vec![Pos, Pos],
            vec![Pos, Neg],
            vec![Neg, Pos],
            vec![Neg, Neg],
        ],
        outputs: vec![vec![Pos], vec![Neg], vec![Neg], vec![Neg]],
        options: PlanOptions::default(),
    }]
}

fn search_case(fixture: &DeepFixture) -> String {
    let net = Net::new(fixture.layers.clone()).expect("深层网络有效");
    let oracle = Oracle::new(fixture.inputs.clone(), fixture.outputs.clone()).expect("oracle");
    let outcome = plan_edits_detailed(&net, &oracle, &fixture.options).expect("计划不报错");
    let scripts = match &outcome {
        PlanOutcome::Failed(failure)
            if matches!(
                failure.reason,
                PlanFailureReason::HiddenCandidatesExhausted { .. }
            ) =>
        {
            let (scripts, nodes) = hidden_candidate_scripts(fixture);
            assert_eq!(
                failure.nodes, nodes,
                "{} 节点数应与脚本之和一致",
                fixture.name
            );
            scripts
        }
        _ => single_output_scripts(fixture),
    };
    format!(
        "  {{ name := \"{}\", layers := [{}], samples := [{}], options := {}, scripts := [{}], expected := {} }}",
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
}

fn lift_case(fixture: &DeepFixture) -> (String, String) {
    let net = Net::new(fixture.layers.clone()).expect("深层网络有效");
    let oracle = Oracle::new(fixture.inputs.clone(), fixture.outputs.clone()).expect("oracle");
    let outcome = plan_edits_detailed(&net, &oracle, &fixture.options).expect("计划不报错");
    let PlanOutcome::Solved(plan) = outcome else {
        panic!("用例 {} 应当有解", fixture.name);
    };
    assert!(
        verify_plan(&net, &oracle, &plan).expect("计划可复核"),
        "用例 {} 必须通过 verify_plan",
        fixture.name
    );
    let solved = format!(
        "  {{ name := \"{}\", layers := [{}], samples := [{}], steps := [{}] }}",
        fixture.name,
        fixture
            .layers
            .iter()
            .map(lean_layer)
            .collect::<Vec<_>>()
            .join(", "),
        lean_samples(&fixture.inputs, &fixture.outputs),
        plan.steps
            .iter()
            .map(lean_step)
            .collect::<Vec<_>>()
            .join(", ")
    );
    let step = plan
        .steps
        .iter()
        .enumerate()
        .map(|(index, step)| {
            let layer = fixture.layers.get(step.layer).expect("步骤层号在界内");
            format!(
                "  {{ name := \"{}_step{}\", layer := {}, layerIndex := {}, row := {}, afterW := {}, afterB := {}, changed := {}, constraints := [{}], expected := {} }}",
                fixture.name,
                index,
                lean_layer(layer),
                step.layer,
                step.row,
                lean_trits(&step.after_weights),
                lean_trit(step.after_bias),
                step.changed,
                lean_step_constraints(&step.checks),
                lean_step(step)
            )
        })
        .collect::<Vec<_>>()
        .join(",\n");
    (solved, step)
}

/// 生成深层残差 `PlanSearchDeep` / `PlanLiftDeep` 两段；错误门向量由 `plan_errors` 生成。
pub fn render() -> String {
    let search = deep_fixtures()
        .iter()
        .map(search_case)
        .collect::<Vec<_>>()
        .join(",\n");
    let mut solved_rows = Vec::new();
    let mut step_rows = Vec::new();
    for fixture in lift_fixtures() {
        let (solved, steps) = lift_case(&fixture);
        solved_rows.push(solved);
        if !steps.is_empty() {
            step_rows.push(steps);
        }
    }
    format!(
        "\nsection PlanSearchDeep\n\n\
         open TritFormal.WSP\n\
         open TritFormal.WSP.PlanVerify\n\
         open TritFormal.WSP.PlanRow\n\
         open TritFormal.WSP.PlanSearch\n\n\
         /-- 深层残差网络搜索对拍：残差两层 + 输出层的成功与隐藏候选耗尽。 -/\n\
         def deepSearchCases : List SearchCase := [\n{search}\n]\n\n\
         /-- 深层残差搜索与 Lean 模型逐例一致（含残差前向与复核门）。 -/\n\
         theorem deep_search_agree : deepSearchCases.all SearchCase.agree = true := by decide\n\n\
         end PlanSearchDeep\n\
         \n\
         section PlanLiftDeep\n\n\
         open TritFormal.WSP\n\
         open TritFormal.WSP.PlanVerify\n\
         open TritFormal.WSP.PlanRow\n\
         open TritFormal.WSP.PlanLift\n\n\
         /-- 深层残差 `plan_edits_detailed` 成功用例。 -/\n\
         def deepLiftSolvedCases : List LiftSolvedCase := [\n{solved}\n]\n\n\
         /-- 深层残差成功计划的 `makeStep` 对拍表。 -/\n\
         def deepLiftStepCases : List LiftStepCase := [\n{steps}\n]\n\n\
         /-- 深层残差计划复核门与 `verifyPlan` 与 Rust 一致。 -/\n\
         theorem deep_lift_solved_agree : deepLiftSolvedCases.all LiftSolvedCase.agree = true := by decide\n\n\
         /-- 深层残差步骤 `makeStep` 与 Rust 一致。 -/\n\
         theorem deep_lift_step_agree : deepLiftStepCases.all LiftStepCase.agree = true := by decide\n\n\
         end PlanLiftDeep\n",
        search = search,
        solved = solved_rows.join(",\n"),
        steps = step_rows.join(",\n")
    )
}
