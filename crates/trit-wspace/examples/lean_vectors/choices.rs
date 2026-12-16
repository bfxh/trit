//! 生成 `WspVectors.lean` 的 `GaugeChoices` 段：把 Rust
//! `choices_at_min_layer_key` 的行表、预筛表、`(kept, skipped)` 逐分支对齐到
//! `WSPGaugeInlineScan.choicesAtMinLayerKey`。

#[path = "plan_deep.rs"]
mod plan_deep;
#[path = "plan_errors.rs"]
mod plan_errors;

use trit_wspace::gauge::lean_choices_probe;
use trit_wspace::{Layer, Trit};

struct ChoiceFixture {
    name: &'static str,
    rows: usize,
    cols: usize,
    w: Vec<Vec<Trit>>,
    b: Vec<Trit>,
}

fn layer(fixture: &ChoiceFixture) -> Layer {
    let flat: Vec<i8> = fixture
        .w
        .iter()
        .flatten()
        .map(|trit| trit.to_i8())
        .collect();
    let bias: Vec<i8> = fixture.b.iter().map(|trit| trit.to_i8()).collect();
    Layer::new(fixture.rows, fixture.cols, &flat, &bias).expect("choices 夹具层合法")
}

fn lean_trit(trit: Trit) -> &'static str {
    match trit {
        Trit::Neg => ".False",
        Trit::Zero => ".Unknown",
        Trit::Pos => ".True",
    }
}

fn lean_trits(trits: &[Trit]) -> String {
    let body = trits
        .iter()
        .map(|&trit| lean_trit(trit))
        .collect::<Vec<_>>()
        .join(", ");
    format!("[{body}]")
}

fn lean_int_list(values: &[i8]) -> String {
    let body = values
        .iter()
        .map(|value| value.to_string())
        .collect::<Vec<_>>()
        .join(", ");
    format!("[{body}]")
}

fn lean_int_lists(rows: &[Vec<i8>]) -> String {
    let body = rows
        .iter()
        .map(|row| lean_int_list(row))
        .collect::<Vec<_>>()
        .join(", ");
    format!("[{body}]")
}

fn lean_bools(values: &[bool]) -> String {
    let body = values
        .iter()
        .map(|value| value.to_string())
        .collect::<Vec<_>>()
        .join(", ");
    format!("[{body}]")
}

fn lean_nats(values: &[usize]) -> String {
    let body = values
        .iter()
        .map(|value| value.to_string())
        .collect::<Vec<_>>()
        .join(", ");
    format!("[{body}]")
}

fn fact(n: usize) -> usize {
    (1..=n).product::<usize>()
}

fn fixtures() -> Vec<ChoiceFixture> {
    use Trit::{Neg, Pos, Zero};
    vec![
        ChoiceFixture {
            name: "choices_1x1_pos",
            rows: 1,
            cols: 1,
            w: vec![vec![Pos]],
            b: vec![Zero],
        },
        ChoiceFixture {
            name: "choices_1x2_zero_tie",
            rows: 1,
            cols: 2,
            w: vec![vec![Zero, Zero]],
            b: vec![Zero],
        },
        ChoiceFixture {
            name: "choices_2x2_duplicate_rows",
            rows: 2,
            cols: 2,
            w: vec![vec![Pos, Zero], vec![Pos, Zero]],
            b: vec![Zero, Zero],
        },
        ChoiceFixture {
            name: "choices_2x2_row_bias",
            rows: 2,
            cols: 2,
            w: vec![vec![Pos, Zero], vec![Zero, Pos]],
            b: vec![Zero, Pos],
        },
        ChoiceFixture {
            name: "choices_2x3_varied",
            rows: 2,
            cols: 3,
            w: vec![vec![Pos, Zero, Neg], vec![Zero, Pos, Pos]],
            b: vec![Zero, Neg],
        },
        ChoiceFixture {
            name: "choices_3x2_duplicate_rows",
            rows: 3,
            cols: 2,
            w: vec![vec![Pos, Neg], vec![Zero, Zero], vec![Pos, Neg]],
            b: vec![Zero, Zero, Zero],
        },
        ChoiceFixture {
            name: "choices_3x3_zero_all_kept",
            rows: 3,
            cols: 3,
            w: vec![
                vec![Zero, Zero, Zero],
                vec![Zero, Zero, Zero],
                vec![Zero, Zero, Zero],
            ],
            b: vec![Zero, Zero, Zero],
        },
    ]
}

