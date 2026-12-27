//! 第八轮红队回归 R32–R34：索引读取的几何绕过与二次方放大、计划复核的二次方去重。

use std::io::Cursor;

use trit_wspace::plan::{EditPlan, PlanStep, verify_plan};
use trit_wspace::wsp2::{BlockIndex, LayerIndex, RowBlock};
use trit_wspace::{Layer, Net, Oracle, Patch, Trit};

#[test]
fn r32_manual_index_cannot_bypass_geometry_into_panic() {
    let bytes = vec![0u8; 8];
    let info = LayerIndex {
        index: 0,
        rows: usize::MAX,
        cols: usize::MAX,
        has_bias_f32: false,
        layer_offset: 0,
        scales_offset: 0,
        bias_f32_offset: None,
        trits_offset: 0,
        bias_offset: 0,
        end_offset: 0,
        row_blocks: vec![RowBlock {
            row_start: 0,
            row_end: 1,
            trits_offset: 0,
            trits_len: 1,
        }],
    };
    let index = BlockIndex {
        source_bytes: bytes.len(),
        source_checksum: 0,
        block_rows: 64,
        layers: vec![info],
    };
    let error = index
        .read_rows(&bytes, 0, 1, 1)
        .expect_err("手工索引必须被几何校验拒绝");
    assert!(
        error.to_string().contains("溢出") || error.to_string().contains("索引"),
        "{error}"
    );
    let mut cursor = Cursor::new(bytes);
    let error = index
        .read_rows_io(&mut cursor, 0, 1, 1)
        .expect_err("流式读取同样必须被几何校验拒绝");
    assert!(
        error.to_string().contains("溢出") || error.to_string().contains("索引"),
        "{error}"
    );
}

#[test]
fn r33_verify_plan_deduplicates_steps_without_quadratic_scan() {
    let rows = 1024usize;
    let weights = vec![0i8; rows];
    let biases = vec![0i8; rows];
    let net = Net::new(vec![Layer::new(rows, 1, &weights, &biases).expect("层")]).expect("网络");
    let oracle = Oracle::new(vec![vec![Trit::Pos]], vec![vec![Trit::Zero; rows]]).expect("oracle");
    let step = |row: usize| PlanStep {
        layer: 0,
        row,
        before_weights: vec![Trit::Zero],
        before_bias: Trit::Zero,
        after_weights: vec![Trit::Zero],
        after_bias: Trit::Zero,
        changed: 0,
        checks: Vec::new(),
    };
    let plan = EditPlan {
        steps: (0..rows).map(step).collect(),
        patch: Patch::new(Vec::new()),
        nodes: 0,
    };
    assert!(verify_plan(&net, &oracle, &plan).expect("可复核"));

    let mut duplicate = plan.clone();
    duplicate.steps.push(step(0));
    assert!(
        !verify_plan(&net, &oracle, &duplicate).expect("可复核"),
        "重复坐标步骤必须被拒绝"
    );

    let mut forged = plan;
    forged.steps[0].changed = 1;
    assert!(
        !verify_plan(&net, &oracle, &forged).expect("可复核"),
        "伪造 changed 必须被拒绝"
    );
}

#[test]
#[rustfmt::skip]
fn r34_many_row_blocks_use_binary_search_and_read_correctly() {
    let rows = 2048usize;
    let layer_offset = 7usize; let scales_offset = 16usize; let trits_offset = scales_offset + rows * 4;
    let bias_offset = trits_offset + rows.div_ceil(4); let end_offset = bias_offset + rows.div_ceil(4);
    let source_bytes = end_offset + 8; let mut bytes = vec![0u8; source_bytes];
    bytes[..4].copy_from_slice(b"WSP2"); bytes[4] = 2; bytes[5..7].copy_from_slice(&1u16.to_le_bytes());
    bytes[7..11].copy_from_slice(&u32::try_from(rows).expect("rows").to_le_bytes()); bytes[11..15].copy_from_slice(&1u32.to_le_bytes()); bytes[15] = 0;
    for index in 0..rows {
        let start = scales_offset + index * 4;
        bytes[start..start + 4].copy_from_slice(&1.0f32.to_le_bytes());
    }
    let mut row_blocks = Vec::with_capacity(rows);
    for index in 0..rows {
        let first = index / 4;
        let last = (index + 1).div_ceil(4);
        row_blocks.push(RowBlock {
            row_start: index,
            row_end: index + 1,
            trits_offset: trits_offset + first,
            trits_len: last - first,
        });
    }
    let info = LayerIndex {
        index: 0,
        rows,
        cols: 1,
        has_bias_f32: false,
        layer_offset,
        scales_offset,
        bias_f32_offset: None,
        trits_offset,
        bias_offset,
        end_offset,
        row_blocks,
    };
    let index = BlockIndex {
        source_bytes,
        source_checksum: 0,
        block_rows: 1,
        layers: vec![info],
    };
    let layer = index
        .read_rows(&bytes, 0, 1, rows - 1)
        .expect("多块切片应可读取");
    assert_eq!((layer.rows(), layer.cols()), (rows - 1, 1));
    assert_eq!(layer.scale(0), Some(1.0));

    let mut cursor = Cursor::new(bytes);
    let streamed = index
        .read_rows_io(&mut cursor, 0, 1, rows - 1)
        .expect("多块流式读取应可读取");
    assert_eq!((streamed.rows(), streamed.cols()), (rows - 1, 1));
    assert_eq!(streamed.scale(0), Some(1.0));
}
