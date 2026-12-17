//! 生成 `WspVectors.lean` 的 `Wsp2IndexIOVectors` 段：用真实 `to_wsp2` 与
//! `BlockIndex::scan` 构造索引，调用 `BlockIndex::read_layer_io` / `BlockIndex::read_rows_io`
//! 得到期望结果，与 Lean `Wsp2IndexIO.readLayerIO` / `readRowsIO` 逐字段对拍。

use std::io::Cursor;
use trit_wspace::wsp2::{BlockIndex, LayerIndex, RowBlock, to_wsp2};
use trit_wspace::{Layer, Net, Trit};

fn layer(rows: usize, cols: usize, with_bias_f32: bool) -> Layer {
    let trits: Vec<i8> = (0..rows * cols).map(|i| [-1, 0, 1][i % 3]).collect();
    let bias: Vec<i8> = (0..rows).map(|i| [1, 0, -1][i % 3]).collect();
    let scales: Vec<f32> = (0..rows).map(|i| 0.25 * (i as f32 + 1.0)).collect();
    let layer = Layer::with_scales(rows, cols, &trits, &bias, scales).expect("夹具层必须合法");
    if with_bias_f32 {
        layer
            .with_bias_f32((0..rows).map(|i| 0.5 + i as f32).collect())
            .expect("bias_f32 夹具必须合法")
    } else {
        layer
    }
}

fn fnv(bytes: &[u8]) -> u64 {
    let mut hash = 0xcbf2_9ce4_8422_2325_u64;
    for &byte in bytes {
        hash ^= u64::from(byte);
        hash = hash.wrapping_mul(0x0000_0100_0000_01b3);
    }
    hash
}

fn resign(body: &mut Vec<u8>) {
    let checksum = fnv(body);
    body.extend_from_slice(&checksum.to_le_bytes());
}

fn mutate(bytes: &[u8], f: impl FnOnce(&mut Vec<u8>)) -> Vec<u8> {
    let mut body = bytes[..bytes.len() - 8].to_vec();
    f(&mut body);
    resign(&mut body);
    body
}

enum Op {
    Layer(usize),
    Rows(usize, usize, usize),
}

struct Case {
    name: &'static str,
    bytes: Vec<u8>,
    index: BlockIndex,
    op: Op,
}

fn scanned(name: &'static str, bytes: Vec<u8>, op: Op) -> Case {
    let index = BlockIndex::scan(&bytes).expect("夹具字节必须可扫描");
    Case {
        name,
        bytes,
        index,
        op,
    }
}

fn run(case: &Case) -> Result<Layer, trit_wspace::Error> {
    let mut reader = Cursor::new(case.bytes.clone());
    match case.op {
        Op::Layer(layer) => case.index.read_layer_io(&mut reader, layer),
        Op::Rows(layer, row_start, rows) => {
            case.index.read_rows_io(&mut reader, layer, row_start, rows)
        }
    }
}

fn render_layer_index(layer: &LayerIndex) -> String {
    let bias_f = match layer.bias_f32_offset {
        Some(offset) => format!("some {offset}"),
        None => "none".to_string(),
    };
    let blocks = layer
        .row_blocks
        .iter()
        .map(|block: &RowBlock| {
            format!(
                "{{ rowStart := {}, rowEnd := {}, tritsOffset := {}, tritsLen := {} }}",
                block.row_start, block.row_end, block.trits_offset, block.trits_len
            )
        })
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

fn render_bytes(bytes: &[u8]) -> String {
    let items = bytes.iter().map(u8::to_string).collect::<Vec<_>>().join(", ");
    format!("[{}]", items)
}

fn trit_name(trit: Trit) -> &'static str {
    match trit.to_i8() {
        -1 => ".False",
        0 => ".Unknown",
        _ => ".True",
    }
}

fn render_bits(values: &[f32]) -> String {
    values
        .iter()
        .map(|value| value.to_bits().to_string())
        .collect::<Vec<_>>()
        .join(", ")
}

