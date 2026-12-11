//! 多层撤销向量段：带 `layer` 的逐点编辑，整网快照在 `Journal::undo` 后逐层还原。
use super::{WEdit, b, lit, n, s, t};
use crate::model::{LayerSpec, lean_trits};
use trit_wspace::{Edit, Layer, Net, Patch, Trit};
/// `(layer, WEdit)` → Rust 编辑。
fn edit_at(layer: usize, e: &WEdit) -> Edit {
    match *e {
        WEdit::Trit(row, col, to) => Edit::SetTrit {
            layer,
            row,
            col,
            to,
        },
        WEdit::Bias(row, to) => Edit::SetBias { layer, row, to },
        WEdit::NegateRow(row) => Edit::NegateRow { layer, row },
        WEdit::SwapRows(a, b) => Edit::SwapRows { layer, a, b },
    }
}
/// `(layer, WEdit)` → Lean 字面量。
fn lit_at(layer: usize, e: &WEdit) -> String {
    format!("({layer}, {})", lit(e))
}
/// 一层 `(权重, 偏置)` 快照。
fn layer_snap(l: &Layer) -> (Vec<Trit>, Vec<Trit>) {
    let b: Vec<Trit> = (0..l.rows())
        .map(|r| l.bias_trit(r).expect("row in range"))
        .collect();
    (l.trits().to_vec(), b)
}
/// 整网快照：逐层 `(权重, 偏置)`。
pub type NetSnap = Vec<(Vec<Trit>, Vec<Trit>)>;
fn snap(net: &Net) -> NetSnap {
    net.layers().iter().map(layer_snap).collect()
}

/// 快照 → Lean 列表字面量。
fn list(ss: &[(Vec<Trit>, Vec<Trit>)]) -> String {
    let rows: Vec<String> = ss
        .iter()
        .map(|(w, b)| format!("({}, {})", lean_trits(w), lean_trits(b)))
        .collect();
    format!("[{}]", rows.join(", "))
}

/// `Option<快照>` → `some [...]` / `none`。
fn option(v: &Option<NetSnap>) -> String {
    match v {
        Some(ss) => format!("some {}", list(ss)),
        None => "none".to_string(),
    }
}

/// 两层夹具网络。
fn build(l1: &LayerSpec, l2: &LayerSpec) -> Net {
    Net::new(vec![l1.layer(), l2.layer()]).expect("夹具网络必须首尾相接")
}

/// 真跑 `Patch::apply` → `Journal::undo`，断言整网回到原样。
fn roundtrip(net: &mut Net, edits: &[(usize, WEdit)]) -> (Option<NetSnap>, Option<NetSnap>) {
    let before = snap(net);
    let full = net.layers().to_vec();
    let rs: Vec<Edit> = edits.iter().map(|(l, e)| edit_at(*l, e)).collect();
    match Patch::new(rs).apply(net) {
        Ok(journal) => {
            let after = snap(net);
            journal.undo(net);
            let revert = snap(net);
            assert_eq!(net.layers(), full.as_slice(), "整层（含 f32）没有逐层还原");
            assert_eq!(revert, before, "多层 Journal::undo 没有回到补丁前的网络");
            (Some(after), Some(revert))
        }
        Err(_) => (None, None),
    }
}

/// 一条多层撤销用例：两层夹具 + 有序 `(layer, 编辑)` 表 + 整网应用后/撤销后快照。
pub fn case(name: &str, l1: &LayerSpec, l2: &LayerSpec, edits: &[(usize, WEdit)]) -> String {
    let mut net = build(l1, l2);
    let (after, revert) = roundtrip(&mut net, edits);
    let list: Vec<String> = edits.iter().map(|(l, e)| lit_at(*l, e)).collect();
    format!(
        "  {{ name := \"{name}\",\n    l1 := {}, l2 := {},\n    edits := [{}],\n    after := {}, revert := {} }}",
        l1.record(),
        l2.record(),
        list.join(", "),
        option(&after),
        option(&revert)
    )
}

