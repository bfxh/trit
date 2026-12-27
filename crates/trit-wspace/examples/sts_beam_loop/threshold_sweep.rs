//! 结构编辑的阈值敏感性：对 baseline 与最终网络一次性算精确点积/norm 分数，
//! 再在多个阈值上重判，不重训；同时报告只在 train 上选阈值、再看 test 的校准结果。

use crate::cli::Args;
use crate::data::Loaded;
use crate::math::predicted_positive;
use serde_json::{Value, json};
use trit_wspace::{Net, Trit};

#[derive(Clone, Copy)]
struct Row {
    threshold: f32,
    base_train: usize,
    base_test: usize,
    final_train: usize,
    final_test: usize,
    fixed: usize,
    regressed: usize,
}

fn pair_scores(
    net: &Net,
    pairs: &[(usize, usize, bool)],
    sentences: &[Vec<Trit>],
) -> Vec<(i64, i64, i64)> {
    let outputs: Vec<Vec<Trit>> = sentences
        .iter()
        .map(|sentence| net.forward(sentence).expect("forward"))
        .collect();
    pairs
        .iter()
        .map(|&(a, b, _)| {
            let (mut dot, mut na2, mut nb2) = (0i64, 0i64, 0i64);
            for (left, right) in outputs[a].iter().zip(&outputs[b]) {
                let (x, y) = (i64::from(left.to_i8()), i64::from(right.to_i8()));
                dot += x * y;
                na2 += x * x;
                nb2 += y * y;
            }
            (dot, na2, nb2)
        })
        .collect()
}

fn predict(scores: &[(i64, i64, i64)], threshold: f32) -> Vec<bool> {
    let threshold_sq = f64::from(threshold) * f64::from(threshold);
    scores
        .iter()
        .map(|&(dot, na2, nb2)| predicted_positive(dot, na2, nb2, threshold_sq))
        .collect()
}

fn wrong_count(pred: &[bool], want: &[bool], indices: &[usize]) -> usize {
    indices
        .iter()
        .filter(|&&index| pred[index] != want[index])
        .count()
}

fn fixed_regressed(
    before: &[bool],
    after: &[bool],
    want: &[bool],
    indices: &[usize],
) -> (usize, usize) {
    let (mut fixed, mut regressed) = (0usize, 0usize);
    for &index in indices {
        let before_wrong = before[index] != want[index];
        let after_wrong = after[index] != want[index];
        fixed += usize::from(before_wrong && !after_wrong);
        regressed += usize::from(!before_wrong && after_wrong);
    }
    (fixed, regressed)
}

fn build_rows(
    base_scores: &[(i64, i64, i64)],
    final_scores: &[(i64, i64, i64)],
    want: &[bool],
    train: &[usize],
    test: &[usize],
    thresholds: &[f32],
) -> Vec<Row> {
    thresholds
        .iter()
        .map(|&threshold| {
            let base = predict(base_scores, threshold);
            let final_pred = predict(final_scores, threshold);
            let (fixed, regressed) = fixed_regressed(&base, &final_pred, want, test);
            Row {
                threshold,
                base_train: wrong_count(&base, want, train),
                base_test: wrong_count(&base, want, test),
                final_train: wrong_count(&final_pred, want, train),
                final_test: wrong_count(&final_pred, want, test),
                fixed,
                regressed,
            }
        })
        .collect()
}

fn pick_train_best(rows: &[Row], base: bool, training_threshold: f32) -> Row {
    let train_wrong = |row: &Row| {
        if base {
            row.base_train
        } else {
            row.final_train
        }
    };
    *rows
        .iter()
        .min_by(|left, right| {
            train_wrong(left)
                .cmp(&train_wrong(right))
                .then_with(|| {
                    (left.threshold - training_threshold)
                        .abs()
                        .total_cmp(&(right.threshold - training_threshold).abs())
                })
                .then_with(|| left.threshold.total_cmp(&right.threshold))
        })
        .expect("non-empty threshold grid")
}

