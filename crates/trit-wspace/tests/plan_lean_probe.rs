//! Lean 向量探针回归：`lean_hidden_candidates` 返回带目标激活与得分的隐藏候选。
use trit_wspace::plan::{PlanOptions, lean_hidden_candidates};
use trit_wspace::{Layer, Net, Oracle, Trit};

#[test]
fn lean_probe_returns_hidden_candidates_with_scores() {
    use Trit::{Neg, Pos};
    let identity = Layer::new(2, 2, &[1, 0, 0, 1], &[0, 0]).expect("层有效");
    let output = Layer::new(1, 2, &[1, 1], &[0]).expect("层有效");
    let net = Net::new(vec![identity, output]).expect("网络有效");
    let inputs = vec![
        vec![Pos, Pos],
        vec![Pos, Neg],
        vec![Neg, Pos],
        vec![Neg, Neg],
    ];
    let outputs = vec![vec![Neg]; inputs.len()];
    let oracle = Oracle::new(inputs, outputs).expect("oracle 有效");
    let options = PlanOptions::default();

    let found = lean_hidden_candidates(&net, &oracle, &options, &[]).expect("探针可运行");
    assert_eq!(found.len(), 8, "两层全负目标应有 8 条去重候选");
    assert!(
        found
            .iter()
            .any(|(_, _, targets, score)| targets.len() == 4 && *score == 2),
        "候选得分应统计补丁后匹配输出层的样本数"
    );

    let skipped = lean_hidden_candidates(&net, &oracle, &options, &[(0, 0)]).expect("探针可运行");
    assert!(!skipped.is_empty(), "剩余行仍有候选");
    assert!(
        skipped
            .iter()
            .all(|(layer, row, _, _)| !(*layer == 0 && *row == 0)),
        "已使用的行不应再次出现在候选中"
    );
}
