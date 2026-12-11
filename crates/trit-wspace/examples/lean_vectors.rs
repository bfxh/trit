//! 生成 `lean/TritFormal/WspVectors.lean`：把 Rust 侧 `trit-wspace` 的真实编辑结果
//! 变成 Lean 能 `decide` 的向量。
//!
//! 用法：`cargo run --quiet --locked -p trit-wspace --example lean_vectors`
//! （`scripts/wsp_lean_align.py` 调用；`--write` 时把输出写回 Lean 文件）。
//!
//! 每条用例只做一件事：给定层形状、权重、偏置和一条 `SetTrit` / `SetBias`，
//! 打印 Patch 应用后的权重（或 `none` 表示越界被拒）。Lean 侧用
//! `WspCore.WLayer.setTrit` 重算并 `decide` 比对。
//!
//! 补丁段（`PatchCase`）则一次给多条 `SetTrit`：Rust 的 `Patch::apply` 先整批
//! 校验再逐条写，任何一条越界整批报错、不留半改状态；Lean 侧用
//! `WspPatch.applyAll` 重算并比对整层权重。

use trit_wspace::{Edit, Layer, Net, Patch, Trit};

fn lean_trit(t: Trit) -> &'static str {
    match t {
        Trit::Neg => ".neg",
        Trit::Zero => ".zero",
        Trit::Pos => ".pos",
    }
}

fn lean_trits(ts: &[Trit]) -> String {
    let body: Vec<&str> = ts.iter().map(|&t| lean_trit(t)).collect();
    format!("[{}]", body.join(", "))
}

fn i8s(ts: &[Trit]) -> Vec<i8> {
    ts.iter().map(|&t| t.to_i8()).collect()
}

/// 一层的固定形状与内容：`(rows, cols, w, b)`。
struct LayerSpec {
    rows: usize,
    cols: usize,
    w: Vec<i8>,
    b: Vec<i8>,
}

impl LayerSpec {
    fn net(&self) -> Net {
        let layer = Layer::new(self.rows, self.cols, &self.w, &self.b).expect("夹具层必须合法");
        Net::new(vec![layer]).expect("夹具网络必须合法")
    }

    fn shape(&self) -> String {
        format!("rows := {}, cols := {}", self.rows, self.cols)
    }

    fn body(&self) -> String {
        let w: Vec<Trit> = self.w.iter().map(|&v| Trit::from_i8(v).unwrap()).collect();
        let b: Vec<Trit> = self.b.iter().map(|&v| Trit::from_i8(v).unwrap()).collect();
        format!("w := {}, b := {}", lean_trits(&w), lean_trits(&b))
    }
}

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

fn option_trits(value: &Option<Vec<Trit>>) -> String {
    match value {
        Some(ts) => format!("some {}", lean_trits(ts)),
        None => "none".to_string(),
    }
}

