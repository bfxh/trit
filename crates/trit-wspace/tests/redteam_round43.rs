//! 第四十三轮红队：权重差分候选规模、行内定位批量累计工作量与学习式全点打分手护栏。

use trit_wspace::learned;
use trit_wspace::safetensors::Weights;
use trit_wspace::{Net, Oracle, Trit, delta, localize};

#[test]
fn r174_delta_diff_weights_rejects_large_candidate_shape() {
    let small_base = Weights {
        rows: 2,
        cols: 2,
        values: vec![1.0; 4],
    };
    let small_tuned = Weights {
        rows: 2,
        cols: 2,
        values: vec![-1.0, 1.0, 1.0, -1.0],
    };
    let (patch, _, stats) =
        delta::diff_weights(&small_base, &small_tuned, None, None, 1.0).expect("small diff");
    assert!(!patch.is_empty());
    assert_eq!(stats.changed(), 2);

    let large_base = Weights {
        rows: 1000,
        cols: 1000,
        values: vec![0.0; 1_000_000],
    };
    let large_tuned = Weights {
        rows: 1000,
        cols: 1000,
        values: vec![0.0; 1_000_000],
    };
    let error = delta::diff_weights(&large_base, &large_tuned, None, None, 1.0)
        .expect_err("large diff shape must be rejected");
    assert!(error.to_string().contains("权重差分候选计算量"), "{error}");
    assert!(error.to_string().contains("超过上限"), "{error}");
}

#[test]
fn r175_localize_rejects_cumulative_batch_work() {
    let small = Net::zeros(&[1, 1]).expect("small net");
    let small_oracle =
        Oracle::new(vec![vec![Trit::Zero]], vec![vec![Trit::Zero]]).expect("small oracle");
    let report = localize::localize(&small, &small_oracle, 1, 1, 0, 1).expect("small localize");
    assert_eq!(report.rows.len(), 1);

    let wide = Net::zeros(&[1, 1000]).expect("wide net");
    let outputs = vec![vec![Trit::Zero; 1000]; 20];
    let oracle = Oracle::new(vec![vec![Trit::Zero]; 20], outputs).expect("oracle");
    let error = localize::localize(&wide, &oracle, 1000, 1000, 0, 1)
        .expect_err("cumulative localize work must be rejected");
    assert!(error.to_string().contains("行内定位批量复核计算量"), "{error}");
    assert!(error.to_string().contains("超过上限"), "{error}");
}

#[test]
fn r176_learned_scoring_rejects_large_output_candidates() {
    let scorer = learned::train(&[], 0, 0.0, 0.0);
    let small = Net::zeros(&[1, 4]).expect("small net");
    let small_oracle =
        Oracle::new(vec![vec![Trit::Pos]], vec![vec![Trit::Zero; 4]]).expect("small oracle");
    let scored = learned::propose(&small, &small_oracle, &scorer, 1).expect("small propose");
    assert_eq!(scored.len(), 1);
    assert!(learned::gradient_scores(&small, &small_oracle).is_ok());

    let large = Net::zeros(&[1, 300_000]).expect("large net");
    let large_oracle = Oracle::new(vec![vec![Trit::Pos]], vec![vec![Trit::Zero; 300_000]])
        .expect("large oracle");
    let error = learned::propose(&large, &large_oracle, &scorer, 1)
        .expect_err("large propose output must be rejected");
    assert!(error.to_string().contains("学习式提议输出候选"), "{error}");
    assert!(error.to_string().contains("超过上限"), "{error}");
    let error = learned::gradient_scores(&large, &large_oracle)
        .expect_err("large gradient output must be rejected");
    assert!(error.to_string().contains("梯度打分输出候选"), "{error}");
    assert!(error.to_string().contains("超过上限"), "{error}");
}
