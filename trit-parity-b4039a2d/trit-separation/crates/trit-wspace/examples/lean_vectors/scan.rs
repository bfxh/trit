//! 生成 `WspVectors.lean` 的 `Wsp2ScanVectors` 段：用真实 `to_wsp2` 写出合法 WSP2
//! 字节，再构造截断/错位/坏版本/坏 flags/尾部垃圾等字节流，调用 `BlockIndex::scan`
//! 得到期望结果，与 Lean `Wsp2Scan.scan` 逐字段对拍。

use trit_wspace::wsp2::{BlockIndex, LayerIndex, RowBlock, to_wsp2};
use trit_wspace::{Layer, Net};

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

fn mutate(mut bytes: Vec<u8>, f: impl FnOnce(&mut Vec<u8>)) -> Vec<u8> {
    let body_len = bytes.len() - 8;
    bytes.truncate(body_len);
    f(&mut bytes);
    resign(&mut bytes);
    bytes
}

fn v1_one_layer() -> Vec<u8> {
    let mut body = Vec::new();
    body.extend_from_slice(b"WSP2");
    body.push(1);
    body.extend_from_slice(&1u16.to_le_bytes());
    body.extend_from_slice(&2u32.to_le_bytes());
    body.extend_from_slice(&2u32.to_le_bytes());
    body.extend_from_slice(&1.0f32.to_le_bytes());
    body.extend_from_slice(&1.0f32.to_le_bytes());
    body.push(0x55); // 四个 0 trit，2-bit 码 1
    body.push(0x05); // 两个 0 bias，2-bit 码 1
    resign(&mut body);
    body
}

fn cases() -> Vec<(&'static str, Vec<u8>)> {
    let small = to_wsp2(
        &Net::new(vec![layer(2, 2, false), layer(1, 2, false)]).expect("两层夹具"),
    )
    .expect("编码两层夹具");
    let with_bias_f = to_wsp2(&Net::new(vec![layer(2, 2, true)]).expect("单层夹具"))
        .expect("编码带 bias_f32 夹具");
    let multi_block = to_wsp2(&Net::new(vec![layer(65, 1, false)]).expect("65 行夹具"))
        .expect("编码 65 行夹具");

    let mut bad_checksum = small.clone();
    *bad_checksum.last_mut().expect("非空") ^= 1;

    let bad_magic = mutate(small.clone(), |body| body[0] ^= 0xff);
    let bad_version = mutate(small.clone(), |body| body[4] = 3);
    let zero_layers = mutate(small.clone(), |body| {
        body[5] = 0;
        body[6] = 0;
    });
    let too_many_layers = mutate(small.clone(), |body| {
        body[5] = 1;
        body[6] = 16;
    });
    let empty_rows = mutate(small.clone(), |body| {
        body[7..11].copy_from_slice(&0u32.to_le_bytes());
    });
    let empty_cols = mutate(small.clone(), |body| {
        body[11..15].copy_from_slice(&0u32.to_le_bytes());
    });
    let unknown_flags_2 = mutate(small.clone(), |body| body[15] = 2);
    let unknown_flags_255 = mutate(small.clone(), |body| body[15] = 255);
    let allocation_guard = mutate(small.clone(), |body| {
        body[7..11].copy_from_slice(&1000u32.to_le_bytes());
    });
    let truncated_trits = mutate(small.clone(), |body| {
        body.remove(24);
    });
    let extra_tail = mutate(small.clone(), |body| body.push(0));
    let bias_flag_without_bytes = mutate(small.clone(), |body| body[15] = 1);
    let version_one_with_flags = mutate(small.clone(), |body| body[4] = 1);
    let truncated_scales = mutate(small.clone(), |body| body.truncate(20));

    vec![
        ("valid_two_layers", small),
        ("valid_bias_f32", with_bias_f),
        ("valid_multi_blocks", multi_block),
        ("valid_version_one", v1_one_layer()),
        ("too_short", vec![0u8; 14]),
        ("bad_checksum", bad_checksum),
        ("bad_magic", bad_magic),
        ("bad_version", bad_version),
        ("zero_layers", zero_layers),
        ("too_many_layers", too_many_layers),
        ("empty_rows", empty_rows),
        ("empty_cols", empty_cols),
        ("unknown_flags_2", unknown_flags_2),
        ("unknown_flags_255", unknown_flags_255),
        ("allocation_guard_rows", allocation_guard),
        ("truncated_trits", truncated_trits),
        ("extra_tail", extra_tail),
        ("bias_flag_without_bytes", bias_flag_without_bytes),
        ("version_one_with_flags", version_one_with_flags),
        ("truncated_scales", truncated_scales),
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
        "{{ sourceBytes := {}, sourceChecksum := {}, blockRows := {}, layers := [{}] }}",
        index.source_bytes, index.source_checksum, index.block_rows, layers
    )
}

fn render_bytes(bytes: &[u8]) -> String {
    let items = bytes
        .iter()
        .map(u8::to_string)
        .collect::<Vec<_>>()
        .join(", ");
    format!("[{}]", items)
}

/// 生成 WSP2 扫描模型的 Lean 段。
pub fn render() -> String {
    let cases = cases();
    let mut out = String::from(
        "\nsection Wsp2ScanVectors\n\n\
         open TritFormal.WSP\n\
         open TritFormal.WSP.Wsp2Scan\n\n\
         structure ScanCase where\n  name : String\n  bytes : List Nat\n  expected : Option ScanIndex\n  deriving DecidableEq\n\n\
         def ScanCase.agree (c : ScanCase) : Bool :=\n  \
         decide (scan c.bytes = c.expected)\n\n\
         /-- Rust 真跑 `BlockIndex::scan` 得到的扫描用例表。 -/\n\
         def scanCases : List ScanCase := [\n",
    );
    for (i, (name, bytes)) in cases.iter().enumerate() {
        let expected = match BlockIndex::scan(bytes) {
            Ok(index) => format!("some {}", render_index(&index)),
            Err(_) => "none".to_string(),
        };
        if i > 0 {
            out.push_str(",\n");
        }
        out.push_str(&format!(
            "  {{ name := \"{}\",\n    bytes := {},\n    expected := {} }}",
            name,
            render_bytes(bytes),
            expected
        ));
    }
    out.push_str(
        "\n]\n\n\
         set_option maxRecDepth 100000 in\n\
         /-- WSP2 扫描结果与 Rust 逐例一致：合法字节得到索引，截断/坏头/越界拒绝。 -/\n\
         theorem scan_agree : scanCases.all ScanCase.agree = true := by decide\n\n\
         end Wsp2ScanVectors\n",
    );
    out
}
