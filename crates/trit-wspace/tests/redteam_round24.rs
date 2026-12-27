//! 第二十四轮红队回归 R99–R103：组合预算、DARE scale 保留与层丢弃顺序、单位 λ 长度、trim 空票 panic。

use trit_wspace::analyze::{analyze_pairs, analyze_triples};
use trit_wspace::{
    Edit, Error, Layer, Net, Oracle, Patch, TaskVector, TrimOptions, TrimTop, Trit, dare_drop,
    dare_drop_layers, dare_drop_rows, merge_tasks_weighted_trim_report, scale_task_blocks,
    scale_task_rows,
};

fn one_layer(trit: i8, scale: f32) -> Net {
    Net::new(vec![
        Layer::with_scales(1, 1, &[trit], &[0], vec![scale]).expect("one layer"),
    ])
    .expect("one-layer net")
}

fn apply(net: &Net, patch: &Patch) -> Net {
    let mut work = net.clone();
    patch.apply(&mut work).expect("apply");
    work
}

#[test]
fn r99_analyze_budget_excludes_same_coordinate_combinations() {
    let pair_net = one_layer(0, 1.0);
    let pair_oracle = Oracle::new(vec![vec![Trit::Zero]], vec![vec![Trit::Zero]]).expect("oracle");
    let pairs = analyze_pairs(&pair_net, &pair_oracle, 0, 4).expect("4 个不同坐标对");
    assert_eq!(pairs.evaluated, 4);
    assert!(matches!(
        analyze_pairs(&pair_net, &pair_oracle, 0, 3),
        Err(Error::PairBudget {
            pairs: 4,
            limit: 3
        })
    ));

    let triple_net = Net::new(vec![
        Layer::new(2, 1, &[0, 0], &[0, 0]).expect("two rows"),
    ])
    .expect("net");
    let triple_oracle =
        Oracle::new(vec![vec![Trit::Zero]], vec![vec![Trit::Zero, Trit::Zero]]).expect("oracle");
    let triples = analyze_triples(&triple_net, &triple_oracle, 0, 32).expect("32 个不同坐标三元组");
    assert_eq!(triples.evaluated, 32);
    assert!(matches!(
        analyze_triples(&triple_net, &triple_oracle, 0, 31),
        Err(Error::CombinationBudget {
            depth: 3,
            combinations: 32,
            limit: 31
        })
    ));
}

#[test]
fn r100_dare_keeps_scale_diffs_and_checks_layer_keep_first() {
    let base = one_layer(0, 1.0);
    let tuned = one_layer(0, 2.0);
    let outcome = dare_drop(&base, &tuned, 0.0, 7).expect("rate zero full diff");
    assert_eq!(outcome.kept, 0);
    assert_eq!(outcome.dropped, 0);
    assert_eq!(outcome.rescaled_rows, 0);
    assert!(outcome.patch.edits().iter().any(|edit| matches!(
        edit,
        Edit::SetScale { layer: 0, row: 0, to } if to.to_bits() == 2.0f32.to_bits()
    )));
    assert_eq!(apply(&base, &outcome.patch).state_hash(), tuned.state_hash());

    let sparse = dare_drop(&base, &tuned, 0.5, 7).expect("scale-only row preserved unscaled");
    assert_eq!(sparse.kept, 0);
    assert_eq!(sparse.dropped, 0);
    assert_eq!(sparse.rescaled_rows, 0);
    assert!(sparse.patch.edits().iter().any(|edit| matches!(
        edit,
        Edit::SetScale { layer: 0, row: 0, to } if to.to_bits() == 2.0f32.to_bits()
    )));
    assert_eq!(apply(&base, &sparse.patch).state_hash(), tuned.state_hash());
    let full = one_layer(1, 2.0);
    let row_full = dare_drop_rows(&base, &full, 0.0, 7).expect("row rate zero full diff");
    assert_eq!(
        apply(&base, &row_full.patch)
            .layer(0)
            .and_then(|layer| layer.scale(0))
            .map(f32::to_bits),
        Some(2.0f32.to_bits())
    );
    let layer_full = dare_drop_layers(&base, &full, 0.0, 7).expect("layer rate zero full diff");
    assert_eq!(
        apply(&base, &layer_full.patch)
            .layer(0)
            .and_then(|layer| layer.scale(0))
            .map(f32::to_bits),
        Some(2.0f32.to_bits())
    );

    let normal_base = one_layer(0, 1.0);
    let normal_tuned = one_layer(1, 1.0);
    let drop_seed = (0..64u64)
        .find(|&seed| {
            dare_drop_layers(&normal_base, &normal_tuned, 0.5, seed)
                .is_ok_and(|outcome| outcome.dropped == 1 && outcome.kept == 0)
        })
        .expect("seed that drops the layer");
    let huge = one_layer(1, 3.0e38);
    let dropped = dare_drop_layers(&normal_base, &huge, 0.5, drop_seed)
        .expect("dropped layer must not rescale or overflow");
    assert_eq!(dropped.dropped, 1);
    assert_eq!(dropped.kept, 0);
    assert_eq!(dropped.rescaled_rows, 0);
    assert_eq!(
        apply(&normal_base, &dropped.patch)
            .layer(0)
            .and_then(|layer| layer.scale(0))
            .map(f32::to_bits),
        Some(3.0e38f32.to_bits())
    );

    let keep_seed = (0..64u64)
        .find(|&seed| {
            dare_drop_layers(&normal_base, &normal_tuned, 0.5, seed)
                .is_ok_and(|outcome| outcome.kept == 1 && outcome.dropped == 0)
        })
        .expect("seed that keeps the layer");
    assert!(matches!(
        dare_drop_layers(&normal_base, &huge, 0.5, keep_seed),
        Err(Error::InvalidScale { row: 0, .. })
    ));
}

