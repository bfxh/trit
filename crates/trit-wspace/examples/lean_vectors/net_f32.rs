//! 生成 `WspVectors.lean` 的 `NetF32Vectors` 段：用真实 `Layer::with_scales` /
//! `with_bias_f32` / `Net::readout` / `Net::permute_rows` / `Net::state_hash`
//! 构造用例，与 Lean `WSPNetF32` 逐位对拍。

use trit_wspace::{Layer, Net, Trit};

fn trit_name(trit: Trit) -> &'static str {
    match trit.to_i8() {
        -1 => "Ternary.False",
        0 => "Ternary.Unknown",
        _ => "Ternary.True",
    }
}

fn trit_list(values: &[i8]) -> String {
    values
        .iter()
        .map(|&v| match v {
            -1 => "Ternary.False",
            0 => "Ternary.Unknown",
            _ => "Ternary.True",
        })
        .collect::<Vec<_>>()
        .join(", ")
}

fn bits_list(values: &[f32]) -> String {
    values
        .iter()
        .map(|v| v.to_bits().to_string())
        .collect::<Vec<_>>()
        .join(", ")
}

fn layer_expr(layer: &Layer) -> String {
    let trits = layer.trits().iter().map(|&t| trit_name(t)).collect::<Vec<_>>().join(", ");
    let bias = layer.bias().iter().map(|&t| trit_name(t)).collect::<Vec<_>>().join(", ");
    let scales = (0..layer.rows())
        .map(|r| layer.scale(r).expect("行号在界").to_bits().to_string())
        .collect::<Vec<_>>()
        .join(", ");
    let bias_f = bits_list(layer.bias_f32());
    format!(
        "{{ rows := {}, cols := {}, trits := [{}], bias := [{}], scales := [{}], biasF := [{}], resid := {} }}",
        layer.rows(),
        layer.cols(),
        trits,
        bias,
        scales,
        bias_f,
        layer.is_residual()
    )
}

fn net_expr(net: &Net) -> String {
    let layers = net
        .layers()
        .iter()
        .map(layer_expr)
        .collect::<Vec<_>>()
        .join(", ");
    format!("[{}]", layers)
}

fn layer(
    rows: usize,
    cols: usize,
    trits: &[i8],
    bias: &[i8],
    scales: &[f32],
    bias_f32: Option<&[f32]>,
    resid: bool,
) -> Layer {
    let mut layer =
        Layer::with_scales(rows, cols, trits, bias, scales.to_vec()).expect("夹具层必须合法");
    if let Some(values) = bias_f32 {
        layer = layer.with_bias_f32(values.to_vec()).expect("夹具 bias_f32 必须合法");
    }
    if resid {
        layer = layer.residual();
    }
    layer
}

fn net(layers: Vec<Layer>) -> Net {
    Net::new(layers).expect("夹具网络必须良构")
}

// ---------------- 构造门 ----------------

struct NfScalesCase {
    name: &'static str,
    rows: usize,
    cols: usize,
    trits: Vec<i8>,
    bias: Vec<i8>,
    scales: Vec<f32>,
    accepted: bool,
}

fn scales_case(
    name: &'static str,
    rows: usize,
    cols: usize,
    trits: &[i8],
    bias: &[i8],
    scales: &[f32],
) -> NfScalesCase {
    let accepted = Layer::with_scales(rows, cols, trits, bias, scales.to_vec()).is_ok();
    NfScalesCase { name, rows, cols, trits: trits.to_vec(), bias: bias.to_vec(), scales: scales.to_vec(), accepted }
}

