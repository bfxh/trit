//! 生成 `WspVectors.lean` 的 `gauge` 段：把 Rust `plan::align_gauge` 的真实结果
//! 变成 Lean `WSPPlanGauge.alignGauge` 的逐例对拍向量。
//! 同时真跑 `GaugeAlignment::apply` / `verify`，确保 Some 用例携带的置换表确实可用。

use trit_wspace::plan::{SignedPerm, align_gauge};
use trit_wspace::{Layer, Net, Trit};

fn mk_layer(
    rows: usize,
    cols: usize,
    trits: &[i8],
    bias: &[i8],
    scales: Vec<f32>,
    mags: Option<Vec<f32>>,
    resid: bool,
) -> Layer {
    let mut layer = Layer::with_scales(rows, cols, trits, bias, scales).expect("夹具层必须合法");
    if let Some(values) = mags {
        layer = layer.with_bias_f32(values).expect("bias_f32 必须有限");
    }
    if resid { layer.residual() } else { layer }
}

fn permute_net(net: &Net, perms: &[SignedPerm]) -> Net {
    assert_eq!(net.depth(), perms.len());
    let mut prev = SignedPerm::identity(net.input_dim());
    let mut layers = Vec::new();
    for (layer, q) in net.layers().iter().zip(perms) {
        let mut trits = Vec::new();
        for target_row in 0..layer.rows() {
            let source_row = q.perm()[target_row];
            for target_col in 0..layer.cols() {
                let source_col = prev.perm()[target_col];
                let value = layer.trit(source_row, source_col).expect("范围内");
                let neg = q.flip()[target_row] ^ prev.flip()[target_col];
                trits.push(if neg { value.neg() } else { value }.to_i8());
            }
        }
        let mut bias = Vec::new();
        let mut scales = Vec::new();
        let mut mags = Vec::new();
        let has_mag = !layer.bias_f32().is_empty();
        for target_row in 0..layer.rows() {
            let source_row = q.perm()[target_row];
            let b = layer.bias_trit(source_row).expect("范围内");
            bias.push(if q.flip()[target_row] { b.neg() } else { b }.to_i8());
            scales.push(layer.scale(source_row).expect("范围内"));
            if has_mag {
                let m = layer.bias_f32()[source_row];
                mags.push(if q.flip()[target_row] { -m } else { m });
            }
        }
        let mut out = Layer::with_scales(layer.rows(), layer.cols(), &trits, &bias, scales)
            .expect("形状一致");
        if has_mag {
            out = out.with_bias_f32(mags).expect("幅度有限");
        }
        if layer.is_residual() {
            out = out.residual();
        }
        layers.push(out);
        prev = q.clone();
    }
    Net::new(layers).expect("网络有效")
}

fn lean_trit(trit: Trit) -> &'static str {
    match trit {
        Trit::Neg => ".False",
        Trit::Zero => ".Unknown",
        Trit::Pos => ".True",
    }
}

fn lean_trits(trits: &[Trit]) -> String {
    let body = trits
        .iter()
        .map(|&value| lean_trit(value))
        .collect::<Vec<_>>()
        .join(", ");
    format!("[{body}]")
}

fn lean_layer(layer: &Layer) -> String {
    let rows = (0..layer.rows())
        .map(|row| lean_trits(layer.row(row).expect("行在界内")))
        .collect::<Vec<_>>()
        .join(", ");
    let bias = lean_trits(layer.bias());
    let scales = (0..layer.rows())
        .map(|row| {
            format!(
                "0x{:08X}",
                layer.scale(row).expect("scale 在界内").to_bits()
            )
        })
        .collect::<Vec<_>>()
        .join(", ");
    let mags = if layer.bias_f32().is_empty() {
        String::new()
    } else {
        layer
            .bias_f32()
            .iter()
            .map(|value| format!("0x{:08X}", value.to_bits()))
            .collect::<Vec<_>>()
            .join(", ")
    };
    format!(
        "{{ rows := {}, cols := {}, w := [{}], b := {}, s := [{}], m := [{}], resid := {} }}",
        layer.rows(),
        layer.cols(),
        rows,
        bias,
        scales,
        mags,
        layer.is_residual()
    )
}

fn lean_net(net: &Net) -> String {
    let layers = net
        .layers()
        .iter()
        .map(lean_layer)
        .collect::<Vec<_>>()
        .join(", ");
    format!(
        "{{ inputDim := {}, layers := [{}] }}",
        net.input_dim(),
        layers
    )
}

fn lean_perm(perm: &SignedPerm) -> String {
    let slots = perm
        .perm()
        .iter()
        .map(ToString::to_string)
        .collect::<Vec<_>>()
        .join(", ");
    let flips = perm
        .flip()
        .iter()
        .map(|&flip| if flip { "true" } else { "false" })
        .collect::<Vec<_>>()
        .join(", ");
    format!("{{ perm := [{}], flip := [{}] }}", slots, flips)
}

