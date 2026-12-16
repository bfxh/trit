//! 生成 `WspVectors.lean` 的 `plan` 段：把 Rust `plan::verify_plan` 的真实判定
//! 变成 Lean `WSPPlanVerify.verifyPlan` 的逐例对拍向量。
//! 每个用例都真跑 `Net::new` / `Oracle::new` / `verify_plan`，期望值由 Rust 侧断言后再写入。
#[path = "candidates.rs"]
mod candidates;
#[path = "gauge.rs"]
mod gauge;
#[path = "lift.rs"]
mod lift;
#[path = "row.rs"]
mod row;
#[path = "search.rs"]
mod search;
use trit_wspace::plan::{EditPlan, PlanStep, RowCheck, verify_plan};
use trit_wspace::{Edit, Layer, Net, Oracle, Patch, Trit};

/// 一层的夹具；同时用于构造 Rust `Layer` 和渲染 Lean `PlanLayerCase`。
struct LayerSpec {
    rows: usize,
    cols: usize,
    w: Vec<Vec<Trit>>,
    b: Vec<Trit>,
    resid: bool,
}
fn layer(rows: usize, cols: usize, w: &[&[Trit]], b: &[Trit], resid: bool) -> LayerSpec {
    LayerSpec {
        rows,
        cols,
        w: w.iter().map(|row| row.to_vec()).collect(),
        b: b.to_vec(),
        resid,
    }
}
impl LayerSpec {
    fn layer(&self) -> Layer {
        let flat: Vec<i8> = self
            .w
            .iter()
            .flatten()
            .map(|&value| value.to_i8())
            .collect();
        let bias: Vec<i8> = self.b.iter().map(|&value| value.to_i8()).collect();
        let layer = Layer::new(self.rows, self.cols, &flat, &bias).expect("夹具层必须合法");
        if self.resid { layer.residual() } else { layer }
    }
    fn lean(&self) -> String {
        let rows = self
            .w
            .iter()
            .map(|row| lean_trits(row))
            .collect::<Vec<_>>()
            .join(", ");
        format!(
            "{{ rows := {}, cols := {}, w := [{}], b := {}, resid := {} }}",
            self.rows,
            self.cols,
            rows,
            lean_trits(&self.b),
            self.resid
        )
    }
}
fn lean_trit(trit: Trit) -> &'static str {
    match trit {
        // Lean 侧 `TritFormal.WSP.Trit` 用带符号三值：False=-1 / Unknown=0 / True=+1。
        Trit::Neg => ".False",
        Trit::Zero => ".Unknown",
        Trit::Pos => ".True",
    }
}
fn lean_trits(trits: &[Trit]) -> String {
    let body = trits
        .iter()
        .map(|&value| lean_trit(value))
        .collect::<Vec<_>>()
        .join(", ");
    format!("[{body}]")
}
fn check(input: &[Trit], target: Trit, preactivation: i32) -> RowCheck {
    RowCheck {
        input: input.to_vec(),
        target,
        preactivation,
    }
}
fn step(
    layer: usize,
    row: usize,
    before: (&[Trit], Trit),
    after: (&[Trit], Trit),
    changed: usize,
    checks: Vec<RowCheck>,
) -> PlanStep {
    PlanStep {
        layer,
        row,
        before_weights: before.0.to_vec(),
        before_bias: before.1,
        after_weights: after.0.to_vec(),
        after_bias: after.1,
        changed,
        checks,
    }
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
fn lean_edit(edit: &Edit) -> String {
    match edit {
        Edit::SetTrit {
            layer,
            row,
            col,
            to,
        } => format!(
            "PlanEditCase.setTrit {} {} {} {}",
            layer,
            row,
            col,
            lean_trit(*to)
        ),
        Edit::SetBias { layer, row, to } => {
            format!("PlanEditCase.setBias {} {} {}", layer, row, lean_trit(*to))
        }
        other => panic!("plan 向量只应包含 SetTrit / SetBias，实际为 {other:?}"),
    }
}
fn render_case(
    name: &str,
    layers: &[LayerSpec],
    inputs: &[&[Trit]],
    outputs: &[&[Trit]],
    steps: Vec<PlanStep>,
    edits: Vec<Edit>,
    expected: bool,
) -> String {
    let net = Net::new(layers.iter().map(LayerSpec::layer).collect()).expect("夹具网络必须合法");
    let oracle = Oracle::new(
        inputs.iter().map(|row| row.to_vec()).collect(),
        outputs.iter().map(|row| row.to_vec()).collect(),
    )
    .expect("夹具 oracle 必须合法");
    let plan = EditPlan {
        steps,
        patch: Patch::new(edits),
        nodes: 0,
    };
    let actual = verify_plan(&net, &oracle, &plan).expect("夹具必须形状合法");
    assert_eq!(
        actual, expected,
        "Rust verify_plan 与用例期望不一致：{name}"
    );
    let layers = layers
        .iter()
        .map(LayerSpec::lean)
        .collect::<Vec<_>>()
        .join(", ");
    let samples = inputs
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
        .join(", ");
    let steps = plan
        .steps
        .iter()
        .map(lean_step)
        .collect::<Vec<_>>()
        .join(", ");
    let patch = plan
        .patch
        .edits()
        .iter()
        .map(lean_edit)
        .collect::<Vec<_>>()
        .join(", ");
    format!(
        "  {{ name := \"{name}\",\n    layers := [{layers}],\n    samples := [{samples}],\n    steps := [{steps}],\n    patch := [{patch}],\n    expected := {} }}",
        if expected { "true" } else { "false" }
    )
}
fn set_trit(layer: usize, row: usize, col: usize, to: Trit) -> Edit {
    Edit::SetTrit {
        layer,
        row,
        col,
        to,
    }
}
fn set_bias(layer: usize, row: usize, to: Trit) -> Edit {
    Edit::SetBias { layer, row, to }
}
/// Lean 侧 `PlanCase` 结构与 `plan_verify_agree` 定理、以及全部 Rust 真跑用例。
pub fn render() -> String {
    let one_in: &[Trit] = &[Trit::Pos];
    let one_neg: &[Trit] = &[Trit::Neg];
    let one_out_pos: &[Trit] = &[Trit::Pos];
    let one_out_neg: &[Trit] = &[Trit::Neg];

    let weight_edit = step(
        0,
        0,
        (&[Trit::Pos], Trit::Zero),
        (&[Trit::Neg], Trit::Zero),
        1,
        vec![check(one_in, Trit::Neg, -1)],
    );
    let bias_edit = step(
        0,
        0,
        (&[Trit::Zero], Trit::Neg),
        (&[Trit::Zero], Trit::Pos),
        1,
        vec![check(one_in, Trit::Pos, 1)],
    );

    let cases = vec![
        render_case(
            "accept_empty_exact",
            &[layer(1, 1, &[&[Trit::Pos]], &[Trit::Zero], false)],
            &[one_in],
            &[one_out_pos],
            Vec::new(),
            Vec::new(),
            true,
        ),
        render_case(
            "accept_weight_edit",
            &[layer(1, 1, &[&[Trit::Pos]], &[Trit::Zero], false)],
            &[one_in],
            &[one_out_neg],
            vec![weight_edit.clone()],
            vec![set_trit(0, 0, 0, Trit::Neg)],
            true,
        ),
        render_case(
            "accept_bias_edit",
            &[layer(1, 1, &[&[Trit::Zero]], &[Trit::Neg], false)],
            &[one_in],
            &[one_out_pos],
            vec![bias_edit.clone()],
            vec![set_bias(0, 0, Trit::Pos)],
            true,
        ),
        render_case(
            "accept_residual_bias",
            &[layer(1, 1, &[&[Trit::Zero]], &[Trit::Neg], true)],
            &[one_in],
            &[one_out_pos],
            vec![bias_edit.clone()],
            vec![set_bias(0, 0, Trit::Pos)],
            true,
        ),
        // 残差层：act = (-1) * (-1) = +1，skip = -1，合起来 0 ⇒ Unknown。
        render_case(
            "accept_residual_cancel_oracle",
            &[layer(1, 1, &[&[Trit::Neg]], &[Trit::Zero], true)],
            &[one_neg],
            &[&[Trit::Zero]],
            Vec::new(),
            Vec::new(),
            true,
        ),
        render_case(
            "accept_two_layer_output_edit",
            &[
                layer(1, 1, &[&[Trit::Pos]], &[Trit::Zero], false),
                layer(1, 1, &[&[Trit::Pos]], &[Trit::Zero], false),
            ],
            &[one_in],
            &[one_out_neg],
            vec![step(
                1,
                0,
                (&[Trit::Pos], Trit::Zero),
                (&[Trit::Neg], Trit::Zero),
                1,
                vec![check(one_in, Trit::Neg, -1)],
            )],
            vec![set_trit(1, 0, 0, Trit::Neg)],
            true,
        ),
        render_case(
            "accept_two_layer_hidden_edit",
            &[
                layer(1, 1, &[&[Trit::Pos]], &[Trit::Zero], false),
                layer(1, 1, &[&[Trit::Pos]], &[Trit::Zero], false),
            ],
            &[one_in],
            &[one_out_neg],
            vec![weight_edit.clone()],
            vec![set_trit(0, 0, 0, Trit::Neg)],
            true,
        ),
        render_case(
            "accept_2x2_row_edit",
            &[layer(
                2,
                2,
                &[&[Trit::Pos, Trit::Zero], &[Trit::Zero, Trit::Pos]],
                &[Trit::Zero, Trit::Pos],
                false,
            )],
            &[&[Trit::Pos, Trit::Zero]],
            &[&[Trit::Neg, Trit::Pos]],
            vec![step(
                0,
                0,
                (&[Trit::Pos, Trit::Zero], Trit::Zero),
                (&[Trit::Neg, Trit::Zero], Trit::Zero),
                1,
                vec![check(&[Trit::Pos, Trit::Zero], Trit::Neg, -1)],
            )],
            vec![set_trit(0, 0, 0, Trit::Neg)],
            true,
        ),
        render_case(
            "reject_patch_mismatch",
            &[layer(1, 1, &[&[Trit::Pos]], &[Trit::Zero], false)],
            &[one_in],
            &[one_out_neg],
            vec![weight_edit.clone()],
            Vec::new(),
            false,
        ),
        render_case(
            "reject_changed",
            &[layer(1, 1, &[&[Trit::Pos]], &[Trit::Zero], false)],
            &[one_in],
            &[one_out_neg],
            vec![PlanStep {
                changed: 0,
                ..weight_edit.clone()
            }],
            vec![set_trit(0, 0, 0, Trit::Neg)],
            false,
        ),
        render_case(
            "reject_witness_target",
            &[layer(1, 1, &[&[Trit::Pos]], &[Trit::Zero], false)],
            &[one_in],
            &[one_out_neg],
            vec![step(
                0,
                0,
                (&[Trit::Pos], Trit::Zero),
                (&[Trit::Neg], Trit::Zero),
                1,
                vec![check(one_in, Trit::Pos, -1)],
            )],
            vec![set_trit(0, 0, 0, Trit::Neg)],
            false,
        ),
        render_case(
            "reject_witness_pre",
            &[layer(1, 1, &[&[Trit::Pos]], &[Trit::Zero], false)],
            &[one_in],
            &[one_out_neg],
            vec![step(
                0,
                0,
                (&[Trit::Pos], Trit::Zero),
                (&[Trit::Neg], Trit::Zero),
                1,
                vec![check(one_in, Trit::Neg, 0)],
            )],
            vec![set_trit(0, 0, 0, Trit::Neg)],
            false,
        ),
        render_case(
            "reject_duplicate_step",
            &[layer(1, 1, &[&[Trit::Pos]], &[Trit::Zero], false)],
            &[one_in],
            &[one_out_pos],
            vec![
                step(
                    0,
                    0,
                    (&[Trit::Pos], Trit::Zero),
                    (&[Trit::Pos], Trit::Zero),
                    0,
                    vec![check(one_in, Trit::Pos, 1)],
                ),
                step(
                    0,
                    0,
                    (&[Trit::Pos], Trit::Zero),
                    (&[Trit::Pos], Trit::Zero),
                    0,
                    vec![check(one_in, Trit::Pos, 1)],
                ),
            ],
            Vec::new(),
            false,
        ),
        render_case(
            "reject_before_mismatch",
            &[layer(1, 1, &[&[Trit::Pos]], &[Trit::Zero], false)],
            &[one_in],
            &[one_out_neg],
            vec![step(
                0,
                0,
                (&[Trit::Zero], Trit::Zero),
                (&[Trit::Neg], Trit::Zero),
                1,
                vec![check(one_in, Trit::Neg, -1)],
            )],
            vec![set_trit(0, 0, 0, Trit::Neg)],
            false,
        ),
        render_case(
            "reject_out_of_range_layer",
            &[layer(1, 1, &[&[Trit::Pos]], &[Trit::Zero], false)],
            &[one_in],
            &[one_out_neg],
            vec![step(
                1,
                0,
                (&[Trit::Pos], Trit::Zero),
                (&[Trit::Neg], Trit::Zero),
                1,
                Vec::new(),
            )],
            vec![set_trit(1, 0, 0, Trit::Neg)],
            false,
        ),
        render_case(
            "reject_out_of_range_row",
            &[layer(1, 1, &[&[Trit::Pos]], &[Trit::Zero], false)],
            &[one_in],
            &[one_out_neg],
            vec![step(
                0,
                1,
                (&[Trit::Pos], Trit::Zero),
                (&[Trit::Neg], Trit::Zero),
                1,
                Vec::new(),
            )],
            vec![set_trit(0, 1, 0, Trit::Neg)],
            false,
        ),
        render_case(
            "reject_oracle_mismatch",
            &[layer(1, 1, &[&[Trit::Pos]], &[Trit::Zero], false)],
            &[one_in],
            &[one_out_neg],
            Vec::new(),
            Vec::new(),
            false,
        ),
    ];

    let mut out = String::from(
        "\nsection PlanVerify\n\n\
         open TritFormal.WSP\n\
         open TritFormal.WSP.PlanVerify\n\n\
         /-- 一层夹具（与 Rust `Net::new` 真跑构造）。 -/\n\
         structure PlanLayerCase where\n  rows : Nat\n  cols : Nat\n  w : List (List Trit)\n  b : List Trit\n  resid : Bool\n  deriving DecidableEq\n\n\
         /-- 一条 oracle 样本。 -/\n\
         structure PlanSampleCase where\n  input : List Trit\n  output : List Trit\n  deriving DecidableEq\n\n\
         /-- 一条行级见证。 -/\n\
         structure PlanCheckCase where\n  input : List Trit\n  target : Trit\n  preactivation : Int\n  deriving DecidableEq\n\n\
         /-- 一条计划步骤。 -/\n\
         structure PlanStepCase where\n  layer : Nat\n  row : Nat\n  beforeW : List Trit\n  beforeB : Trit\n  afterW : List Trit\n  afterB : Trit\n  changed : Nat\n  checks : List PlanCheckCase\n  deriving DecidableEq\n\n\
         /-- 一条补丁编辑。 -/\n\
         inductive PlanEditCase where\n  | setTrit (layer row col : Nat) (to : Trit)\n  | setBias (layer row : Nat) (to : Trit)\n  deriving DecidableEq\n\n\
         /-- 一个 `verify_plan` 对拍用例：网络、oracle、计划与 Rust 侧期望结果。 -/\n\
         structure PlanCase where\n  name : String\n  layers : List PlanLayerCase\n  samples : List PlanSampleCase\n  steps : List PlanStepCase\n  patch : List PlanEditCase\n  expected : Bool\n  deriving DecidableEq\n\n\
         def PlanLayerCase.toLayer (c : PlanLayerCase) : PlanLayer :=\n  { rows := c.rows, cols := c.cols, w := c.w, b := c.b, resid := c.resid }\n\n\
         def PlanSampleCase.toSample (c : PlanSampleCase) : Sample :=\n  { input := c.input, output := c.output }\n\n\
         def PlanCheckCase.toCheck (c : PlanCheckCase) : RowCheck :=\n  { input := c.input, target := c.target, preactivation := c.preactivation }\n\n\
         def PlanStepCase.toStep (c : PlanStepCase) : PlanStep :=\n  { layer := c.layer, row := c.row, beforeW := c.beforeW, beforeB := c.beforeB,\n    afterW := c.afterW, afterB := c.afterB, changed := c.changed,\n    checks := c.checks.map PlanCheckCase.toCheck }\n\n\
         def PlanEditCase.toEdit : PlanEditCase → PlanEdit\n  | .setTrit layer row col to => .setTrit layer row col to\n  | .setBias layer row to => .setBias layer row to\n\n\
         def PlanCase.toNet (c : PlanCase) : PlanNet :=\n  { layers := c.layers.map PlanLayerCase.toLayer }\n\n\
         def PlanCase.toPlan (c : PlanCase) : Plan :=\n  { steps := c.steps.map PlanStepCase.toStep, patch := c.patch.map PlanEditCase.toEdit }\n\n\
         def PlanCase.toSamples (c : PlanCase) : List Sample :=\n  c.samples.map PlanSampleCase.toSample\n\n\
         /-- Lean `verifyPlan` 重算，与 Rust `verify_plan` 的期望结果比。 -/\n\
         def PlanCase.agree (c : PlanCase) : Bool :=\n  decide (verifyPlan c.toNet c.toPlan c.toSamples = c.expected)\n\n\
         /-- Rust 侧真跑 `verify_plan` 得到的用例表。 -/\n\
         def planCases : List PlanCase := [\n",
    );
    out.push_str(&cases.join(",\n"));
    out.push_str(
        "\n]\n\n\
         /-- `verify_plan` 与 Lean `verifyPlan` 逐例一致（含接受与各类篡改拒绝）。 -/\n\
         theorem plan_verify_agree : planCases.all PlanCase.agree = true := by decide\n\n\
         end PlanVerify\n",
    );
    out.push_str(&gauge::render());
    out.push_str(&row::render());
    out.push_str(&lift::render());
    out.push_str(&candidates::render());
    out.push_str(&search::render());
    out
}
