//! 第四十轮红队：组合枚举工作量、repair 全候选与搜索预算护栏。

use trit_wspace::repair::{RepairOptions, repair};
use trit_wspace::{Layer, Net, Oracle, Trit, analyze};

fn small_repair_fixture() -> (Net, Oracle) {
    let net = Net::new(vec![Layer::new(1, 1, &[1], &[0]).expect("layer")]).expect("net");
    let oracle =
        Oracle::new(vec![vec![Trit::Pos]], vec![vec![Trit::Neg]]).expect("repair oracle");
    (net, oracle)
}

fn two_sample_oracle(width: usize) -> Oracle {
    let mut second = vec![Trit::Zero; width];
    second[0] = Trit::Pos;
    Oracle::new(
        vec![vec![Trit::Zero; width], second],
        vec![vec![Trit::Pos], vec![Trit::Neg]],
    )
    .expect("two-sample oracle")
}

#[test]
fn r165_pair_and_triple_combination_work_guard() {
    let small = Net::zeros(&[4, 4]).expect("small net");
    let small_oracle =
        Oracle::new(vec![vec![Trit::Zero; 4]], vec![vec![Trit::Zero; 4]]).expect("small oracle");
    let pairs = analyze::analyze_pairs(&small, &small_oracle, 1, usize::MAX).expect("small pairs");
    assert!(pairs.evaluated > 0);
    let triples =
        analyze::analyze_triples(&small, &small_oracle, 1, usize::MAX).expect("small triples");
    assert!(triples.evaluated > 0);

    let medium = Net::zeros(&[500, 1]).expect("medium net");
    let medium_oracle =
        Oracle::new(vec![vec![Trit::Zero; 500]], vec![vec![Trit::Pos]]).expect("medium oracle");
    let error = analyze::analyze_pairs(&medium, &medium_oracle, 1, usize::MAX)
        .expect_err("pair combination amplification must be rejected");
    assert!(
        error.to_string().contains("双编辑分析组合枚举计算量"),
        "{error}"
    );
    assert!(error.to_string().contains("超过上限"), "{error}");
    let error = analyze::analyze_triples(&medium, &medium_oracle, 1, usize::MAX)
        .expect_err("triple combination amplification must be rejected");
    assert!(
        error.to_string().contains("三编辑分析组合枚举计算量"),
        "{error}"
    );
    assert!(error.to_string().contains("超过上限"), "{error}");
}

#[test]
fn r166_repair_rejects_oversized_candidate_screening() {
    let (small, small_oracle) = small_repair_fixture();
    let found = repair(&small, &small_oracle, &RepairOptions::default())
        .expect("small repair")
        .expect("one edit must fix");
    assert_eq!(found.patch.len(), 1);

    let large = Net::zeros(&[8000, 1]).expect("large net");
    let oracle =
        Oracle::new(vec![vec![Trit::Zero; 8000]], vec![vec![Trit::Pos]]).expect("large oracle");
    let error = repair(&large, &oracle, &RepairOptions::default())
        .expect_err("oversized repair screening must be rejected");
    assert!(
        error.to_string().contains("精确修补全候选筛选计算量"),
        "{error}"
    );
    assert!(error.to_string().contains("超过上限"), "{error}");
}

#[test]
fn r167_repair_rejects_unbounded_search_budgets() {
    let (small, small_oracle) = small_repair_fixture();
    assert!(
        repair(&small, &small_oracle, &RepairOptions::default())
            .expect("small bfs repair")
            .is_some()
    );
    let beam_small = Net::zeros(&[20, 1]).expect("small beam net");
    let beam_small_oracle = two_sample_oracle(20);
    let small_options = RepairOptions {
        max_edits: 2,
        beam_width: 4,
        exhaustive_pairs: 0,
        ..RepairOptions::default()
    };
    repair(&beam_small, &beam_small_oracle, &small_options).expect("small beam repair");

    let bfs = Net::zeros(&[11, 1]).expect("bfs net");
    let bfs_oracle = Oracle::new(vec![vec![Trit::Zero; 11]], vec![vec![Trit::Pos]])
        .expect("bfs oracle");
    let options = RepairOptions {
        exhaustive_states: u64::MAX,
        ..RepairOptions::default()
    };
    let error = repair(&bfs, &bfs_oracle, &options)
        .expect_err("huge exhaustive_states must be rejected");
    assert!(
        error.to_string().contains("精确修补 BFS 搜索计算量"),
        "{error}"
    );
    assert!(error.to_string().contains("超过上限"), "{error}");

    let beam = Net::zeros(&[100, 1]).expect("beam net");
    let beam_oracle = two_sample_oracle(100);
    let options = RepairOptions {
        beam_width: usize::MAX,
        ..RepairOptions::default()
    };
    let error =
        repair(&beam, &beam_oracle, &options).expect_err("huge beam_width must be rejected");
    assert!(
        error.to_string().contains("精确修补束搜索计算量"),
        "{error}"
    );
    assert!(error.to_string().contains("超过上限"), "{error}");

    let pair = Net::zeros(&[500, 1]).expect("pair net");
    let pair_oracle = two_sample_oracle(500);
    let options = RepairOptions {
        max_edits: 2,
        exhaustive_pairs: usize::MAX,
        ..RepairOptions::default()
    };
    let error = repair(&pair, &pair_oracle, &options)
        .expect_err("huge exhaustive_pairs must be rejected");
    assert!(
        error.to_string().contains("精确修补半径二穷举计算量"),
        "{error}"
    );
    assert!(error.to_string().contains("超过上限"), "{error}");
}