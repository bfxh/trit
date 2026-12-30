//! 生成 `WspVectors.lean` 的 `RepairCoreVectors` 段：覆盖 `repair/options.rs`、
//! `repair/softplus.rs`、`repair/energy.rs` 的独立模块模型，与 Lean `WSPRepairCore` 对拍。

use trit_wspace::repair::softplus_reference;
use trit_wspace::{Layer, Net, Oracle, RepairOptions, Trit};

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

fn trit_rows(rows: &[Vec<Trit>]) -> String {
    rows.iter().map(|r| format!("[{}]", trit_list(r))).collect::<Vec<_>>().join(", ")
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

fn trit_slice(values: &[i8]) -> Vec<Trit> {
    values.iter().map(|&v| Trit::from_i8(v).expect("夹具 trit 合法")).collect()
}

fn layer(rows: usize, cols: usize, trits: &[i8], bias: &[i8], scales: &[f32]) -> Layer {
    Layer::with_scales(rows, cols, trits, bias, scales.to_vec()).expect("夹具层合法")
}

struct RcOptsCase {
    max_edits: usize,
    beam_width: usize,
    exhaustive_pairs: usize,
    exhaustive_states: u64,
    scope_none: bool,
    row_ops: bool,
    keep_none: bool,
}

fn opts_case() -> RcOptsCase {
    let d = RepairOptions::default();
    RcOptsCase {
        max_edits: d.max_edits,
        beam_width: d.beam_width,
        exhaustive_pairs: d.exhaustive_pairs,
        exhaustive_states: d.exhaustive_states,
        scope_none: d.scope.is_none(),
        row_ops: d.row_ops,
        keep_none: d.keep.is_none(),
    }
}

struct RcSoftplusCase {
    name: &'static str,
    input: u32,
    output: u32,
    passthrough: bool,
}

fn softplus_case(name: &'static str, bits: u32) -> RcSoftplusCase {
    let value = f32::from_bits(bits);
    RcSoftplusCase {
        name,
        input: bits,
        output: softplus_reference(value).to_bits(),
        passthrough: value > 20.0,
    }
}

fn softplus_cases() -> Vec<RcSoftplusCase> {
    let patterns = [
        ("sp_zero", 0x0000_0000_u32),
        ("sp_neg_zero", 0x8000_0000),
        ("sp_one", 0x3F80_0000),
        ("sp_neg_one", 0xBF80_0000),
        ("sp_four", 0x4080_0000),
        ("sp_neg_four", 0xC080_0000),
        ("sp_ten", 0x4120_0000),
        ("sp_neg_ten", 0xC120_0000),
        ("sp_neg_twenty", 0xC1A0_0000),
        ("sp_below_neg_twenty", 0xC1A0_0001),
        ("sp_twenty", 0x41A0_0000),
        ("sp_above_twenty", 0x41A0_0001),
        ("sp_twenty_five", 0x41C8_0000),
        ("sp_hundred", 0x42C8_0000),
        ("sp_pos_inf", 0x7F80_0000),
        ("sp_neg_inf", 0xFF80_0000),
        ("sp_qnan", 0x7FC0_0000),
        ("sp_snan", 0x7F80_0001),
        ("sp_neg_qnan", 0xFFC0_0000),
        ("sp_min_subnormal", 0x0000_0001),
        ("sp_neg_tiny", 0x8000_0001),
        ("sp_max_finite", 0x7F7F_FFFF),
        ("sp_neg_max_finite", 0xFF7F_FFFF),
    ];
    patterns.into_iter().map(|(name, bits)| softplus_case(name, bits)).collect()
}

struct RcEnergyCase {
    name: &'static str,
    net: Net,
    inputs: Vec<Vec<Trit>>,
    wants: Vec<Vec<Trit>>,
    keep_loss: Option<usize>,
    expected: Option<u32>,
}

/// 与 `repair/energy.rs::energy` 同式重算（softplus 走同一个确定性多项式）。
fn energy_replica(net: &Net, oracle: &Oracle, keep: Option<&Oracle>) -> (Option<usize>, Option<u32>) {
    let mut total = 0.0_f32;
    for (input, want) in oracle.inputs().iter().zip(oracle.outputs()) {
        let as_f32: Vec<f32> = input.iter().map(|&v| f32::from(v.to_i8())).collect();
        let raw = match net.readout(&as_f32) {
            Ok(raw) => raw,
            Err(_) => return (None, None),
        };
        for (&value, &target) in raw.iter().zip(want) {
            let out = match target {
                Trit::Pos => softplus_reference(-value),
                Trit::Neg => softplus_reference(value),
                Trit::Zero => softplus_reference(value.abs()),
            };
            total += out;
        }
    }
    let mut keep_loss = None;
    if let Some(keep) = keep {
        match keep.loss(net) {
            Ok(loss) => {
                keep_loss = Some(loss);
                total += 10.0 * loss as f32;
            }
            Err(_) => return (None, None),
        }
    }
    (keep_loss, Some(total.to_bits()))
}

fn energy_case(name: &'static str, net: Net, oracle: &Oracle, keep: Option<&Oracle>) -> RcEnergyCase {
    let (keep_loss, expected) = energy_replica(&net, oracle, keep);
    RcEnergyCase {
        name,
        inputs: oracle.inputs().to_vec(),
        wants: oracle.outputs().to_vec(),
        net,
        keep_loss,
        expected,
    }
}

fn energy_cases() -> Vec<RcEnergyCase> {
    let simple = Net::new(vec![layer(2, 2, &[1, -1, 0, 1], &[1, -1], &[0.5, 0.25])]).expect("网络合法");
    let oracle = Oracle::new(
        vec![trit_slice(&[1, -1]), trit_slice(&[-1, 0])],
        vec![trit_slice(&[1, 0]), trit_slice(&[0, -1])],
    )
    .expect("oracle 合法");
    let keep_exact = Oracle::new(
        vec![trit_slice(&[1, -1]), trit_slice(&[-1, 0])],
        net_outputs(&simple, &[&[1, -1], &[-1, 0]]),
    )
    .expect("oracle 合法");
    let keep_mismatch = Oracle::new(
        vec![trit_slice(&[1, -1]), trit_slice(&[-1, 0])],
        vec![trit_slice(&[-1, 0]), trit_slice(&[0, 1])],
    )
    .expect("oracle 合法");

    let overflow_net = Net::new(vec![layer(1, 1, &[1], &[1], &[f32::MAX])]).expect("网络合法");
    let overflow_oracle = Oracle::new(
        vec![trit_slice(&[1]), trit_slice(&[-1])],
        vec![trit_slice(&[-1]), trit_slice(&[0])],
    )
    .expect("oracle 合法");

    let multi = Net::new(vec![
        layer(2, 2, &[1, -1, 1, 1], &[1, 0], &[0.5, 1.5]),
        layer(2, 2, &[1, 0, -1, 1], &[0, 1], &[1.0, 0.25]),
    ])
    .expect("网络合法");
    let multi_oracle = Oracle::new(
        vec![trit_slice(&[1, -1])],
        vec![trit_slice(&[1, 0])],
    )
    .expect("oracle 合法");

    let width_bad = Oracle::new(
        vec![trit_slice(&[1, -1, 0])],
        vec![trit_slice(&[1, 0])],
    )
    .expect("oracle 合法");

    vec![
        energy_case("energy_basic_mix", simple.clone(), &oracle, None),
        energy_case("energy_keep_exact_zero", simple.clone(), &oracle, Some(&keep_exact)),
        energy_case("energy_keep_mismatch", simple.clone(), &oracle, Some(&keep_mismatch)),
        energy_case("energy_overflow_inf", overflow_net, &overflow_oracle, None),
        energy_case("energy_multi_layer", multi, &multi_oracle, None),
        energy_case("energy_readout_shape_error", simple, &width_bad, None),
    ]
}

fn net_outputs(net: &Net, inputs: &[&[i8]]) -> Vec<Vec<Trit>> {
    inputs
        .iter()
        .map(|input| net.forward(&trit_slice(input)).expect("夹具前向必须成功"))
        .collect()
}

pub fn render() -> String {
    let opts = opts_case();
    let mut out = format!(
        "\nsection RepairCoreVectors\n\n\
         open TritFormal.WSP\nopen TritFormal.WSP.NetF32\nopen TritFormal.WSP.RepairSearch\nopen TritFormal.WSP.RepairCore\n\n\
         structure RcOptsCase where\n\
           maxEdits : Nat\n\
           beamWidth : Nat\n\
           exhaustivePairs : Nat\n\
           exhaustiveStates : Nat\n\
           scopeNone : Bool\n\
           rowOps : Bool\n\
           keepNone : Bool\n\
           deriving DecidableEq\n\n\
         def RcOptsCase.agree (c : RcOptsCase) : Bool :=\n\
           defaultROpts.maxEdits == c.maxEdits &&\n\
           defaultROpts.beamWidth == c.beamWidth &&\n\
           defaultROpts.exhaustivePairs == c.exhaustivePairs &&\n\
           defaultROpts.exhaustiveStates == c.exhaustiveStates &&\n\
           defaultROpts.scope.isNone == c.scopeNone &&\n\
           defaultROpts.rowOps == c.rowOps &&\n\
           defaultROpts.keepTable.isNone == c.keepNone\n\n\
         /-- Rust `RepairOptions::default()` 的 7 个字段。 -/\n\
         def rcOptsCases : List RcOptsCase := [\n\
           {{ maxEdits := {}, beamWidth := {}, exhaustivePairs := {}, exhaustiveStates := {}, scopeNone := {}, rowOps := {}, keepNone := {} }}\n\
         ]\n\n\
         theorem rc_opts_agree : rcOptsCases.all RcOptsCase.agree = true := by decide\n\n\
         structure RcSoftplusCase where\n\
           name : String\n\
           input : UInt32\n\
           output : UInt32\n\
           passthrough : Bool\n\
           deriving DecidableEq\n\n\
         def RcSoftplusCase.agree (c : RcSoftplusCase) : Bool :=\n\
           isGtTwenty c.input == c.passthrough &&\n\
           softplusBits c.input == c.output\n\n\
         /-- Rust 分段多项式 `softplus` 的直通分支与位模式。 -/\n\
         def rcSoftplusCases : List RcSoftplusCase := [\n",
        opts.max_edits, opts.beam_width, opts.exhaustive_pairs, opts.exhaustive_states,
        opts.scope_none, opts.row_ops, opts.keep_none
    );
    for (i, c) in softplus_cases().iter().enumerate() {
        if i > 0 { out.push_str(",\n"); }
        out.push_str(&format!(
            "  {{ name := \"{}\", input := {}, output := {}, passthrough := {} }}",
            c.name, c.input, c.output, c.passthrough
        ));
    }
    out.push_str(
        "\n]\n\n\
         set_option maxRecDepth 1000000 in\n\
         theorem rc_softplus_agree : rcSoftplusCases.all RcSoftplusCase.agree = true := by decide\n\n\
         structure RcEnergyCase where\n\
           name : String\n\
           layers : List LayerF\n\
           inputs : List (List Trit)\n\
           wants : List (List Trit)\n\
           keepLoss : Option Nat\n\
           expected : Option UInt32\n\
           deriving DecidableEq\n\n\
         def RcEnergyCase.agree (c : RcEnergyCase) : Bool :=\n\
           energyF c.layers c.inputs c.wants c.keepLoss == c.expected\n\n\
         /-- Rust `repair/energy.rs` 的 readout / target 分支 / 累加 / keep 项用例。 -/\n\
         def rcEnergyCases : List RcEnergyCase := [\n",
    );
    for (i, c) in energy_cases().iter().enumerate() {
        if i > 0 { out.push_str(",\n"); }
        let keep = match c.keep_loss {
            Some(loss) => format!("some {loss}"),
            None => "none".to_string(),
        };
        let expected = match c.expected {
            Some(bits) => format!("some {bits}"),
            None => "none".to_string(),
        };
        out.push_str(&format!(
            "  {{ name := \"{}\",\n    layers := {},\n    inputs := [{}],\n    wants := [{}],\n    keepLoss := {},\n    expected := {} }}",
            c.name,
            net_expr(&c.net),
            trit_rows(&c.inputs),
            trit_rows(&c.wants),
            keep,
            expected
        ));
    }
    out.push_str(
        "\n]\n\n\
         set_option maxRecDepth 1000000 in\n\
         theorem rc_energy_agree : rcEnergyCases.all RcEnergyCase.agree = true := by decide\n\nend RepairCoreVectors\n",
    );
    out
}