fn scales_cases() -> Vec<NfScalesCase> {
    let t4 = [-1, 0, 1, 1];
    let b2 = [0, 1];
    let s2 = [1.0_f32, 0.5];
    vec![
        scales_case("valid_basic", 2, 2, &t4, &b2, &s2),
        scales_case("rows_zero", 0, 2, &[], &[], &[]),
        scales_case("cols_zero", 2, 0, &[], &b2, &s2),
        scales_case("trits_short", 2, 2, &[1, 0, 1], &b2, &s2),
        scales_case("trits_long", 2, 2, &[1, 0, 1, 1, 0], &b2, &s2),
        scales_case("bias_short", 2, 2, &t4, &[0], &s2),
        scales_case("bias_long", 2, 2, &t4, &[0, 1, -1], &s2),
        scales_case("scales_short", 2, 2, &t4, &b2, &[1.0]),
        scales_case("scales_long", 2, 2, &t4, &b2, &[1.0, 1.0, 2.0]),
        scales_case("scale_zero", 1, 1, &[1], &[0], &[0.0]),
        scales_case("scale_neg_zero", 1, 1, &[1], &[0], &[-0.0]),
        scales_case("scale_negative", 1, 1, &[1], &[0], &[-1.0]),
        scales_case("scale_inf", 1, 1, &[1], &[0], &[f32::INFINITY]),
        scales_case("scale_neg_inf", 1, 1, &[1], &[0], &[f32::NEG_INFINITY]),
        scales_case("scale_qnan", 1, 1, &[1], &[0], &[f32::from_bits(0x7FC0_0000)]),
        scales_case("scale_snan", 1, 1, &[1], &[0], &[f32::from_bits(0x7F80_0001)]),
        scales_case("scale_neg_nan", 1, 1, &[1], &[0], &[f32::from_bits(0xFFC0_0000)]),
        scales_case("scale_min_subnormal", 1, 1, &[1], &[0], &[f32::from_bits(1)]),
        scales_case("scale_max_finite", 1, 1, &[1], &[0], &[f32::MAX]),
        scales_case("scale_one", 1, 1, &[1], &[0], &[1.0]),
        scales_case("scale_neg_tiny", 1, 1, &[1], &[0], &[f32::from_bits(0x8000_0001)]),
    ]
}

struct NfBiasCase {
    name: &'static str,
    rows: usize,
    cols: usize,
    trits: Vec<i8>,
    bias: Vec<i8>,
    scales: Vec<f32>,
    initial: Vec<f32>,
    values: Vec<f32>,
    expected: Option<Vec<f32>>,
}

fn bias_case(
    name: &'static str,
    initial: &[f32],
    values: &[f32],
) -> NfBiasCase {
    let base = Layer::with_scales(2, 2, &[-1, 0, 1, 1], &[0, 1], vec![1.0, 0.5])
        .expect("夹具层必须合法");
    let base = if initial.is_empty() {
        base
    } else {
        base.with_bias_f32(initial.to_vec()).expect("初始 bias_f32 必须合法")
    };
    let expected = base
        .with_bias_f32(values.to_vec())
        .ok()
        .map(|l| l.bias_f32().to_vec());
    NfBiasCase {
        name,
        rows: 2,
        cols: 2,
        trits: vec![-1, 0, 1, 1],
        bias: vec![0, 1],
        scales: vec![1.0, 0.5],
        initial: initial.to_vec(),
        values: values.to_vec(),
        expected,
    }
}

fn bias_cases() -> Vec<NfBiasCase> {
    vec![
        bias_case("set_valid", &[], &[0.25, -0.5]),
        bias_case("set_zero_and_neg_zero", &[], &[0.0, -0.0]),
        bias_case("set_subnormal_and_max", &[], &[f32::from_bits(1), f32::MAX]),
        bias_case("clear_already_empty", &[], &[]),
        bias_case("clear_existing", &[0.25, -0.5], &[]),
        bias_case("replace_existing", &[0.25, -0.5], &[1.5, 2.5]),
        bias_case("len_short", &[], &[0.25]),
        bias_case("len_long", &[], &[0.25, -0.5, 1.0]),
        bias_case("nan", &[], &[0.25, f32::NAN]),
        bias_case("inf", &[], &[f32::INFINITY, -0.5]),
        bias_case("neg_inf", &[0.25, -0.5], &[-0.5, f32::NEG_INFINITY]),
        bias_case("neg_nan", &[], &[f32::from_bits(0xFFC0_0000), 0.0]),
    ]
}

