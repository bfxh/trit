//! 真跑 `Patch::apply` → `Journal::undo`，拿两端的层快照拼一条 Lean 用例。

use super::{Snap, edit, journal_tile::WEdit, lit};
use crate::model::LayerSpec;
use trit_wspace::Patch;
#[path = "journal_case_snap.rs"]
mod snapmod;
use snapmod::{option, option_bits, snap};

/// 应用后、撤销后的层快照；被拒时都是 `None`。同时断言撤销回到原样。
fn roundtrip(spec: &LayerSpec, edits: &[WEdit]) -> (Option<Snap>, Option<Snap>) {
    let mut net = spec.net();
    let before = snap(&net);
    let patch = Patch::new(edits.iter().map(edit).collect());
    match patch.apply(&mut net) {
        Ok(journal) => {
            let after = snap(&net);
            journal.undo(&mut net);
            let revert = snap(&net);
            assert_eq!(revert, before, "Journal::undo 没有回到补丁前的层");
            (Some(after), Some(revert))
        }
        Err(_) => (None, None),
    }
}

/// 一条撤销用例：层夹具 + 有序编辑表 + Rust 侧应用后/撤销后的权重、偏置与 scale。
pub fn case(name: &str, spec: &LayerSpec, edits: &[WEdit]) -> String {
    let (after, revert) = roundtrip(spec, edits);
    let list: Vec<String> = edits.iter().map(lit).collect();
    format!(
        "  {{ name := \"{name}\", {}, {}, scales := {},\n    edits := [{}],\n    afterW := {}, afterB := {}, afterS := {},\n    revertW := {}, revertB := {}, revertS := {} }}",
        spec.shape(),
        spec.body(),
        spec.scales_lit(),
        list.join(", "),
        option(after.as_ref().map(|p| &p.0)),
        option(after.as_ref().map(|p| &p.1)),
        option_bits(after.as_ref().map(|p| &p.2)),
        option(revert.as_ref().map(|p| &p.0)),
        option(revert.as_ref().map(|p| &p.1)),
        option_bits(revert.as_ref().map(|p| &p.2))
    )
}
