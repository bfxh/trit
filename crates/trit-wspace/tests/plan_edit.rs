//! 证明携带的编辑计划：gauge 对齐、行级 margin 求解、隐藏层回推与证书复核。

use trit_wspace::plan::{
    PlanOptions, RowConstraint, RowSolveOptions, RowSolveOutcome, SignedPerm, align_gauge,
    plan_edits, row_output, solve_row, verify_plan,
};
use trit_wspace::{Layer, Net, Oracle, Trit};

fn pair(a: Trit, b: Trit) -> Vec<Trit> {
    vec![a, b]
}

fn permute_net(net: &Net, perms: &[SignedPerm]) -> Net {
    let mut prev = SignedPerm::identity(net.input_dim());
    let mut layers = Vec::new();
    for (index, layer) in net.layers().iter().enumerate() {
        let q = &perms[index];
        let mut trits = Vec::new();
        for target_row in 0..layer.rows() {
            let source_row = q.perm()[target_row];
            for target_col in 0..layer.cols() {
                let source_col = prev.perm()[target_col];
                let value = layer.trit(source_row, source_col).expect("范围内");
                let neg = q.flip()[target_row] ^ prev.flip()[target_col];
                trits.push(if neg { value.neg() } else { value }.to_i8());
            }
        }
        let mut bias = Vec::new();
        let mut scales = Vec::new();
        let mut mags = Vec::new();
        let has_mag = !layer.bias_f32().is_empty();
        for target_row in 0..layer.rows() {
            let source_row = q.perm()[target_row];
            let b = layer.bias_trit(source_row).expect("范围内");
            bias.push(if q.flip()[target_row] { b.neg() } else { b }.to_i8());
            scales.push(layer.scale(source_row).expect("范围内"));
            if has_mag {
                let m = layer.bias_f32()[source_row];
                mags.push(if q.flip()[target_row] { -m } else { m });
            }
        }
        let mut out = Layer::with_scales(layer.rows(), layer.cols(), &trits, &bias, scales)
            .expect("形状一致");
        if has_mag {
            out = out.with_bias_f32(mags).expect("幅度有限");
        }
        if layer.is_residual() {
            out = out.residual();
        }
        layers.push(out);
        prev = q.clone();
    }
    Net::new(layers).expect("网络有效")
}

fn gauge_source() -> Net {
    let hidden = Layer::with_scales(2, 2, &[1, 0, 0, -1], &[0, 1], vec![1.0, 2.0])
        .expect("形状一致")
        .with_bias_f32(vec![0.5, -1.5])
        .expect("幅度有限");
    let out = Layer::with_scales(1, 2, &[-1, 1], &[0], vec![1.0]).expect("形状一致");
    Net::new(vec![hidden, out]).expect("网络有效")
}

#[test]
fn gauge_alignment_recovers_signed_permutation_and_applies_back() {
    let from = gauge_source();
    let q0 = SignedPerm::new(vec![1, 0], vec![true, false]).expect("合法置换");
    let q1 = SignedPerm::identity(1);
    let to = permute_net(&from, &[q0.clone(), q1.clone()]);
    assert_ne!(from, to);
    let found = align_gauge(&from, &to)
        .expect("对齐不报错")
        .expect("存在对齐");
    assert_eq!(found.layers(), &[q0, q1]);
    assert_eq!(found.apply(&from).expect("可应用"), to);
    assert!(found.verify(&from, &to).expect("可校验"));
}