// ---------------- readout / sign ----------------

struct NfReadoutCase {
    name: &'static str,
    net: Net,
    input: Vec<f32>,
    expected: Option<Vec<f32>>,
}

fn readout_case(name: &'static str, net: Net, input: &[f32]) -> NfReadoutCase {
    let expected = net.readout(input).ok();
    NfReadoutCase { name, net, input: input.to_vec(), expected }
}

fn readout_cases() -> Vec<NfReadoutCase> {
    let mut cases = Vec::new();

    let single = net(vec![layer(2, 2, &[1, -1, 0, 1], &[1, -1], &[0.5, 0.25], None, false)]);
    cases.push(readout_case("single_layer_raw", single, &[0.1, 0.2]));

    let sequential = net(vec![layer(1, 3, &[1, 1, 1], &[0], &[1.0], None, false)]);
    cases.push(readout_case(
        "single_layer_sequential_rounding",
        sequential,
        &[f32::from_bits(0x4B80_0000), 1.0, 1.0],
    ));

    let scale_round = net(vec![layer(1, 1, &[1], &[1], &[0.1], None, false)]);
    cases.push(readout_case("single_layer_scale_roundtrip", scale_round, &[3.3]));

    let subnormal_scale = net(vec![layer(1, 1, &[1], &[0], &[f32::from_bits(1)], None, false)]);
    cases.push(readout_case(
        "single_layer_subnormal_scale",
        subnormal_scale,
        &[f32::from_bits(0x3F00_0000), 1.5, 3.0],
    ));

    let overflow_scale = net(vec![layer(1, 1, &[1], &[1], &[f32::MAX], None, false)]);
    cases.push(readout_case("single_layer_overflow_inf", overflow_scale, &[2.0]));

    let multiline = net(vec![layer(
        2,
        3,
        &[1, -1, 0, 0, 1, -1],
        &[1, 0],
        &[0.5, 2.0],
        Some(&[0.25, -0.5]),
        false,
    )]);
    cases.push(readout_case("two_layer_with_bias_f32", multiline.clone(), &[0.5, -1.5, 2.0]));
    cases.push(readout_case("two_layer_input_short", multiline.clone(), &[0.5, -1.5]));
    cases.push(readout_case("two_layer_input_long", multiline, &[0.5, -1.5, 2.0, 0.0]));

    let hidden = net(vec![
        layer(2, 2, &[1, -1, 1, 1], &[1, 0], &[0.5, 1.5], None, false),
        layer(3, 2, &[1, 0, -1, 1, 0, 1], &[0, 1, -1], &[1.0, 0.25, 2.0], None, false),
        layer(2, 3, &[1, -1, 1, 0, 1, -1], &[1, 0], &[0.5, 0.125], None, false),
    ]);
    cases.push(readout_case(
        "three_layer_sign_activate_raw_trit",
        hidden.clone(),
        &[0.1, -1.3],
    ));
    cases.push(readout_case(
        "three_layer_negative_hidden",
        hidden,
        &[-4.0, -0.2],
    ));

    // 边界 f32 输入经两层网络：首层 raw → sign_f32 → 末层 raw_trit。
    let sign_net = net(vec![
        layer(1, 1, &[1], &[0], &[1.0], None, false),
        layer(1, 1, &[1], &[0], &[1.0], None, false),
    ]);
    for (name, bits) in [
        ("bound_neg_zero", 0x8000_0000_u32),
        ("bound_pos_zero", 0x0000_0000_u32),
        ("bound_qnan", 0x7FC0_0000_u32),
        ("bound_snan", 0x7F80_0001_u32),
        ("bound_neg_nan", 0xFFC0_0000_u32),
        ("bound_pos_inf", 0x7F80_0000_u32),
        ("bound_neg_inf", 0xFF80_0000_u32),
        ("bound_min_subnormal", 0x0000_0001_u32),
        ("bound_neg_min_subnormal", 0x8000_0001_u32),
        ("bound_max_finite", 0x7F7F_FFFF_u32),
        ("bound_neg_max_finite", 0xFF7F_FFFF_u32),
        ("bound_one", 0x3F80_0000_u32),
        ("bound_neg_one", 0xBF80_0000_u32),
    ] {
        cases.push(readout_case(name, sign_net.clone(), &[f32::from_bits(bits)]));
    }

    // 首层读数落在舍入边界：subnormal scale × 0.5 归零（Zero）。
    let underflow_first = net(vec![
        layer(1, 1, &[1], &[0], &[f32::from_bits(1)], None, false),
        layer(1, 1, &[1], &[0], &[1.0], None, false),
    ]);
    cases.push(readout_case("first_layer_underflow_to_zero", underflow_first.clone(), &[0.5]));
    cases.push(readout_case("first_layer_tie_even_to_pos", underflow_first, &[1.5]));

    let overflow_first = net(vec![
        layer(1, 1, &[1], &[1], &[f32::MAX], None, false),
        layer(1, 1, &[1], &[0], &[1.0], None, false),
    ]);
    cases.push(readout_case("first_layer_overflow_to_pos", overflow_first, &[2.0]));

    let nan_first = net(vec![
        layer(1, 1, &[1], &[0], &[1.0], None, false),
        layer(1, 1, &[1], &[0], &[1.0], None, false),
    ]);
    cases.push(readout_case("first_layer_nan_is_zero", nan_first, &[f32::NAN]));

    // 残差位不参与 readout（Rust readout 不调用 residual::skip），模型按同一条实现。
    let residual_net = net(vec![
        layer(1, 1, &[1], &[0], &[1.0], None, true),
        layer(1, 1, &[1], &[0], &[1.0], None, true),
    ]);
    cases.push(readout_case("residual_flags_ignored_by_readout", residual_net, &[-2.0]));

    cases
}

