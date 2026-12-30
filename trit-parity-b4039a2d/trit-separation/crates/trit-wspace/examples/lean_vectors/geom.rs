//! 生成 `WspVectors.lean` 的 `Wsp2GeomVectors` 段：用真实 `to_wsp2` / `BlockIndex::scan`
//! 构造索引，再对索引字段做定向篡改，调用 `BlockIndex::from_json` 与 Lean
//! `Wsp2Geom.check` 逐例对拍整份几何校验的接受/拒绝结果。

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

fn cases() -> Vec<(&'static str, BlockIndex)> {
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
        ("rows_mul_overflow", rows_mul_overflow),
        ("cols_mul_overflow", cols_mul_overflow),
    ]
}

fn render_block(block: &RowBlock) -> String {
    format!(
        "{{ rowStart := {}, rowEnd := {}, tritsOffset := {}, tritsLen := {} }}",
        block.row_start, block.row_end, block.trits_offset, block.trits_len
    )
}

fn render_layer(layer: &LayerIndex) -> String {
    let bias_f = match layer.bias_f32_offset {
        Some(offset) => format!("some {offset}"),
        None => "none".to_string(),
    };
    let blocks = layer
        .row_blocks
        .iter()
        .map(render_block)
        .collect::<Vec<_>>()
        .join(", ");
    format!(
        "{{ index := {}, rows := {}, cols := {}, hasBiasF := {}, layerOffset := {}, \
         scalesOffset := {}, biasFOffset := {}, tritsOffset := {}, biasOffset := {}, \
         endOffset := {}, rowBlocks := [{}] }}",
        layer.index,
        layer.rows,
        layer.cols,
        layer.has_bias_f32,
        layer.layer_offset,
        layer.scales_offset,
        bias_f,
        layer.trits_offset,
        layer.bias_offset,
        layer.end_offset,
        blocks,
    )
}

fn render_index(index: &BlockIndex) -> String {
    let layers = index
        .layers
        .iter()
        .map(render_layer)
        .collect::<Vec<_>>()
        .join(", ");
    format!(
        "{{ sourceBytes := {}, layers := [{}] }}",
        index.source_bytes, layers
    )
}

/// 生成 WSP2 索引几何向量的 Lean 段。
pub fn render() -> String {
    let cases = cases();
    let mut out = String::from(
        "\nsection Wsp2GeomVectors\n\n\
         open TritFormal.WSP\n\
         open TritFormal.WSP.Wsp2Geom\n\n\
         structure GeomCase where\n  name : String\n  index : GeomIndex\n  expected : Bool\n  deriving DecidableEq\n\n\
         def GeomCase.agree (c : GeomCase) : Bool :=\n  \
         decide (check c.index = c.expected)\n\n\
         /-- Rust 真跑 `BlockIndex::from_json`（先做字段检查，再走 `geom::check`）得到的用例表。 -/\n\
         def geomCases : List GeomCase := [\n",
    );
    for (i, (name, index)) in cases.iter().enumerate() {
        let expected = BlockIndex::from_json(&index.to_json()).is_ok();
        if i > 0 {
            out.push_str(",\n");
        }
        out.push_str(&format!(
            "  {{ name := \"{}\",\n    index := {},\n    expected := {} }}",
            name,
            render_index(index),
            expected
        ));
    }
    out.push_str(
        "\n]\n\n\
         /-- 索引几何校验与 Rust 逐例一致：合法索引接受，越界/重叠/行块缺口拒绝。 -/\n\
         theorem geom_accept_agree : geomCases.all GeomCase.agree = true := by decide\n\n\
         end Wsp2GeomVectors\n",
    );
    out
}
