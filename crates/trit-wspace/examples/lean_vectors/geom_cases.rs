//! WSP2 几何向量的夹具与定向篡改用例。

use trit_wspace::wsp2::{BlockIndex, LayerIndex, RowBlock, to_wsp2};
use trit_wspace::{Layer, Net};

fn layer(rows: usize, cols: usize, bias_f32: Option<Vec<f32>>) -> Layer {
    let trits = vec![0i8; rows * cols];
    let bias = vec![0i8; rows];
    let scales = vec![1.0f32; rows];
    let layer = Layer::with_scales(rows, cols, &trits, &bias, scales).expect("夹具层必须合法");
    match bias_f32 {
        Some(values) => layer.with_bias_f32(values).expect("bias_f32 夹具必须合法"),
        None => layer,
    }
}

fn base_index() -> BlockIndex {
    let first = layer(70, 2, Some(vec![0.5f32; 70]));
    let second = layer(2, 70, None);
    let net = Net::new(vec![first, second]).expect("两层夹具必须首尾相接");
    let bytes = to_wsp2(&net).expect("WSP2 编码必须成功");
    BlockIndex::scan(&bytes).expect("扫描自己写出的 WSP2 必须成功")
}

fn mutate_layer0(index: &mut BlockIndex, f: impl FnOnce(&mut LayerIndex)) {
    f(&mut index.layers[0]);
}

pub(super) fn cases() -> Vec<(&'static str, BlockIndex)> {
    let base = base_index();
    assert_eq!(base.layers.len(), 2);
    assert!(base.layers[0].row_blocks.len() >= 2, "70 行应切成多个块");

    let mut overlap = base.clone();
    overlap.layers[1].layer_offset = overlap.layers[0].end_offset - 1;

    let mut scales_shift = base.clone();
    mutate_layer0(&mut scales_shift, |l| l.scales_offset += 1);

    let mut biasf_shift = base.clone();
    mutate_layer0(&mut biasf_shift, |l| {
        l.scales_offset += 1;
        l.bias_f32_offset = l.bias_f32_offset.map(|offset| offset + 1);
    });

    let mut trits_bias_shift = base.clone();
    mutate_layer0(&mut trits_bias_shift, |l| l.bias_offset += 1);

    let mut bias_end_shift = base.clone();
    mutate_layer0(&mut bias_end_shift, |l| l.end_offset += 1);

    let mut end_beyond_source = base.clone();
    let last_end = end_beyond_source
        .layers
        .last()
        .expect("两层夹具")
        .end_offset;
    end_beyond_source.source_bytes = last_end - 1;

    let mut row_block_gap = base.clone();
    let second_start = row_block_gap.layers[0].row_blocks[1].row_start;
    row_block_gap.layers[0].row_blocks[1].row_start = second_start + 1;

    let mut row_block_past_rows = base.clone();
    let layer_rows = row_block_past_rows.layers[0].rows;
    let last_block = row_block_past_rows.layers[0]
        .row_blocks
        .last_mut()
        .expect("70 行应切成多个块");
    last_block.row_end = layer_rows + 1;

    let mut row_block_missing_tail = base.clone();
    row_block_missing_tail.layers[0]
        .row_blocks
        .pop()
        .expect("70 行应切成多个块");

    let mut row_block_before_trits = base.clone();
    let trits_offset = row_block_before_trits.layers[0].trits_offset;
    row_block_before_trits.layers[0].row_blocks[0].trits_offset = trits_offset - 1;

    let mut row_block_past_trits = base.clone();
    let block_len = row_block_past_trits.layers[0].row_blocks[0].trits_len;
    row_block_past_trits.layers[0].row_blocks[0].trits_len = block_len + 1000;

    let mut single_block_split = base.clone();
    single_block_split.layers[0].row_blocks = vec![RowBlock {
        row_start: 0,
        row_end: 70,
        trits_offset: single_block_split.layers[0].trits_offset,
        trits_len: 35,
    }];

    let mut row_block_offset_formula = base.clone();
    row_block_offset_formula.layers[0].row_blocks[1].trits_offset = trits_offset + 1;

    let mut row_block_zero_rows = base.clone();
    let empty = RowBlock {
        row_start: 0,
        row_end: 0,
        trits_offset,
        trits_len: 1,
    };
    row_block_zero_rows.layers[0].row_blocks.insert(0, empty);

    let mut rows_mul_overflow = base.clone();
    mutate_layer0(&mut rows_mul_overflow, |l| l.rows = usize::MAX / 2);

    let mut cols_mul_overflow = base.clone();
    mutate_layer0(&mut cols_mul_overflow, |l| l.cols = usize::MAX / 2);

    vec![
        ("valid_two_layers_biasf", base),
        ("overlap_layers", overlap),
        ("scales_offset_shift", scales_shift),
        ("bias_f32_end_shift", biasf_shift),
        ("trits_bias_offset_shift", trits_bias_shift),
        ("bias_end_offset_shift", bias_end_shift),
        ("end_beyond_source", end_beyond_source),
        ("row_block_start_gap", row_block_gap),
        ("row_block_end_past_rows", row_block_past_rows),
        ("row_block_missing_tail", row_block_missing_tail),
        ("row_block_before_trits", row_block_before_trits),
        ("row_block_past_trits", row_block_past_trits),
        ("single_block_split", single_block_split),
        ("row_block_offset_formula", row_block_offset_formula),
        ("row_block_zero_rows", row_block_zero_rows),
        ("rows_mul_overflow", rows_mul_overflow),
        ("cols_mul_overflow", cols_mul_overflow),
    ]
}