#[test]
fn gauge_alignment_respects_residual_coupling() {
    let residual_hidden = Layer::with_scales(2, 2, &[1, 0, 0, 1], &[0, 0], vec![1.0, 1.0])
        .expect("形状一致")
        .residual();
    let out = Layer::with_scales(1, 2, &[1, 0], &[0], vec![1.0]).expect("形状一致");
    let from = Net::new(vec![residual_hidden, out]).expect("网络有效");
    let identity = vec![SignedPerm::identity(2), SignedPerm::identity(1)];
    let same = permute_net(&from, &identity);
    assert!(align_gauge(&from, &same).expect("不报错").is_some());

    // 残差层的输入输出共用坐标：单独置换隐藏层行、下一层列不是合法 gauge。
    let broken = permute_net(
        &from,
        &[
            SignedPerm::new(vec![1, 0], vec![false, false]).expect("合法置换"),
            SignedPerm::identity(1),
        ],
    );
    assert!(align_gauge(&from, &broken).expect("不报错").is_none());

    // 普通隐藏层 -> 残差隐藏层 -> 输出层：同一个 Q 从普通层一路传到残差层。
    let plain = Layer::with_scales(2, 2, &[1, 0, 0, 1], &[0, 0], vec![1.0, 2.0]).expect("形状一致");
    let residual = Layer::with_scales(2, 2, &[1, 0, 0, -1], &[0, 1], vec![1.0, 1.0])
        .expect("形状一致")
        .residual();
    let out = Layer::with_scales(1, 2, &[1, 0], &[0], vec![1.0]).expect("形状一致");
    let from3 = Net::new(vec![plain, residual, out]).expect("网络有效");
    let q0 = SignedPerm::new(vec![1, 0], vec![false, false]).expect("合法置换");
    let to3 = permute_net(&from3, &[q0.clone(), q0.clone(), SignedPerm::identity(1)]);
    let found = align_gauge(&from3, &to3)
        .expect("不报错")
        .expect("存在对齐");
    assert_eq!(found.layers(), &[q0.clone(), q0, SignedPerm::identity(1)]);
    assert_eq!(found.apply(&from3).expect("可应用"), to3);
}

#[test]
fn row_solver_finds_minimal_edit_and_rejects_parallel_targets() {
    let layer = Layer::new(1, 2, &[1, 1], &[0]).expect("层有效");
    let constraints = vec![RowConstraint {
        input: vec![Trit::Pos, Trit::Pos],
        target: Trit::Neg,
    }];
    let outcome = solve_row(
        &layer,
        0,
        &constraints,
        &RowSolveOptions {
            max_changes: 3,
            max_nodes: 20_000,
        },
    )
    .expect("求解不报错");
    let RowSolveOutcome::Solved(solution) = outcome else {
        panic!("应当有解: {outcome:?}");
    };
    assert_eq!(solution.changed, 2);
    assert_eq!(
        row_output(
            &layer,
            0,
            &solution.new_weights,
            solution.new_bias,
            &constraints[0].input
        )
        .expect("可计算"),
        Trit::Neg
    );

    let one = Layer::new(1, 1, &[0], &[0]).expect("层有效");
    let conflict = vec![
        RowConstraint {
            input: vec![Trit::Pos],
            target: Trit::Pos,
        },
        RowConstraint {
            input: vec![Trit::Pos],
            target: Trit::Neg,
        },
    ];
    let outcome = solve_row(
        &one,
        0,
        &conflict,
        &RowSolveOptions {
            max_changes: 2,
            max_nodes: 20_000,
        },
    )
    .expect("求解不报错");
    assert!(matches!(outcome, RowSolveOutcome::Infeasible { .. }));
}

#[test]
fn row_solver_handles_residual_skip_semantics() {
    let layer = Layer::new(1, 1, &[1], &[0]).expect("层有效").residual();
    let constraints = vec![RowConstraint {
        input: vec![Trit::Pos],
        target: Trit::Zero,
    }];
    let outcome = solve_row(
        &layer,
        0,
        &constraints,
        &RowSolveOptions {
            max_changes: 2,
            max_nodes: 20_000,
        },
    )
    .expect("求解不报错");
    let RowSolveOutcome::Solved(solution) = outcome else {
        panic!("残差行应当有解: {outcome:?}");
    };
    assert_eq!(solution.changed, 1);
    assert_eq!(solution.new_weights, vec![Trit::Neg]);
    assert_eq!(
        row_output(
            &layer,
            0,
            &solution.new_weights,
            solution.new_bias,
            &constraints[0].input
        )
        .expect("可计算"),
        Trit::Zero
    );
}

#[test]
fn plan_solves_output_layer_and_verifies_certificate() {
    let net = Net::new(vec![Layer::new(1, 1, &[1], &[-1]).expect("层有效")]).expect("网络有效");
    let inputs = vec![vec![Trit::Pos], vec![Trit::Neg], vec![Trit::Zero]];
    let oracle = Oracle::new(
        inputs,
        vec![vec![Trit::Neg], vec![Trit::Neg], vec![Trit::Neg]],
    )
    .expect("oracle 有效");
    let plan = plan_edits(&net, &oracle, &PlanOptions::default())
        .expect("计划不报错")
        .expect("计划存在");
    assert_eq!(plan.steps.len(), 1);
    assert_eq!(plan.steps[0].layer, 0);
    assert_eq!(plan.steps[0].changed, 1);
    assert!(verify_plan(&net, &oracle, &plan).expect("可校验"));
    let mut fixed = net.clone();
    plan.patch.apply(&mut fixed).expect("补丁可应用");
    assert!(oracle.exact(&fixed).expect("可前向"));

    let mut tampered = plan.clone();
    tampered.steps[0].checks[0].preactivation += 1;
    assert!(!verify_plan(&net, &oracle, &tampered).expect("可校验"));
}

