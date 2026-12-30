//! 生成 `WspVectors.lean` 的 `PlanCandidates` 段：真跑 Rust `hidden_candidates`，
//! 与 Lean `PlanCandidates.hiddenCandidates` 逐例对拍候选列表（层号、行号、目标
//! 激活与分数）。
use trit_wspace::plan::{PlanOptions, lean_hidden_candidates};
use trit_wspace::{Layer, Net, Oracle, Trit};

fn layer(rows: usize, cols: usize, w: &[i8], b: &[i8]) -> Layer {
    Layer::new(rows, cols, w, b).expect("夹具层必须合法")
}

fn residual_layer(rows: usize, cols: usize, w: &[i8], b: &[i8]) -> Layer {
    layer(rows, cols, w, b).residual()
}

fn lean_trit(value: Trit) -> &'static str {
    match value {
        Trit::Neg => ".False",
        Trit::Zero => ".Unknown",
        Trit::Pos => ".True",
    }
}

fn lean_trits(values: &[Trit]) -> String {
    let body = values
        .iter()
        .map(|&value| lean_trit(value))
        .collect::<Vec<_>>()
        .join(", ");
    format!("[{body}]")
}

fn lean_layer(layer: &Layer) -> String {
    let rows = (0..layer.rows())
        .map(|row| lean_trits(layer.row(row).expect("行在界内")))
        .collect::<Vec<_>>()
        .join(", ");
    format!(
        "{{ rows := {}, cols := {}, w := [{}], b := {}, resid := {} }}",
        layer.rows(),
        layer.cols(),
        rows,
        lean_trits(layer.bias()),
        layer.is_residual()
    )
}

fn lean_samples(inputs: &[Vec<Trit>], outputs: &[Vec<Trit>]) -> String {
    inputs
        .iter()
        .zip(outputs)
        .map(|(input, output)| {
            format!(
                "{{ input := {}, output := {} }}",
                lean_trits(input),
                lean_trits(output)
            )
        })
        .collect::<Vec<_>>()
        .join(",\n    ")
}

struct CandidateFixture {
    name: &'static str,
    layers: Vec<Layer>,
    inputs: Vec<Vec<Trit>>,
    outputs: Vec<Vec<Trit>>,
    used: Vec<(usize, usize)>,
    max_branch: usize,
}

fn four_inputs() -> Vec<Vec<Trit>> {
    use Trit::{Neg, Pos};
    vec![
        vec![Pos, Pos],
        vec![Pos, Neg],
        vec![Neg, Pos],
        vec![Neg, Neg],
    ]
}

fn fixtures() -> Vec<CandidateFixture> {
    use Trit::{Neg, Pos};
    let inputs = four_inputs();
    let all_neg = vec![vec![Neg]; inputs.len()];
    let identity = layer(2, 2, &[1, 0, 0, 1], &[0, 0]);
    let output = layer(1, 2, &[1, 1], &[0]);
    let residual = residual_layer(2, 2, &[1, 1, 1, -1], &[0, 0]);
    let zero_layer = layer(2, 2, &[0, 0, 0, 0], &[0, 0]);
    vec![
        CandidateFixture {
            name: "candidates_two_layer_all_neg",
            layers: vec![identity.clone(), output.clone()],
            inputs: inputs.clone(),
            outputs: all_neg.clone(),
            used: Vec::new(),
            max_branch: 64,
        },
        CandidateFixture {
            name: "candidates_used_row0_truncated",
            layers: vec![identity.clone(), output.clone()],
            inputs: inputs.clone(),
            outputs: all_neg.clone(),
            used: vec![(0, 0)],
            max_branch: 3,
        },
        CandidateFixture {
            name: "candidates_residual_hidden",
            layers: vec![residual, output.clone()],
            inputs: inputs.clone(),
            outputs: vec![vec![Pos], vec![Neg], vec![Neg], vec![Pos]],
            used: Vec::new(),
            max_branch: 64,
        },
        CandidateFixture {
            name: "candidates_three_layers_order",
            layers: vec![identity.clone(), zero_layer, output.clone()],
            inputs: inputs.clone(),
            outputs: all_neg.clone(),
            used: Vec::new(),
            max_branch: 6,
        },
        CandidateFixture {
            name: "candidates_single_layer_empty",
            layers: vec![output],
            inputs,
            outputs: all_neg,
            used: Vec::new(),
            max_branch: 64,
        },
    ]
}