fn selected_json(row: Row, base: bool) -> Value {
    if base {
        json!({
            "threshold": row.threshold,
            "train_wrong": row.base_train,
            "test_wrong": row.base_test,
        })
    } else {
        json!({
            "threshold": row.threshold,
            "train_wrong": row.final_train,
            "test_wrong": row.final_test,
        })
    }
}

pub(crate) fn report(
    args: &Args,
    data: &Loaded,
    final_net: &Net,
    train: &[usize],
    test: &[usize],
) -> Option<Value> {
    if args.eval_thresholds.is_empty() {
        return None;
    }
    let base_scores = pair_scores(&data.base_net, &data.pairs, &data.sentences);
    let final_scores = pair_scores(final_net, &data.pairs, &data.sentences);
    let rows = build_rows(
        &base_scores,
        &final_scores,
        &data.want,
        train,
        test,
        &args.eval_thresholds,
    );
    let rows_json: Vec<Value> = rows
        .iter()
        .map(|row| {
            json!({
                "threshold": row.threshold,
                "baseline": {"train_wrong": row.base_train, "test_wrong": row.base_test},
                "final": {"train_wrong": row.final_train, "test_wrong": row.final_test},
                "test_improvement": row.base_test as i64 - row.final_test as i64,
                "test_fixed": row.fixed,
                "test_regressed": row.regressed,
            })
        })
        .collect();
    let base_best = pick_train_best(&rows, true, args.threshold);
    let final_best = pick_train_best(&rows, false, args.threshold);
    Some(json!({
        "train_pairs": train.len(),
        "test_pairs": test.len(),
        "grid": args.eval_thresholds,
        "note": "thresholds do not retrain; baseline/final predictions are re-thresholded from exact int scores",
        "selection_policy": "min train_wrong; tie break closest to training threshold, then lower threshold",
        "rows": rows_json,
        "train_selected": {
            "baseline": selected_json(base_best, true),
            "final": selected_json(final_best, false),
        },
    }))
}

pub(crate) fn attach(
    out: &mut Value,
    args: &Args,
    data: &Loaded,
    final_net: &Net,
    train: &[usize],
    test: &[usize],
) {
    if let Some(sweep) = report(args, data, final_net, train, test) {
        out["threshold_sweep"] = sweep;
    }
}
#[cfg(test)]
mod tests {
    use super::{Row, fixed_regressed, pick_train_best, predict, wrong_count};

    fn row(
        threshold: f32,
        base_train: usize,
        base_test: usize,
        final_train: usize,
        final_test: usize,
    ) -> Row {
        Row {
            threshold,
            base_train,
            base_test,
            final_train,
            final_test,
            fixed: 0,
            regressed: 0,
        }
    }

    #[test]
    fn exact_square_threshold_handles_boundary() {
        let scores = [(2i64, 4i64, 4i64)];
        assert_eq!(predict(&scores, 0.5), vec![true]);
        assert_eq!(predict(&scores, 0.55), vec![false]);
        assert_eq!(predict(&[(-2, 4, 4)], 0.5), vec![false]);
    }

    #[test]
    fn counts_and_train_selection_are_deterministic() {
        let before = [true, false, true, false];
        let after = [true, true, false, false];
        let want = [true, true, true, true];
        assert_eq!(wrong_count(&before, &want, &[0, 1, 2, 3]), 2);
        assert_eq!(
            fixed_regressed(&before, &after, &want, &[0, 1, 2, 3]),
            (1, 1)
        );
        let rows = [
            row(0.4, 5, 3, 4, 2),
            row(0.5, 5, 2, 5, 1),
            row(0.6, 6, 1, 4, 2),
        ];
        assert_eq!(pick_train_best(&rows, true, 0.5).threshold, 0.5);
        assert_eq!(pick_train_best(&rows, false, 0.5).threshold, 0.4);
    }
}