fn render_layer(layer: &Layer) -> String {
    let trits = layer
        .trits()
        .iter()
        .map(|&trit| trit_name(trit))
        .collect::<Vec<_>>()
        .join(", ");
    let bias = layer
        .bias()
        .iter()
        .map(|&trit| trit_name(trit))
        .collect::<Vec<_>>()
        .join(", ");
    let scales = (0..layer.rows())
        .map(|row| {
            layer
                .scale(row)
                .expect("行号在界")
                .to_bits()
                .to_string()
        })
        .collect::<Vec<_>>()
        .join(", ");
    let bias_f32 = layer.bias_f32();
    let has_bias_f = !bias_f32.is_empty();
    format!(
        "{{ rows := {}, cols := {}, hasBiasF := {}, trits := [{}], bias := [{}], \
         scales := [{}], biasF := [{}] }}",
        layer.rows(),
        layer.cols(),
        has_bias_f,
        trits,
        bias,
        scales,
        render_bits(bias_f32),
    )
}

fn render_op(op: &Op) -> String {
    match *op {
        Op::Layer(layer) => format!(".readLayer {}", layer),
        Op::Rows(layer, row_start, rows) => {
            format!(".readRows {} {} {}", layer, row_start, rows)
        }
    }
}

fn cases() -> Vec<Case> {
    let small_bytes = to_wsp2(
        &Net::new(vec![layer(5, 4, false), layer(3, 5, true)]).expect("两层夹具"),
    )
    .expect("编码两层夹具");
    let small_idx = BlockIndex::scan(&small_bytes).expect("扫描两层夹具");
    let multi_bytes =
        to_wsp2(&Net::new(vec![layer(66, 3, false)]).expect("66 行夹具")).expect("编码 66 行夹具");

    let mut bad_tail = small_bytes.clone();
    *bad_tail.last_mut().expect("非空") ^= 1;
    let bad_len = small_bytes[..small_bytes.len() - 1].to_vec();

    let bad_trit_bytes = mutate(&small_bytes, |body| {
        body[small_idx.layers[0].trits_offset] = 0xFF;
    });
    let bad_scale_bytes = mutate(&small_bytes, |body| {
        let off = small_idx.layers[0].scales_offset;
        body[off..off + 4].copy_from_slice(&f32::NAN.to_bits().to_le_bytes());
    });
    let bad_biasf_bytes = mutate(&small_bytes, |body| {
        let off = small_idx.layers[1]
            .bias_f32_offset
            .expect("第二层带 bias_f32");
        body[off..off + 4].copy_from_slice(&f32::INFINITY.to_bits().to_le_bytes());
    });
    let bad_scale_idx = BlockIndex::scan(&bad_scale_bytes).expect("扫描不校验 scale 数值");
    let bad_biasf_idx = BlockIndex::scan(&bad_biasf_bytes).expect("扫描不校验 bias_f32 数值");
    let bad_trit_idx = BlockIndex::scan(&bad_trit_bytes).expect("扫描不解包 trit");

    vec![
        scanned("small_layer0", small_bytes.clone(), Op::Layer(0)),
        scanned("small_layer1_bias_f32", small_bytes.clone(), Op::Layer(1)),
        scanned("small_layer_out_of_range", small_bytes.clone(), Op::Layer(2)),
        scanned("small_rows_full", small_bytes.clone(), Op::Rows(0, 0, 5)),
        scanned(
            "small_rows_prefix",
            small_bytes.clone(),
            Op::Rows(1, 1, 2),
        ),
        scanned(
            "small_rows_zero",
            small_bytes.clone(),
            Op::Rows(0, 2, 0),
        ),
        scanned(
            "small_rows_past_end",
            small_bytes.clone(),
            Op::Rows(0, 4, 2),
        ),
        scanned(
            "small_rows_bad_layer",
            small_bytes.clone(),
            Op::Rows(2, 0, 1),
        ),
        Case {
            name: "small_read_layer_bad_len",
            bytes: bad_len,
            index: small_idx.clone(),
            op: Op::Layer(0),
        },
        Case {
            name: "small_read_layer_bad_tail",
            bytes: bad_tail.clone(),
            index: small_idx.clone(),
            op: Op::Layer(0),
        },
        Case {
            name: "small_read_rows_bad_tail",
            bytes: bad_tail,
            index: small_idx.clone(),
            op: Op::Rows(0, 0, 2),
        },
        Case {
            name: "small_read_layer_bad_trit",
            bytes: bad_trit_bytes.clone(),
            index: bad_trit_idx.clone(),
            op: Op::Layer(0),
        },
        Case {
            name: "small_read_rows_bad_trit",
            bytes: bad_trit_bytes,
            index: bad_trit_idx,
            op: Op::Rows(0, 0, 1),
        },
        Case {
            name: "small_read_layer_bad_scale",
            bytes: bad_scale_bytes,
            index: bad_scale_idx,
            op: Op::Layer(0),
        },
        Case {
            name: "small_read_layer_bad_bias_f32",
            bytes: bad_biasf_bytes,
            index: bad_biasf_idx,
            op: Op::Layer(1),
        },
        scanned("multi_layer_read_layer", multi_bytes.clone(), Op::Layer(0)),
        scanned("multi_layer_rows_full", multi_bytes.clone(), Op::Rows(0, 0, 66)),
        scanned(
            "multi_layer_rows_within_block",
            multi_bytes.clone(),
            Op::Rows(0, 3, 4),
        ),
        scanned(
            "multi_layer_rows_span_blocks",
            multi_bytes.clone(),
            Op::Rows(0, 61, 6),
        ),
        scanned(
            "multi_layer_rows_second_block",
            multi_bytes,
            Op::Rows(0, 64, 1),
        ),
        Case {
            name: "inconsistent_offset_some_flag_false_layer",
            bytes: small_bytes.clone(),
            index: {
                let mut index = small_idx.clone();
                index.layers[1].has_bias_f32 = false;
                index
            },
            op: Op::Layer(1),
        },
        Case {
            name: "inconsistent_offset_some_flag_false_rows",
            bytes: small_bytes.clone(),
            index: {
                let mut index = small_idx.clone();
                index.layers[1].has_bias_f32 = false;
                index
            },
            op: Op::Rows(1, 1, 2),
        },
        Case {
            name: "inconsistent_flag_true_offset_none_layer",
            bytes: small_bytes.clone(),
            index: {
                let mut index = small_idx.clone();
                index.layers[0].has_bias_f32 = true;
                index
            },
            op: Op::Layer(0),
        },
        Case {
            name: "inconsistent_flag_true_offset_none_rows",
            bytes: small_bytes.clone(),
            index: {
                let mut index = small_idx.clone();
                index.layers[0].has_bias_f32 = true;
                index
            },
            op: Op::Rows(0, 1, 2),
        },
    ]
}