fn lean_expected(expected: &Option<Vec<SignedPerm>>) -> String {
    match expected {
        None => String::from("none"),
        Some(perms) => format!(
            "some [{}]",
            perms.iter().map(lean_perm).collect::<Vec<_>>().join(", ")
        ),
    }
}

fn cases() -> Vec<(&'static str, Net, Net, Option<Vec<SignedPerm>>)> {
    let plain = Net::new(vec![
        mk_layer(
            2,
            2,
            &[1, 0, 0, -1],
            &[0, 1],
            vec![1.0, 2.0],
            Some(vec![0.5, -1.5]),
            false,
        ),
        mk_layer(1, 2, &[-1, 1], &[0], vec![1.0], None, false),
    ])
    .expect("网络有效");
    let id1 = SignedPerm::identity(1);
    let id2 = SignedPerm::identity(2);
    let flip_swap = SignedPerm::new(vec![1, 0], vec![true, false]).expect("合法置换");
    let flip_one = SignedPerm::new(vec![1, 0], vec![false, true]).expect("合法置换");
    let swap = SignedPerm::new(vec![1, 0], vec![false, false]).expect("合法置换");

    let residual = Net::new(vec![
        mk_layer(2, 2, &[1, 0, 0, 1], &[0, 0], vec![1.0, 1.0], None, true),
        mk_layer(1, 2, &[1, 0], &[0], vec![1.0], None, false),
    ])
    .expect("网络有效");
    let chain = Net::new(vec![
        mk_layer(
            2,
            2,
            &[1, 0, 0, 1],
            &[0, 0],
            vec![1.0, 2.0],
            Some(vec![0.25, -0.75]),
            false,
        ),
        mk_layer(
            2,
            2,
            &[1, 0, 0, -1],
            &[0, 1],
            vec![1.0, 1.0],
            Some(vec![0.5, 1.5]),
            true,
        ),
        mk_layer(1, 2, &[1, 0], &[0], vec![1.0], None, false),
    ])
    .expect("网络有效");

    let scale_src = Net::new(vec![
        mk_layer(2, 2, &[1, 0, 0, 1], &[0, 0], vec![1.0, 1.0], None, false),
        mk_layer(1, 2, &[1, 0], &[0], vec![1.0], None, false),
    ])
    .expect("网络有效");
    let scale_dst = Net::new(vec![
        mk_layer(2, 2, &[1, 0, 0, 1], &[0, 0], vec![2.0, 1.0], None, false),
        mk_layer(1, 2, &[1, 0], &[0], vec![1.0], None, false),
    ])
    .expect("网络有效");

    let mag_src = Net::new(vec![
        mk_layer(
            2,
            2,
            &[1, 0, 0, 1],
            &[0, 0],
            vec![1.0, 1.0],
            Some(vec![0.5, -1.5]),
            false,
        ),
        mk_layer(1, 2, &[1, 0], &[0], vec![1.0], None, false),
    ])
    .expect("网络有效");
    let mag_dst = Net::new(vec![
        mk_layer(
            2,
            2,
            &[1, 0, 0, 1],
            &[0, 0],
            vec![1.0, 1.0],
            Some(vec![0.5, 1.5]),
            false,
        ),
        mk_layer(1, 2, &[1, 0], &[0], vec![1.0], None, false),
    ])
    .expect("网络有效");

    let output_src = Net::new(vec![
        mk_layer(2, 2, &[1, 0, 0, 1], &[0, 0], vec![1.0, 1.0], None, false),
        mk_layer(2, 2, &[1, 0, 0, 1], &[0, 0], vec![1.0, 1.0], None, false),
    ])
    .expect("网络有效");
    let bias_src =
        Net::new(vec![mk_layer(1, 1, &[1], &[0], vec![1.0], None, false)]).expect("网络有效");
    let bias_dst =
        Net::new(vec![mk_layer(1, 1, &[1], &[1], vec![1.0], None, false)]).expect("网络有效");
    let single =
        Net::new(vec![mk_layer(1, 1, &[1], &[0], vec![1.0], None, false)]).expect("网络有效");

    vec![
        (
            "accept_single_identity",
            single.clone(),
            single.clone(),
            Some(vec![SignedPerm::identity(1)]),
        ),
        (
            "accept_plain_signed",
            plain.clone(),
            permute_net(&plain, &[flip_swap.clone(), id1.clone()]),
            Some(vec![flip_swap.clone(), id1.clone()]),
        ),
        (
            "accept_plain_identity",
            plain.clone(),
            permute_net(&plain, &[id2.clone(), id1.clone()]),
            Some(vec![id2.clone(), id1.clone()]),
        ),
        (
            "accept_residual_identity",
            residual.clone(),
            permute_net(&residual, &[id2.clone(), id1.clone()]),
            Some(vec![id2.clone(), id1.clone()]),
        ),
        (
            "accept_residual_coupled",
            chain.clone(),
            permute_net(&chain, &[flip_one.clone(), flip_one.clone(), id1.clone()]),
            Some(vec![flip_one.clone(), flip_one.clone(), id1.clone()]),
        ),
        (
            "reject_residual_coupling",
            residual.clone(),
            permute_net(&residual, &[swap.clone(), id1.clone()]),
            None,
        ),
        ("reject_scale_mismatch", scale_src, scale_dst, None),
        ("reject_bias_f32_mismatch", mag_src, mag_dst, None),
        (
            "reject_output_permutation",
            output_src.clone(),
            permute_net(&output_src, &[id2.clone(), swap.clone()]),
            None,
        ),
        ("reject_bias_mismatch", bias_src, bias_dst, None),
    ]
}

