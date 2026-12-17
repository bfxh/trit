//! 生成 `WspVectors.lean` 的 `Wsp2IndexJsonVectors` 段：用真实 `to_wsp2` /
//! `BlockIndex::scan` 构造索引，对 `to_json()` 做字段级篡改后调用
//! `BlockIndex::from_json`，与 Lean `Wsp2IndexJson.indexFromJson` 对拍；
//! 同时用 `to_json().to_string()` 对拍 `Wsp2IndexJson.toJson` 的紧凑渲染。

use serde_json::{Value, json};
use trit_wspace::wsp2::{BlockIndex, LayerIndex, RowBlock, to_wsp2};
use trit_wspace::{Layer, Net};

fn layer(rows: usize, cols: usize, bias_f32: Option<Vec<f32>>) -> Layer {
    let trits: Vec<i8> = (0..rows * cols).map(|i| [-1, 0, 1][i % 3]).collect();
    let bias: Vec<i8> = (0..rows).map(|i| [1, 0, -1][i % 3]).collect();
    let scales: Vec<f32> = (0..rows).map(|i| 0.25 * (i as f32 + 1.0)).collect();
    let layer = Layer::with_scales(rows, cols, &trits, &bias, scales).expect("夹具层必须合法");
    match bias_f32 {
        Some(values) => layer.with_bias_f32(values).expect("bias_f32 夹具必须合法"),
        None => layer,
    }
}

fn base_index() -> BlockIndex {
    let net = Net::new(vec![
        layer(2, 2, Some(vec![0.5, 1.5])),
        layer(2, 2, None),
    ])
    .expect("两层夹具必须首尾相接");
    let bytes = to_wsp2(&net).expect("WSP2 编码必须成功");
    BlockIndex::scan(&bytes).expect("扫描自己写出的 WSP2 必须成功")
}

fn set_field(value: &mut Value, key: &str, new_value: Value) {
    value
        .as_object_mut()
        .expect("对象")
        .insert(key.to_string(), new_value);
}

fn remove_field(value: &mut Value, key: &str) {
    value.as_object_mut().expect("对象").remove(key);
}

fn mutate(base: &Value, f: impl FnOnce(&mut Value)) -> Value {
    let mut value = base.clone();
    f(&mut value);
    value
}

fn escape_lean_string(text: &str) -> String {
    text.replace('\\', "\\\\").replace('"', "\\\"")
}

fn render_json_value(value: &Value) -> String {
    match value {
        Value::Null => ".null".to_string(),
        Value::Bool(flag) => format!(".bool {flag}"),
        Value::Number(number) => {
            let n = number
                .as_u64()
                .expect("向量只用非负整数 JSON 数字");
            format!(".num {n}")
        }
        Value::String(text) => format!(".str \"{}\"", escape_lean_string(text)),
        Value::Array(items) => {
            let rendered = items
                .iter()
                .map(render_json_value)
                .collect::<Vec<_>>()
                .join(", ");
            format!(".arr [{rendered}]")
        }
        Value::Object(map) => {
            let rendered = map
                .iter()
                .map(|(key, value)| {
                    format!(
                        "(\"{}\", {})",
                        escape_lean_string(key),
                        render_json_value(value)
                    )
                })
                .collect::<Vec<_>>()
                .join(", ");
            format!(".obj [{rendered}]")
        }
    }
}

fn render_block(block: &RowBlock) -> String {
    format!(
        "{{ rowStart := {}, rowEnd := {}, tritsOffset := {}, tritsLen := {} }}",
        block.row_start, block.row_end, block.trits_offset, block.trits_len
    )
}

fn render_layer_index(layer: &LayerIndex) -> String {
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
        .map(render_layer_index)
        .collect::<Vec<_>>()
        .join(", ");
    format!(
        "{{ sourceBytes := {}, sourceChecksum := {}, blockRows := {}, layers := [{}] }}",
        index.source_bytes, index.source_checksum, index.block_rows, layers
    )
}