/// 把一组 `(row, col, to)` 打成一条补丁，真跑 `Patch::apply`。
/// `None` 表示整批被拒（至少一条越界），不是“部分应用”。
fn patch_apply(spec: &LayerSpec, edits: &[(usize, usize, Trit)]) -> Option<Vec<Trit>> {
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

fn patch_case(name: &str, spec: &LayerSpec, edits: &[(usize, usize, Trit)]) -> String {
    let w = patch_apply(spec, edits);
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

#[allow(clippy::too_many_arguments)]
fn case(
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

fn main() {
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

    let cases = [
        case("set_trit_corner", &wide, 0, 0, Trit::Pos, 0, Trit::Neg),
        case("set_trit_inner", &wide, 1, 2, Trit::Neg, 1, Trit::Zero),
        case("set_trit_col_oob", &wide, 0, 3, Trit::Pos, 0, Trit::Pos),
        case("set_trit_row_oob", &wide, 2, 0, Trit::Pos, 2, Trit::Pos),
        case("set_trit_narrow", &narrow, 2, 0, Trit::Pos, 0, Trit::Pos),
    ];

    let patch_cases = [
        patch_case("patch_two_hits", &wide, &[(0, 0, Trit::Pos), (1, 2, Trit::Neg)]),
        patch_case("patch_same_cell", &wide, &[(0, 1, Trit::Pos), (0, 1, Trit::Neg)]),
        patch_case("patch_oob_second", &wide, &[(0, 0, Trit::Neg), (0, 3, Trit::Pos)]),
        patch_case("patch_oob_first", &wide, &[(5, 0, Trit::Pos), (0, 0, Trit::Neg)]),
        patch_case(
            "patch_oob_middle",
            &wide,
            &[(0, 0, Trit::Pos), (3, 0, Trit::Zero), (1, 1, Trit::Neg)],
        ),
        patch_case("patch_empty", &wide, &[]),
        patch_case(
            "patch_narrow_full",
            &narrow,
            &[(0, 0, Trit::Neg), (1, 0, Trit::Zero), (2, 0, Trit::Pos)],
        ),
        patch_case(
            "patch_narrow_oob",
            &narrow,
            &[(2, 0, Trit::Pos), (2, 1, Trit::Pos)],
        ),
    ];

    println!(
        "/-\n自动生成，勿手改：`python3 scripts/wsp_lean_align.py --write`\n\
         来源：`crates/trit-wspace/examples/lean_vectors.rs`（真跑 `Patch::apply`）\n-/\n\
         import TritFormal.WspCore\nimport TritFormal.WspPatch\n\nnamespace WspVectors\n\nopen WTrit\n\n\
         /-- 一条 `SetTrit` + 一条 `SetBias` 的 Rust 侧结果。`none` 表示越界被拒。 -/\n\
         structure Case where\n  /-- 用例名。 -/\n  name : String\n  /-- 行数。 -/\n  rows : Nat\n  /-- 列数。 -/\n  cols : Nat\n  /-- 权重，行主序。 -/\n  w : List WTrit\n  /-- 偏置。 -/\n  b : List WTrit\n  /-- 权重行号。 -/\n  row : Nat\n  /-- 权重列号。 -/\n  col : Nat\n  /-- 目标权重。 -/\n  to : WTrit\n  /-- Rust 侧写权重后的整层权重。 -/\n  expectedW : Option (List WTrit)\n  /-- 偏置行号。 -/\n  biasRow : Nat\n  /-- 目标偏置。 -/\n  biasTo : WTrit\n  /-- Rust 侧写偏置后的整层偏置。 -/\n  expectedB : Option (List WTrit)\n  deriving DecidableEq, Repr\n\n\
         /-- Lean 模型重算，与 Rust 期望逐字段比。 -/\n\
         def Case.agree (c : Case) : Bool :=\n  \
         let L : WLayer := {{ rows := c.rows, cols := c.cols, w := c.w, b := c.b }}\n  \
         (c.expectedW == (L.setTrit c.row c.col c.to).map (fun L' => L'.w)) &&\n  \
         (c.expectedB == (L.setBias c.biasRow c.biasTo).map (fun L' => L'.b))\n\n\
         /-- Rust 侧 `Trit::sign_of` 的整数读数：`(输入, 输出的 i8)`。 -/\n\
         def signCases : List (Int × Int) := ["
    );

    let inputs: [i32; 7] = [-9, -1, 0, 1, 4, 127, -128];
    let rows: Vec<String> = inputs
        .iter()
        .map(|&n| format!("({n}, {})", Trit::sign_of(n).to_i8()))
        .collect();
    println!("{}]", rows.join(", "));

    println!("\n/-- Rust 侧跑出来的用例。 -/\ndef cases : List Case := [");
    println!("{}", cases.join(",\n"));
    println!("\n]");

    println!(
        "\n/-- 一条补丁（多条 `SetTrit` 顺序应用）在 Rust 侧的结果。\n\
         `none` 表示整批被拒：任何一条越界都不写，不存在半改状态。 -/\n\
         structure PatchCase where\n  /-- 用例名。 -/\n  name : String\n  /-- 行数。 -/\n  rows : Nat\n  /-- 列数。 -/\n  cols : Nat\n  /-- 权重，行主序。 -/\n  w : List WTrit\n  /-- 偏置。 -/\n  b : List WTrit\n  /-- 补丁内容，按应用顺序。 -/\n  edits : List (Nat × Nat × WTrit)\n  /-- Rust 侧整批应用后的整层权重。 -/\n  expectedW : Option (List WTrit)\n  deriving DecidableEq, Repr\n\n\
         /-- Lean `WspPatch.applyAll` 重算整批结果，与 Rust 逐条比。 -/\n\
         def PatchCase.agree (c : PatchCase) : Bool :=\n  \
         let L : WLayer := {{ rows := c.rows, cols := c.cols, w := c.w, b := c.b }}\n  \
         let es : List TritEdit := c.edits.map (fun ⟨row, col, to⟩ => {{ row := row, col := col, to := to }})\n  \
         c.expectedW == (applyAll L es).map (fun L' => L'.w)\n"
    );

    println!("\n/-- Rust 侧跑出来的补丁用例。 -/\ndef patchCases : List PatchCase := [");
    println!("{}", patch_cases.join(",\n"));
    println!("\n]");

    println!(
        "\n/-- 补丁事务与 Rust 一致：越界整批 `none`，在界整批写成功。 -/\n\
         theorem patch_agree : patchCases.all PatchCase.agree = true := by decide\n\n\
         /-- 模型与 Rust 向量逐条一致：`decide` 穷举这些有限用例。 -/\n\
         theorem vectors_agree : cases.all Case.agree = true := by decide\n\n\
         /-- `signOf` 的整数读数与 Rust `sign_of` 一致。 -/\n\
         theorem sign_agree :\n    \
         signCases.all (fun (n, r) => WTrit.toInt (WTrit.signOf n) == r) = true := by\n  decide\n\n\
         end WspVectors"
    );
}