fn render_case(fixture: &ChoiceFixture) -> String {
    let rust_layer = layer(fixture);
    let (row_keys, allowed, kept, skipped) = lean_choices_probe(&rust_layer);
    let count = fact(fixture.rows) * (1usize << fixture.rows);
    assert_eq!(
        row_keys.len(),
        fixture.rows * 2,
        "{} 行表长度",
        fixture.name
    );
    assert_eq!(
        allowed.len(),
        fixture.rows * 2,
        "{} allowed 长度",
        fixture.name
    );
    assert!(!kept.is_empty(), "{} 至少保留一个候选", fixture.name);
    assert_eq!(skipped, count - kept.len(), "{} skipped 同式", fixture.name);
    let rows = fixture
        .w
        .iter()
        .map(|row| lean_trits(row))
        .collect::<Vec<_>>()
        .join(", ");
    format!(
        "  {{ name := \"{}\", layer := {{ rows := {}, cols := {}, w := [{}], b := {} }}, \
         rk := {}, allowed := {}, kept := {}, skipped := {} }}",
        fixture.name,
        fixture.rows,
        fixture.cols,
        rows,
        lean_trits(&fixture.b),
        lean_int_lists(&row_keys),
        lean_bools(&allowed),
        lean_nats(&kept),
        skipped
    )
}

/// 生成 `WspVectors.lean` 的 `GaugeChoices` 段。
pub fn render() -> String {
    let cases = fixtures()
        .iter()
        .map(render_case)
        .collect::<Vec<_>>()
        .join(",\n");
    format!(
        "\nsection GaugeChoices\n\n\
         open TritFormal.WSP\n\
         open TritFormal.WSP.CanonicalKey\n\
         open TritFormal.WSP.GaugeCandidate\n\
         open TritFormal.WSP.GaugeRowTable\n\
         open TritFormal.WSP.GaugeChoiceFast\n\n\
         /-- `choices_at_min_layer_key` 对拍层：只含 layerKey 会用到的字段。 -/\n\
         structure ChoiceLayerCase where\n  rows : Nat\n  cols : Nat\n  w : List (List Trit)\n  b : List Trit\n\n\
         def ChoiceLayerCase.toLayer (c : ChoiceLayerCase) : Layer :=\n  {{ rows := c.rows, cols := c.cols, w := c.w, b := c.b, s := [] }}\n\n\
         /-- 单层候选过滤的逐分支读数：行表、allowed 表、kept 与 skipped。 -/\n\
         structure ChoiceCase where\n  name : String\n  layer : ChoiceLayerCase\n  rk : List (List Int)\n  allowed : List Bool\n  kept : List Nat\n  skipped : Nat\n\n\
         /-- Lean 行表、预筛表与 `(kept, skipped)` 与 Rust 逐分支一致。 -/\n\
         def ChoiceCase.agree (c : ChoiceCase) : Bool :=\n  \
         let l := c.layer.toLayer\n  \
         decide (rowKeys l = c.rk) &&\n  \
         decide (rowAllowedTable l = c.allowed) &&\n  \
         decide (choicesAtMinLayerKeyFast l = (c.kept, c.skipped))\n\n\
         /-- Rust 侧真跑 `choices_at_min_layer_key` 得到的逐分支用例表。 -/\n\
         def choiceCases : List ChoiceCase := [\n{cases}\n]\n\n\
         /-- 首行预筛、行表最小值与 kept/skipped 与 Rust 逐例一致。 -/\n\
         theorem gauge_choices_agree : choiceCases.all ChoiceCase.agree = true := by decide\n\n\
         end GaugeChoices\n"
    ) + &plan_deep::render()
        + &plan_errors::render()
}
