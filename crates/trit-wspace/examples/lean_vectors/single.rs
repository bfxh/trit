//! 单编辑向量段：一条 `SetTrit` + 一条 `SetBias` 的 Rust 实跑结果。

use trit_wspace::{Edit, Patch, Trit};

use crate::model::{LayerSpec, i8s, lean_trit, option_trits};

fn set_trit(spec: &LayerSpec, row: usize, col: usize, to: Trit) -> Option<Vec<Trit>> {
    let mut net = spec.net();
    let edit = Edit::SetTrit {
        layer: 0,
        row,
        col,
        to,
    };
    Patch::new(vec![edit]).apply(&mut net).ok()?;
    Some(net.layer(0).expect("单层网络").trits().to_vec())
}

fn set_bias(spec: &LayerSpec, row: usize, to: Trit) -> Option<Vec<Trit>> {
    let mut net = spec.net();
    let edit = Edit::SetBias { layer: 0, row, to };
    Patch::new(vec![edit]).apply(&mut net).ok()?;
    Some(net.layer(0).expect("单层网络").bias().to_vec())
}

/// 一条用例：层夹具 + 一条 `SetTrit` + 一条 `SetBias` 的期望结果。
#[allow(clippy::too_many_arguments)]
pub fn case(
    name: &str,
    spec: &LayerSpec,
    row: usize,
    col: usize,
    to: Trit,
    bias_row: usize,
    bias_to: Trit,
) -> String {
    let w = set_trit(spec, row, col, to);
    let b = set_bias(spec, bias_row, bias_to);
    format!(
        "  {{ name := \"{name}\", {}, {},\n    row := {row}, col := {col}, to := {},\n    expectedW := {},\n    biasRow := {bias_row}, biasTo := {}, expectedB := {} }}",
        spec.shape(),
        spec.body(),
        lean_trit(to),
        option_trits(&w),
        lean_trit(bias_to),
        option_trits(&b)
    )
}

/// 渲染 `Case` 结构、`agree`、`signCases` 与用例表。
pub fn render(cases: &[String], sign_rows: &[String]) -> String {
    let mut out = String::from(
        "/-- 一条 `SetTrit` + 一条 `SetBias` 的 Rust 侧结果。`none` 表示越界被拒。 -/\n\
         structure Case where\n  /-- 用例名。 -/\n  name : String\n  /-- 行数。 -/\n  rows : Nat\n  /-- 列数。 -/\n  cols : Nat\n  /-- 权重，行主序。 -/\n  w : List WTrit\n  /-- 偏置。 -/\n  b : List WTrit\n  /-- 权重行号。 -/\n  row : Nat\n  /-- 权重列号。 -/\n  col : Nat\n  /-- 目标权重。 -/\n  to : WTrit\n  /-- Rust 侧写权重后的整层权重。 -/\n  expectedW : Option (List WTrit)\n  /-- 偏置行号。 -/\n  biasRow : Nat\n  /-- 目标偏置。 -/\n  biasTo : WTrit\n  /-- Rust 侧写偏置后的整层偏置。 -/\n  expectedB : Option (List WTrit)\n  deriving DecidableEq, Repr\n\n\
         /-- Lean 模型重算，与 Rust 期望逐字段比。 -/\n\
         def Case.agree (c : Case) : Bool :=\n  \
         let L : WLayer := { rows := c.rows, cols := c.cols, w := c.w, b := c.b }\n  \
         (c.expectedW == (L.setTrit c.row c.col c.to).map (fun L' => L'.w)) &&\n  \
         (c.expectedB == (L.setBias c.biasRow c.biasTo).map (fun L' => L'.b))\n\n\
         /-- Rust 侧 `Trit::sign_of` 的整数读数：`(输入, 输出的 i8)`。 -/\n\
         def signCases : List (Int × Int) := [",
    );
    out.push_str(&sign_rows.join(", "));
    out.push_str("]\n\n/-- Rust 侧跑出来的用例。 -/\ndef cases : List Case := [\n");
    out.push_str(&cases.join(",\n"));
    out.push_str("\n]\n");
    out
}

/// `sign_of` 的输入读数行：`(输入, 输出的 i8)`。
pub fn sign_rows(inputs: &[i32]) -> Vec<String> {
    inputs
        .iter()
        .map(|&n| format!("({n}, {})", Trit::sign_of(n).to_i8()))
        .collect()
}

/// 单编辑用例的层夹具与内容。
pub fn fixtures() -> (LayerSpec, LayerSpec) {
    let wide = LayerSpec {
        rows: 2,
        cols: 3,
        w: i8s(&[
            Trit::Neg,
            Trit::Zero,
            Trit::Pos,
            Trit::Pos,
            Trit::Neg,
            Trit::Zero,
        ]),
        b: i8s(&[Trit::Zero, Trit::Pos]),
    };
    let narrow = LayerSpec {
        rows: 3,
        cols: 1,
        w: i8s(&[Trit::Pos, Trit::Neg, Trit::Zero]),
        b: i8s(&[Trit::Neg, Trit::Zero, Trit::Pos]),
    };
    (wide, narrow)
}

/// 单编辑用例表。
pub fn cases(wide: &LayerSpec, narrow: &LayerSpec) -> Vec<String> {
    vec![
        case("set_trit_corner", wide, 0, 0, Trit::Pos, 0, Trit::Neg),
        case("set_trit_inner", wide, 1, 2, Trit::Neg, 1, Trit::Zero),
        case("set_trit_col_oob", wide, 0, 3, Trit::Pos, 0, Trit::Pos),
        case("set_trit_row_oob", wide, 2, 0, Trit::Pos, 2, Trit::Pos),
        case("set_trit_narrow", narrow, 2, 0, Trit::Pos, 0, Trit::Pos),
    ]
}
