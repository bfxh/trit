//! 第二十九轮红队回归 R123–R126：学习式入口、单样本整验证集复核、
//! 行探针 / 行内定位与 gauge 行排序的计算量护栏。

use trit_wspace::{Analysis, Net, Oracle, Trit, explain, gauge, learned, localize, probe};

fn zero_oracle(input_dim: usize, output_dim: usize, samples: usize) -> Oracle {
    let inputs = vec![vec![Trit::Zero; input_dim]; samples];
    let outputs = vec![vec![Trit::Zero; output_dim]; samples];
    Oracle::new(inputs, outputs).expect("oracle")
}

#[test]
fn r123_learned_entries_reject_oversized_feature_work() {
    let small = Net::zeros(&[2, 2]).expect("small net");
    let small_oracle = zero_oracle(2, 2, 2);
    let scorer = learned::train(&[], 0, 0.0, 0.0);
    assert!(
        learned::propose(&small, &small_oracle, &scorer, 10).is_ok(),
        "小网学习式提议仍应可用"
    );
    assert!(
        learned::gradient_scores(&small, &small_oracle).is_ok(),
        "小网梯度打分仍应可用"
    );

    let net = Net::zeros(&[10, 100, 10]).expect("2110 参数网络");
    let oracle = zero_oracle(10, 10, 6_000);
    let error = learned::propose(&net, &oracle, &scorer, 10).expect_err("学习式提议应被护栏拒绝");
    assert!(error.to_string().contains("学习式提议计算量"), "{error}");
    assert!(error.to_string().contains("超过上限"), "{error}");
    let error = learned::gradient_scores(&net, &oracle).expect_err("梯度打分应被护栏拒绝");
    assert!(error.to_string().contains("梯度打分计算量"), "{error}");
    assert!(error.to_string().contains("超过上限"), "{error}");

    let wide_oracle = zero_oracle(10, 10, 12_000);
    let empty = Analysis {
        before_loss: 0,
        evaluated: 0,
        candidates: Vec::new(),
    };
    let error = learned::samples_from_analysis(&net, &wide_oracle, &empty)
        .expect_err("学习式样本构造应被护栏拒绝");
    assert!(error.to_string().contains("学习式样本计算量"), "{error}");
    assert!(error.to_string().contains("候选数 0"), "{error}");
}

#[test]
fn r124_explain_sample_rejects_oversized_full_oracle_review() {
    let net = Net::zeros(&[10, 80, 10]).expect("1690 参数网络");
    let oracle = zero_oracle(10, 10, 1_000);
    let error = explain::explain_sample(&net, &oracle, 0, 100)
        .expect_err("top 候选的整验证集复核应被护栏拒绝");
    assert!(error.to_string().contains("单样本解释整验证集复核计算量"), "{error}");
    assert!(error.to_string().contains("候选数 100"), "{error}");
    assert!(error.to_string().contains("超过上限"), "{error}");
}

#[test]
fn r125_probe_and_localize_reject_oversized_forward_work() {
    let net = Net::zeros(&[10, 80, 10]).expect("90 行网络");
    let probe_oracle = zero_oracle(10, 10, 20_000);
    let error = probe::probe_rows(&net, &probe_oracle, 1, 1).expect_err("行探针应被护栏拒绝");
    assert!(error.to_string().contains("行探针计算量"), "{error}");
    assert!(error.to_string().contains("探针行 1"), "{error}");
    assert!(error.to_string().contains("超过上限"), "{error}");

    let small_probe = zero_oracle(10, 10, 100);
    let report = probe::probe_rows(&net, &small_probe, 1, 1).expect("预算内小探针仍可用");
    assert_eq!(report.probed_rows, 1);

    let wide = Net::zeros(&[2, 200]).expect("3 位置网络");
    let localize_oracle = zero_oracle(2, 200, 24_000);
    let error = localize::localize_row(&wide, &localize_oracle, 0, 0, 0, 0)
        .expect_err("行内全位置定位应被护栏拒绝");
    assert!(error.to_string().contains("行内定位计算量"), "{error}");
    assert!(error.to_string().contains("位置数 3"), "{error}");
    assert!(error.to_string().contains("超过上限"), "{error}");
}

#[test]
fn r126_gauge_normalize_rejects_quadratic_row_sort() {
    let tiny = Net::zeros(&[1, 2, 1]).expect("tiny net");
    gauge::normalize_rules(&tiny).expect("小网 gauge normalize 仍应可用");

    let wide = Net::zeros(&[1, 7_100, 1]).expect("7100 隐藏行网络");
    let error = gauge::normalize_rules(&wide).expect_err("二次行排序应被护栏拒绝");
    assert!(error.to_string().contains("gauge normalize 行排序计算量"), "{error}");
    assert!(error.to_string().contains("超过上限"), "{error}");
}