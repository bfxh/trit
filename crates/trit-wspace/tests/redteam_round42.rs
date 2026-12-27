//! 第四十二轮红队：单元移植输出规模、每任务 DARE 零权重计数与加权 DARE rate 校验顺序。

use trit_wspace::{
    Error, Layer, Net, TaskVector, merge_tasks_dare, merge_tasks_weighted_dare,
    merge_tasks_weighted_per_task_dare_report, transplant_units,
};

fn one_layer(trit: i8) -> Net {
    Net::new(vec![Layer::new(1, 1, &[trit], &[0]).expect("layer")]).expect("net")
}

#[test]
fn r171_transplant_rejects_large_row_set_amplification() {
    let small_src =
        Net::new(vec![Layer::new(2, 2, &[1, -1, 0, 1], &[0, 0]).expect("src")]).expect("src net");
    let small_dst = Net::new(vec![Layer::new(2, 2, &[-1, 1, 1, -1], &[0, 0]).expect("dst")])
        .expect("dst net");
    let patch = transplant_units(&small_src, &small_dst, 0, &[0, 1]).expect("small transplant");
    assert!(!patch.is_empty());

    let rows = 200usize;
    let cols = 26_000usize;
    let area = rows * cols;
    let src_trits = vec![1i8; area];
    let dst_trits = vec![-1i8; area];
    let bias = vec![0i8; rows];
    let source = Net::new(vec![Layer::new(rows, cols, &src_trits, &bias).expect("large source")])
        .expect("large source net");
    let dest = Net::new(vec![Layer::new(rows, cols, &dst_trits, &bias).expect("large dest")])
        .expect("large dest net");
    let all_rows: Vec<usize> = (0..rows).collect();
    let error = transplant_units(&source, &dest, 0, &all_rows)
        .expect_err("large transplant output must be rejected");
    assert!(
        error.to_string().contains("单元移植输出估计计算量"),
        "{error}"
    );
    assert!(error.to_string().contains("超过上限"), "{error}");
}

#[test]
fn r172_per_task_dare_ignores_zero_weight_tasks_in_dropped() {
    let base = one_layer(-1);
    let tuned = one_layer(1);
    let task = TaskVector::between(&base, &tuned).expect("task");

    let mut kept = false;
    for seed in 0..64u64 {
        let (net, report) = merge_tasks_weighted_per_task_dare_report(
            &base,
            std::slice::from_ref(&task),
            &[1.0],
            0.5,
            seed,
        )
        .expect("active task merge");
        if net != base {
            assert_eq!(report.changed(), 1, "seed {seed}");
            assert_eq!(report.dropped(), 0, "seed {seed}");
            kept = true;
            break;
        }
    }
    assert!(kept, "active task must keep its edit for some seed");

    for seed in 0..128u64 {
        let (net, report) = merge_tasks_weighted_per_task_dare_report(
            &base,
            std::slice::from_ref(&task),
            &[0.0],
            0.5,
            seed,
        )
        .expect("zero weight merge");
        assert_eq!(net, base, "zero weight task must not change net (seed {seed})");
        assert_eq!(report.tasks(), 1);
        assert_eq!(report.ignored_tasks(), 1);
        assert_eq!(report.voted(), 0);
        assert_eq!(
            report.dropped(),
            0,
            "zero weight task must not contribute dropped edits (seed {seed})"
        );
    }
}

#[test]
fn r173_weighted_dare_rejects_invalid_rate_before_merge() {
    let base = one_layer(-1);
    let other = one_layer(1);
    let empty_task = TaskVector::between(&base, &base).expect("empty task");
    merge_tasks_weighted_dare(
        &base,
        std::slice::from_ref(&empty_task),
        &[1.0],
        0.5,
        7,
    )
    .expect("valid weighted dare");
    merge_tasks_dare(&base, std::slice::from_ref(&empty_task), 0.5, 7).expect("valid dare");

    let mismatched = TaskVector::between(&base, &other).expect("mismatched task");
    for rate in [1.0, -0.5, f32::NAN] {
        let error = merge_tasks_weighted_dare(
            &other,
            std::slice::from_ref(&mismatched),
            &[1.0],
            rate,
            7,
        )
        .expect_err("invalid rate must be rejected");
        assert!(matches!(error, Error::InvalidRate { .. }), "{error}");
        let error = merge_tasks_dare(&other, std::slice::from_ref(&mismatched), rate, 7)
            .expect_err("invalid rate must be rejected");
        assert!(matches!(error, Error::InvalidRate { .. }), "{error}");
    }
    let error = merge_tasks_weighted_dare(
        &base,
        std::slice::from_ref(&empty_task),
        &[1.0, 2.0],
        1.0,
        7,
    )
    .expect_err("weight shape mismatch must still win");
    assert!(matches!(error, Error::Shape { .. }), "{error}");
}