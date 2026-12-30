//! 编辑计划的失败诊断、小网穷举对拍与随机健全性检查。

use trit_wspace::plan::{
    PlanFailureReason, PlanOptions, PlanOutcome, RowConstraint, RowSolveOptions, RowSolveOutcome,
    plan_edits, plan_edits_detailed, row_output, solve_row, verify_plan,
};
use trit_wspace::{Layer, Net, Oracle, Trit};

struct Rng(u64);

impl Rng {
    fn new(seed: u64) -> Self {
        Self(seed)
    }

    fn next(&mut self) -> u64 {
        self.0 = self
            .0
            .wrapping_mul(6_364_136_223_846_793_005)
            .wrapping_add(1_442_695_040_888_963_407);
        self.0
    }

    fn below(&mut self, bound: usize) -> usize {
        (self.next() >> 33) as usize % bound
    }

    fn trit(&mut self) -> Trit {
        [Trit::Neg, Trit::Zero, Trit::Pos][self.below(3)]
    }

    fn trits(&mut self, len: usize) -> Vec<Trit> {
        (0..len).map(|_| self.trit()).collect()
    }

    fn i8s(&mut self, len: usize) -> Vec<i8> {
        (0..len).map(|_| self.trit().to_i8()).collect()
    }
}

fn all_rows(cols: usize) -> Vec<(Vec<Trit>, Trit)> {
    let values = [Trit::Neg, Trit::Zero, Trit::Pos];
    let count = 3usize.pow((cols + 1) as u32);
    let mut rows = Vec::with_capacity(count);
    for index in 0..count {
        let mut code = index;
        let mut weights = Vec::with_capacity(cols);
        for _ in 0..cols {
            weights.push(values[code % 3]);
            code /= 3;
        }
        rows.push((weights, values[code % 3]));
    }
    rows
}

fn changed(left: &[Trit], left_bias: Trit, right: &[Trit], right_bias: Trit) -> usize {
    left.iter().zip(right).filter(|(a, b)| a != b).count() + usize::from(left_bias != right_bias)
}

fn brute_min(layer: &Layer, row: usize, constraints: &[RowConstraint]) -> Option<usize> {
    let old_weights = layer.row(row).expect("行存在").to_vec();
    let old_bias = layer.bias_trit(row).expect("偏置存在");
    let mut best = None;
    for (weights, bias) in all_rows(layer.cols()) {
        let ok = constraints.iter().all(|constraint| {
            row_output(layer, row, &weights, bias, &constraint.input).expect("可计算")
                == constraint.target
        });
        if !ok {
            continue;
        }
        let count = changed(&old_weights, old_bias, &weights, bias);
        best = Some(best.map_or(count, |current: usize| current.min(count)));
    }
    best
}

#[test]
fn diagnostics_distinguish_total_budget_row_budget_and_infeasible() {
    let net = Net::new(vec![Layer::new(1, 2, &[1, 1], &[0]).expect("层有效")]).expect("网络有效");
    let oracle =
        Oracle::new(vec![vec![Trit::Pos, Trit::Pos]], vec![vec![Trit::Neg]]).expect("oracle 有效");

    let zero_total = PlanOptions {
        max_total_nodes: 0,
        ..PlanOptions::default()
    };
    match plan_edits_detailed(&net, &oracle, &zero_total).expect("不报错") {
        PlanOutcome::Failed(failure) => {
            assert_eq!(failure.reason, PlanFailureReason::TotalBudgetExhausted);
            assert_eq!(failure.nodes, 0);
            assert_eq!(failure.mismatches, 1);
        }
        PlanOutcome::Solved(_) => panic!("总预算为 0 不应成功"),
    }

    let zero_row = PlanOptions {
        max_row_changes: 0,
        ..PlanOptions::default()
    };
    match plan_edits_detailed(&net, &oracle, &zero_row).expect("不报错") {
        PlanOutcome::Failed(failure) => {
            assert_eq!(
                failure.reason,
                PlanFailureReason::RowInfeasible {
                    layer: 0,
                    row: 0,
                    max_changes: 0,
                }
            );
            assert_eq!(failure.mismatches, 1);
            assert!(failure.nodes > 0);
        }
        PlanOutcome::Solved(_) => panic!("禁止改动时不应成功"),
    }

    let tight_row = PlanOptions {
        max_row_changes: 2,
        max_row_nodes: 1,
        max_total_nodes: 100,
        ..PlanOptions::default()
    };
    match plan_edits_detailed(&net, &oracle, &tight_row).expect("不报错") {
        PlanOutcome::Failed(failure) => {
            assert_eq!(
                failure.reason,
                PlanFailureReason::RowBudgetExhausted { layer: 0, row: 0 }
            );
            assert_eq!(failure.nodes, 1);
            assert_eq!(failure.mismatches, 1);
        }
        PlanOutcome::Solved(_) => panic!("单节点预算不应成功"),
    }
}