#[test]
fn r101_scale_units_rejects_wrong_lambdas_for_empty_vector() {
    let net = Net::new(vec![
        Layer::new(2, 1, &[0, 0], &[0, 0]).expect("layer"),
    ])
    .expect("net");
    let empty = TaskVector::between(&net, &net).expect("empty task vector");
    let dims = [(2usize, 1usize)];
    let short = scale_task_rows(&empty, &[], &dims).expect_err("缺行 λ 必须报错");
    assert!(matches!(
        short,
        Error::Shape {
            what: "unit_lambdas",
            expected: 2,
            got: 0
        }
    ));
    let long = scale_task_rows(&empty, &[1.0, 1.0, 1.0], &dims).expect_err("多余 λ 必须报错");
    assert!(matches!(
        long,
        Error::Shape {
            what: "unit_lambdas",
            expected: 2,
            got: 3
        }
    ));
    assert!(
        scale_task_rows(&empty, &[1.0, 1.0], &dims)
            .expect("长度匹配")
            .edits()
            .is_empty()
    );
    let blocks = scale_task_blocks(&empty, &[1.0], &[(2, 2)], 2)
        .expect_err("2 行 × 1 块应有 2 个 λ");
    assert!(matches!(
        blocks,
        Error::Shape {
            what: "unit_lambdas",
            expected: 2,
            got: 1
        }
    ));
}

#[test]
fn r102_trim_keep_zero_available_is_not_panic() {
    let fraction = TrimOptions {
        top: Some(TrimTop::Fraction(1.0)),
        margin: 0.0,
    };
    assert_eq!(fraction.keep(0), 0);
    assert_eq!(fraction.keep(1), 1);
    let count = TrimOptions {
        top: Some(TrimTop::Count(0)),
        margin: 0.0,
    };
    assert_eq!(count.keep(0), 0);
    assert_eq!(count.keep(3), 0);
}

#[test]
fn r103_trim_count_zero_drops_vote_without_panic() {
    let base = one_layer(0, 1.0);
    let tuned = one_layer(1, 1.0);
    let task = TaskVector::between(&base, &tuned).expect("task");
    let options = TrimOptions {
        top: Some(TrimTop::Count(0)),
        margin: 0.0,
    };
    let (merged, report) =
        merge_tasks_weighted_trim_report(&base, &[task], &[1.0], &options).expect("trim");
    assert_eq!(report.voted(), 1);
    assert_eq!(report.dropped(), 1);
    assert_eq!(report.changed(), 0);
    assert_eq!(merged.state_hash(), base.state_hash());
}