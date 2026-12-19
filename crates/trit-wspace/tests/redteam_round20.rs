//! 第二十轮红队回归 R79–R83：patch_facts tile 边界、激活文件有界读取、
//! Evaluation 公开字段过滤、LowRankResidual 行号边界与 scale dims checked。

use trit_wspace::activations::{MAGIC, read_mask, read_matrix_with_limit};
use trit_wspace::certify::patch_facts;
use trit_wspace::eval::{Classification, Evaluation};
use trit_wspace::residual::LowRankResidual;
use trit_wspace::{
    Edit, Layer, Net, Oracle, Patch, TaskVector, Trit, scale_task_blocks, scale_task_rows,
};

fn temp_path(tag: &str) -> std::path::PathBuf {
    std::env::temp_dir().join(format!(
        "trit-wspace-r20-{tag}-{}-{:?}.bin",
        std::process::id(),
        std::thread::current().id()
    ))
}

#[test]
fn r79_patch_facts_checks_tile_bounds_before_enumerating() {
    let net = Net::zeros(&[2, 2]).expect("2x2 net");
    let overflow = Patch::new(vec![Edit::FillTile {
        layer: 0,
        row_start: usize::MAX,
        rows: 2,
        col_start: 0,
        cols: 1,
        to: Trit::Pos,
    }]);
    let facts = patch_facts(&net, &overflow);
    assert_eq!(facts.touched, 2, "cost 仍按饱和乘法计数");
    assert_eq!(facts.repeated, 0, "溢出 tile 不应展开坐标");
    assert_eq!(facts.noop, 0);

    let out_of_bounds = Patch::new(vec![
        Edit::FillTile {
            layer: 0,
            row_start: 2,
            rows: 1,
            col_start: 0,
            cols: 1,
            to: Trit::Pos,
        },
        Edit::FillTile {
            layer: 0,
            row_start: 2,
            rows: 1,
            col_start: 0,
            cols: 1,
            to: Trit::Pos,
        },
    ]);
    assert_eq!(patch_facts(&net, &out_of_bounds).repeated, 0);

    let valid = Patch::new(vec![
        Edit::FillTile {
            layer: 0,
            row_start: 0,
            rows: 1,
            col_start: 0,
            cols: 1,
            to: Trit::Pos,
        },
        Edit::FillTile {
            layer: 0,
            row_start: 0,
            rows: 1,
            col_start: 0,
            cols: 1,
            to: Trit::Pos,
        },
    ]);
    assert_eq!(patch_facts(&net, &valid).repeated, 1);
}

#[test]
fn r80_activation_readers_reject_trailing_bytes_by_declared_length() {
    let matrix_path = temp_path("matrix");
    let mut bytes = Vec::new();
    bytes.extend_from_slice(&MAGIC);
    bytes.extend_from_slice(&1u32.to_le_bytes());
    bytes.extend_from_slice(&1u32.to_le_bytes());
    bytes.extend_from_slice(&1.5f32.to_le_bytes());
    bytes.extend_from_slice(&[0u8; 64]);
    std::fs::write(&matrix_path, bytes).expect("write matrix");
    let error = read_matrix_with_limit(&matrix_path, 1).expect_err("trailing bytes must reject");
    let message = error.to_string();
    assert!(
        message.contains("长度 84") && message.contains("期望 20"),
        "{message}"
    );
    let _ = std::fs::remove_file(&matrix_path);

    let mask_path = temp_path("mask");
    let mut bytes = Vec::new();
    bytes.extend_from_slice(b"WSPMSK1\0");
    bytes.extend_from_slice(&1u32.to_le_bytes());
    bytes.extend_from_slice(&1u32.to_le_bytes());
    bytes.push(1);
    bytes.extend_from_slice(&[0u8; 64]);
    std::fs::write(&mask_path, bytes).expect("write mask");
    let error = read_mask(&mask_path).expect_err("trailing bytes must reject");
    let message = error.to_string();
    assert!(
        message.contains("长度 81") && message.contains("期望 17"),
        "{message}"
    );
    let _ = std::fs::remove_file(&mask_path);

    let huge_path = temp_path("mask-huge");
    let mut bytes = Vec::new();
    bytes.extend_from_slice(b"WSPMSK1\0");
    bytes.extend_from_slice(&u32::MAX.to_le_bytes());
    bytes.extend_from_slice(&u32::MAX.to_le_bytes());
    std::fs::write(&huge_path, bytes).expect("write huge mask header");
    let error = read_mask(&huge_path).expect_err("oversized mask must reject");
    assert!(
        error.to_string().contains("掩码过大"),
        "应命中元素上限而不是长度分支：{error}"
    );
    let _ = std::fs::remove_file(&huge_path);
}