#[test]
fn diagnostics_classify_hidden_candidate_absence_and_exhaustion() {
    let hidden = Layer::new(1, 1, &[1], &[0]).expect("层有效");
    let out = Layer::new(1, 1, &[1], &[0]).expect("层有效");
    let net = Net::new(vec![hidden, out]).expect("网络有效");
    let oracle = Oracle::new(
        vec![vec![Trit::Pos], vec![Trit::Neg]],
        vec![vec![Trit::Pos], vec![Trit::Pos]],
    )
    .expect("oracle 有效");

    let no_branch = PlanOptions {
        max_row_changes: 0,
        max_hidden_edits: 1,
        max_branch: 0,
        ..PlanOptions::default()
    };
    match plan_edits_detailed(&net, &oracle, &no_branch).expect("不报错") {
        PlanOutcome::Failed(failure) => {
            assert_eq!(failure.reason, PlanFailureReason::NoHiddenCandidates);
            assert_eq!(failure.mismatches, 1);
        }
        PlanOutcome::Solved(_) => panic!("输出层无解且禁止候选不应成功"),
    }

    let exhausted = PlanOptions {
        max_row_changes: 0,
        max_hidden_edits: 1,
        max_branch: 8,
        ..PlanOptions::default()
    };
    match plan_edits_detailed(&net, &oracle, &exhausted).expect("不报错") {
        PlanOutcome::Failed(failure) => match failure.reason {
            PlanFailureReason::HiddenCandidatesExhausted { tried, budget_hits } => {
                assert!(tried > 0);
                assert_eq!(budget_hits, 0);
            }
            other => panic!("失败原因应为隐藏候选耗尽: {other:?}"),
        },
        PlanOutcome::Solved(_) => panic!("禁止输出层改动时不应成功"),
    }
}

#[test]
fn row_solver_matches_brute_force_on_small_layers() {
    let mut rng = Rng::new(0x5eed_2026_0001);
    for case in 0..120 {
        let (layer, row) = if case % 3 == 0 {
            let weights = rng.i8s(4);
            let bias = rng.i8s(2);
            let layer = Layer::new(2, 2, &weights, &bias)
                .expect("层有效")
                .residual();
            (layer, rng.below(2))
        } else {
            let weights = rng.i8s(2);
            let bias = rng.i8s(1);
            (Layer::new(1, 2, &weights, &bias).expect("层有效"), 0)
        };
        let sample_count = 1 + rng.below(3);
        let constraints: Vec<RowConstraint> = (0..sample_count)
            .map(|_| RowConstraint {
                input: rng.trits(2),
                target: rng.trit(),
            })
            .collect();
        let expected = brute_min(&layer, row, &constraints);
        let options = RowSolveOptions {
            max_changes: 3,
            max_nodes: 200_000,
        };
        let outcome = solve_row(&layer, row, &constraints, &options).expect("求解不报错");
        match expected {
            Some(min_changes) => {
                let RowSolveOutcome::Solved(solution) = outcome else {
                    panic!("穷举有解但求解器返回 {outcome:?}");
                };
                assert_eq!(solution.changed, min_changes);
                for constraint in &constraints {
                    assert_eq!(
                        row_output(
                            &layer,
                            row,
                            &solution.new_weights,
                            solution.new_bias,
                            &constraint.input
                        )
                        .expect("可计算"),
                        constraint.target
                    );
                }
            }
            None => assert!(
                matches!(outcome, RowSolveOutcome::Infeasible { .. }),
                "穷举无解但求解器返回 {outcome:?}"
            ),
        }
    }
}

