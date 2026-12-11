//! 补丁向量段：一次多条 `SetTrit`，真跑 `Patch::apply`（整批校验，越界整批拒绝）。

use trit_wspace::{Edit, Patch, Trit};

use crate::model::{LayerSpec, lean_trit, option_trits};

/// 把一组 `(row, col, to)` 打成一条补丁并应用；`None` 表示整批被拒。
fn apply(spec: &LayerSpec, edits: &[(usize, usize, Trit)]) -> Option<Vec<Trit>> {
    let mut net = spec.net();
    let edits: Vec<Edit> = edits
        .iter()
        .map(|&(row, col, to)| Edit::SetTrit {
            layer: 0,
            row,
            col,
            to,
        })
        .collect();
    Patch::new(edits).apply(&mut net).ok()?;
    Some(net.layer(0).expect("单层网络").trits().to_vec())
}

/// 一条补丁用例：层夹具 + 有序编辑表 + Rust 侧整层权重。
pub fn case(name: &str, spec: &LayerSpec, edits: &[(usize, usize, Trit)]) -> String {
    let w = apply(spec, edits);
    let list: Vec<String> = edits
        .iter()
        .map(|&(row, col, to)| format!("({row}, {col}, {})", lean_trit(to)))
        .collect();
    format!(
        "  {{ name := \"{name}\", {}, {},\n    edits := [{}],\n    expectedW := {} }}",
        spec.shape(),
        spec.body(),
        list.join(", "),
        option_trits(&w)
    )
}

/// 渲染 `PatchCase` 结构与用例表。
pub fn render(cases: &[String]) -> String {
    let mut out = String::from(
        "\n/-- 一条补丁（多条 `SetTrit` 顺序应用）在 Rust 侧的结果。\n\
         `none` 表示整批被拒：任何一条越界都不写，不存在半改状态。 -/\n\
         structure PatchCase where\n  /-- 用例名。 -/\n  name : String\n  /-- 行数。 -/\n  rows : Nat\n  /-- 列数。 -/\n  cols : Nat\n  /-- 权重，行主序。 -/\n  w : List WTrit\n  /-- 偏置。 -/\n  b : List WTrit\n  /-- 补丁内容，按应用顺序。 -/\n  edits : List (Nat × Nat × WTrit)\n  /-- Rust 侧整批应用后的整层权重。 -/\n  expectedW : Option (List WTrit)\n  deriving DecidableEq, Repr\n\n\
         /-- Lean `WspPatch.applyAll` 重算整批结果，与 Rust 逐条比。 -/\n\
         def PatchCase.agree (c : PatchCase) : Bool :=\n  \
         let L : WLayer := { rows := c.rows, cols := c.cols, w := c.w, b := c.b }\n  \
         let es : List TritEdit := c.edits.map (fun ⟨row, col, to⟩ => { row := row, col := col, to := to })\n  \
         c.expectedW == (applyAll L es).map (fun L' => L'.w)\n\n\
         /-- Rust 侧跑出来的补丁用例。 -/\ndef patchCases : List PatchCase := [\n",
    );
    out.push_str(&cases.join(",\n"));
    out.push_str("\n]\n");
    out
}

/// 补丁用例表：全在界 / 同格连写 / 越界在首/中/尾 / 空补丁 / 窄层。
pub fn cases(wide: &LayerSpec, narrow: &LayerSpec) -> Vec<String> {
    vec![
        case(
            "patch_two_hits",
            wide,
            &[(0, 0, Trit::Pos), (1, 2, Trit::Neg)],
        ),
        case(
            "patch_same_cell",
            wide,
            &[(0, 1, Trit::Pos), (0, 1, Trit::Neg)],
        ),
        case(
            "patch_oob_second",
            wide,
            &[(0, 0, Trit::Neg), (0, 3, Trit::Pos)],
        ),
        case(
            "patch_oob_first",
            wide,
            &[(5, 0, Trit::Pos), (0, 0, Trit::Neg)],
        ),
        case(
            "patch_oob_middle",
            wide,
            &[(0, 0, Trit::Pos), (3, 0, Trit::Zero), (1, 1, Trit::Neg)],
        ),
        case("patch_empty", wide, &[]),
        case(
            "patch_narrow_full",
            narrow,
            &[(0, 0, Trit::Neg), (1, 0, Trit::Zero), (2, 0, Trit::Pos)],
        ),
        case(
            "patch_narrow_oob",
            narrow,
            &[(2, 0, Trit::Pos), (2, 1, Trit::Pos)],
        ),
    ]
}
