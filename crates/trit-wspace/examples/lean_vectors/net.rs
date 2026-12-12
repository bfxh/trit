//! 前向向量段：两层网络真跑 `Net::new`（相邻层检查）与 `Net::forward`。
use crate::model::{LayerSpec, lean_trits};
use trit_wspace::{Net, Trit};

/// 两层网络的前向用例；输入长度不对时 Rust 返回 `Err`，Lean 侧记 `none`。
pub fn case(name: &str, a: &LayerSpec, b: &LayerSpec, inputs: &[&[Trit]]) -> String {
    let net = Net::new(vec![a.layer(), b.layer()]).expect("夹具网络必须首尾相接");
    let batch: Vec<Vec<Trit>> = inputs.iter().map(|x| x.to_vec()).collect();
    let row_ok: Option<Vec<Vec<Trit>>> = inputs.iter().map(|x| net.forward(x).ok()).collect();
    assert!(net.forward_batch(&batch).ok() == row_ok, "batch≠逐行");
    let expected: Vec<String> = inputs
        .iter()
        .map(|x| match net.forward(x).ok() {
            Some(v) => format!("some {}", lean_trits(&v)),
            None => "none".to_string(),
        })
        .collect();
    let ins: Vec<String> = inputs.iter().map(|x| lean_trits(x)).collect();
    format!(
        "  {{ name := \"{name}\",\n    l1 := {},\n    l2 := {},\n    hn := by decide,\n    inputs := [{}],\n    expected := [{}] }}",
        a.record(),
        b.record(),
        ins.join(", "),
        expected.join(", ")
    )
}
/// 渲染 `NetCase` 结构与用例表。
pub fn render(cases: &[String]) -> String {
    let mut out = String::from(
        "\n/-- 两层网络的前向用例：`Net::new` 真检查相接，`forward` 真跑。\n\
         输入长度不对时 Rust 返回 `Err`，这里记 `none`。 -/\n\
         structure NetCase where\n  /-- 用例名。 -/\n  name : String\n  /-- 首层。 -/\n  l1 : WLayer\n  /-- 次层。 -/\n  l2 : WLayer\n  /-- 相邻层相接的证明（`decide` 在字面量上成立）。 -/\n  hn : l1.rows = l2.cols\n  /-- 输入批次。 -/\n  inputs : List (List WTrit)\n  /-- 每个输入的 Rust 输出；`none` 表示长度不对。 -/\n  expected : List (Option (List WTrit))\n\n\
         /-- 把两层装成良构网络。 -/\n\
         def NetCase.net (c : NetCase) : WNet :=\n  \
         { head := c.l1, tail := [c.l2], chain := WChain.cons c.hn (WChain.nil c.l2) }\n\n\
         /-- Lean `forward` 重算每个输入，与 Rust 输出逐条比。 -/\n\
         def NetCase.agree (c : NetCase) : Bool :=\n  \
         c.inputs.map (fun x => c.net.forward x) == c.expected\n\n\
         /-- Rust 侧跑出来的前向用例。 -/\ndef netCases : List NetCase := [\n",
    );
    out.push_str(&cases.join(",\n"));
    out.push_str("\n]\n");
    out
}
/// 两层夹具：3 维输入 → 2 行隐层 → 1 行输出（相邻层 2 = 2）。
pub fn fixtures() -> (LayerSpec, LayerSpec) {
    let l1 = LayerSpec {
        rows: 2,
        cols: 3,
        w: crate::model::i8s(&[
            Trit::Pos,
            Trit::Neg,
            Trit::Zero,
            Trit::Neg,
            Trit::Zero,
            Trit::Pos,
        ]),
        b: crate::model::i8s(&[Trit::Neg, Trit::Pos]),
    };
    let l2 = LayerSpec {
        rows: 1,
        cols: 2,
        w: crate::model::i8s(&[Trit::Pos, Trit::Neg]),
        b: crate::model::i8s(&[Trit::Zero]),
    };
    (l1, l2)
}

/// 前向用例表：三值组合 + 一条输入长度不对的用例。
pub fn cases(l1: &LayerSpec, l2: &LayerSpec) -> Vec<String> {
    vec![
        case(
            "net_two_layers",
            l1,
            l2,
            &[
                &[Trit::Pos, Trit::Pos, Trit::Neg],
                &[Trit::Neg, Trit::Neg, Trit::Neg],
                &[Trit::Zero, Trit::Zero, Trit::Zero],
                &[Trit::Pos, Trit::Neg, Trit::Pos],
            ],
        ),
        case("net_input_short", l1, l2, &[&[Trit::Pos]]),
    ]
}
