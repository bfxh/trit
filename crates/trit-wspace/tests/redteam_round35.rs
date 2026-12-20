//! 第三十五轮红队回归 R148–R150：任务缩放模式/单位索引的工作量护栏、
//! 行为采样入口的样本数×网络规模护栏；R147 的 HTTP 总期限单测在
//! `cli/cli_mcp/http/request/deadline.rs` 内。

use trit_wspace::certify::behavior_set;
use trit_wspace::{
    Error, Layer, Net, Oracle, ScaleUnit, TaskVector, UnitPart, UnitPattern,
    scale_task_blocks_patterns, scale_task_rows_patterns, scale_task_units,
};

fn one_edit_per_cell(count: usize, target: i8) -> TaskVector {
    let base = Net::new(vec![Layer::new(1, count, &vec![0; count], &[0]).expect("base")])
        .expect("base net");
    let tuned = Net::new(vec![
        Layer::new(1, count, &vec![target; count], &[0]).expect("tuned"),
    ])
    .expect("tuned net");
    TaskVector::between(&base, &tuned).expect("vector")
}

fn ladder(depth: usize, target: i8) -> Net {
    let layers: Vec<Layer> = (0..depth)
        .map(|_| Layer::new(1, 1, &[target], &[0]).expect("layer"))
        .collect();
    Net::new(layers).expect("net")
}

#[test]
fn r148_pattern_scaling_rejects_quadratic_pattern_scan() {
    let vector = one_edit_per_cell(1400, 1);
    assert_eq!(vector.edits().len(), 1400);
    let rows = vec![
        UnitPattern {
            parts: vec![UnitPart::Any, UnitPart::Any],
            lambda: 1.0,
        };
        1400
    ];
    let error = scale_task_rows_patterns(&vector, &rows).expect_err("行模式匹配量应被拦截");
    assert!(matches!(error, Error::Wire(_)), "{error}");
    assert!(error.to_string().contains("超过上限"), "{error}");
    let blocks = vec![
        UnitPattern {
            parts: vec![UnitPart::Any, UnitPart::Any, UnitPart::Any],
            lambda: 1.0,
        };
        1400
    ];
    let error = scale_task_blocks_patterns(&vector, &blocks, 1).expect_err("块模式匹配量应被拦截");
    assert!(matches!(error, Error::Wire(_)), "{error}");
    assert!(error.to_string().contains("超过上限"), "{error}");

    let legal = [UnitPattern {
        parts: vec![UnitPart::Any, UnitPart::Any],
        lambda: 1.0,
    }];
    assert_eq!(
        scale_task_rows_patterns(&vector, &legal)
            .expect("单条模式")
            .edits()
            .len(),
        1400
    );
}

#[test]
fn r149_unit_scaling_rejects_repeated_prefix_dims_scan() {
    let base = ladder(2000, 0);
    let tuned = ladder(2000, 1);
    let vector = TaskVector::between(&base, &tuned).expect("vector");
    let dims = vec![(1, 1); 2000];
    let lambdas = vec![1.0; 2000];
    for unit in [ScaleUnit::Row, ScaleUnit::Block(1)] {
        let error = scale_task_units(&vector, &lambdas, &dims, unit).expect_err("单位索引扫描量应被拦截");
        assert!(matches!(error, Error::Wire(_)), "{error}");
        assert!(error.to_string().contains("超过上限"), "{error}");
    }
    assert_eq!(
        scale_task_units(&vector, &lambdas, &dims, ScaleUnit::Layer)
            .expect("层单位不需要 dims 扫描")
            .edits()
            .len(),
        2000
    );
}

#[test]
fn r150_behavior_sampling_rejects_sample_network_product() {
    let wide = Net::new(vec![
        Layer::new(1, 100, &[1; 100], &[0]).expect("wide"),
    ])
    .expect("wide net");
    let error = behavior_set(&wide, 30_000, 7).expect_err("宽输入采样应被拦截");
    assert!(matches!(error, Error::Wire(_)), "{error}");
    assert!(error.to_string().contains("超过上限"), "{error}");
    assert!(behavior_set(&wide, 64, 7).is_ok());

    let deep = Net::new(vec![
        Layer::new(500, 20, &[0; 500 * 20], &[0; 500]).expect("deep"),
    ])
    .expect("deep net");
    let error = Oracle::sampled_behavior(&deep, 20, 512, 7).expect_err("大网络采样应被拦截");
    assert!(matches!(error, Error::Wire(_)), "{error}");
    assert!(error.to_string().contains("超过上限"), "{error}");
    assert!(Oracle::sampled_behavior(&deep, 20, 16, 7).is_ok());
}