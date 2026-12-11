//! 撤销向量段：真跑 `Patch::apply` 拿日志，再 `Journal::undo` 逆序写回，比对原始权重。

use trit_wspace::{Edit, Patch, Trit};

use crate::model::{LayerSpec, lean_trit, option_trits};

/// 应用后、撤销后的整层权重；被拒时两者都是 `None`。同时断言撤销确实回到原样。
fn roundtrip(
    spec: &LayerSpec,
    edits: &[(usize, usize, Trit)],
) -> (Option<Vec<Trit>>, Option<Vec<Trit>>) {
    let mut net = spec.net();
    let before = net.layer(0).expect("单层网络").trits().to_vec();
    let patch = Patch::new(
        edits
            .iter()
            .map(|&(row, col, to)| Edit::SetTrit {
                layer: 0,
                row,
                col,
                to,
            })
            .collect(),
    );
    match patch.apply(&mut net) {
        Ok(journal) => {
            let after = net.layer(0).expect("单层网络").trits().to_vec();
            journal.undo(&mut net);
            let revert = net.layer(0).expect("单层网络").trits().to_vec();
            assert_eq!(revert, before, "Journal::undo 没有回到补丁前的权重");
            (Some(after), Some(revert))
        }
        Err(_) => (None, None),
    }
}

/// 一条撤销用例：层夹具 + 有序编辑表 + Rust 侧应用后/撤销后的整层权重。
pub fn case(name: &str, spec: &LayerSpec, edits: &[(usize, usize, Trit)]) -> String {
    let (after, revert) = roundtrip(spec, edits);
    let list: Vec<String> = edits
        .iter()
        .map(|&(row, col, to)| format!("({row}, {col}, {})", lean_trit(to)))
        .collect();
    format!(
        "  {{ name := \"{name}\", {}, {},\n    edits := [{}],\n    afterW := {},\n    revertW := {} }}",
        spec.shape(),
        spec.body(),
        list.join(", "),
        option_trits(&after),
        option_trits(&revert)
    )
}

/// 渲染 `JournalCase` 结构与用例表。
pub fn render(cases: &[String]) -> String {
    let mut out = String::from(
        "\n/-- 一次补丁的 Rust 实跑：应用后的权重与 `Journal::undo` 之后的权重。\n\
         被拒时两者皆 `none`（整批校验失败，没有日志可撤）。 -/\n\
         structure JournalCase where\n  /-- 用例名。 -/\n  name : String\n  /-- 行数。 -/\n  rows : Nat\n  /-- 列数。 -/\n  cols : Nat\n  /-- 权重，行主序。 -/\n  w : List WTrit\n  /-- 偏置。 -/\n  b : List WTrit\n  /-- 补丁内容，按应用顺序。 -/\n  edits : List (Nat × Nat × WTrit)\n  /-- Rust 侧应用后的整层权重。 -/\n  afterW : Option (List WTrit)\n  /-- Rust 侧撤销后的整层权重（应等于原 `w`）。 -/\n  revertW : Option (List WTrit)\n  deriving DecidableEq, Repr\n\n\
         /-- Lean 重算日志并逆序撤销，与 Rust 实跑逐条比：应用结果、撤销结果都要一致。 -/\n\
         def JournalCase.agree (c : JournalCase) : Bool :=\n  \
         let L : WLayer := { rows := c.rows, cols := c.cols, w := c.w, b := c.b }\n  \
         let es : List TritEdit := c.edits.map (fun ⟨row, col, to⟩ => { row := row, col := col, to := to })\n  \
         match applyAllJ L es with\n  \
         | none => c.afterW == none && c.revertW == none\n  \
         | some p =>\n      \
         c.afterW == some p.1.w && c.revertW == some L.w &&\n        \
         (applyAll p.1 p.2.reverse).map (fun L0 => L0.w) == some L.w\n\n\
         /-- Rust 侧跑出来的撤销用例。 -/\ndef journalCases : List JournalCase := [\n",
    );
    out.push_str(&cases.join(",\n"));
    out.push_str("\n]\n");
    out
}
