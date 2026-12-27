//! 三值句向量的精确 int 分数计算、阈值判定与紧凑序列化。

use crate::math::predicted_positive;
use trit_wspace::{Net, Trit};

pub(super) fn pair_scores(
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

pub(super) fn predict(scores: &[(i64, i64, i64)], threshold: f32) -> Vec<bool> {
    let threshold_sq = f64::from(threshold) * f64::from(threshold);
    scores
        .iter()
        .map(|&(dot, na2, nb2)| predicted_positive(dot, na2, nb2, threshold_sq))
        .collect()
}

pub(super) fn compact_scores(scores: &[(i64, i64, i64)]) -> Vec<String> {
    scores
        .iter()
        .map(|&(dot, na2, nb2)| format!("{dot},{na2},{nb2}"))
        .collect()
}

#[cfg(test)]
mod tests {
    use super::{compact_scores, predict};

    #[test]
    fn exact_square_threshold_handles_boundary() {
        let scores = [(2i64, 4i64, 4i64)];
        assert_eq!(predict(&scores, 0.5), vec![true]);
        assert_eq!(predict(&scores, 0.55), vec![false]);
        assert_eq!(predict(&[(-2, 4, 4)], 0.5), vec![false]);
    }

    #[test]
    fn compact_scores_round_trips_exact_triples() {
        let scores = [(2i64, 4i64, 4i64), (-3, 9, 5)];
        assert_eq!(compact_scores(&scores), vec!["2,4,4", "-3,9,5"]);
    }
}
