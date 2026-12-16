//! `WspVectors` 的 `PlanErrors` 段：`check_arch` / `solve_row` / `plan_edits_detailed`
//! 的错误门分类与优先级向量，真跑 Rust 错误路径后与 `WSPPlanErrors` 逐例对拍。

use super::plan_deep::{layer, lean_layer, lean_samples, lean_trits};
use trit_wspace::plan::{
    PlanOptions, RowConstraint, RowSolveOptions, plan_edits_detailed, solve_row,
};
use trit_wspace::{Error, Layer, Net, Oracle, Trit};

struct ErrorFixture {
    name: &'static str,
    gate: &'static str,
    layers: Vec<Layer>,
    inputs: Vec<Vec<Trit>>,
    outputs: Vec<Vec<Trit>>,
    row: usize,
    constraints: Vec<Vec<Trit>>,
    expected: Option<(&'static str, usize, usize)>,
}

fn check_err_tag(err: &Error) -> (&'static str, usize, usize) {
    match err {
        Error::Shape {
            what,
            expected,
            got,
        } => {
            let kind = match *what {
                "input" => "inputDim",
                "output" => "outputDim",
                "residual" => "residual",
                "row constraint input" => "constraintInput",
                other => panic!("未登记的 Shape what={other}"),
            };
            (kind, *expected, *got)
        }
        Error::OutOfBounds { layer, row, col } => {
            assert_eq!((*layer, *col), (0, 0), "OutOfBounds 夹具只产生 (0, row, 0)");
            ("rowOutOfBounds", 0, *row)
        }
        other => panic!("未登记的 plan 错误 {other:?}"),
    }
}

fn error_fixtures() -> Vec<ErrorFixture> {
    use Trit::{Neg, Pos, Zero};
    let bad_resid = layer(2, 3, &[0, 0, 0, 0, 0, 0], &[0, 0], true);
    let normal_1x2 = layer(1, 2, &[1, 1], &[0], false);
    let normal_1x1 = layer(1, 1, &[1], &[0], false);
    let chain_bad = vec![
        layer(3, 3, &[1, 0, 0, 0, 1, 0, 0, 0, 1], &[0, 0, 0], false),
        bad_resid.clone(),
        layer(1, 2, &[0, 0], &[0], false),
    ];
    vec![
        ErrorFixture {
            name: "err_arch_input",
            gate: "checkArch",
            layers: vec![normal_1x2.clone()],
            inputs: vec![vec![Pos]],
            outputs: vec![vec![Pos]],
            row: 0,
            constraints: Vec::new(),
            expected: Some(("inputDim", 1, 2)),
        },
        ErrorFixture {
            name: "err_arch_output",
            gate: "checkArch",
            layers: vec![normal_1x1.clone()],
            inputs: vec![vec![Pos]],
            outputs: vec![vec![Pos, Pos]],
            row: 0,
            constraints: Vec::new(),
            expected: Some(("outputDim", 2, 1)),
        },
        ErrorFixture {
            name: "err_arch_input_before_output",
            gate: "checkArch",
            layers: vec![normal_1x2.clone()],
            inputs: vec![vec![Pos]],
            outputs: vec![vec![Pos, Pos]],
            row: 0,
            constraints: Vec::new(),
            expected: Some(("inputDim", 1, 2)),
        },
        ErrorFixture {
            name: "err_row_out_of_bounds",
            gate: "row",
            layers: vec![normal_1x2.clone()],
            inputs: vec![vec![Pos, Pos]],
            outputs: vec![vec![Pos]],
            row: 1,
            constraints: vec![vec![Pos, Pos]],
            expected: Some(("rowOutOfBounds", 1, 1)),
        },
        ErrorFixture {
            name: "err_row_residual_before_constraint",
            gate: "row",
            layers: vec![bad_resid.clone()],
            inputs: vec![vec![Pos, Pos, Pos]],
            outputs: vec![vec![Pos, Pos]],
            row: 0,
            constraints: vec![vec![Pos]],
            expected: Some(("residual", 2, 3)),
        },
        ErrorFixture {
            name: "err_row_out_of_bounds_before_residual",
            gate: "row",
            layers: vec![bad_resid.clone()],
            inputs: vec![vec![Pos, Pos, Pos]],
            outputs: vec![vec![Pos, Pos]],
            row: 2,
            constraints: vec![vec![Pos]],
            expected: Some(("rowOutOfBounds", 2, 2)),
        },
        ErrorFixture {
            name: "err_row_constraint_input",
            gate: "row",
            layers: vec![normal_1x2.clone()],
            inputs: vec![vec![Pos, Pos]],
            outputs: vec![vec![Pos]],
            row: 0,
            constraints: vec![vec![Pos]],
            expected: Some(("constraintInput", 2, 1)),
        },
        ErrorFixture {
            name: "err_row_ok",
            gate: "row",
            layers: vec![normal_1x2.clone()],
            inputs: vec![vec![Pos, Pos]],
            outputs: vec![vec![Pos]],
            row: 0,
            constraints: vec![vec![Zero, Zero]],
            expected: None,
        },
        ErrorFixture {
            name: "err_plan_residual_first_layer",
            gate: "plan",
            layers: vec![bad_resid],
            inputs: vec![vec![Pos, Pos, Pos]],
            outputs: vec![vec![Pos, Pos]],
            row: 0,
            constraints: Vec::new(),
            expected: Some(("residual", 2, 3)),
        },
        ErrorFixture {
            name: "err_plan_residual_later_layer",
            gate: "plan",
            layers: chain_bad,
            inputs: vec![vec![Pos, Neg, Pos]],
            outputs: vec![vec![Pos]],
            row: 0,
            constraints: Vec::new(),
            expected: Some(("residual", 2, 3)),
        },
        ErrorFixture {
            name: "err_plan_input_mismatch",
            gate: "plan",
            layers: vec![normal_1x2.clone()],
            inputs: vec![vec![Pos]],
            outputs: vec![vec![Pos]],
            row: 0,
            constraints: Vec::new(),
            expected: Some(("inputDim", 1, 2)),
        },
        ErrorFixture {
            name: "err_plan_output_mismatch",
            gate: "plan",
            layers: vec![normal_1x1.clone()],
            inputs: vec![vec![Pos]],
            outputs: vec![vec![Pos, Pos]],
            row: 0,
            constraints: Vec::new(),
            expected: Some(("outputDim", 2, 1)),
        },
    ]
}

fn validate_error_fixture(fixture: &ErrorFixture) {
    match fixture.gate {
        "checkArch" => {
            let net = Net::new(fixture.layers.clone()).expect("错误夹具网络合法");
            let oracle =
                Oracle::new(fixture.inputs.clone(), fixture.outputs.clone()).expect("oracle");
            match fixture.expected {
                Some((_, exp, got)) => {
                    let err = oracle.check_arch(&net).expect_err("check_arch 应报错");
                    assert_eq!(check_err_tag(&err), (fixture.expected.unwrap().0, exp, got));
                }
                None => assert!(oracle.check_arch(&net).is_ok()),
            }
        }
        "row" => {
            let layer = fixture.layers.first().expect("row 夹具至少一层");
            let constraints: Vec<RowConstraint> = fixture
                .constraints
                .iter()
                .map(|input| RowConstraint {
                    input: input.clone(),
                    target: Trit::Zero,
                })
                .collect();
            let opts = RowSolveOptions::default();
            match fixture.expected {
                Some((kind, exp, got)) => {
                    let err = solve_row(layer, fixture.row, &constraints, &opts)
                        .expect_err("solve_row 应报错");
                    let tag = check_err_tag(&err);
                    if kind == "rowOutOfBounds" {
                        assert_eq!(tag.0, kind);
                        assert_eq!(tag.2, got);
                        assert_eq!(exp, layer.rows());
                    } else {
                        assert_eq!(tag, (kind, exp, got));
                    }
                }
                None => {
                    solve_row(layer, fixture.row, &constraints, &opts).expect("solve_row 不应报错");
                }
            }
        }
        "plan" => {
            let net = Net::new(fixture.layers.clone()).expect("错误夹具网络合法");
            let oracle =
                Oracle::new(fixture.inputs.clone(), fixture.outputs.clone()).expect("oracle");
            match fixture.expected {
                Some((kind, exp, got)) => {
                    let err = plan_edits_detailed(&net, &oracle, &PlanOptions::default())
                        .expect_err("plan_edits_detailed 应报错");
                    assert_eq!(check_err_tag(&err), (kind, exp, got));
                }
                None => {
                    plan_edits_detailed(&net, &oracle, &PlanOptions::default())
                        .expect("plan_edits_detailed 不应报错");
                }
            }
        }
        other => panic!("未登记 gate {other}"),
    }
}

fn lean_plan_error(expected: Option<(&'static str, usize, usize)>) -> String {
    match expected {
        None => "none".to_owned(),
        Some((kind, expected, got)) => {
            format!("some {{ kind := .{kind}, expected := {expected}, got := {got} }}")
        }
    }
}

fn error_case(fixture: &ErrorFixture) -> String {
    validate_error_fixture(fixture);
    let constraints = fixture
        .constraints
        .iter()
        .map(|input| format!("{{ input := {} }}", lean_trits(input)))
        .collect::<Vec<_>>()
        .join(", ");
    format!(
        "  {{ name := \"{}\", gate := .{}, layers := [{}], samples := [{}], row := {}, constraints := [{}], expected := {} }}",
        fixture.name,
        fixture.gate,
        fixture
            .layers
            .iter()
            .map(lean_layer)
            .collect::<Vec<_>>()
            .join(", "),
        lean_samples(&fixture.inputs, &fixture.outputs),
        fixture.row,
        constraints,
        lean_plan_error(fixture.expected)
    )
}

/// 生成 `WspVectors.lean` 的 `PlanErrors` 段。
pub fn render() -> String {
    let errors = error_fixtures()
        .iter()
        .map(error_case)
        .collect::<Vec<_>>()
        .join(",\n");
    format!(
        "\nsection PlanErrors\n\n\
         open TritFormal.WSP\n\
         open TritFormal.WSP.PlanVerify\n\
         open TritFormal.WSP.PlanRow\n\
         open TritFormal.WSP.PlanErrors\n\n\
         /-- 错误门：`check_arch`、`solve_row` 或 `plan_edits_detailed` 的前置错误。 -/\n\
         inductive ErrorGate where\n\
         | checkArch\n\
         | row\n\
         | plan\n\
         deriving DecidableEq\n\n\
         structure ErrConstraintCase where\n\
         \x20\x20input : List Trit\n\
         deriving DecidableEq\n\n\
         def ErrConstraintCase.toConstraint (c : ErrConstraintCase) : RowConstraint :=\n\
         \x20\x20{{ input := c.input, target := .Unknown }}\n\n\
         /-- 一个错误门对拍用例。 -/\n\
         structure PlanErrorCase where\n\
         \x20\x20name : String\n\
         \x20\x20gate : ErrorGate\n\
         \x20\x20layers : List PlanLayerCase\n\
         \x20\x20samples : List PlanSampleCase\n\
         \x20\x20row : Nat\n\
         \x20\x20constraints : List ErrConstraintCase\n\
         \x20\x20expected : Option PlanError\n\
         deriving DecidableEq\n\n\
         def PlanErrorCase.toNet (c : PlanErrorCase) : PlanNet :=\n\
         \x20\x20{{ layers := c.layers.map PlanLayerCase.toLayer }}\n\n\
         def PlanErrorCase.toSamples (c : PlanErrorCase) : List Sample :=\n\
         \x20\x20c.samples.map PlanSampleCase.toSample\n\n\
         def PlanErrorCase.result (c : PlanErrorCase) : Option PlanError :=\n\
         \x20\x20match c.gate with\n\
         \x20\x20| .checkArch => checkArch c.toNet c.toSamples\n\
         \x20\x20| .plan => planGate c.toNet c.toSamples\n\
         \x20\x20| .row =>\n\
         \x20\x20\x20\x20match c.layers with\n\
         \x20\x20\x20\x20| [] => none\n\
         \x20\x20\x20\x20| l :: _ => rowError l.toLayer c.row (c.constraints.map ErrConstraintCase.toConstraint)\n\n\
         def PlanErrorCase.agree (c : PlanErrorCase) : Bool :=\n\
         \x20\x20decide (c.result = c.expected)\n\n\
         /-- Rust 侧真跑 `check_arch` / `solve_row` / `plan_edits_detailed` 得到的错误门用例。 -/\n\
         def planErrorCases : List PlanErrorCase := [\n{errors}\n]\n\n\
         /-- 形状错误分类、expected/got 与错误门优先级与 Rust 逐例一致。 -/\n\
         theorem plan_error_agree : planErrorCases.all PlanErrorCase.agree = true := by decide\n\n\
         end PlanErrors\n",
        errors = errors
    )
}