#[test]
fn r81_evaluation_mismatches_value_skips_forged_public_indices() {
    let oracle = Oracle::new(vec![vec![Trit::Pos]], vec![vec![Trit::Pos]]).expect("oracle");
    let evaluation = Evaluation {
        outputs: vec![vec![Trit::Pos]],
        mismatches: vec![0, 1, usize::MAX],
        loss: 3,
        accuracy: 0.0,
        signature: 0,
        classification: Classification {
            classes: 0,
            confusion: Vec::new(),
            per_class: Vec::new(),
        },
    };
    let value = evaluation.mismatches_value(&oracle, 10);
    let items = value["items"].as_array().expect("items array");
    assert_eq!(items.len(), 1, "只有下标 0 在 oracle/outputs 内");
    assert_eq!(items[0]["index"], 0);
    assert_eq!(value["count"], 3);
    assert_eq!(value["truncated"], true);

    let missing = Evaluation {
        outputs: Vec::new(),
        mismatches: vec![0],
        loss: 1,
        accuracy: 0.0,
        signature: 0,
        classification: Classification {
            classes: 0,
            confusion: Vec::new(),
            per_class: Vec::new(),
        },
    };
    let value = missing.mismatches_value(&oracle, 1);
    assert_eq!(value["items"].as_array().map(Vec::len), Some(0));
}

#[test]
fn r82_low_rank_residual_correction_rejects_bad_row_without_panic() {
    let residual = LowRankResidual::build(
        &[1.5, 0.0, 0.0, 1.5],
        2,
        2,
        &[1i8, 0, 0, 1],
        &[1.0, 1.0],
        2,
        2,
    )
    .expect("build")
    .expect("rank 2 sidecar");
    assert!(residual.correction(0, &[1.0, 0.0]).is_finite());
    assert_eq!(residual.correction(2, &[0.0, 0.0]), 0.0);
    assert_eq!(residual.correction(usize::MAX, &[0.0, 0.0]), 0.0);
    assert_eq!(residual.correction_direct(usize::MAX, &[0.0, 0.0]), 0.0);
}

#[test]
fn r83_scale_task_units_checked_dims_and_lambda_index() {
    let base = Net::zeros(&[2, 2]).expect("base");
    let tuned = Net::new(vec![Layer::new(2, 2, &[0, 0, 0, 1], &[0, 0]).expect("layer")])
        .expect("tuned");
    let task = TaskVector::between(&base, &tuned).expect("task");
    let error = scale_task_blocks(&task, &[1.0], &[(2, usize::MAX)], 1)
        .expect_err("block 行/列索引溢出应返回错误");
    assert!(error.to_string().contains("dims_index"), "{error}");

    let base2 = Net::zeros(&[1, 2, 2]).expect("base2");
    let tuned2 = Net::new(vec![
        Layer::zeros(2, 1).expect("l0"),
        Layer::new(2, 2, &[1, 0, 0, 0], &[0, 0]).expect("l1"),
    ])
    .expect("tuned2");
    let task2 = TaskVector::between(&base2, &tuned2).expect("task2");
    let error = scale_task_blocks(&task2, &[1.0], &[(usize::MAX, 2), (1, 1)], 1)
        .expect_err("block 面积乘加溢出应返回错误");
    assert!(error.to_string().contains("dims_index"), "{error}");
    let error = scale_task_rows(&task2, &[1.0], &[(usize::MAX, 1), (1, 1)])
        .expect_err("Rust usize::MAX 索引缺 lambda 应返回错误");
    assert!(error.to_string().contains("unit_lambdas"), "{error}");

    let base3 = Net::zeros(&[1, 2, 2, 1]).expect("base3");
    let tuned3 = Net::new(vec![
        Layer::zeros(2, 1).expect("a0"),
        Layer::zeros(2, 2).expect("a1"),
        Layer::new(1, 2, &[1, 0], &[0]).expect("a2"),
    ])
    .expect("tuned3");
    let task3 = TaskVector::between(&base3, &tuned3).expect("task3");
    let error = scale_task_rows(&task3, &[1.0], &[(usize::MAX, 1), (1, 0), (1, 0)])
        .expect_err("行前缀累加溢出应返回错误");
    assert!(error.to_string().contains("dims_index"), "{error}");
}