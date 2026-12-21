//! 第四十一轮红队：调权评估、重放分类与多任务偏置合并的计算量护栏。

use trit_wspace::rebase::rebase;
use trit_wspace::{
    Edit, Layer, Net, Oracle, Patch, TaskVector, Trit, TuneMerge, TuneMetric, merge_tasks,
    merge_tasks_weighted, tune_task_weights_metric, tune_task_weights_with,
};

fn one_layer() -> Net {
    Net::new(vec![Layer::new(1, 1, &[1], &[0]).expect("layer")]).expect("net")
}

#[test]
fn r168_tune_rejects_unbounded_evaluation_work() {
    let base = one_layer();
    let task = TaskVector::between(&base, &base).expect("small task");
    let oracle =
        Oracle::new(vec![vec![Trit::Zero]], vec![vec![Trit::Zero]]).expect("small oracle");
    let small = tune_task_weights_metric(
        &base,
        std::slice::from_ref(&task),
        &oracle,
        1,
        TuneMetric::Exact,
        &[1.0, 2.0],
        TuneMerge::Plain,
    )
    .expect("small tune");
    assert!(small.evaluations() >= 1);
    assert!(tune_task_weights_with(
        &base,
        std::slice::from_ref(&task),
        1,
        |_| Ok(0),
    )
    .is_ok());

    let error = tune_task_weights_metric(
        &base,
        std::slice::from_ref(&task),
        &oracle,
        usize::MAX,
        TuneMetric::Exact,
        &[1.0, 2.0],
        TuneMerge::Plain,
    )
    .expect_err("huge rounds must be rejected");
    assert!(
        error.to_string().contains("任务权重调优估计计算量"),
        "{error}"
    );
    assert!(error.to_string().contains("超过上限"), "{error}");

    let tasks = vec![task.clone(); 2000];
    let grid: Vec<f32> = (0..1000).map(|i| i as f32 + 0.5).collect();
    let error = tune_task_weights_metric(
        &base,
        &tasks,
        &oracle,
        1,
        TuneMetric::Readout,
        &grid,
        TuneMerge::Plain,
    )
    .expect_err("huge task/grid product must be rejected");
    assert!(
        error.to_string().contains("任务权重调优估计计算量"),
        "{error}"
    );
    assert!(error.to_string().contains("超过上限"), "{error}");
    assert!(
        tune_task_weights_with(&base, std::slice::from_ref(&task), usize::MAX, |_| Ok(0)).is_err(),
        "custom tuning path must share the guard"
    );
}

#[test]
fn r169_rebase_rejects_per_edit_large_layer_work() {
    let small = one_layer();
    let patch = Patch::new(vec![Edit::SetBias {
        layer: 0,
        row: 0,
        to: Trit::Pos,
    }]);
    let report = rebase(&small, &small, &patch, false).expect("small rebase");
    assert!(!report.rejected);
    assert_eq!(report.clean.len(), 1);

    let rows = 5000;
    let trits = vec![1i8; rows];
    let biases = vec![0i8; rows];
    let base_layer = Layer::new(rows, 1, &trits, &biases)
        .expect("base layer")
        .with_bias_f32(vec![1.0; rows])
        .expect("base bias");
    let base = Net::new(vec![base_layer]).expect("base net");
    let target_layer = Layer::new(rows, 1, &trits, &biases)
        .expect("target layer")
        .with_bias_f32(vec![2.0; rows])
        .expect("target bias");
    let target = Net::new(vec![target_layer]).expect("target net");
    let edits = vec![
        Edit::SetBias {
            layer: 0,
            row: 0,
            to: Trit::Pos,
        };
        6000
    ];
    let patch = Patch::new(edits);
    let error = rebase(&base, &target, &patch, false)
        .expect_err("repeated SetBias on large layer must be rejected");
    assert!(
        error.to_string().contains("三方重放逐编辑分类估计计算量"),
        "{error}"
    );
    assert!(error.to_string().contains("超过上限"), "{error}");
}

#[test]
fn r170_task_merge_rejects_bias_row_task_amplification() {
    let small = one_layer();
    let small_task = TaskVector::between(&small, &small).expect("small task");
    assert!(merge_tasks(&small, std::slice::from_ref(&small_task)).is_ok());
    assert!(merge_tasks_weighted(&small, std::slice::from_ref(&small_task), &[1.0]).is_ok());

    let rows = 6000;
    let base = Net::new(vec![Layer::new(rows, 1, &vec![1i8; rows], &vec![0i8; rows])
        .expect("layer")
        .with_bias_f32(vec![1.0; rows])
        .expect("bias")])
    .expect("base net");
    let task = TaskVector::between(&base, &base).expect("big task");
    let tasks = vec![task; 20_000];
    let weights = vec![1.0_f32; 20_000];
    let error = merge_tasks_weighted(&base, &tasks, &weights)
        .expect_err("rows × tasks bias merge amplification must be rejected");
    assert!(
        error.to_string().contains("多任务 f32 偏置合并估计计算量"),
        "{error}"
    );
    assert!(error.to_string().contains("超过上限"), "{error}");
    let error =
        merge_tasks(&base, &tasks).expect_err("unweighted merge must share the bias guard");
    assert!(
        error.to_string().contains("多任务 f32 偏置合并估计计算量"),
        "{error}"
    );
    assert!(error.to_string().contains("超过上限"), "{error}");
}