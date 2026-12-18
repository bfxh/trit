//! 生成 `WspVectors.lean` 的 `Wsp2WireVectors` 段：用真实 `to_wsp2` / `from_wsp2`
//! 构造编码与解码用例，与 Lean `WSPWire.toWsp2` / `WSPWire.decFile` 逐字节、逐字段对拍。
//! 覆盖 v2 / v1 解码、bias_f32、2-bit 打包补齐、坏 magic/版本/校验和、层数边界、分配护栏、
//! flags 未知位、非法 scale/bias/trit、截断、尾部多余字节与跨层形状不匹配。

use trit_wspace::wsp2::{BlockIndex, from_wsp2, to_wsp2};
use trit_wspace::{Layer, Net, Trit};

fn layer(
    rows: usize,
    cols: usize,
    scales: &[f32],
    trits: &[i8],
    bias: &[i8],
    bias_f32: Option<&[f32]>,
) -> Layer {
    let layer = Layer::with_scales(rows, cols, trits, bias, scales.to_vec()).expect("夹具层必须合法");
    match bias_f32 {
        Some(values) => layer
            .with_bias_f32(values.to_vec())
            .expect("bias_f32 夹具必须合法"),
        None => layer,
    }
}

fn pattern_trits(count: usize) -> Vec<i8> {
    (0..count).map(|i| [-1, 0, 1][i % 3]).collect()
}

fn pattern_bias(count: usize) -> Vec<i8> {
    (0..count).map(|i| [1, 0, -1][i % 3]).collect()
}

fn positive_scales(count: usize) -> Vec<f32> {
    (0..count).map(|i| 0.25 * (i as f32 + 1.0)).collect()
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

fn pack_trits(values: &[Trit]) -> Vec<u8> {
    let mut out = vec![0u8; values.len().div_ceil(4)];
    for (index, trit) in values.iter().enumerate() {
        let code = match trit.to_i8() {
            -1 => 0u8,
            0 => 1,
            1 => 2,
            _ => 3,
        };
        out[index / 4] |= code << ((index % 4) * 2);
    }
    out
}

/// 构造任意层序列（允许跨层形状不匹配）的 v1/v2 字节，用于负向夹具。
fn raw_bytes(layers: &[Layer], version: u8) -> Vec<u8> {
    let mut out = b"WSP2".to_vec();
    out.push(version);
    let count = u16::try_from(layers.len()).expect("夹具层数");
    out.extend_from_slice(&count.to_le_bytes());
    for layer in layers {
        let rows = u32::try_from(layer.rows()).expect("夹具行数");
        let cols = u32::try_from(layer.cols()).expect("夹具列数");
        out.extend_from_slice(&rows.to_le_bytes());
        out.extend_from_slice(&cols.to_le_bytes());
        let has_bias_f = !layer.bias_f32().is_empty();
        if version == 2 {
            out.push(u8::from(has_bias_f));
        }
        for scale in layer.scales() {
            out.extend_from_slice(&scale.to_le_bytes());
        }
        if version == 2 && has_bias_f {
            for value in layer.bias_f32() {
                out.extend_from_slice(&value.to_le_bytes());
            }
        }
        out.extend_from_slice(&pack_trits(layer.trits()));
        out.extend_from_slice(&pack_trits(layer.bias()));
    }
    resign(&mut out);
    out
}

fn set_u32(body: &mut [u8], offset: usize, value: u32) {
    body[offset..offset + 4].copy_from_slice(&value.to_le_bytes());
}

fn write_bits(body: &mut [u8], offset: usize, bits: u32) {
    body[offset..offset + 4].copy_from_slice(&bits.to_le_bytes());
}

fn trit_name(trit: Trit) -> &'static str {
    match trit.to_i8() {
        -1 => ".False",
        0 => ".Unknown",
        _ => ".True",
    }
}

fn render_trits(values: &[Trit]) -> String {
    values
        .iter()
        .map(|&trit| trit_name(trit))
        .collect::<Vec<_>>()
        .join(", ")
}

