//! 真跑 `Patch::apply` → `Journal::undo`，拿两端的层快照拼一条 Lean 用例。

use trit_wspace::{Layer, Net, Patch, Trit};

use super::{Snap, WEdit, edit, lit};
use crate::model::LayerSpec;

/// 单层网络的第 0 层。
fn layer(net: &Net) -> &Layer {
    net.layer(0).expect("单层网络")
}

/// 整层 `(权重, 偏置)` 快照。
fn snap(net: &Net) -> Snap {
    let l = layer(net);
    let b = (0..l.rows()).map(|r| l.bias_trit(r).expect("row in range"));
    (l.trits().to_vec(), b.collect())
}

/// `Option<Vec<Trit>>` → `some [...]` / `none`。
fn option(v: Option<&Vec<Trit>>) -> String {
    match v {
        Some(ts) => format!("some {}", list(ts)),
        None => "none".to_string(),
    }
}

/// 三值列表 → Lean 字面量。
fn list(ts: &[Trit]) -> String {
    let body: Vec<&str> = ts.iter().map(|&t| crate::model::lean_trit(t)).collect();
    format!("[{}]", body.join(", "))
}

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

/// 一条撤销用例：层夹具 + 有序编辑表 + Rust 侧应用后/撤销后的权重与偏置。
pub fn case(name: &str, spec: &LayerSpec, edits: &[WEdit]) -> String {
    let (after, revert) = roundtrip(spec, edits);
    let list: Vec<String> = edits.iter().map(lit).collect();
    format!(
        "  {{ name := \"{name}\", {}, {},\n    edits := [{}],\n    afterW := {}, afterB := {},\n    revertW := {}, revertB := {} }}",
        spec.shape(),
        spec.body(),
        list.join(", "),
        option(after.as_ref().map(|p| &p.0)),
        option(after.as_ref().map(|p| &p.1)),
        option(revert.as_ref().map(|p| &p.0)),
        option(revert.as_ref().map(|p| &p.1))
    )
}