/// 生成 `WspVectors.lean` 的 `GaugeAlign` 段。
pub fn render() -> String {
    let cases = cases();
    for (name, src, dst, expected) in &cases {
        let found = align_gauge(src, dst).expect("同架构夹具不报错");
        let layers = found.as_ref().map(|alignment| alignment.layers().to_vec());
        assert_eq!(
            &layers, expected,
            "用例 {name} 的 Rust 结果与夹具期望不一致"
        );
        if let Some(alignment) = &found {
            assert!(alignment.verify(src, dst).expect("verify 不报错"), "{name}");
            assert_eq!(
                alignment.apply(src).expect("apply 不报错"),
                *dst,
                "用例 {name} 的 apply 结果不是目标网络"
            );
        }
    }
    let body = cases
        .iter()
        .map(|(name, src, dst, expected)| {
            format!(
                "  {{ name := \"{}\", src := {}, dst := {}, expected := {} }}",
                name,
                lean_net(src),
                lean_net(dst),
                lean_expected(expected)
            )
        })
        .collect::<Vec<_>>()
        .join(",\n");
    let mut out = String::from(
        "\nsection GaugeAlign\n\n\
         open TritFormal.WSP\n\
         open TritFormal.WSP.PlanGauge\n\n\
         /-- 一层 gauge 夹具（scale / bias_f32 以 32 位模式表示）。 -/\n\
         structure GaugeLayerCase where\n  rows : Nat\n  cols : Nat\n  w : List (List Trit)\n  b : List Trit\n  s : List UInt32\n  m : List UInt32\n  resid : Bool\n  deriving DecidableEq\n\n\
         /-- 一个三值网络夹具。 -/\n\
         structure GaugeNetCase where\n  inputDim : Nat\n  layers : List GaugeLayerCase\n  deriving DecidableEq\n\n\
         /-- 一个 `align_gauge` 对拍用例：源网络、目标网络与 Rust 侧真实输出。 -/\n\
         structure GaugeCase where\n  name : String\n  src : GaugeNetCase\n  dst : GaugeNetCase\n  expected : Option (List SPerm)\n  deriving DecidableEq\n\n\
         def GaugeLayerCase.toLayer (c : GaugeLayerCase) : GLayer :=\n  { rows := c.rows, cols := c.cols, w := c.w, b := c.b, s := c.s, m := c.m, resid := c.resid }\n\n\
         def GaugeNetCase.toNet (c : GaugeNetCase) : GNet :=\n  { inputDim := c.inputDim, layers := c.layers.map GaugeLayerCase.toLayer }\n\n\
         /-- Lean `alignGauge` 与 Rust 的置换表逐条一致；Some 还要过约束与 `verifyAlignment`。 -/\n\
         def GaugeCase.agree (c : GaugeCase) : Bool :=\n  decide (alignGauge c.src.toNet c.dst.toNet = c.expected) &&\n  match c.expected with\n  | none => true\n  | some qs => constraintsOK c.src.inputDim (c.src.layers.map GaugeLayerCase.toLayer) qs &&\n      verifyAlignment c.src.toNet c.dst.toNet qs\n\n\
         /-- Rust 侧真跑 `align_gauge` 得到的用例表。 -/\n\
         def gaugeCases : List GaugeCase := [\n",
    );
    out.push_str(&body);
    out.push_str(
        "\n]\n\n\
         /-- `align_gauge` 与 Lean `alignGauge` 逐例一致（含残差耦合与输出层约束）。 -/\n\
         theorem gauge_align_agree : gaugeCases.all GaugeCase.agree = true := by decide\n\n\
         end GaugeAlign\n",
    );
    out
}
