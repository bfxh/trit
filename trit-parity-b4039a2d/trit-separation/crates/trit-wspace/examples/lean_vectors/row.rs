//! 生成 `WspVectors.lean` 的 `row` 段：把 Rust `plan::row` 的公开结果
//! 变成 Lean `WSPPlanRow` 的逐例对拍向量。
//!
//! - `probe` 用例真跑 `row_preactivation` / `row_output` / `verify_row_checks`，
//!   与 Lean `rowPre` / `rowOut` / `verifyRowChecks` 比对；
//! - `solve` 用例真跑 `solve_row`，Lean 用穷举参照 `minimalChanges` 核对最小改动数
//!   与解的有效性，并覆盖残差层不可达目标与无解冲突。

use trit_wspace::plan::{
    RowCheck, RowConstraint, RowSolveOptions, RowSolveOutcome, row_output, row_preactivation,
    solve_row, verify_row_checks,
};
use trit_wspace::{Layer, Trit};

fn trit(value: i8) -> Trit {
    match value {
        -1 => Trit::Neg,
        0 => Trit::Zero,
        1 => Trit::Pos,
        other => panic!("非法三值: {other}"),
    }
}

fn trits(values: &[i8]) -> Vec<Trit> {
    values.iter().map(|&value| trit(value)).collect()
}

