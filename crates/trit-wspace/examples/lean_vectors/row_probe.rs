//! `PlanRow` 的行探针夹具：真跑 `row_preactivation` / `row_output` /
//! `verify_row_checks`，渲染 `RowProbeCase` 对拍表。

use super::{lean_checks, lean_layer, lean_trit, lean_trits};
use trit_wspace::plan::{RowCheck, row_output, row_preactivation, verify_row_checks};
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

fn check(input: &[i8], target: i8, preactivation: i32) -> RowCheck {
    RowCheck {
        input: trits(input),
        target: trit(target),
        preactivation,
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

/// 渲染 `rowProbeCases` 的全部表项。
pub(super) fn render_rows() -> String {
    probe_cases()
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
        .join(",\n")
}
