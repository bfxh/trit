//! 完整层（含 `bias_f32`）撤销用例：真跑 `Patch::apply` → `Journal::undo`。
//!
//! 与 `journal_case` 分开：那个段只快照 `w` / `b` / `scales`，这里额外把
//! `bias_f32` 的 32-bit 位模式纳入应用后与撤销后的比对，专门钉住
//! `SetBias` 清空偏置、`SwapRows` 同步换行这两条整层语义。
use super::journal::{b, edit, journal_tile::WEdit, lit, nets, render as render_base, s, sc};
use crate::model::{LayerSpec, i8s, lean_trits};
use trit_wspace::{Layer, Net, Trit};
#[path = "f32_net_journal.rs"]
mod net;

type Snap = (Vec<Trit>, Vec<Trit>, Vec<u32>, Vec<u32>);

struct Spec {
    rows: usize,
    cols: usize,
    w: Vec<Trit>,
    b: Vec<Trit>,
    scales: Vec<u32>,
    bias_f32: Vec<u32>,
}

fn f32s(bits: &[u32]) -> Vec<f32> {
    bits.iter().map(|bits| f32::from_bits(*bits)).collect()
}

fn bits(values: &[f32]) -> Vec<u32> {
    values.iter().map(|value| value.to_bits()).collect()
}

fn layer(spec: &Spec) -> Layer {
    Layer::with_scales(
        spec.rows,
        spec.cols,
        &i8s(&spec.w),
        &i8s(&spec.b),
        f32s(&spec.scales),
    )
    .expect("夹具层必须合法")
    .with_bias_f32(f32s(&spec.bias_f32))
    .expect("夹具 bias_f32 必须合法")
}

fn snap(net: &Net) -> Snap {
    let layer = net.layer(0).expect("单层网络");
    let bias = (0..layer.rows())
        .map(|row| layer.bias_trit(row).expect("row in range"))
        .collect();
    (
        layer.trits().to_vec(),
        bias,
        bits(layer.scales()),
        bits(layer.bias_f32()),
    )
}

fn roundtrip(spec: &Spec, edits: &[WEdit]) -> (Option<Snap>, Option<Snap>) {
    let mut net = Net::new(vec![layer(spec)]).expect("单层网络");
    let before = snap(&net);
    let patch = trit_wspace::Patch::new(edits.iter().map(edit).collect());
    match patch.apply(&mut net) {
        Ok(journal) => {
            let after = snap(&net);
            journal.undo(&mut net);
            let revert = snap(&net);
            assert_eq!(revert, before, "Journal::undo 没有回到补丁前的完整层");
            (Some(after), Some(revert))
        }
        Err(_) => (None, None),
    }
}

fn option_trits(value: Option<&Vec<Trit>>) -> String {
    match value {
        Some(ts) => format!("some {}", lean_trits(ts)),
        None => "none".to_string(),
    }
}

fn option_bits(value: Option<&Vec<u32>>) -> String {
    match value {
        Some(values) => format!("some {}", list_bits(values)),
        None => "none".to_string(),
    }
}

fn list_bits(values: &[u32]) -> String {
    let body: Vec<String> = values.iter().map(|value| format!("{value}")).collect();
    format!("[{}]", body.join(", "))
}

fn case(name: &str, spec: &Spec, edits: &[WEdit]) -> String {
    let (after, revert) = roundtrip(spec, edits);
    let list: Vec<String> = edits.iter().map(lit).collect();
    format!(
        "  {{ name := \"{name}\", rows := {}, cols := {}, w := {}, b := {}, scales := {}, biasF32 := {},\n    edits := [{}],\n    afterW := {}, afterB := {}, afterS := {}, afterF := {},\n    revertW := {}, revertB := {}, revertS := {}, revertF := {} }}",
        spec.rows,
        spec.cols,
        lean_trits(&spec.w),
        lean_trits(&spec.b),
        list_bits(&spec.scales),
        list_bits(&spec.bias_f32),
        list.join(", "),
        option_trits(after.as_ref().map(|snap| &snap.0)),
        option_trits(after.as_ref().map(|snap| &snap.1)),
        option_bits(after.as_ref().map(|snap| &snap.2)),
        option_bits(after.as_ref().map(|snap| &snap.3)),
        option_trits(revert.as_ref().map(|snap| &snap.0)),
        option_trits(revert.as_ref().map(|snap| &snap.1)),
        option_bits(revert.as_ref().map(|snap| &snap.2)),
        option_bits(revert.as_ref().map(|snap| &snap.3)),
    )
}