struct NfSignCase {
    bits: u32,
    expected: Trit,
}

fn sign_cases() -> Vec<NfSignCase> {
    let net = net(vec![
        layer(1, 1, &[1], &[0], &[1.0], None, false),
        layer(1, 1, &[1], &[0], &[1.0], None, false),
    ]);
    let bit_patterns = [
        0x8000_0000_u32, // -0.0
        0x0000_0000,     // +0.0
        0x7FC0_0000,     // quiet NaN
        0x7F80_0001,     // signaling NaN
        0xFFC0_0000,     // negative quiet NaN
        0xFF80_0001,     // negative signaling NaN
        0x7F80_0000,     // +inf
        0xFF80_0000,     // -inf
        0x0000_0001,     // min positive subnormal
        0x8000_0001,     // min negative subnormal
        0x007F_FFFF,     // max subnormal
        0x807F_FFFF,     // -max subnormal
        0x0080_0000,     // min normal
        0x8080_0000,     // -min normal
        0x7F7F_FFFF,     // max finite
        0xFF7F_FFFF,     // -max finite
        0x3F80_0000,     // 1.0
        0xBF80_0000,     // -1.0
    ];
    bit_patterns
        .into_iter()
        .map(|bits| {
            let out = net
                .readout(&[f32::from_bits(bits)])
                .expect("单输入网络必须成功")[0]
                .to_bits();
            let expected = match out {
                0x0000_0000 => Trit::Zero,
                0x3F80_0000 => Trit::Pos,
                0xBF80_0000 => Trit::Neg,
                other => panic!("sign 代理网络输出异常位模式 {other:#010x}"),
            };
            NfSignCase { bits, expected }
        })
        .collect()
}

// ---------------- permute / state_hash ----------------

struct NfPermuteCase {
    name: &'static str,
    net: Net,
    layer: usize,
    perm: Vec<usize>,
    expected: Option<Net>,
}