fn parse_cases(base: &Value) -> Vec<(&'static str, Value)> {
    let mut cases: Vec<(&'static str, Value)> = vec![
        ("valid_base", base.clone()),
        (
            "extra_unknown_fields",
            mutate(base, |value| {
                set_field(value, "extra", json!(true));
                set_field(&mut value["layers"][0], "extra_layer", json!([1, 2]));
                set_field(
                    &mut value["layers"][0]["row_blocks"][0],
                    "extra_block",
                    json!("x"),
                );
            }),
        ),
        (
            "bias_offset_wrong_type_no_bias",
            mutate(base, |value| {
                set_field(&mut value["layers"][1], "bias_f32_offset", json!("bad"));
            }),
        ),
        (
            "bias_offset_missing_with_bias",
            mutate(base, |value| {
                remove_field(&mut value["layers"][0], "bias_f32_offset");
            }),
        ),
        (
            "bias_offset_string_with_bias",
            mutate(base, |value| {
                set_field(&mut value["layers"][0], "bias_f32_offset", json!("bad"));
            }),
        ),
        (
            "has_bias_false_with_offset",
            mutate(base, |value| {
                set_field(&mut value["layers"][1], "bias_f32_offset", json!(10));
            }),
        ),
        (
            "missing_magic",
            mutate(base, |value| remove_field(value, "magic")),
        ),
        (
            "wrong_magic",
            mutate(base, |value| set_field(value, "magic", json!("WSP2-IDX2"))),
        ),
        (
            "non_string_magic",
            mutate(base, |value| set_field(value, "magic", json!(1))),
        ),
        (
            "wrong_version",
            mutate(base, |value| set_field(value, "version", json!(2))),
        ),
        (
            "missing_version",
            mutate(base, |value| remove_field(value, "version")),
        ),
        (
            "missing_source_bytes",
            mutate(base, |value| remove_field(value, "source_bytes")),
        ),
        (
            "source_bytes_wrong_type",
            mutate(base, |value| set_field(value, "source_bytes", json!("89"))),
        ),
        (
            "missing_source_checksum",
            mutate(base, |value| remove_field(value, "source_checksum")),
        ),
        (
            "block_rows_zero",
            mutate(base, |value| set_field(value, "block_rows", json!(0))),
        ),
        (
            "layers_empty",
            mutate(base, |value| set_field(value, "layers", json!([]))),
        ),
        (
            "layers_wrong_type",
            mutate(base, |value| set_field(value, "layers", json!({}))),
        ),
        (
            "layer_index_gap",
            mutate(base, |value| {
                set_field(&mut value["layers"][1], "index", json!(3));
            }),
        ),
        (
            "layer_rows_zero",
            mutate(base, |value| {
                set_field(&mut value["layers"][0], "rows", json!(0));
            }),
        ),
        (
            "layer_cols_zero",
            mutate(base, |value| {
                set_field(&mut value["layers"][0], "cols", json!(0));
            }),
        ),
        (
            "has_bias_missing",
            mutate(base, |value| {
                remove_field(&mut value["layers"][0], "has_bias_f32");
            }),
        ),
        (
            "has_bias_wrong_type",
            mutate(base, |value| {
                set_field(&mut value["layers"][0], "has_bias_f32", json!(1));
            }),
        ),
        (
            "offset_order_invalid",
            mutate(base, |value| {
                let layer0 = &mut value["layers"][0];
                let scales = layer0["scales_offset"].as_u64().expect("数字");
                set_field(layer0, "layer_offset", json!(scales));
            }),
        ),
        (
            "row_blocks_missing",
            mutate(base, |value| {
                remove_field(&mut value["layers"][0], "row_blocks");
            }),
        ),
        (
            "row_blocks_empty",
            mutate(base, |value| {
                set_field(&mut value["layers"][0], "row_blocks", json!([]));
            }),
        ),
        (
            "row_blocks_wrong_type",
            mutate(base, |value| {
                set_field(&mut value["layers"][0], "row_blocks", json!("no"));
            }),
        ),
        (
            "row_block_missing_field",
            mutate(base, |value| {
                remove_field(
                    &mut value["layers"][0]["row_blocks"][0],
                    "row_end",
                );
            }),
        ),
        (
            "row_block_range_empty",
            mutate(base, |value| {
                let block = &mut value["layers"][0]["row_blocks"][0];
                set_field(block, "row_start", json!(2));
            }),
        ),
        (
            "row_block_trits_len_zero",
            mutate(base, |value| {
                set_field(
                    &mut value["layers"][0]["row_blocks"][0],
                    "trits_len",
                    json!(0),
                );
            }),
        ),
        (
            "row_blocks_gap",
            mutate(base, |value| {
                let block = value["layers"][0]["row_blocks"][0].clone();
                let mut second = block.clone();
                set_field(&mut second, "row_start", json!(2));
                set_field(&mut second, "row_end", json!(3));
                set_field(
                    &mut value["layers"][0],
                    "row_blocks",
                    json!([block, second]),
                );
            }),
        ),
        (
            "row_blocks_coverage_short",
            mutate(base, |value| {
                set_field(
                    &mut value["layers"][0]["row_blocks"][0],
                    "row_end",
                    json!(1),
                );
            }),
        ),
        (
            "row_block_trits_offset_mismatch",
            mutate(base, |value| {
                let block = &mut value["layers"][0]["row_blocks"][0];
                let offset = block["trits_offset"].as_u64().expect("数字");
                set_field(block, "trits_offset", json!(offset + 1));
            }),
        ),
        (
            "row_block_trits_len_mismatch",
            mutate(base, |value| {
                let block = &mut value["layers"][0]["row_blocks"][0];
                let len = block["trits_len"].as_u64().expect("数字");
                set_field(block, "trits_len", json!(len + 1));
            }),
        ),
        (
            "row_block_cols_mul_overflow",
            mutate(base, |value| {
                set_field(
                    &mut value["layers"][1],
                    "cols",
                    json!(usize::MAX as u64),
                );
            }),
        ),
        (
            "geometry_layer_overlap",
            mutate(base, |value| {
                let layer0_end = value["layers"][0]["end_offset"].as_u64().expect("数字");
                set_field(
                    &mut value["layers"][1],
                    "layer_offset",
                    json!(layer0_end - 1),
                );
            }),
        ),
        (
            "geometry_scales_shift",
            mutate(base, |value| {
                let layer0 = &mut value["layers"][0];
                let scales = layer0["scales_offset"].as_u64().expect("数字");
                set_field(layer0, "scales_offset", json!(scales + 1));
            }),
        ),
    ];
    // 确保所有变异都仍能渲染成非负整数 JSON 数字；负例只走字段检查。
    for (name, value) in &mut cases {
        let rendered = render_json_value(value);
        assert!(rendered.starts_with(".obj"), "用例 {name} 必须是对象");
    }
    cases
}