fn bits_bytes(values: &[f32]) -> Vec<u8> {
    values
        .iter()
        .flat_map(|value| value.to_bits().to_le_bytes())
        .collect()
}

fn render_bytes(bytes: &[u8]) -> String {
    let items = bytes
        .iter()
        .map(u8::to_string)
        .collect::<Vec<_>>()
        .join(", ");
    format!("[{}]", items)
}

fn render_layer(layer: &Layer) -> String {
    format!(
        "{{ rows := {}, cols := {}, scales := {}, biasF := {}, trits := [{}], bias := [{}], resid := {} }}",
        layer.rows(),
        layer.cols(),
        render_bytes(&bits_bytes(layer.scales())),
        render_bytes(&bits_bytes(layer.bias_f32())),
        render_trits(layer.trits()),
        render_trits(layer.bias()), layer.is_residual(),
    )
}

fn render_net(net: &Net) -> String {
    let layers = net
        .layers()
        .iter()
        .map(render_layer)
        .collect::<Vec<_>>()
        .join(", ");
    format!("{{ layers := [{}] }}", layers)
}

struct EncCase {
    name: &'static str,
    net: Net,
}

struct DecCase {
    name: &'static str,
    bytes: Vec<u8>,
}

fn fixture_single_no_bias() -> Net {
    let trits = [-1, -1, -1, -1];
    let bias = [-1, 1];
    Net::new(vec![layer(2, 2, &[1.0, 1.0], &trits, &bias, None)]).expect("XOR 夹具")
}

fn fixture_two_layer_bias() -> Net {
    let l0 = layer(
        3,
        2,
        &[0.25, 0.5, 1.0],
        &pattern_trits(6),
        &pattern_bias(3),
        Some(&[0.5, 1.5, 2.5]),
    );
    let l1 = layer(
        2,
        3,
        &[1.0, 2.0],
        &pattern_trits(6),
        &pattern_bias(2),
        None,
    );
    Net::new(vec![l0, l1]).expect("两层夹具")
}

fn fixture_padding_rows5() -> Net {
    Net::new(vec![layer(
        5,
        3,
        &positive_scales(5),
        &pattern_trits(15),
        &pattern_bias(5),
        None,
    )])
    .expect("补齐夹具")
}

fn fixture_bias_rows5() -> Net {
    let bias_f = [0.5, 1.0, 1.5, 2.0, 2.5];
    Net::new(vec![layer(
        5,
        2,
        &positive_scales(5),
        &pattern_trits(10),
        &pattern_bias(5),
        Some(&bias_f),
    )])
    .expect("bias_f32 补齐夹具")
}

fn encode_cases() -> Vec<EncCase> {
    vec![
        EncCase {
            name: "single_no_bias",
            net: fixture_single_no_bias(),
        },
        EncCase {
            name: "two_layer_with_bias_f32",
            net: fixture_two_layer_bias(),
        },
        EncCase {
            name: "padding_rows5",
            net: fixture_padding_rows5(),
        },
        EncCase {
            name: "bias_f32_rows5",
            net: fixture_bias_rows5(),
        },
    ]
}