fn layer(rows: usize, cols: usize, w: &[i8], b: &[i8], resid: bool) -> Layer {
    let layer = Layer::new(rows, cols, w, b).expect("夹具层必须合法");
    if resid { layer.residual() } else { layer }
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

fn lean_checks(checks: &[RowCheck]) -> String {
    let body = checks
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
    format!("[{body}]")
}

fn lean_constraints(constraints: &[RowConstraint]) -> String {
    let body = constraints
        .iter()
        .map(|constraint| {
            format!(
                "{{ input := {}, target := {} }}",
                lean_trits(&constraint.input),
                lean_trit(constraint.target)
            )
        })
        .collect::<Vec<_>>()
        .join(", ");
    format!("[{body}]")
}

fn lean_expected(outcome: &RowSolveOutcome) -> String {
    match outcome {
        RowSolveOutcome::Solved(solution) => format!(
            "some ({}, {}, {})",
            lean_trits(&solution.new_weights),
            lean_trit(solution.new_bias),
            solution.changed
        ),
        RowSolveOutcome::Infeasible { .. } => "none".to_string(),
        RowSolveOutcome::BudgetExhausted { .. } => {
            panic!("对拍夹具不产生 BudgetExhausted")
        }
    }
}

struct ProbeCase {
    name: &'static str,
    layer: Layer,
    row: usize,
    weights: Vec<Trit>,
    bias: Trit,
    input: Vec<Trit>,
    checks: Vec<RowCheck>,
    expected_verify: bool,
}

fn check(input: &[i8], target: i8, preactivation: i32) -> RowCheck {
    RowCheck {
        input: trits(input),
        target: trit(target),
        preactivation,
    }
}

fn probe_cases() -> Vec<ProbeCase> {
    let plain = layer(1, 2, &[1, 1], &[0], false);
    let residual = layer(2, 2, &[1, 0, 0, -1], &[0, 0], true);
    let row_two = layer(2, 2, &[-1, 1, 0, -1], &[-1, 0], false);
    vec![
        ProbeCase {
            name: "plain_pos_accept",
            layer: plain.clone(),
            row: 0,
            weights: trits(&[1, 1]),
            bias: Trit::Zero,
            input: trits(&[1, 1]),
            checks: vec![check(&[1, 1], 1, 2)],
            expected_verify: true,
        },
        ProbeCase {
            name: "plain_neg_tampered_pre",
            layer: row_two,
            row: 1,
            weights: trits(&[-1, 1]),
            bias: Trit::Neg,
            input: trits(&[1, -1]),
            checks: vec![check(&[1, -1], -1, -2)],
            expected_verify: false,
        },
        ProbeCase {
            name: "residual_skip_zero",
            layer: residual,
            row: 1,
            weights: trits(&[0, -1]),
            bias: Trit::Zero,
            input: trits(&[1, -1]),
            checks: vec![check(&[1, -1], 0, 1)],
            expected_verify: true,
        },
        ProbeCase {
            name: "plain_wrong_target_rejected",
            layer: plain,
            row: 0,
            weights: trits(&[1, 1]),
            bias: Trit::Zero,
            input: trits(&[1, 1]),
            checks: vec![check(&[1, 1], -1, 2)],
            expected_verify: false,
        },
    ]
}

struct SolveCase {
    name: &'static str,
    layer: Layer,
    row: usize,
    constraints: Vec<RowConstraint>,
    max_changes: usize,
}

fn constraint(input: &[i8], target: i8) -> RowConstraint {
    RowConstraint {
        input: trits(input),
        target: trit(target),
    }
}

fn solve_cases() -> Vec<SolveCase> {
    vec![
        SolveCase {
            name: "solve_two_weight_flip",
            layer: layer(1, 2, &[1, 1], &[0], false),
            row: 0,
            constraints: vec![constraint(&[1, 1], -1)],
            max_changes: 3,
        },
        SolveCase {
            name: "solve_conflict_infeasible",
            layer: layer(1, 1, &[0], &[0], false),
            row: 0,
            constraints: vec![constraint(&[1], 1), constraint(&[1], -1)],
            max_changes: 2,
        },
        SolveCase {
            name: "solve_already_satisfied",
            layer: layer(1, 1, &[1], &[0], false),
            row: 0,
            constraints: vec![constraint(&[1], 1)],
            max_changes: 1,
        },
        SolveCase {
            name: "solve_bias_only",
            layer: layer(1, 2, &[0, 0], &[0], false),
            row: 0,
            constraints: vec![constraint(&[0, 0], 1)],
            max_changes: 1,
        },
        SolveCase {
            name: "solve_residual_skip_zero",
            layer: layer(1, 1, &[1], &[0], true),
            row: 0,
            constraints: vec![constraint(&[1], 0)],
            max_changes: 2,
        },
        SolveCase {
            name: "solve_residual_unreachable",
            layer: layer(1, 1, &[1], &[0], true),
            row: 0,
            constraints: vec![constraint(&[-1], 1)],
            max_changes: 2,
        },
        SolveCase {
            name: "solve_no_constraints",
            layer: layer(1, 2, &[1, 0], &[-1], false),
            row: 0,
            constraints: Vec::new(),
            max_changes: 2,
        },
    ]
}

fn assert_probe(case: &ProbeCase) -> (i32, Trit, bool) {
    let pre = row_preactivation(&case.layer, case.row, &case.weights, case.bias, &case.input)
        .expect("探测行 pre-activation 必须合法");
    let out = row_output(&case.layer, case.row, &case.weights, case.bias, &case.input)
        .expect("探测行输出必须合法");
    let verify = verify_row_checks(
        &case.layer,
        case.row,
        &case.weights,
        case.bias,
        &case.checks,
    )
    .expect("探测行记录必须合法");
    assert_eq!(
        verify, case.expected_verify,
        "用例 {} 的 verify_row_checks 与夹具期望不一致",
        case.name
    );
    (pre, out, verify)
}

fn assert_solve(case: &SolveCase) -> RowSolveOutcome {
    let outcome = solve_row(
        &case.layer,
        case.row,
        &case.constraints,
        &RowSolveOptions {
            max_changes: case.max_changes,
            max_nodes: 200_000,
        },
    )
    .expect("求解夹具必须合法");
    if let RowSolveOutcome::Solved(solution) = &outcome {
        assert!(solution.changed <= case.max_changes);
        for constraint in &case.constraints {
            assert_eq!(
                row_output(
                    &case.layer,
                    case.row,
                    &solution.new_weights,
                    solution.new_bias,
                    &constraint.input
                )
                .expect("解的输出必须可计算"),
                constraint.target,
                "用例 {} 的解没有命中约束",
                case.name
            );
        }
        let old_weights = case.layer.row(case.row).expect("行在界内");
        let old_bias = case.layer.bias()[case.row];
        let changed = old_weights
            .iter()
            .zip(&solution.new_weights)
            .filter(|pair| pair.0 != pair.1)
            .count()
            + usize::from(old_bias != solution.new_bias);
        assert_eq!(
            changed, solution.changed,
            "用例 {} 的 changed 计数不一致",
            case.name
        );
    }
    outcome
}

/// 生成 `WspVectors.lean` 的 `PlanRow` 段。
pub fn render() -> String {
    let probes = probe_cases();
    let probe_rows = probes
        .iter()
        .map(|case| {
            let (pre, out, verify) = assert_probe(case);
            format!(
                "  {{ name := \"{}\", layer := {}, row := {}, weights := {}, bias := {}, \
                 input := {}, expectedPre := {}, expectedOut := {}, checks := {}, \
                 expectedVerify := {} }}",
                case.name,
                lean_layer(&case.layer),
                case.row,
                lean_trits(&case.weights),
                lean_trit(case.bias),
                lean_trits(&case.input),
                pre,
                lean_trit(out),
                lean_checks(&case.checks),
                verify
            )
        })
        .collect::<Vec<_>>()
        .join(",\n");
    let solves = solve_cases();
    let solve_rows = solves
        .iter()
        .map(|case| {
            let outcome = assert_solve(case);
            format!(
                "  {{ name := \"{}\", layer := {}, row := {}, constraints := {}, \
                 maxChanges := {}, expected := {} }}",
                case.name,
                lean_layer(&case.layer),
                case.row,
                lean_constraints(&case.constraints),
                case.max_changes,
                lean_expected(&outcome)
            )
        })
        .collect::<Vec<_>>()
        .join(",\n");
    let mut out = String::from(
        "\nsection PlanRow\n\n\
         open TritFormal.WSP\n\
         open TritFormal.WSP.PlanVerify\n\
         open TritFormal.WSP.PlanRow\n\n\
         /-- 一层行探测夹具。 -/\n\
         structure RowLayoutCase where\n  rows : Nat\n  cols : Nat\n  w : List (List Trit)\n  b : List Trit\n  resid : Bool\n  deriving DecidableEq\n\n\
         def RowLayoutCase.toLayer (c : RowLayoutCase) : PlanLayer :=\n  { rows := c.rows, cols := c.cols, w := c.w, b := c.b, resid := c.resid }\n\n\
         /-- 一条输入→目标约束（对应 Rust `RowConstraint`）。 -/\n\
         structure RowConstraintCase where\n  input : List Trit\n  target : Trit\n  deriving DecidableEq\n\n\
         def RowConstraintCase.toConstraint (c : RowConstraintCase) : RowConstraint :=\n  { input := c.input, target := c.target }\n\n\
         /-- 一条行级见证（对应 Rust `RowCheck`）。 -/\n\
         structure RowCheckCase where\n  input : List Trit\n  target : Trit\n  preactivation : Int\n  deriving DecidableEq\n\n\
         def RowCheckCase.toCheck (c : RowCheckCase) : RowCheck :=\n  { input := c.input, target := c.target, preactivation := c.preactivation }\n\n\
         /-- `row_preactivation` / `row_output` / `verify_row_checks` 对拍用例。 -/\n\
         structure RowProbeCase where\n  name : String\n  layer : RowLayoutCase\n  row : Nat\n  weights : List Trit\n  bias : Trit\n  input : List Trit\n  expectedPre : Int\n  expectedOut : Trit\n  checks : List RowCheckCase\n  expectedVerify : Bool\n  deriving DecidableEq\n\n\
         /-- Lean 重算三个公开探针，与 Rust 期望逐项一致。 -/\n\
         def RowProbeCase.agree (c : RowProbeCase) : Bool :=\n  decide (rowPre c.weights c.bias c.input = c.expectedPre) &&\n  decide (rowOut c.layer.toLayer c.row c.weights c.bias c.input = c.expectedOut) &&\n  decide (verifyRowChecks c.layer.toLayer c.row c.weights c.bias\n    (c.checks.map RowCheckCase.toCheck) = c.expectedVerify)\n\n\
         /-- `solve_row` 对拍用例：Rust 输出（无解为 `none`）与穷举参照。 -/\n\
         structure RowSolveCase where\n  name : String\n  layer : RowLayoutCase\n  row : Nat\n  constraints : List RowConstraintCase\n  maxChanges : Nat\n  expected : Option (List Trit × Trit × Nat)\n  deriving DecidableEq\n\n\
         /-- Lean 穷举参照 `minimalChanges` 与 Rust 结果核验：解的约束、改动数、最小性。 -/\n\
         def RowSolveCase.agree (c : RowSolveCase) : Bool :=\n  let L := c.layer.toLayer\n  let oldW := c.layer.w.getD c.row []\n  let oldB := c.layer.b.getD c.row .Unknown\n  let cs := c.constraints.map RowConstraintCase.toConstraint\n  match c.expected with\n  | none => decide (minimalChanges L c.row oldW oldB cs c.maxChanges = none)\n  | some (ws, b, k) =>\n      rowSatisfies L c.row ws b cs &&\n      decide (changedCount oldW ws oldB b = k) &&\n      decide (minimalChanges L c.row oldW oldB cs c.maxChanges = some k)\n\n\
         /-- Rust 侧真跑行探针得到的用例表。 -/\n\
         def rowProbeCases : List RowProbeCase := [\n",
    );
    out.push_str(&probe_rows);
    out.push_str(
        "\n]\n\n\
         /-- Rust 侧真跑 `solve_row` 得到的用例表。 -/\n\
         def rowSolveCases : List RowSolveCase := [\n",
    );
    out.push_str(&solve_rows);
    out.push_str(
        "\n]\n\n\
         /-- 行 pre-activation / 输出 / 记录复核与 Lean 模型逐例一致。 -/\n\
         theorem row_probe_agree : rowProbeCases.all RowProbeCase.agree = true := by decide\n\n\
         /-- `solve_row` 的解有效性、最小改动数与无解分类与穷举参照逐例一致。 -/\n\
         theorem row_solve_agree : rowSolveCases.all RowSolveCase.agree = true := by decide\n\n\
         end PlanRow\n",
    );
    out
}
