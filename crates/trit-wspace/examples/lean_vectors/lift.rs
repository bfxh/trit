//! 生成 `WspVectors.lean` 的 `PlanLift` 段：把 Rust `plan::plan_edits_detailed`
//! 的真实结果变成 Lean `WSPPlanLift` 的逐例对拍向量。
//!
//! - solved 用例真跑 `plan_edits_detailed` / `verify_plan` / `plan_edits`，Lean 用
//!   `planEditsDetailed` + `verifyPlan` 复核完整结果（含步骤与节点数）；
//! - step 用例从 solved 计划的每一步提取，Lean 用 `makeStep` 精确重建 `PlanStep`；
//! - 失败诊断用例放在 `lift_failed.rs`，覆盖全部公开可触发的 `PlanFailureReason`。

#[path = "lift_failed.rs"]
mod lift_failed;

use trit_wspace::plan::{
    EditPlan, PlanOptions, PlanOutcome, PlanStep, RowCheck, plan_edits, plan_edits_detailed,
    verify_plan,
};
use trit_wspace::{Layer, Net, Oracle, Trit};

pub(super) fn layer(rows: usize, cols: usize, w: &[i8], b: &[i8]) -> Layer {
    Layer::new(rows, cols, w, b).expect("夹具层必须合法")
}

pub(super) fn lean_trit(value: Trit) -> &'static str {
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
    let body = checks
        .iter()
        .map(|check| {
            format!(
                "{{ input := {}, target := {} }}",
                lean_trits(&check.input),
                lean_trit(check.target)
            )
        })
        .collect::<Vec<_>>()
        .join(", ");
    format!("[{body}]")
}

fn pair(a: Trit, b: Trit) -> Vec<Trit> {
    vec![a, b]
}

pub(super) fn lean_options(options: &PlanOptions) -> String {
    format!(
        "{{ maxRowChanges := {}, maxRowNodes := {}, maxTotalNodes := {}, maxHiddenEdits := {}, maxBranch := {} }}",
        options.max_row_changes,
        options.max_row_nodes,
        options.max_total_nodes,
        options.max_hidden_edits,
        options.max_branch
    )
}

struct SolvedFixture {
    name: &'static str,
    layers: Vec<Layer>,
    inputs: Vec<Vec<Trit>>,
    outputs: Vec<Vec<Trit>>,
    options: PlanOptions,
}

fn forward_outputs(net: &Net, inputs: &[Vec<Trit>]) -> Vec<Vec<Trit>> {
    inputs
        .iter()
        .map(|input| net.forward(input).expect("夹具前向必须可算"))
        .collect()
}

fn solved_fixtures() -> Vec<SolvedFixture> {
    let identity = layer(2, 2, &[1, 0, 0, 1], &[0, 0]);
    let four_inputs = vec![
        pair(Trit::Pos, Trit::Pos),
        pair(Trit::Pos, Trit::Neg),
        pair(Trit::Neg, Trit::Pos),
        pair(Trit::Neg, Trit::Neg),
    ];
    let good_out = Net::new(vec![identity.clone(), layer(1, 2, &[1, 1], &[-1])])
        .expect("输出层回推夹具网络有效");
    let out_outputs = forward_outputs(&good_out, &four_inputs);
    let hidden_good = Net::new(vec![
        layer(2, 2, &[1, 0, 1, 1], &[0, -1]),
        layer(1, 2, &[1, 1], &[0]),
    ])
    .expect("隐藏层回推夹具网络有效");
    let hidden_outputs = forward_outputs(&hidden_good, &four_inputs);
    let one_inputs = vec![vec![Trit::Pos], vec![Trit::Neg], vec![Trit::Zero]];
    let exact_net = Net::new(vec![layer(1, 1, &[1], &[-1])]).expect("单层夹具网络有效");
    let exact_outputs = forward_outputs(&exact_net, &one_inputs);
    vec![
        SolvedFixture {
            name: "lift_output_edit_1x1",
            layers: vec![layer(1, 1, &[1], &[-1])],
            inputs: one_inputs.clone(),
            outputs: vec![vec![Trit::Neg], vec![Trit::Neg], vec![Trit::Neg]],
            options: PlanOptions::default(),
        },
        SolvedFixture {
            name: "lift_output_already_exact",
            layers: vec![layer(1, 1, &[1], &[-1])],
            inputs: one_inputs,
            outputs: exact_outputs,
            options: PlanOptions::default(),
        },
        SolvedFixture {
            name: "lift_output_edit_two_layer",
            layers: vec![identity.clone(), layer(1, 2, &[1, 0], &[-1])],
            inputs: four_inputs.clone(),
            outputs: out_outputs,
            options: PlanOptions::default(),
        },
        SolvedFixture {
            name: "lift_hidden_row_pushback",
            layers: vec![identity.clone(), layer(1, 2, &[1, 1], &[0])],
            inputs: four_inputs.clone(),
            outputs: hidden_outputs,
            options: PlanOptions::default(),
        },
        SolvedFixture {
            name: "lift_hidden_two_edits",
            layers: vec![identity.clone(), identity, layer(1, 2, &[1, 1], &[0])],
            inputs: four_inputs,
            outputs: vec![
                vec![Trit::Zero],
                vec![Trit::Neg],
                vec![Trit::Neg],
                vec![Trit::Neg],
            ],
            options: PlanOptions {
                max_hidden_edits: 2,
                ..PlanOptions::default()
            },
        },
    ]
}