fn decode_cases() -> Vec<DecCase> {
    let two_net = fixture_two_layer_bias();
    let two_bytes = to_wsp2(&two_net).expect("编码两层夹具");
    let one_net = fixture_single_no_bias();
    let one_bytes = to_wsp2(&one_net).expect("编码单层夹具");
    let pad_bytes = to_wsp2(&fixture_padding_rows5()).expect("编码补齐夹具");
    let bias_rows_bytes = to_wsp2(&fixture_bias_rows5()).expect("编码 bias 夹具");
    let index = BlockIndex::scan(&two_bytes).expect("扫描两层夹具");
    let info = &index.layers[0];
    let flags_offset = info.scales_offset - 1;
    let scale_offset = info.scales_offset;
    let trits_offset = info.trits_offset;
    let bias_offset = info.bias_offset;
    let bias_f_offset = info.bias_f32_offset.expect("两层夹具首层带 bias_f32");

    let v1_layer = layer(2, 2, &[1.0, 1.0], &[-1, -1, -1, -1], &[-1, 1], None);
    let v1_bytes = raw_bytes(&[v1_layer], 1);

    let ill_l0 = layer(2, 2, &[1.0, 1.0], &[-1, -1, -1, -1], &[-1, 1], None);
    let ill_l1 = layer(1, 3, &[1.0], &[-1, 0, 1], &[0], None);
    let ill_shaped = raw_bytes(&[ill_l0, ill_l1], 2);

    let bad_checksum = {
        let mut bytes = two_bytes.clone();
        *bytes.last_mut().expect("非空") ^= 1;
        bytes
    };
    let truncated_payload = {
        let mut body = two_bytes[..two_bytes.len() - 8].to_vec();
        body.pop();
        resign(&mut body);
        body
    };
    let trailing_byte = {
        let mut body = two_bytes[..two_bytes.len() - 8].to_vec();
        body.push(0);
        resign(&mut body);
        body
    };

    vec![
        DecCase {
            name: "valid_two_layer_bias_f32",
            bytes: two_bytes.clone(),
        },
        DecCase {
            name: "valid_single_no_bias",
            bytes: one_bytes.clone(),
        },
        DecCase {
            name: "valid_padding_rows5",
            bytes: pad_bytes,
        },
        DecCase {
            name: "valid_bias_f32_rows5",
            bytes: bias_rows_bytes,
        },
        DecCase {
            name: "valid_v1",
            bytes: v1_bytes,
        },
        DecCase {
            name: "too_short_14",
            bytes: two_bytes[..14].to_vec(),
        },
        DecCase {
            name: "bad_magic",
            bytes: mutate(&two_bytes, |body| body[0] ^= 1),
        },
        DecCase {
            name: "bad_version_3",
            bytes: mutate(&two_bytes, |body| body[4] = 3),
        },
        DecCase {
            name: "bad_version_0",
            bytes: mutate(&two_bytes, |body| body[4] = 0),
        },
        DecCase {
            name: "bad_checksum",
            bytes: bad_checksum,
        },
        DecCase {
            name: "zero_layers",
            bytes: mutate(&two_bytes, |body| {
                body[5] = 0;
                body[6] = 0;
            }),
        },
        DecCase {
            name: "layers_4097",
            bytes: mutate(&two_bytes, |body| {
                body[5] = 1;
                body[6] = 16;
            }),
        },
        DecCase {
            name: "rows_zero",
            bytes: mutate(&two_bytes, |body| set_u32(body, 7, 0)),
        },
        DecCase {
            name: "cols_zero",
            bytes: mutate(&two_bytes, |body| set_u32(body, 11, 0)),
        },
        DecCase {
            name: "allocation_guard_rows_max",
            bytes: mutate(&two_bytes, |body| set_u32(body, 7, u32::MAX)),
        },
        DecCase {
            name: "unknown_flags_2",
            bytes: mutate(&two_bytes, |body| body[flags_offset] = 2),
        },
        DecCase {
            name: "unknown_flags_3",
            bytes: mutate(&two_bytes, |body| body[flags_offset] = 3),
        },
        DecCase {
            name: "flag_bias_without_bias_f32",
            bytes: mutate(&one_bytes, |body| body[15] = 1),
        },
        DecCase {
            name: "scale_zero",
            bytes: mutate(&two_bytes, |body| write_bits(body, scale_offset, 0)),
        },
        DecCase {
            name: "scale_neg_zero",
            bytes: mutate(&two_bytes, |body| {
                write_bits(body, scale_offset, (-0.0f32).to_bits())
            }),
        },
        DecCase {
            name: "scale_nan",
            bytes: mutate(&two_bytes, |body| {
                write_bits(body, scale_offset, f32::NAN.to_bits())
            }),
        },
        DecCase {
            name: "scale_negative",
            bytes: mutate(&two_bytes, |body| {
                write_bits(body, scale_offset, (-1.0f32).to_bits())
            }),
        },
        DecCase {
            name: "scale_inf",
            bytes: mutate(&two_bytes, |body| {
                write_bits(body, scale_offset, f32::INFINITY.to_bits())
            }),
        },
        DecCase {
            name: "bias_f32_nan",
            bytes: mutate(&two_bytes, |body| {
                write_bits(body, bias_f_offset, f32::NAN.to_bits())
            }),
        },
        DecCase {
            name: "bias_f32_inf",
            bytes: mutate(&two_bytes, |body| {
                write_bits(body, bias_f_offset, f32::INFINITY.to_bits())
            }),
        },
        DecCase {
            name: "bad_trit_code3",
            bytes: mutate(&two_bytes, |body| body[trits_offset] = 0xFF),
        },
        DecCase {
            name: "bad_bias_code3",
            bytes: mutate(&two_bytes, |body| body[bias_offset] = 0xFF),
        },
        DecCase {
            name: "truncated_payload",
            bytes: truncated_payload,
        },
        DecCase {
            name: "trailing_payload_byte",
            bytes: trailing_byte,
        },
        DecCase {
            name: "shape_mismatch",
            bytes: ill_shaped,
        },
    ]
}