/// 生成 WSP2 索引 JSON 模型的 Lean 段。
pub fn render() -> String {
    let base = base_index();
    let base_json = base.to_json();
    let cases = parse_cases(&base_json);
    let mut out = String::from(
        "\nsection Wsp2IndexJsonVectors\n\n\
         open TritFormal.WSP\n\
         open TritFormal.WSP.Wsp2Geom\n\
         open TritFormal.WSP.Wsp2Scan\n\
         open TritFormal.WSP.Wsp2IndexJson\n\n\
         structure JsonParseCase where\n\
           name : String\n\
           input : JsonVal\n\
           expected : Option ScanIndex\n\n\
         def JsonParseCase.agree (c : JsonParseCase) : Bool :=\n\
           decide (indexFromJson c.input = c.expected)\n\n\
         structure JsonRenderCase where\n\
           name : String\n\
           index : ScanIndex\n\
           expected : String\n\
           deriving DecidableEq\n\n\
         def JsonRenderCase.agree (c : JsonRenderCase) : Bool :=\n\
           decide (renderVal (toJson c.index) = c.expected)\n\n\
         /-- Rust 真跑 `BlockIndex::from_json` 得到的解析用例表。 -/\n\
         def jsonParseCases : List JsonParseCase := [\n",
    );
    for (i, (name, value)) in cases.iter().enumerate() {
        let expected = match BlockIndex::from_json(value) {
            Ok(index) => format!("some {}", render_index(&index)),
            Err(_) => "none".to_string(),
        };
        if i > 0 {
            out.push_str(",\n");
        }
        out.push_str(&format!(
            "  {{ name := \"{}\",\n    input := {},\n    expected := {} }}",
            name,
            render_json_value(value),
            expected
        ));
    }
    out.push_str("\n]\n\n/-- Rust `BlockIndex::to_json()` 的紧凑 JSON 字符串。 -/\n\
         def jsonRenderCases : List JsonRenderCase := [\n");
    let expected_string = base.to_json().to_string();
    out.push_str(&format!(
        "  {{ name := \"base_index\",\n    index := {},\n    expected := \"{}\" }}",
        render_index(&base),
        escape_lean_string(&expected_string)
    ));
    out.push_str(
        "\n]\n\n\
         set_option maxRecDepth 200000 in\n\
         theorem index_json_parse_agree : jsonParseCases.all JsonParseCase.agree = true := by decide\n\n\
         set_option maxRecDepth 200000 in\n\
         theorem index_json_render_agree : jsonRenderCases.all JsonRenderCase.agree = true := by decide\n\n\
         end Wsp2IndexJsonVectors\n",
    );
    out
}