fn permute_case(name: &'static str, net: Net, layer_index: usize, perm: &[usize]) -> NfPermuteCase {
    let expected = net.permute_rows(layer_index, perm).ok();
    NfPermuteCase { name, net, layer: layer_index, perm: perm.to_vec(), expected }
}

#[rustfmt::skip]
fn permute_cases() -> Vec<NfPermuteCase> {
    let base = net(vec![layer(3, 3, &[1, -1, 0, 0, 1, 1, -1, 0, 1], &[1, 0, -1], &[0.5, 1.25, 2.0], Some(&[0.25, -0.5, 1.0]), false), layer(2, 3, &[1, 0, -1, -1, 1, 0], &[0, 1], &[0.75, 1.0], None, false)]);
    let res_target = net(vec![layer(3, 3, &[1, -1, 0, 0, 1, 1, -1, 0, 1], &[1, 0, -1], &[0.5, 1.25, 2.0], None, true), layer(2, 3, &[1, 0, -1, -1, 1, 0], &[0, 1], &[0.75, 1.0], None, false)]);
    let res_next = net(vec![layer(3, 3, &[1, -1, 0, 0, 1, 1, -1, 0, 1], &[1, 0, -1], &[1.0, 1.0, 1.0], None, false), layer(3, 3, &[1, 0, 0, 0, 1, 0, 0, 0, 1], &[0, 0, 0], &[1.0, 1.0, 1.0], None, true), layer(1, 3, &[1, -1, 1], &[0], &[1.0], None, false)]);
    let three = net(vec![layer(2, 2, &[1, 0, -1, 1], &[0, 1], &[0.5, 1.0], None, false), layer(2, 2, &[1, -1, 0, 1], &[1, 0], &[1.5, 0.25], Some(&[2.0, -2.0]), false), layer(1, 2, &[1, 1], &[0], &[1.0], None, false)]);
    vec![
        permute_case("two_layer_perm_3", base.clone(), 0, &[2, 0, 1]),
        permute_case("two_layer_identity_perm", base.clone(), 0, &[0, 1, 2]),
        permute_case("three_layer_perm_last_hidden", three.clone(), 1, &[1, 0]),
        permute_case("residual_target_rejected", res_target, 0, &[2, 0, 1]),
        permute_case("residual_next_rejected", res_next.clone(), 0, &[2, 0, 1]),
        permute_case("residual_hidden_rejected", res_next, 1, &[2, 0, 1]),
        permute_case("output_layer_rejected", base.clone(), 1, &[1, 0]),
        permute_case("single_layer_output_rejected", net(vec![layer(1, 1, &[1], &[0], &[1.0], None, false)]), 0, &[0]),
        permute_case("layer_out_of_bounds", base.clone(), 2, &[0]),
        permute_case("perm_too_short", base.clone(), 0, &[2, 0]),
        permute_case("perm_too_long", base.clone(), 0, &[2, 0, 1, 0]),
        permute_case("perm_duplicate", base.clone(), 0, &[2, 2, 1]),
        permute_case("perm_out_of_range", base, 0, &[2, 0, 3]),
    ]
}

struct NfHashCase {
    name: &'static str,
    net: Net,
    expected: u64,
}

fn hash_case(name: &'static str, net: Net) -> NfHashCase {
    let expected = net.state_hash();
    NfHashCase { name, net, expected }
}

