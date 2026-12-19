//! 生成 `WspVectors.lean` 的 `Wsp2GeomVectors` 段：调用真实 `BlockIndex::from_json`
//! 与 Lean `Wsp2Geom.check` 对篡改夹具逐例对拍整份几何校验的接受/拒绝结果。

use trit_wspace::wsp2::{BlockIndex, LayerIndex, RowBlock};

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
    let cases = super::geom_cases::cases();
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