#[test]
fn plan_is_empty_when_already_exact() {
    let net = Net::new(vec![Layer::new(1, 1, &[1], &[-1]).expect("层有效")]).expect("网络有效");
    let inputs = vec![vec![Trit::Pos], vec![Trit::Neg], vec![Trit::Zero]];
    let outputs = inputs
        .iter()
        .map(|input| net.forward(input).expect("可前向"))
        .collect();
    let oracle = Oracle::new(inputs, outputs).expect("oracle 有效");
    let plan = plan_edits(&net, &oracle, &PlanOptions::default())
        .expect("计划不报错")
        .expect("计划存在");
    assert!(plan.steps.is_empty());
    assert!(plan.patch.is_empty());
    assert!(verify_plan(&net, &oracle, &plan).expect("可校验"));
}

#[test]
fn plan_solves_two_layer_net_at_output_layer() {
    let hidden = Layer::new(2, 2, &[1, 0, 0, 1], &[0, 0]).expect("层有效");
    let out_good = Layer::new(1, 2, &[1, 1], &[-1]).expect("层有效");
    let good = Net::new(vec![hidden.clone(), out_good]).expect("网络有效");
    let out_bad = Layer::new(1, 2, &[1, 0], &[-1]).expect("层有效");
    let bad = Net::new(vec![hidden, out_bad]).expect("网络有效");
    let inputs = vec![
        pair(Trit::Pos, Trit::Pos),
        pair(Trit::Pos, Trit::Neg),
        pair(Trit::Neg, Trit::Pos),
        pair(Trit::Neg, Trit::Neg),
    ];
    let outputs: Vec<Vec<Trit>> = inputs
        .iter()
        .map(|input| good.forward(input).expect("可前向"))
        .collect();
    let oracle = Oracle::new(inputs, outputs).expect("oracle 有效");
    let plan = plan_edits(&bad, &oracle, &PlanOptions::default())
        .expect("计划不报错")
        .expect("计划存在");
    assert!(!plan.steps.is_empty());
    assert!(plan.steps.iter().all(|s| s.layer == 1));
    assert!(verify_plan(&bad, &oracle, &plan).expect("可校验"));
    let mut fixed = bad.clone();
    plan.patch.apply(&mut fixed).expect("补丁可应用");
    assert!(oracle.exact(&fixed).expect("可前向"));
}

#[test]
fn plan_lifts_to_hidden_row_when_output_layer_is_infeasible() {
    let hidden_good = Layer::new(2, 2, &[1, 0, 1, 1], &[0, -1]).expect("层有效");
    let out = Layer::new(1, 2, &[1, 1], &[0]).expect("层有效");
    let good = Net::new(vec![hidden_good, out.clone()]).expect("网络有效");
    let hidden_bad = Layer::new(2, 2, &[1, 0, 0, 1], &[0, 0]).expect("层有效");
    let bad = Net::new(vec![hidden_bad, out]).expect("网络有效");
    let inputs = vec![
        pair(Trit::Pos, Trit::Pos),
        pair(Trit::Pos, Trit::Neg),
        pair(Trit::Neg, Trit::Pos),
        pair(Trit::Neg, Trit::Neg),
    ];
    let outputs: Vec<Vec<Trit>> = inputs
        .iter()
        .map(|input| good.forward(input).expect("可前向"))
        .collect();
    let oracle = Oracle::new(inputs, outputs).expect("oracle 有效");
    assert!(!oracle.exact(&bad).expect("可前向"));

    let plan = plan_edits(&bad, &oracle, &PlanOptions::default())
        .expect("计划不报错")
        .expect("回推应当找到计划");
    assert!(
        plan.steps.iter().any(|s| s.layer == 0),
        "必须改动隐藏层：{plan:?}"
    );
    assert!(verify_plan(&bad, &oracle, &plan).expect("可校验"));
    let mut fixed = bad.clone();
    plan.patch.apply(&mut fixed).expect("补丁可应用");
    assert!(oracle.exact(&fixed).expect("可前向"));
}
