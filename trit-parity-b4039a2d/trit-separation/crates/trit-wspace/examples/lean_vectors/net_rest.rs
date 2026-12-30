//! 生成 `WspVectors.lean` 的 `NetRestVectors` 段：覆盖 `net/{access,shape,residual}.rs`
//! 与 `Net::forward` 残差跳连控制流，与 Lean `WSPNetRest` 逐例对拍。

use trit_wspace::{Error, Layer, Net, Trit};

fn trit_name(trit: Trit) -> &'static str {
    match trit.to_i8() {
        -1 => "Ternary.False",
        0 => "Ternary.Unknown",
        _ => "Ternary.True",
    }
}

fn trit_list(values: &[Trit]) -> String {
    values.iter().map(|&t| trit_name(t)).collect::<Vec<_>>().join(", ")
}

fn bits_list(values: &[f32]) -> String {
    values.iter().map(|v| v.to_bits().to_string()).collect::<Vec<_>>().join(", ")
}

fn layer_expr(layer: &Layer) -> String {
    let trits = layer.trits().iter().map(|&t| trit_name(t)).collect::<Vec<_>>().join(", ");
    let bias = layer.bias().iter().map(|&t| trit_name(t)).collect::<Vec<_>>().join(", ");
    let scales = (0..layer.rows())
        .map(|r| layer.scale(r).expect("行号在界").to_bits().to_string())
        .collect::<Vec<_>>()
        .join(", ");
    format!(
        "{{ rows := {}, cols := {}, trits := [{}], bias := [{}], scales := [{}], biasF := [{}], resid := {} }}",
        layer.rows(), layer.cols(), trits, bias, scales, bits_list(layer.bias_f32()), layer.is_residual()
    )
}

fn net_expr(net: &Net) -> String {
    let layers = net.layers().iter().map(layer_expr).collect::<Vec<_>>().join(", ");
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
    let mut l = Layer::with_scales(rows, cols, trits, bias, scales.to_vec()).expect("夹具层合法");
    if let Some(values) = bias_f32 {
        l = l.with_bias_f32(values.to_vec()).expect("夹具 bias_f32 合法");
    }
    if resid {
        l = l.residual();
    }
    l
}

struct NfAccessCase {
    name: &'static str,
    layer: Layer,
    bias_f: Vec<f32>,
    scales: Vec<f32>,
    resid: bool,
    restored: Vec<f32>,
    restored_layer: Layer,
    residualized: Layer,
}

fn access_case(name: &'static str, layer: Layer, restored: &[f32]) -> NfAccessCase {
    let restored_layer = layer.clone().with_bias_f32(restored.to_vec()).expect("恢复值合法");
    NfAccessCase {
        name,
        bias_f: layer.bias_f32().to_vec(),
        scales: (0..layer.rows()).map(|r| layer.scale(r).expect("行号在界")).collect(),
        resid: layer.is_residual(),
        restored: restored.to_vec(),
        restored_layer,
        residualized: layer.clone().residual(),
        layer,
    }
}

fn access_cases() -> Vec<NfAccessCase> {
    let base = layer(2, 2, &[1, -1, 0, 1], &[1, -1], &[0.5, 0.25], None, false);
    let with_bias = layer(2, 2, &[-1, 0, 1, 1], &[0, 1], &[1.0, 2.0], Some(&[0.25, -0.5]), false);
    let already_resid = layer(1, 2, &[1, 0], &[1], &[0.5], Some(&[3.0]), true);
    vec![
        access_case("access_no_bias", base, &[0.0, 0.0]),
        access_case("access_with_bias", with_bias, &[1.5, -2.25]),
        access_case("access_already_resid", already_resid, &[2.0]),
    ]
}

struct NfAreaCase {
    name: &'static str,
    rows: usize,
    cols: usize,
    expected: String,
}

fn area_outcome(rows: usize, cols: usize) -> String {
    match Layer::with_scales(rows, cols, &[], &[], Vec::new()) {
        Err(Error::EmptyLayer { .. }) => "AreaOutcome.empty".to_string(),
        Err(Error::Wire(_)) => "AreaOutcome.overflow".to_string(),
        Err(Error::Shape { what: "trits", expected, .. }) => {
            format!("AreaOutcome.ok {expected}")
        }
        other => panic!("checked_area 夹具得到未预期结果: {other:?}"),
    }
}

fn area_cases() -> Vec<NfAreaCase> {
    let cases = [
        ("area_rows_zero", 0usize, 2usize),
        ("area_cols_zero", 2, 0),
        ("area_both_zero", 0, 0),
        ("area_one", 1, 1),
        ("area_two_by_three", 2, 3),
        ("area_overflow_max_two", usize::MAX, 2),
        ("area_large_ok", 65_536, 65_536),
        ("area_max_by_one", usize::MAX, 1),
    ];
    cases
        .into_iter()
        .map(|(name, rows, cols)| NfAreaCase { name, rows, cols, expected: area_outcome(rows, cols) })
        .collect()
}

struct NfForwardCase {
    name: &'static str,
    net: Net,
    input: Vec<Trit>,
    expected: Option<Vec<Trit>>,
}

fn trit_slice(values: &[i8]) -> Vec<Trit> {
    values.iter().map(|&v| Trit::from_i8(v).expect("夹具输入 trit 合法")).collect()
}