fn expected_rows(fixture: &CandidateFixture) -> String {
    let net = Net::new(fixture.layers.clone()).expect("夹具网络有效");
    let oracle =
        Oracle::new(fixture.inputs.clone(), fixture.outputs.clone()).expect("夹具 oracle 有效");
    let options = PlanOptions {
        max_branch: fixture.max_branch,
        ..PlanOptions::default()
    };
    let found =
        lean_hidden_candidates(&net, &oracle, &options, &fixture.used).expect("候选生成不报错");
    if fixture.name == "candidates_single_layer_empty" {
        assert!(found.is_empty(), "单层网络不应有隐藏候选");
    } else {
        assert!(!found.is_empty(), "用例 {} 应有隐藏候选", fixture.name);
    }
    let mut seen = std::collections::HashSet::new();
    for (layer, row, targets, score) in &found {
        assert!(
            seen.insert((*layer, *row, targets.clone())),
            "用例 {} 存在重复候选",
            fixture.name
        );
        assert_eq!(
            targets.len(),
            fixture.inputs.len(),
            "用例 {} 的 targets 长度应与样本数一致",
            fixture.name
        );
        assert!(*score <= targets.len() * 4, "分数上界应合理");
    }
    if fixture.name == "candidates_used_row0_truncated" {
        assert!(
            found
                .iter()
                .all(|(layer, row, _, _)| !(*layer == 0 && *row == 0))
        );
        assert!(found.len() <= fixture.max_branch);
    }
    found
        .iter()
        .map(|(layer, row, targets, score)| {
            format!(
                "{{ layer := {}, row := {}, targets := {}, score := {} }}",
                layer,
                row,
                lean_trits(targets),
                score
            )
        })
        .collect::<Vec<_>>()
        .join(",\n    ")
}

/// 生成 `WspVectors.lean` 的 `PlanCandidates` 段。
pub fn render() -> String {
    let rows = fixtures()
        .iter()
        .map(|fixture| {
            let used = fixture
                .used
                .iter()
                .map(|(layer, row)| format!("({layer}, {row})"))
                .collect::<Vec<_>>()
                .join(", ");
            let expected = expected_rows(fixture);
            format!(
                "  {{ name := \"{}\", layers := [{}], samples := [{}], used := [{}], \
                 maxBranch := {}, expected := [{}] }}",
                fixture.name,
                fixture
                    .layers
                    .iter()
                    .map(lean_layer)
                    .collect::<Vec<_>>()
                    .join(", "),
                lean_samples(&fixture.inputs, &fixture.outputs),
                used,
                fixture.max_branch,
                expected
            )
        })
        .collect::<Vec<_>>()
        .join(",\n");
    format!(
        "\nsection PlanCandidates\n\n\
         open TritFormal.WSP\n\
         open TritFormal.WSP.PlanVerify\n\
         open TritFormal.WSP.PlanCandidates\n\n\
         /-- 一个隐藏候选条目：层、行、逐样本目标与评分。 -/\n\
         structure CandidateItemCase where\n  layer : Nat\n  row : Nat\n  targets : List Trit\n  score : Nat\n  deriving DecidableEq\n\n\
         /-- 一组隐藏候选对拍用例。 -/\n\
         structure CandidateCase where\n  name : String\n  layers : List PlanLayerCase\n  samples : List PlanSampleCase\n  used : List (Nat × Nat)\n  maxBranch : Nat\n  expected : List CandidateItemCase\n  deriving DecidableEq\n\n\
         def CandidateCase.toNet (c : CandidateCase) : PlanNet :=\n  {{ layers := c.layers.map PlanLayerCase.toLayer }}\n\n\
         def CandidateCase.toSamples (c : CandidateCase) : List Sample :=\n  c.samples.map PlanSampleCase.toSample\n\n\
         /-- Lean `hiddenCandidates`（含激活收集、翻转模式、去重、评分、排序截断）与 Rust 一致。 -/\n\
         def CandidateCase.agree (c : CandidateCase) : Bool :=\n  let net := c.toNet\n  let samples := c.toSamples\n  let actual := hiddenCandidates net samples (mismatchIndices net samples) c.used c.maxBranch\n  let expected := c.expected.map fun e =>\n    ({{ layer := e.layer, row := e.row, targets := e.targets, score := e.score }} : HiddenCandidate)\n  decide (actual = expected)\n\n\
         /-- Rust 侧真跑 `hidden_candidates` 得到的候选表。 -/\n\
         def candidateCases : List CandidateCase := [\n{rows}\n]\n\n\
         /-- 隐藏候选生成与 Lean 模型逐例一致。 -/\n\
         theorem candidate_agree : candidateCases.all CandidateCase.agree = true := by decide\n\n\
         end PlanCandidates\n"
    )
}
