//! 完整层多层撤销向量段：带 `layer` 的编辑，整网快照逐层含 `bias_f32`。
use super::super::journal::{b, edit_at, journal_tile::WEdit, lit, s, sc};
use crate::model::LayerSpec;
use trit_wspace::{Layer, Net, Patch, Trit};
#[path = "f32_net_snap.rs"]
mod snapmod;
use snapmod::{Snap, bits_body, option, snap};

fn f32s(bits: &[u32]) -> Vec<f32> {
    bits.iter().map(|bits| f32::from_bits(*bits)).collect()
}

fn layer(spec: &LayerSpec, bias_f32: &[u32]) -> Layer {
    Layer::with_scales(spec.rows, spec.cols, &spec.w, &spec.b, spec.scales())
        .expect("夹具层必须合法")
        .with_bias_f32(f32s(bias_f32))
        .expect("夹具 bias_f32 必须合法")
}

fn build(l1: &LayerSpec, bf1: &[u32], l2: &LayerSpec, bf2: &[u32]) -> Net {
    Net::new(vec![layer(l1, bf1), layer(l2, bf2)]).expect("夹具网络必须首尾相接")
}

fn roundtrip(net: &mut Net, edits: &[(usize, WEdit)]) -> (Option<Snap>, Option<Snap>) {
    let before = snap(net);
    let full = net.layers().to_vec();
    let rs: Vec<trit_wspace::Edit> = edits.iter().map(|(l, e)| edit_at(*l, e)).collect();
    match Patch::new(rs).apply(net) {
        Ok(journal) => {
            let after = snap(net);
            journal.undo(net);
            let revert = snap(net);
            assert_eq!(
                net.layers(),
                full.as_slice(),
                "整网（含 bias_f32）没有逐层还原"
            );
            assert_eq!(revert, before, "多层 Journal::undo 没有回到补丁前的网络");
            (Some(after), Some(revert))
        }
        Err(_) => (None, None),
    }
}

fn record(spec: &LayerSpec, bias_f32: &[u32]) -> String {
    format!(
        "{{ base := {}, biasF32 := [{}] }}",
        spec.record(),
        bits_body(bias_f32)
    )
}

fn case(
    name: &str,
    l1: &LayerSpec,
    bf1: &[u32],
    l2: &LayerSpec,
    bf2: &[u32],
    edits: &[(usize, WEdit)],
) -> String {
    let mut net = build(l1, bf1, l2, bf2);
    let (after, revert) = roundtrip(&mut net, edits);
    let list: Vec<String> = edits
        .iter()
        .map(|(layer, e)| format!("({layer}, {})", lit(e)))
        .collect();
    format!(
        "  {{ name := \"{name}\",\n    l1 := {},\n    l2 := {},\n    edits := [{}],\n    after := {}, revert := {} }}",
        record(l1, bf1),
        record(l2, bf2),
        list.join(", "),
        option(&after),
        option(&revert)
    )
}

/// 渲染完整层多层结构、比对定义与用例表。
pub fn render(l1: &LayerSpec, l2: &LayerSpec) -> String {
    let mut out = String::from(
        "\n/-- 完整层多层撤销用例：`Edit.layer` 真定位，整网快照逐层含 `biasF32`。\n\
         被拒时全部 `none`（整批校验失败，没有日志可撤）。 -/\n\
         structure F32NetJournalCase where\n  /-- 用例名。 -/\n  name : String\n  /-- 首层（完整层）。 -/\n  l1 : WF32Layer\n  /-- 次层（完整层）。 -/\n  l2 : WF32Layer\n  /-- 补丁内容：`(layer, 编辑)`，按应用顺序。 -/\n  edits : List (Nat × WEdit)\n  /-- Rust 侧应用后的整网快照（逐层含 `biasF32`）。 -/\n  after : Option (List (List WTrit × List WTrit × List UInt32 × List UInt32))\n  /-- Rust 侧撤销后的整网快照（应等于原网络）。 -/\n  revert : Option (List (List WTrit × List WTrit × List UInt32 × List UInt32))\n  deriving DecidableEq, Repr\n\n\
         /-- 两层装成完整层表。 -/\ndef F32NetJournalCase.net (c : F32NetJournalCase) : WFLayers := [c.l1, c.l2]\n\n\
         /-- 整网快照视图：逐层 `(权重, 偏置, scale, biasF32)`。 -/\ndef F32NetJournalCase.view (n : WFLayers) :\n    List (List WTrit × List WTrit × List UInt32 × List UInt32) :=\n  n.map (fun F => (F.base.w, F.base.b, F.base.scales, F.biasF32))\n\n\
         /-- Lean 重算完整层跨层日志并逆序撤销，与 Rust 实跑逐层比。 -/\n\
         def F32NetJournalCase.agree (c : F32NetJournalCase) : Bool :=\n  \
         let net := c.net\n  \
         match applyAllNFJ net c.edits with\n  \
         | none => c.after == none && c.revert == none\n  \
         | some p =>\n      \
         c.after == some (F32NetJournalCase.view p.1) &&\n        \
         c.revert == some (F32NetJournalCase.view net) &&\n        \
         (applyAllBackNF p.1 p.2.reverse).map F32NetJournalCase.view ==\n          \
         some (F32NetJournalCase.view net)\n\n\
         /-- Rust 侧跑出来的完整层多层撤销用例。 -/\ndef f32NetJournalCases : List F32NetJournalCase := [\n",
    );
    let bf1 = [0x3e80_0000, 0xbf40_0000];
    let bf2 = [0x3f00_0000];
    let cases = [
        case(
            "f32_net_bias",
            l1,
            &bf1,
            l2,
            &bf2,
            &[(0, b(0, Trit::Pos)), (1, b(0, Trit::Neg))],
        ),
        case("f32_net_swap", l1, &bf1, l2, &bf2, &[(0, s(0, 1))]),
        case(
            "f32_net_mixed",
            l1,
            &bf1,
            l2,
            &bf2,
            &[(0, sc(0, 0x4040_0000)), (0, s(0, 1)), (1, b(0, Trit::Pos))],
        ),
        case(
            "f32_net_reject",
            l1,
            &bf1,
            l2,
            &bf2,
            &[(0, sc(0, 0x7fc0_0000))],
        ),
        case(
            "f32_net_layer_oob",
            l1,
            &bf1,
            l2,
            &bf2,
            &[(2, b(0, Trit::Pos))],
        ),
        case("f32_net_empty", l1, &bf1, l2, &bf2, &[]),
    ];
    out.push_str(&cases.join(",\n"));
    out.push_str(
        "\n]\n\n/-- 完整层多层撤销与 Rust 一致：跨层应用与逆序撤销后整网逐层（含 `biasF32`）相同。 -/\n\
         theorem f32_net_journal_agree : f32NetJournalCases.all F32NetJournalCase.agree = true := by decide\n",
    );
    out
}