/// 渲染 `NetJournalCase` 结构、比对定义与用例表。
pub fn render(cases: &[String]) -> String {
    let mut out = String::from(
        "\n/-- 多层撤销用例：`Edit.layer` 真定位，整网快照在 `Journal::undo` 后逐层比对。\n\
         被拒时全部 `none`（整批校验失败，没有日志可撤）。 -/\n\
         structure NetJournalCase where\n  /-- 用例名。 -/\n  name : String\n  /-- 首层。 -/\n  l1 : WLayer\n  /-- 次层。 -/\n  l2 : WLayer\n  /-- 补丁内容：`(layer, 编辑)`，按应用顺序。 -/\n  edits : List (Nat × WEdit)\n  /-- Rust 侧应用后的整网快照。 -/\n  after : Option (List (List WTrit × List WTrit))\n  /-- Rust 侧撤销后的整网快照（应等于原网络）。 -/\n  revert : Option (List (List WTrit × List WTrit))\n  deriving DecidableEq, Repr\n\n\
         /-- 两层装成层表。 -/\ndef NetJournalCase.net (c : NetJournalCase) : WLayers := [c.l1, c.l2]\n\n\
         /-- 整网快照视图：逐层 `(权重, 偏置)`。 -/\ndef NetJournalCase.view (n : WLayers) : List (List WTrit × List WTrit) :=\n  n.map (fun L => (L.w, L.b))\n\n\
         /-- Lean 重算跨层日志并逆序撤销，与 Rust 实跑逐层比。 -/\n\
         def NetJournalCase.agree (c : NetJournalCase) : Bool :=\n  \
         let net := c.net\n  \
         match applyAllNJ net c.edits with\n  \
         | none => c.after == none && c.revert == none\n  \
         | some p =>\n      \
         c.after == some (NetJournalCase.view p.1) &&\n        \
         c.revert == some (NetJournalCase.view net) &&\n        \
         (applyAllN p.1 p.2.reverse).map NetJournalCase.view == some (NetJournalCase.view net)\n\n\
         /-- Rust 侧跑出来的多层撤销用例。 -/\ndef netJournalCases : List NetJournalCase := [\n",
    );
    out.push_str(&cases.join(",\n"));
    out.push_str(
        "\n]\n\n/-- 多层撤销与 Rust 一致：跨层应用与逆序撤销后整网快照逐层相同。 -/\n\
         theorem net_journal_agree : netJournalCases.all NetJournalCase.agree = true := by decide\n",
    );
    out
}

/// 用例表：跨层 / 同格连写 / 写偏置 / 越界层号 / 越界列 / 空补丁。
pub fn nets(l1: &LayerSpec, l2: &LayerSpec) -> Vec<String> {
    vec![
        case(
            "net_journal_two_layers",
            l1,
            l2,
            &[(0, t(0, 0, Trit::Neg)), (1, t(0, 1, Trit::Pos))],
        ),
        case(
            "net_journal_same_cell",
            l1,
            l2,
            &[(1, t(0, 0, Trit::Pos)), (1, t(0, 0, Trit::Neg))],
        ),
        case(
            "net_journal_bias",
            l1,
            l2,
            &[(0, b(0, Trit::Pos)), (1, b(0, Trit::Neg))],
        ),
        case("net_journal_negate", l1, l2, &[(0, n(1)), (1, n(0))]),
        case("net_journal_swap", l1, l2, &[(0, s(0, 1)), (1, s(0, 0))]),
        case("net_journal_layer_oob", l1, l2, &[(2, t(0, 0, Trit::Pos))]),
        case("net_journal_col_oob", l1, l2, &[(1, t(0, 2, Trit::Pos))]),
        case("net_journal_empty", l1, l2, &[]),
    ]
}
