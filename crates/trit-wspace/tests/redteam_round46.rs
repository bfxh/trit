//! 第四十六轮红队：GPTQ 有限大权重溢出、gauge 行匹配护栏与计划搜索两道工作量护栏。

use trit_wspace::gptq;
use trit_wspace::plan::{PlanOptions, align_gauge, lean_hidden_candidates, plan_edits_detailed};
use trit_wspace::{Net, Oracle, Trit};

#[test]
fn r184_gptq_absmean_handles_large_finite_weights() {
    let weight = [f32::MAX, f32::MAX];
    let (trits, scales) = gptq::absmean(&weight, 1, 2).expect("有限大权重应可三值化");
    assert_eq!(trits, vec![1, 1]);
    assert!(scales[0].is_finite() && scales[0] > 0.0, "{:?}", scales);
}

#[test]
fn r185_gptq_quantize_grouped_handles_large_finite_weights() {
    let weight = [f32::MAX, f32::MAX];
    let hessian = [1.0, 0.0, 0.0, 1.0];
    let (trits, scales) =
        gptq::quantize_grouped(&weight, 1, 2, &hessian, 2).expect("有限大权重应可分组量化");
    assert_eq!(trits, vec![1, 1]);
    assert!(scales[0].is_finite() && scales[0] > 0.0, "{:?}", scales);
}

#[test]
fn r186_plan_entries_guard_sampling_work() {
    let net = Net::zeros(&[1, 10_000, 1]).expect("宽松网");
    let inputs = vec![vec![Trit::Zero]; 501];
    let outputs = vec![vec![Trit::Zero]; 501];
    let oracle = Oracle::new(inputs, outputs).expect("oracle");
    let error = plan_edits_detailed(&net, &oracle, &PlanOptions::default())
        .expect_err("编辑计划搜索必须先拦超限采样前向");
    let message = error.to_string();
    assert!(message.contains("编辑计划搜索"), "{message}");
    assert!(message.contains("超过上限"), "{message}");
    let error = lean_hidden_candidates(&net, &oracle, &PlanOptions::default(), &[])
        .expect_err("隐藏候选探针也必须先拦超限采样前向");
    let message = error.to_string();
    assert!(message.contains("编辑计划搜索"), "{message}");
}

#[test]
fn r187_hidden_candidates_guard_scoring_work() {
    let net = Net::zeros(&[1000, 50, 1]).expect("宽输入网络");
    let inputs = vec![vec![Trit::Zero; 1000]; 10];
    let outputs = vec![vec![Trit::Pos]; 10];
    let oracle = Oracle::new(inputs, outputs).expect("oracle");
    let error = lean_hidden_candidates(&net, &oracle, &PlanOptions::default(), &[])
        .expect_err("隐藏候选全量评分必须先拦超限工作量");
    let message = error.to_string();
    assert!(message.contains("隐藏候选"), "{message}");
    assert!(message.contains("超过上限"), "{message}");
    let options = PlanOptions {
        max_row_changes: 0,
        ..PlanOptions::default()
    };
    let error = plan_edits_detailed(&net, &oracle, &options)
        .expect_err("计划回推同样必须命中隐藏候选护栏");
    assert!(error.to_string().contains("隐藏候选"), "{error}");
}

#[test]
fn r188_align_gauge_guards_quadratic_row_matching() {
    let net = Net::zeros(&[1, 5000, 1]).expect("大行数网络");
    let error = align_gauge(&net, &net).expect_err("gauge 行匹配必须受工作量护栏约束");
    let message = error.to_string();
    assert!(message.contains("gauge 对齐"), "{message}");
    assert!(message.contains("超过上限"), "{message}");
}