fn hash_cases() -> Vec<NfHashCase> {
    let base = net(vec![
        layer(2, 2, &[1, -1, 0, 1], &[1, 0], &[0.5, 1.0], None, false),
        layer(1, 2, &[1, -1], &[0], &[2.0], None, false),
    ]);
    let scaled = net(vec![
        layer(2, 2, &[1, -1, 0, 1], &[1, 0], &[3.0, 0.125], None, false),
        layer(1, 2, &[1, -1], &[0], &[0.25], None, false),
    ]);
    let bias_f = net(vec![
        layer(2, 2, &[1, -1, 0, 1], &[1, 0], &[0.5, 1.0], Some(&[0.25, -0.5]), false),
        layer(1, 2, &[1, -1], &[0], &[2.0], Some(&[3.0]), false),
    ]);
    let changed_bias = net(vec![
        layer(2, 2, &[1, -1, 0, 1], &[1, -1], &[0.5, 1.0], None, false),
        layer(1, 2, &[1, -1], &[0], &[2.0], None, false),
    ]);
    let changed_trit = net(vec![
        layer(2, 2, &[1, 1, 0, 1], &[1, 0], &[0.5, 1.0], None, false),
        layer(1, 2, &[1, -1], &[0], &[2.0], None, false),
    ]);
    let residual = net(vec![
        layer(2, 2, &[1, -1, 0, 1], &[1, 0], &[0.5, 1.0], None, true),
        layer(1, 2, &[1, -1], &[0], &[2.0], None, false),
    ]);
    let one_layer = net(vec![layer(1, 2, &[1, -1], &[0], &[1.0], None, false)]);
    vec![
        hash_case("hash_two_layer", base.clone()),
        hash_case("hash_scale_and_bias_f32_ignored", scaled),
        hash_case("hash_bias_f32_ignored", bias_f),
        hash_case("hash_changed_bias", changed_bias),
        hash_case("hash_changed_trit", changed_trit),
        hash_case("hash_residual_flag_changes", residual),
        hash_case("hash_one_layer", one_layer),
    ]
}