fn forward_case(name: &'static str, layers: Vec<Layer>, input: &[i8]) -> NfForwardCase {
    let net = Net::new(layers).expect("夹具网络良构");
    let input = trit_slice(input);
    let expected = net.forward(&input).ok();
    NfForwardCase { name, net, input, expected }
}

fn forward_cases() -> Vec<NfForwardCase> {
    let plain = |resid| layer(2, 2, &[1, -1, 0, 1], &[1, -1], &[1.0, 0.5], None, resid);
    let wide = |resid| layer(1, 2, &[1, -1], &[1], &[1.0], None, resid);
    let next = || layer(2, 2, &[1, 1, -1, 0], &[0, 1], &[0.5, 1.0], None, false);
    vec![
        forward_case("fwd_single_plain", vec![plain(false)], &[1, -1]),
        forward_case("fwd_single_resid_same", vec![plain(true)], &[1, -1]),
        forward_case("fwd_single_resid_shape_none", vec![wide(true)], &[1, -1]),
        forward_case("fwd_single_plain_shape_ok", vec![wide(false)], &[1, -1]),
        forward_case("fwd_two_layer_resid_middle", vec![plain(true), next()], &[-1, 1]),
        forward_case("fwd_two_layer_plain", vec![plain(false), next()], &[-1, 1]),
        forward_case("fwd_input_len_bad", vec![plain(true)], &[1]),
    ]
}

pub fn render() -> String {
    let mut out = String::from(
        "\nsection NetRestVectors\n\n\
         open TritFormal.WSP\nopen TritFormal.WSP.NetF32\nopen TritFormal.WSP.NetRest\n\n\
         structure NfAccessCase where\n\
           name : String\n\
           layer : LayerF\n\
           biasF : List UInt32\n\
           scales : List UInt32\n\
           resid : Bool\n\
           restored : List UInt32\n\
           restoredLayer : LayerF\n\
           residualized : LayerF\n\
           deriving DecidableEq\n\n\
         def NfAccessCase.agree (c : NfAccessCase) : Bool :=\n\
           biasF32 c.layer == c.biasF && layerScales c.layer == c.scales &&\n\
           isResidualF c.layer == c.resid &&\n\
           restoreBiasF32 c.layer c.restored == c.restoredLayer &&\n\
           residualF c.layer == c.residualized\n\n\
         /-- Rust `Layer::bias_f32` / `scales` / `restore_bias_f32` / `residual` 用例。 -/\n\
         def nfAccessCases : List NfAccessCase := [\n",
    );
    for (i, c) in access_cases().iter().enumerate() {
        if i > 0 { out.push_str(",\n"); }
        out.push_str(&format!(
            "  {{ name := \"{}\", layer := {}, biasF := [{}], scales := [{}], resid := {}, restored := [{}], restoredLayer := {}, residualized := {} }}",
            c.name, layer_expr(&c.layer), bits_list(&c.bias_f), bits_list(&c.scales), c.resid,
            bits_list(&c.restored), layer_expr(&c.restored_layer), layer_expr(&c.residualized)
        ));
    }
    out.push_str(
        "\n]\n\n\
         theorem nf_access_agree : nfAccessCases.all NfAccessCase.agree = true := by decide\n\n\
         structure NfAreaCase where\n\
           name : String\n\
           rows : Nat\n\
           cols : Nat\n\
           expected : AreaOutcome\n\
           deriving DecidableEq\n\n\
         def NfAreaCase.agree (c : NfAreaCase) : Bool :=\n\
           checkedAreaF c.rows c.cols == c.expected\n\n\
         /-- Rust `net/shape.rs::checked_area` 的零维 / 合法 / 64 位溢出用例。 -/\n\
         def nfAreaCases : List NfAreaCase := [\n",
    );
    for (i, c) in area_cases().iter().enumerate() {
        if i > 0 { out.push_str(",\n"); }
        out.push_str(&format!(
            "  {{ name := \"{}\", rows := {}, cols := {}, expected := {} }}",
            c.name, c.rows, c.cols, c.expected
        ));
    }
    out.push_str(
        "\n]\n\n\
         theorem nf_area_agree : nfAreaCases.all NfAreaCase.agree = true := by decide\n\n\
         structure NfForwardCase where\n\
           name : String\n\
           layers : List LayerF\n\
           input : List Trit\n\
           expected : Option (List Trit)\n\
           deriving DecidableEq\n\n\
         def NfForwardCase.agree (c : NfForwardCase) : Bool :=\n\
           forwardF c.layers c.input == c.expected\n\n\
         /-- Rust `Net::forward` 的残差跳连同形 / 异形 / 长度错误 / 双层路径。 -/\n\
         def nfForwardCases : List NfForwardCase := [\n",
    );
    for (i, c) in forward_cases().iter().enumerate() {
        if i > 0 { out.push_str(",\n"); }
        let expected = match &c.expected {
            Some(v) => format!("some [{}]", trit_list(v)),
            None => "none".to_string(),
        };
        out.push_str(&format!(
            "  {{ name := \"{}\", layers := {}, input := [{}], expected := {} }}",
            c.name, net_expr(&c.net), trit_list(&c.input), expected
        ));
    }
    out.push_str(
        "\n]\n\n\
         theorem nf_forward_agree : nfForwardCases.all NfForwardCase.agree = true := by decide\n\nend NetRestVectors\n",
    );
    out
}