/// 生成 WSP2 索引读取模型的 Lean 段。
pub fn render() -> String {
    let cases = cases();
    let mut out = String::from(
        "\nsection Wsp2IndexIOVectors\n\n\
         open TritFormal.WSP.Wsp2Scan\n\
         open TritFormal.WSP.Wsp2IndexRead\n\
         open TritFormal.WSP.Wsp2IndexIO\n\n\
         inductive IOO where\n\
           | readLayer (layer : Nat)\n\
           | readRows (layer rowStart rows : Nat)\n\
           deriving DecidableEq\n\n\
         def IOO.run (idx : ScanIndex) (bytes : List Nat) : IOO → Option ReadLayer\n\
           | .readLayer layer => TritFormal.WSP.Wsp2IndexIO.readLayerIO idx bytes layer\n\
           | .readRows layer rowStart rows => TritFormal.WSP.Wsp2IndexIO.readRowsIO idx bytes layer rowStart rows\n\n\
         structure IOCase where\n\
           name : String\n\
           index : ScanIndex\n\
           bytes : List Nat\n\
           op : IOO\n\
           expected : Option ReadLayer\n\
           deriving DecidableEq\n\n\
         def IOCase.agree (c : IOCase) : Bool :=\n\
           decide (c.op.run c.index c.bytes = c.expected)\n\n\
         /-- Rust 真跑 `BlockIndex::read_layer_io` / `read_rows_io` 得到的读取用例表。 -/\n\
         def ioCases : List IOCase := [\n",
    );
    for (i, case) in cases.iter().enumerate() {
        let expected = match run(case) {
            Ok(layer) => format!("some {}", render_layer(&layer)),
            Err(_) => "none".to_string(),
        };
        if i > 0 {
            out.push_str(",\n");
        }
        out.push_str(&format!(
            "  {{ name := \"{}\",\n    index := {},\n    bytes := {},\n    op := {},\n    expected := {} }}",
            case.name,
            render_index(&case.index),
            render_bytes(&case.bytes),
            render_op(&case.op),
            expected
        ));
    }
    out.push_str(
        "\n]\n\n\
         set_option maxRecDepth 200000 in\n\
         /-- WSP2 索引读取与 Rust 逐例一致：整层/跨块/前缀读取逐字段相同，坏源/坏块/非法数值拒绝。 -/\n\
         theorem index_io_agree : ioCases.all IOCase.agree = true := by decide\n\n\
         end Wsp2IndexIOVectors\n",
    );
    out
}