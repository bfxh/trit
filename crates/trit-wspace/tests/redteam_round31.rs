//! 第三十一轮红队回归 R131–R134：修补作用域行号溢出、低秩残差输入契约与 TIES 裁剪参数。

use trit_wspace::residual::LowRankResidual;
use trit_wspace::{
    Edit, Error, Layer, Net, Oracle, RepairOptions, TaskVector, TrimOptions, TrimTop, Trit,
    merge_tasks_weighted_trim_report, repair,
};

#[test]
fn r131_repair_scope_row_ops_handles_usize_max_row_without_panic() {
    let net = Net::zeros(&[5, 5]).expect("5x5 net");
    let oracle = Oracle::new(
        vec![vec![Trit::Zero; 5]],
        vec![vec![Trit::Pos; 5]],
    )
    .expect("oracle");
    let options = RepairOptions {
        max_edits: 1,
        scope: Some(vec![Edit::SetTrit {
            layer: 0,
            row: usize::MAX,
            col: 0,
            to: Trit::Pos,
        }]),
        row_ops: true,
        ..RepairOptions::default()
    };
    let error = repair(&net, &oracle, &options).expect_err("out-of-range scope edit must error");
    assert!(
        matches!(
            error,
            Error::OutOfBounds {
                layer: 0,
                row: usize::MAX,
                col: 0
            }
        ),
        "{error}"
    );
}

#[test]
fn r132_low_rank_residual_rejects_non_finite_weight() {
    for value in [f32::NAN, f32::INFINITY, f32::NEG_INFINITY] {
        let error = LowRankResidual::build(&[value], 1, 1, &[1], &[1.0], 1, 1)
            .expect_err("non-finite weight must be rejected");
        assert!(
            matches!(error, Error::Wire(ref message) if message.contains("非有限")),
            "{error}"
        );
    }
}

#[test]
fn r133_low_rank_residual_rejects_non_positive_or_non_finite_scale() {
    for value in [0.0, -1.0, f32::NAN, f32::INFINITY] {
        let error = LowRankResidual::build(&[1.0], 1, 1, &[0], &[value], 1, 1)
            .expect_err("invalid scale must be rejected");
        assert!(
            matches!(
                error,
                Error::InvalidScale { row: 0, value: got }
                    if got.to_bits() == value.to_bits()
            ),
            "{error}"
        );
    }
}

#[test]
fn r134_ties_trim_rejects_invalid_fraction_and_margin() {
    let base = Net::new(vec![Layer::new(1, 1, &[0], &[0]).expect("layer")]).expect("net");
    let mut tuned = base.clone();
    trit_wspace::Patch::new(vec![Edit::SetTrit {
        layer: 0,
        row: 0,
        col: 0,
        to: Trit::Pos,
    }])
    .apply(&mut tuned)
    .expect("apply");
    let tasks = [TaskVector::between(&base, &tuned).expect("task")];
    let weights = [1.0];

    for (top, margin, needle) in [
        (Some(TrimTop::Fraction(f32::NAN)), 0.0, "Fraction"),
        (Some(TrimTop::Fraction(-0.1)), 0.0, "Fraction"),
        (Some(TrimTop::Fraction(f32::INFINITY)), 0.0, "Fraction"),
        (None, f64::NAN, "margin"),
        (None, -1.0, "margin"),
        (None, f64::INFINITY, "margin"),
    ] {
        let trim = TrimOptions { top, margin };
        let error = merge_tasks_weighted_trim_report(&base, &tasks, &weights, &trim)
            .expect_err("invalid trim option must be rejected");
        assert!(
            matches!(error, Error::Wire(ref message) if message.contains(needle)),
            "{error}"
        );
    }
}