/// 生成 WSP2 编解码模型的 Lean 段。
pub fn render() -> String {
    let enc_cases = encode_cases();
    let dec_cases = decode_cases();
    let mut out = String::from(
        "\nsection Wsp2WireVectors\n\n\
         structure WireEncCase where\n\
           name : String\n\
           file : TritFormal.WSP.WFile\n\
           expected : List Nat\n\
           deriving DecidableEq\n\n\
         def WireEncCase.agree (c : WireEncCase) : Bool :=\n\
           decide (TritFormal.WSP.toWsp2 c.file = some c.expected)\n\n\
         structure WireDecCase where\n\
           name : String\n\
           bytes : List Nat\n\
           expected : Option TritFormal.WSP.WFile\n\
           deriving DecidableEq\n\n\
         def WireDecCase.agree (c : WireDecCase) : Bool :=\n\
           decide (TritFormal.WSP.decFile c.bytes = c.expected)\n\n\
         /-- Rust 真跑 `to_wsp2` 的编码用例表（期望字节逐字节来自实现）。 -/\n\
         def wireEncCases : List WireEncCase := [\n",
    );
    for (i, case) in enc_cases.iter().enumerate() {
        let bytes = to_wsp2(&case.net).expect("夹具编码必须成功");
        if i > 0 {
            out.push_str(",\n");
        }
        out.push_str(&format!(
            "  {{ name := \"{}\",\n    file := {},\n    expected := {} }}",
            case.name,
            render_net(&case.net),
            render_bytes(&bytes)
        ));
    }
    out.push_str(
        "\n]\n\n\
         /-- Rust 真跑 `from_wsp2` 的解码用例表（成功给出完整 WFile，失败为 none）。 -/\n\
         def wireDecCases : List WireDecCase := [\n",
    );
    for (i, case) in dec_cases.iter().enumerate() {
        let expected = match from_wsp2(&case.bytes) {
            Ok(net) => format!("some {}", render_net(&net)),
            Err(_) => "none".to_string(),
        };
        if i > 0 {
            out.push_str(",\n");
        }
        out.push_str(&format!(
            "  {{ name := \"{}\",\n    bytes := {},\n    expected := {} }}",
            case.name,
            render_bytes(&case.bytes),
            expected
        ));
    }
    out.push_str(
        "\n]\n\n\
         set_option maxRecDepth 200000 in\n\
         /-- WSP2 编码与 Rust 逐字节一致：v2、bias_f32、2-bit 补齐全覆盖。 -/\n\
         theorem wire_encode_agree : wireEncCases.all WireEncCase.agree = true := by decide\n\n\
         set_option maxRecDepth 200000 in\n\
         /-- WSP2 解码与 Rust 逐例一致：v2/v1、坏头/坏校验、护栏、非法位模式与形状拒绝。 -/\n\
         theorem wire_decode_agree : wireDecCases.all WireDecCase.agree = true := by decide\n\n\
         end Wsp2WireVectors\n",
    );
    out
}