pub fn render() -> String {
    let mut out = String::from(
        "\nsection NetF32Vectors\n\n\
         open TritFormal.WSP\nopen TritFormal.WSP.NetF32\n\n\
         structure NfScalesCase where\n\
           name : String\n\
           rows : Nat\n\
           cols : Nat\n\
           trits : List Trit\n\
           bias : List Trit\n\
           scales : List UInt32\n\
           accepted : Bool\n\
           deriving DecidableEq\n\n\
         def NfScalesCase.agree (c : NfScalesCase) : Bool :=\n\
           (withScalesF c.rows c.cols c.trits c.bias c.scales).isSome == c.accepted\n\n\
         /-- Rust `Layer::with_scales` 的构造门用例。 -/\n\
         def nfScalesCases : List NfScalesCase := [\n",
    );
    for (i, c) in scales_cases().iter().enumerate() {
        if i > 0 { out.push_str(",\n"); }
        out.push_str(&format!(
            "  {{ name := \"{}\", rows := {}, cols := {}, trits := [{}], bias := [{}], scales := [{}], accepted := {} }}",
            c.name, c.rows, c.cols, trit_list(&c.trits), trit_list(&c.bias),
            c.scales.iter().map(|v| v.to_bits().to_string()).collect::<Vec<_>>().join(", "),
            c.accepted
        ));
    }
    out.push_str(
        "\n]\n\n\
         theorem nf_scales_agree : nfScalesCases.all NfScalesCase.agree = true := by decide\n\n\
         structure NfBiasCase where\n\
           name : String\n\
           rows : Nat\n\
           cols : Nat\n\
           trits : List Trit\n\
           bias : List Trit\n\
           scales : List UInt32\n\
           initial : List UInt32\n\
           values : List UInt32\n\
           expected : Option (List UInt32)\n\
           deriving DecidableEq\n\n\
         def NfBiasCase.startLayer (c : NfBiasCase) : LayerF :=\n\
           { rows := c.rows, cols := c.cols, trits := c.trits, bias := c.bias\n\
           , scales := c.scales, biasF := c.initial, resid := false }\n\n\
         def NfBiasCase.agree (c : NfBiasCase) : Bool :=\n\
           ((withBiasF32F c.startLayer c.values).map (fun l => l.biasF)) == c.expected\n\n\
         /-- Rust `Layer::with_bias_f32` 的写入 / 清空 / 拒绝用例。 -/\n\
         def nfBiasCases : List NfBiasCase := [\n",
    );
    for (i, c) in bias_cases().iter().enumerate() {
        if i > 0 { out.push_str(",\n"); }
        let expected = match &c.expected {
            Some(v) => format!("some [{}]", bits_list(v)),
            None => "none".to_string(),
        };
        out.push_str(&format!(
            "  {{ name := \"{}\", rows := {}, cols := {}, trits := [{}], bias := [{}], scales := [{}], initial := [{}], values := [{}], expected := {} }}",
            c.name, c.rows, c.cols, trit_list(&c.trits), trit_list(&c.bias),
            c.scales.iter().map(|v| v.to_bits().to_string()).collect::<Vec<_>>().join(", "),
            bits_list(&c.initial), bits_list(&c.values), expected
        ));
    }
    out.push_str(
        "\n]\n\n\
         theorem nf_bias_f32_agree : nfBiasCases.all NfBiasCase.agree = true := by decide\n\n\
         structure NfSignCase where\n\
           bits : UInt32\n\
           expected : Trit\n\
           deriving DecidableEq\n\n\
         def NfSignCase.agree (c : NfSignCase) : Bool := signF32 c.bits == c.expected\n\n\
         /-- `sign_f32` 对 -0.0 / NaN / ±∞ / subnormal / 有限非零的位模式判定。 -/\n\
         def nfSignCases : List NfSignCase := [\n",
    );
    for (i, c) in sign_cases().iter().enumerate() {
        if i > 0 { out.push_str(",\n"); }
        let expected = match c.expected.to_i8() {
            -1 => "Ternary.False",
            0 => "Ternary.Unknown",
            _ => "Ternary.True",
        };
        out.push_str(&format!(
            "  {{ bits := {}, expected := {} }}",
            c.bits, expected
        ));
    }
    out.push_str(
        "\n]\n\n\
         theorem nf_sign_f32_agree : nfSignCases.all NfSignCase.agree = true := by decide\n\n\
         structure NfReadoutCase where\n\
           name : String\n\
           layers : List LayerF\n\
           input : List UInt32\n\
           expected : Option (List UInt32)\n\
           deriving DecidableEq\n\n\
         def NfReadoutCase.agree (c : NfReadoutCase) : Bool :=\n\
           readoutF c.layers c.input == c.expected\n\n\
         /-- Rust `Net::readout` 的 f32 乘加 / 符号判决 / `raw_trit` 逐位用例。 -/\n\
         def nfReadoutCases : List NfReadoutCase := [\n",
    );
    for (i, c) in readout_cases().iter().enumerate() {
        if i > 0 { out.push_str(",\n"); }
        let expected = match &c.expected {
            Some(v) => format!("some [{}]", bits_list(v)),
            None => "none".to_string(),
        };
        let bits = c.input.iter().map(|v| v.to_bits().to_string()).collect::<Vec<_>>().join(", ");
        out.push_str(&format!(
            "  {{ name := \"{}\",\n    layers := {},\n    input := [{}],\n    expected := {} }}",
            c.name, net_expr(&c.net), bits, expected
        ));
    }
    out.push_str(
        "\n]\n\n\
         set_option maxRecDepth 200000 in\n\
         theorem nf_readout_agree : nfReadoutCases.all NfReadoutCase.agree = true := by decide\n\n\
         structure NfPermuteCase where\n\
           name : String\n\
           layers : List LayerF\n\
           layer : Nat\n\
           perm : List Nat\n\
           expected : Option (List LayerF)\n\
           deriving DecidableEq\n\n\
         def NfPermuteCase.agree (c : NfPermuteCase) : Bool :=\n\
           permuteRowsF c.layers c.layer c.perm == c.expected\n\n\
         /-- Rust `Net::permute_rows` 的成功置换与拒绝路径用例。 -/\n\
         def nfPermuteCases : List NfPermuteCase := [\n",
    );
    for (i, c) in permute_cases().iter().enumerate() {
        if i > 0 { out.push_str(",\n"); }
        let expected = match &c.expected {
            Some(n) => format!("some {}", net_expr(n)),
            None => "none".to_string(),
        };
        let perm = c.perm.iter().map(usize::to_string).collect::<Vec<_>>().join(", ");
        out.push_str(&format!(
            "  {{ name := \"{}\", layers := {}, layer := {}, perm := [{}], expected := {} }}",
            c.name, net_expr(&c.net), c.layer, perm, expected
        ));
    }
    out.push_str(
        "\n]\n\n\
         /-- Rust `Net::state_hash` 的 FNV-1a 64 数值用例：每个用例按 ≤12 字节分块，\n\
         每块单独 `decide`，再用 `fnvBytes_append` 拼回整条哈希（避开 kernel 对\n\
         45 字节以上 Nat 折叠的递归深度限制）。 -/\n",
    );
    let fnv = |mut hash: u64, bytes: &[u8]| -> u64 {
        for &b in bytes {
            hash ^= u64::from(b);
            hash = hash.wrapping_mul(0x0000_0100_0000_01b3);
        }
        hash
    };
    for (idx, case) in hash_cases().iter().enumerate() {
        let mut bytes: Vec<u8> = Vec::new();
        bytes.extend_from_slice(&(case.net.layers().len() as u64).to_le_bytes());
        for layer in case.net.layers() {
            bytes.extend_from_slice(&(layer.rows() as u64).to_le_bytes());
            bytes.extend_from_slice(&(layer.cols() as u64).to_le_bytes());
            bytes.push(u8::from(layer.is_residual()));
            for t in layer.trits() {
                bytes.push(t.to_i8() as u8);
            }
            for t in layer.bias() {
                bytes.push(t.to_i8() as u8);
            }
        }
        assert_eq!(fnv(0xcbf2_9ce4_8422_2325, &bytes), case.expected, "state_hash 字节流与 Rust 不一致: {}", case.name);
        let literals = bytes.iter().map(u8::to_string).collect::<Vec<_>>().join(", ");
        let chunks: Vec<Vec<u8>> = bytes.chunks(12).map(|c| c.to_vec()).collect();
        let chunk_exprs: Vec<String> = chunks
            .iter()
            .map(|c| format!("[{}]", c.iter().map(u8::to_string).collect::<Vec<_>>().join(", ")))
            .collect();
        let joined = chunk_exprs.join(" ++ ");
        let theorem_text = format!(
            "\ntheorem nf_hash_{idx} : stateHash {} = {} := by\n  have hb : stateBytes {} = [{}] := by decide\n  rw [stateHash, hb]\n  have hsplit : [{}] = {} := by decide\n  rw [hsplit]\n  simp only [fnvBytes_append]\n",
            net_expr(&case.net), case.expected, net_expr(&case.net), literals, literals, joined
        );
        out.push_str(&theorem_text);
        let mut h = 0xcbf2_9ce4_8422_2325_u64;
        let mut chunk_lemmas = Vec::new();
        for chunk in &chunks {
            let next = fnv(h, chunk);
            chunk_lemmas.push(format!(
                "fnvBytes {} [{}] = {}",
                h,
                chunk.iter().map(u8::to_string).collect::<Vec<_>>().join(", "),
                next
            ));
            h = next;
        }
        assert_eq!(h, case.expected, "分块哈希与整条不一致: {}", case.name);
        for (ci, lemma) in chunk_lemmas.iter().enumerate() {
            out.push_str(&format!("  have e{ci} : {lemma} := by decide\n"));
        }
        let rws = (0..chunk_lemmas.len()).map(|i| format!("e{i}")).collect::<Vec<_>>().join(", ");
        out.push_str(&format!("  rw [{rws}]\n"));
    }
    out.push_str("\nend NetF32Vectors\n");
    out
}