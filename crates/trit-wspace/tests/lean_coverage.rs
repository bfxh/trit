//! 编辑面 → 证明域的覆盖台账：新增 `Edit` 变体必须在这里归类，否则编译不过。

use trit_wspace::{Edit, Trit};

/// 一条编辑在 Lean 证明域里的状态。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
enum Coverage {
    /// 已有模型与定理（`WspJournal.lean` / `WspNetJournal.lean`）。
    Modeled,
    /// 只有 `.github/lean-pending.txt` 里的缺口说明。
    Pending,
}

/// 覆盖归类；`match` 是穷举的，加 `Edit` 变体会在这里编译失败。
fn coverage(edit: &Edit) -> Coverage {
    match edit {
        Edit::SetTrit { .. } | Edit::SetBias { .. } => Coverage::Modeled,
        Edit::SetScale { .. }
        | Edit::SwapRows { .. }
        | Edit::NegateRow { .. }
        | Edit::SetTile { .. }
        | Edit::FillTile { .. } => Coverage::Pending,
    }
}

/// 每个变体一条代表（名字与 `lean-pending.txt` 的写法一致）。
fn samples() -> Vec<(&'static str, Edit)> {
    vec![
        (
            "SetTrit",
            Edit::SetTrit {
                layer: 0,
                row: 0,
                col: 0,
                to: Trit::Pos,
            },
        ),
        (
            "SetBias",
            Edit::SetBias {
                layer: 0,
                row: 0,
                to: Trit::Neg,
            },
        ),
        (
            "SetScale",
            Edit::SetScale {
                layer: 0,
                row: 0,
                to: 2.0,
            },
        ),
        (
            "SwapRows",
            Edit::SwapRows {
                layer: 0,
                a: 0,
                b: 1,
            },
        ),
        ("NegateRow", Edit::NegateRow { layer: 0, row: 0 }),
        (
            "SetTile",
            Edit::SetTile {
                layer: 0,
                row_start: 0,
                rows: 1,
                col_start: 0,
                cols: 1,
                values: vec![Trit::Zero],
            },
        ),
        (
            "FillTile",
            Edit::FillTile {
                layer: 0,
                row_start: 0,
                rows: 1,
                col_start: 0,
                cols: 1,
                to: Trit::Zero,
            },
        ),
    ]
}

/// 未证变体必须在 `lean-pending.txt` 里被点名；数量变化要同步更新台账。
#[test]
fn every_edit_variant_is_classified() {
    let doc = std::fs::read_to_string(concat!(
        env!("CARGO_MANIFEST_DIR"),
        "/../../.github/lean-pending.txt"
    ))
    .expect("`.github/lean-pending.txt` 必须可读");
    let mut pending = Vec::new();
    for (name, edit) in samples() {
        if coverage(&edit) == Coverage::Pending {
            pending.push(name);
        }
    }
    for name in &pending {
        assert!(doc.contains(name), "未证明面清单没点名 `{name}`");
    }
    assert_eq!(
        pending,
        vec!["SetScale", "SwapRows", "NegateRow", "SetTile", "FillTile"],
        "未证变体集合变了：同步 lean-pending.txt 与证明域"
    );
}