#[test]
fn single_layer_plan_matches_brute_force() {
    let mut rng = Rng::new(0x5eed_2026_0002);
    let options = PlanOptions {
        max_row_changes: 3,
        max_row_nodes: 200_000,
        max_total_nodes: 2_000_000,
        max_hidden_edits: 0,
        max_branch: 4,
    };
    for _ in 0..100 {
        let weights = rng.i8s(2);
        let bias = rng.i8s(1);
        let layer = Layer::new(1, 2, &weights, &bias).expect("层有效");
        let net = Net::new(vec![layer.clone()]).expect("网络有效");
        let sample_count = 1 + rng.below(3);
        let inputs: Vec<Vec<Trit>> = (0..sample_count).map(|_| rng.trits(2)).collect();
        let targets: Vec<Trit> = (0..sample_count).map(|_| rng.trit()).collect();
        let outputs: Vec<Vec<Trit>> = targets.iter().map(|&target| vec![target]).collect();
        let oracle = Oracle::new(inputs.clone(), outputs).expect("oracle 有效");
        let constraints: Vec<RowConstraint> = inputs
            .into_iter()
            .zip(&targets)
            .map(|(input, &target)| RowConstraint { input, target })
            .collect();
        let expected = brute_min(&layer, 0, &constraints);
        let outcome = plan_edits_detailed(&net, &oracle, &options).expect("计划不报错");
        match expected {
            Some(min_changes) => {
                let PlanOutcome::Solved(plan) = outcome else {
                    panic!("穷举有解但计划失败: {outcome:?}");
                };
                assert_eq!(plan.steps.len(), usize::from(min_changes > 0));
                if min_changes > 0 {
                    assert_eq!(plan.steps[0].changed, min_changes);
                }
                assert!(verify_plan(&net, &oracle, &plan).expect("可复核"));
                let mut fixed = net.clone();
                plan.patch.apply(&mut fixed).expect("补丁可应用");
                assert!(oracle.exact(&fixed).expect("可前向"));
                assert_eq!(
                    plan_edits(&net, &oracle, &options).expect("计划不报错"),
                    Some(plan)
                );
            }
            None => {
                let PlanOutcome::Failed(failure) = outcome else {
                    panic!("穷举无解但计划成功: {outcome:?}");
                };
                assert_eq!(
                    failure.reason,
                    PlanFailureReason::RowInfeasible {
                        layer: 0,
                        row: 0,
                        max_changes: 3,
                    }
                );
                assert_eq!(failure.mismatches, oracle.loss(&net).expect("可计算"));
                assert!(
                    plan_edits(&net, &oracle, &options)
                        .expect("计划不报错")
                        .is_none()
                );
            }
        }
    }
}

#[test]
fn two_layer_plans_are_sound_and_diagnostics_consistent() {
    let mut rng = Rng::new(0x5eed_2026_0003);
    let options = PlanOptions {
        max_row_changes: 1,
        max_row_nodes: 2_000,
        max_total_nodes: 8_000,
        max_hidden_edits: 1,
        max_branch: 6,
    };
    let mut solved = 0usize;
    let mut failed = 0usize;
    for case in 0..80 {
        let hidden = if case % 2 == 0 {
            let weights = rng.i8s(4);
            let bias = rng.i8s(2);
            let layer = Layer::new(2, 2, &weights, &bias).expect("层有效");
            layer.residual()
        } else {
            let weights = rng.i8s(4);
            let bias = rng.i8s(2);
            Layer::new(2, 2, &weights, &bias).expect("层有效")
        };
        let out_weights = rng.i8s(2);
        let out_bias = rng.i8s(1);
        let out = Layer::new(1, 2, &out_weights, &out_bias).expect("层有效");
        let net = Net::new(vec![hidden, out]).expect("网络有效");
        let sample_count = 2 + rng.below(3);
        let inputs: Vec<Vec<Trit>> = (0..sample_count).map(|_| rng.trits(2)).collect();
        let outputs: Vec<Vec<Trit>> = (0..sample_count).map(|_| vec![rng.trit()]).collect();
        let oracle = Oracle::new(inputs, outputs).expect("oracle 有效");
        let outcome = plan_edits_detailed(&net, &oracle, &options).expect("计划不报错");
        match outcome {
            PlanOutcome::Solved(plan) => {
                solved += 1;
                assert!(plan.nodes <= options.max_total_nodes);
                assert!(
                    plan.steps
                        .iter()
                        .all(|step| step.changed <= options.max_row_changes)
                );
                assert!(verify_plan(&net, &oracle, &plan).expect("可复核"));
                let mut fixed = net.clone();
                plan.patch.apply(&mut fixed).expect("补丁可应用");
                assert!(oracle.exact(&fixed).expect("可前向"));
                assert_eq!(
                    plan_edits(&net, &oracle, &options).expect("计划不报错"),
                    Some(plan)
                );
            }
            PlanOutcome::Failed(failure) => {
                failed += 1;
                assert!(failure.nodes <= options.max_total_nodes);
                assert_eq!(failure.mismatches, oracle.loss(&net).expect("可计算"));
                assert!(!oracle.exact(&net).expect("可前向"));
                assert!(
                    plan_edits(&net, &oracle, &options)
                        .expect("计划不报错")
                        .is_none()
                );
            }
        }
    }
    assert!(solved > 0 && failed > 0, "随机样本没有覆盖成功与失败两支");
}