pub fn render() -> String {
    let mut out = String::from(
        "\n/-- 完整层 `WF32Layer` 的撤销用例：应用后与撤销后的 `w` / `b` / `scales` /\n\
         `biasF32` 位模式逐项比对，`none` 表示整批被拒。 -/\n\
         structure F32JournalCase where\n  /-- 用例名。 -/\n  name : String\n  /-- 行数。 -/\n  rows : Nat\n  /-- 列数。 -/\n  cols : Nat\n  /-- 权重，行主序。 -/\n  w : List WTrit\n  /-- 偏置。 -/\n  b : List WTrit\n  /-- scale 的 f32 位模式。 -/\n  scales : List UInt32\n  /-- `bias_f32` 的 32-bit 位模式。 -/\n  biasF32 : List UInt32\n  /-- 补丁内容，按应用顺序。 -/\n  edits : List WEdit\n  /-- Rust 侧应用后的整层权重。 -/\n  afterW : Option (List WTrit)\n  /-- Rust 侧应用后的整层偏置。 -/\n  afterB : Option (List WTrit)\n  /-- Rust 侧应用后的整层 scale。 -/\n  afterS : Option (List UInt32)\n  /-- Rust 侧应用后的整层 `biasF32`。 -/\n  afterF : Option (List UInt32)\n  /-- Rust 侧撤销后的整层权重（应等于原 `w`）。 -/\n  revertW : Option (List WTrit)\n  /-- Rust 侧撤销后的整层偏置（应等于原 `b`）。 -/\n  revertB : Option (List WTrit)\n  /-- Rust 侧撤销后的整层 scale（应等于原 `scales`）。 -/\n  revertS : Option (List UInt32)\n  /-- Rust 侧撤销后的整层 `biasF32`（应等于原 `biasF32`）。 -/\n  revertF : Option (List UInt32)\n  deriving DecidableEq, Repr\n\n\
         /-- 完整层日志重算：应用、逆序撤销和两端的 `biasF32` 都要一致。 -/\n\
         def F32JournalCase.agree (c : F32JournalCase) : Bool :=\n  \
         let F : WF32Layer := { base := { rows := c.rows, cols := c.cols, w := c.w, b := c.b, scales := c.scales }, biasF32 := c.biasF32 }\n  \
         match applyAllWFJ F c.edits with\n  \
         | none =>\n      \
         c.afterW == none && c.afterB == none && c.afterS == none && c.afterF == none &&\n        \
         c.revertW == none && c.revertB == none && c.revertS == none && c.revertF == none\n  \
         | some p =>\n      \
         c.afterW == some p.1.base.w && c.afterB == some p.1.base.b &&\n      \
         c.afterS == some p.1.base.scales && c.afterF == some p.1.biasF32 &&\n      \
         c.revertW == some F.base.w && c.revertB == some F.base.b &&\n      \
         c.revertS == some F.base.scales && c.revertF == some F.biasF32 &&\n      \
         (applyAllBackWF p.1 p.2.reverse).map (fun F0 => (F0.base.w, F0.base.b, F0.base.scales, F0.biasF32)) ==\n        \
         some (F.base.w, F.base.b, F.base.scales, F.biasF32)\n\n\
         /-- Rust 侧跑出来的完整层撤销用例。 -/\ndef f32JournalCases : List F32JournalCase := [\n",
    );
    let set_bias = Spec {
        rows: 2,
        cols: 1,
        w: vec![Trit::Pos, Trit::Neg],
        b: vec![Trit::Pos, Trit::Neg],
        scales: vec![0x3fc0_0000, 0x4020_0000],
        bias_f32: vec![0x3e80_0000, 0xbf40_0000],
    };
    let swap = Spec {
        rows: 2,
        cols: 2,
        w: vec![Trit::Pos, Trit::Neg, Trit::Zero, Trit::Pos],
        b: vec![Trit::Pos, Trit::Neg],
        scales: vec![0x3fc0_0000, 0x4020_0000],
        bias_f32: vec![0x3e80_0000, 0xbf40_0000],
    };
    let mut cases = vec![
        case("f32_set_bias", &set_bias, &[b(0, Trit::Neg)]),
        case("f32_swap_rows", &swap, &[s(0, 1)]),
        case(
            "f32_mixed_scale_swap_bias",
            &swap,
            &[sc(0, 0x3f80_0000), s(0, 1), b(1, Trit::Pos)],
        ),
    ];
    cases.push(case("f32_reject_bad_scale", &swap, &[sc(0, 0x7fc0_0000)]));
    out.push_str(&format!("{}\n]\n\n", cases.join(",\n")));
    out.push_str(
        "/-- 完整层批量日志与 Rust 一致：七种编辑的应用、逆序撤销和 `biasF32` 都不漂移。 -/\n\
         theorem f32_journal_agree : f32JournalCases.all F32JournalCase.agree = true := by decide\n",
    );
    out
}

/// 撤销段总入口：基础层日志 + 完整层（含 `biasF32`）+ 完整层多层日志。
pub fn render_all(cases: &[String], l1: &LayerSpec, l2: &LayerSpec) -> String {
    render_base(cases, &nets(l1, l2)) + &render() + &net::render(l1, l2)
}