fn assert_solved(fixture: &SolvedFixture) -> EditPlan {
    let net = Net::new(fixture.layers.clone()).expect("solved 夹具网络有效");
    let oracle = Oracle::new(fixture.inputs.clone(), fixture.outputs.clone())
        .expect("solved 夹具 oracle 有效");
    let outcome = plan_edits_detailed(&net, &oracle, &fixture.options).expect("计划不报错");
    let PlanOutcome::Solved(plan) = outcome else {
        panic!("用例 {} 应当有解: {}", fixture.name, outcome_str(&outcome));
    };
    assert!(
        verify_plan(&net, &oracle, &plan).expect("计划可复核"),
        "用例 {} 的 verify_plan 必须为 true",
        fixture.name
    );
    assert_eq!(
        plan_edits(&net, &oracle, &fixture.options).expect("计划不报错"),
        Some(plan.clone()),
        "用例 {} 的 plan_edits 与 detailed 不一致",
        fixture.name
    );
    plan
}

pub(super) fn outcome_str(outcome: &PlanOutcome) -> String {
    match outcome {
        PlanOutcome::Solved(plan) => format!("Solved(steps={})", plan.steps.len()),
        PlanOutcome::Failed(failure) => format!("Failed({:?})", failure.reason),
    }
}

/// 生成 `WspVectors.lean` 的 `PlanLift` 段。
pub fn render() -> String {
    let mut solved_rows = Vec::new();
    let mut step_rows = Vec::new();
    for fixture in solved_fixtures() {
        let plan = assert_solved(&fixture);
        let steps = &plan.steps;
        solved_rows.push(format!(
            "  {{ name := \"{}\", layers := [{}], samples := [{}], options := {}, \
             steps := [{}], nodes := {} }}",
            fixture.name,
            fixture
                .layers
                .iter()
                .map(lean_layer)
                .collect::<Vec<_>>()
                .join(", "),
            lean_samples(&fixture.inputs, &fixture.outputs),
            lean_options(&fixture.options),
            steps.iter().map(lean_step).collect::<Vec<_>>().join(", "),
            plan.nodes
        ));
        for (index, step) in steps.iter().enumerate() {
            let layer = fixture.layers.get(step.layer).expect("步骤层号在界内");
            step_rows.push(format!(
                "  {{ name := \"{}_step{}\", layer := {}, layerIndex := {}, row := {}, \
                 afterW := {}, afterB := {}, changed := {}, constraints := {}, expected := {} }}",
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
            ));
        }
    }
    let failed_rows = lift_failed::render_rows();

    let mut out = String::from(
        "\nsection PlanLift\n\n\
         open TritFormal.WSP\n\
         open TritFormal.WSP.PlanVerify\n\
         open TritFormal.WSP.PlanRow\n\
         open TritFormal.WSP.PlanLift\n\n\
         /-- 一个 `plan_edits_detailed` 成功用例：网络、oracle、预算、Rust 步骤与节点数。 -/\n\
         structure LiftSolvedCase where\n  name : String\n  layers : List PlanLayerCase\n  samples : List PlanSampleCase\n  options : PlanOptions\n  steps : List PlanStepCase\n  nodes : Nat\n\n\
         def LiftSolvedCase.toNet (c : LiftSolvedCase) : PlanNet :=\n  { layers := c.layers.map PlanLayerCase.toLayer }\n\n\
         def LiftSolvedCase.toSamples (c : LiftSolvedCase) : List Sample :=\n  c.samples.map PlanSampleCase.toSample\n\n\
         def LiftSolvedCase.toSteps (c : LiftSolvedCase) : List PlanStep :=\n  c.steps.map PlanStepCase.toStep\n\n\
         def LiftSolvedCase.toPlan (c : LiftSolvedCase) : Plan :=\n  { steps := c.toSteps, patch := compilePatch c.toSteps }\n\n\
         /-- Lean 完整搜索模型 `planEditsDetailed` / `planEdits` 与 Rust 结果（含节点数）一致。 -/\n\
         def LiftSolvedCase.agree (c : LiftSolvedCase) : Bool :=\n  decide (planEditsDetailed c.toNet c.toSamples c.options =\n    PlanOutcome.solved c.toPlan c.nodes) &&\n  decide (verifyPlan c.toNet c.toPlan c.toSamples = true) &&\n  decide (planEdits c.toNet c.toSamples c.options = some c.toPlan)\n\n\
         /-- 一条从 solved 计划提取的 `makeStep` 对拍用例。 -/\n\
         structure LiftStepCase where\n  name : String\n  layer : PlanLayerCase\n  layerIndex : Nat\n  row : Nat\n  afterW : List Trit\n  afterB : Trit\n  changed : Nat\n  constraints : List RowConstraintCase\n  expected : PlanStepCase\n\n\
         /-- Lean `makeStep` 重建出的步骤与 Rust `PlanStep` 逐字段相等。 -/\n\
         def LiftStepCase.agree (c : LiftStepCase) : Bool :=\n  decide (makeStep c.layer.toLayer c.layerIndex c.row c.afterW c.afterB c.changed\n    (c.constraints.map RowConstraintCase.toConstraint) = some c.expected.toStep)\n\n\
         /-- 一个失败诊断用例：网络、预算、Rust 失败分类、节点数与失配数。 -/\n\
         structure LiftFailedCase where\n  name : String\n  layers : List PlanLayerCase\n  samples : List PlanSampleCase\n  options : PlanOptions\n  expectedReason : PlanFailureReason\n  nodes : Nat\n  mismatches : Nat\n\n\
         def LiftFailedCase.toNet (c : LiftFailedCase) : PlanNet :=\n  { layers := c.layers.map PlanLayerCase.toLayer }\n\n\
         def LiftFailedCase.toSamples (c : LiftFailedCase) : List Sample :=\n  c.samples.map PlanSampleCase.toSample\n\n\
         /-- Lean `planEditsDetailed` 的失败分类 / 节点数 / 失配数与 Rust 一致；`planEdits` 为 none。 -/\n\
         def LiftFailedCase.agree (c : LiftFailedCase) : Bool :=\n  decide (planEditsDetailed c.toNet c.toSamples c.options =\n    PlanOutcome.failed\n      { reason := c.expectedReason, nodes := c.nodes, mismatches := c.mismatches }) &&\n  decide (planEdits c.toNet c.toSamples c.options = none)\n\n\
         /-- Rust 侧真跑 `plan_edits_detailed` 得到的成功用例表。 -/\n\
         def liftSolvedCases : List LiftSolvedCase := [\n",
    );
    out.push_str(&solved_rows.join(",\n"));
    out.push_str(
        "\n]\n\n\
         /-- Rust 计划中每一步的 `makeStep` 对拍表。 -/\n\
         def liftStepCases : List LiftStepCase := [\n",
    );
    out.push_str(&step_rows.join(",\n"));
    out.push_str(
        "\n]\n\n\
         /-- Rust 侧真跑失败诊断得到的完整失败用例表（含预算与候选分类）。 -/\n\
         def liftFailedCases : List LiftFailedCase := [\n",
    );
    out.push_str(&failed_rows);
    out.push_str(
        "\n]\n\n\
         /-- 完整搜索模型与独立复核门和 Rust 逐例一致（含节点数）。 -/\n\
         theorem lift_solved_agree : liftSolvedCases.all LiftSolvedCase.agree = true := by decide\n\n\
         /-- 计划步骤构造 `makeStep` 的字段、见证与复核与 Rust 逐例一致。 -/\n\
         theorem lift_step_agree : liftStepCases.all LiftStepCase.agree = true := by decide\n\n\
         /-- 计划失败分类、节点数与失配数与 Rust 逐例一致。 -/\n\
         theorem lift_failed_agree : liftFailedCases.all LiftFailedCase.agree = true := by decide\n\n\
         end PlanLift\n",
    );
    out
}
