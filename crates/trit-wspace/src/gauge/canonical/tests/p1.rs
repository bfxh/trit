use super::*;

#[test]
fn signed_permutation_enumeration_matches_index_order() {
    // 过滤阶段用游标枚举记编号，展开阶段用编号随机访问；两者顺序必须逐位一致，
    // 否则 kept 里的编号会指向别的候选。
    for rows in 0..=4usize {
        let materialized = signed_permutations(rows);
        let mut seen = Vec::new();
        for_each_signed_permutation(rows, |index, perm, signs| {
            assert_eq!(index, seen.len(), "rows={rows} 的编号应连续");
            seen.push((perm.to_vec(), signs.to_vec()));
            Ok(())
        })
        .unwrap();
        assert_eq!(seen, materialized, "rows={rows} 枚举顺序应与编号一致");
    }
}

#[test]
fn signed_permutation_cursor_matches_index_at_seven_rows() {
    // `for_each_signed_permutation` 是生产过滤用的游标，`signed_permutation_at`
    // 是展开阶段按 kept 编号复原的随机访问。7 行有 645_120 个候选，不整层
    // 物化：边枚举边逐位比对，避免测试自己占几十 MB。
    for rows in 0..=7usize {
        let count = signed_permutation_count(rows).unwrap();
        let mut visited = 0usize;
        for_each_signed_permutation(rows, |index, perm, signs| {
            assert_eq!(index, visited, "rows={rows} 的编号应连续");
            let (expected_perm, expected_signs) = signed_permutation_at(rows, index);
            assert_eq!(perm, expected_perm.as_slice(), "rows={rows} index={index}");
            assert_eq!(
                signs,
                expected_signs.as_slice(),
                "rows={rows} index={index}"
            );
            visited += 1;
            Ok(())
        })
        .unwrap();
        assert_eq!(visited, count, "rows={rows} 应枚举完整轨道");
    }
}

#[test]
fn prefix_pruning_matches_exhaustive_search_and_actually_prunes() {
    // Lean `WSPCanonicalSearch.visit_sound` 的锚点：下界剪枝与 incumbent 更新
    // 不丢更优叶；这里用全枚举对拍实际 `search` 的剪枝结果。
    let mut total_pruned = 0;
    for seed in 0u64..16 {
        let net = Net::random(&[3, 3, 3, 2], seed).unwrap();
        let mut stats = SearchStats::default();
        let pruned =
            canonicalize_impl(&net, &mut stats, usize::MAX, usize::MAX, usize::MAX).unwrap();
        let exhaustive = brute_force(&net).unwrap();
        assert_eq!(pruned.net, exhaustive, "seed {seed} 的剪枝结果应等于全枚举");
        assert_eq!(pruned.candidates, 2304, "seed {seed} 轨道大小");
        total_pruned += pruned.pruned;
    }
    assert!(total_pruned > 0, "前缀剪枝应实际发生");
}

#[test]
#[ignore = "manual four-row two-hidden-layer oracle; 147_456 leaf candidates"]
fn four_row_deep_filter_matches_exhaustive() {
    // 逐层最小键过滤在第二层也生效，这里用 4 行双隐层网（384² = 147_456 个
    // 叶候选）与全枚举逐位对拍，覆盖“首层键相同但列序不同”的分支。
    for seed in 0u64..4 {
        let net = Net::random(&[3, 4, 4, 2], seed).unwrap();
        let mut stats = SearchStats::default();
        let canonical = canonicalize_impl(
            &net,
            &mut stats,
            MAX_LAYER_CANDIDATES,
            MAX_SEARCH_NODES,
            MAX_SCAN_WORK,
        )
        .unwrap();
        let exhaustive = brute_force(&net).unwrap();
        assert_eq!(
            canonical.net, exhaustive,
            "seed {seed} 的逐层过滤结果应等于全枚举"
        );
        assert_eq!(canonical.candidates, 147_456, "seed {seed} 轨道大小");
    }
}

#[test]
#[ignore = "manual deep seven-row gauge invariance; ~1s per canonical net"]
fn deep_seven_row_filter_is_gauge_invariant() {
    // 7+6 和 7+7 没有可枚举的 oracle，用 gauge 不变性替代：若逐层最小键过滤
    // 丢掉过最小元，任意 gauge 变换后的规范形就会分叉。
    for arch in [[3, 7, 6, 2], [3, 7, 7, 2]] {
        let net = Net::random(&arch, 0).unwrap();
        let base = canonicalize(&net).unwrap();
        assert_eq!(canonicalize(&base).unwrap(), base, "{arch:?} 应幂等");
        for text in [
            "swap-adjacent 0",
            "swap-adjacent-row 1 3",
            "negate-row 1 5",
            "negate-row 0 2",
            "set-scale 0 4 2.5",
        ] {
            let mut moved = net.clone();
            GaugeRule::parse(text).unwrap().apply(&mut moved).unwrap();
            assert_eq!(
                canonicalize(&moved).unwrap(),
                base,
                "{arch:?} 规则 `{text}`"
            );
        }
    }
}

#[test]
fn node_budget_rejects_instead_of_falling_back() {
    let net = Net::random(&[3, 3, 3, 2], 1).unwrap();
    let mut stats = SearchStats::default();
    let err = canonicalize_impl(&net, &mut stats, usize::MAX, 1, usize::MAX).unwrap_err();
    assert!(matches!(err, Error::Wire(_)), "节点预算应报 Wire 错误");
    assert!(stats.nodes > 1, "预算检查应发生在递归搜索中");
}

#[test]
fn scan_budget_rejects_instead_of_falling_back() {
    // Lean `WSPGaugeInlineScan.scanChoicesAllowedBounded_eq_none_iff` 的锚点：
    // 预算不足时返回拒绝，不返回部分扫描结果。
    let net = Net::random(&[3, 7, 2], 0).unwrap();
    let mut stats = SearchStats::default();
    let err = canonicalize_impl(&net, &mut stats, usize::MAX, usize::MAX, 1000).unwrap_err();
    match err {
        Error::Wire(message) => {
            assert!(
                message.contains("扫描"),
                "错误信息应说明扫描预算：{message}"
            )
        }
        other => panic!("扫描预算应报 Wire 错误，实际 {other:?}"),
    }
    assert!(stats.scanned > 1000, "扫描计数应已超过预算");
}

#[test]
fn bounded_success_returns_the_unbounded_result() {
    // 预算契约的 Rust 锚点：把无界搜索实测出的节点数/扫描量当预算，恰好够
    // 就必须成功、且与无界搜索逐位相同；少一格就必须报错，不能返回另一个网。
    // Lean `WSPCanonicalSearch.visit_some` 对应“已有 incumbent 时不会静默返回
    // `none`”，所以唯一的失败源应是预算，而不是搜索本身；
    // `visitBounded_result_eq_visit` 进一步保证成功返回的结果与无界 `visit` 相同；
    // `visitBounded_exists_of_nodes_le` 给出“预算够必成功”的 Lean 对应。
    for shape in [
        &[3usize, 3, 3, 2][..],
        &[3, 4, 3, 2],
        &[3, 4, 2],
        &[3, 5, 2],
    ] {
        for seed in 0u64..3 {
            let net = Net::random(shape, seed).unwrap();
            let mut wide = SearchStats::default();
            let unbounded =
                canonicalize_impl(&net, &mut wide, usize::MAX, usize::MAX, usize::MAX).unwrap();

            let mut tight = SearchStats::default();
            let bounded =
                canonicalize_impl(&net, &mut tight, usize::MAX, wide.nodes, wide.scanned).unwrap();
            assert_eq!(
                bounded.net, unbounded.net,
                "{shape:?} seed {seed}: 预算够时的结果必须与无界搜索一致"
            );
            assert_eq!(
                tight.nodes, wide.nodes,
                "{shape:?} seed {seed}: 节点数应相同"
            );
            assert_eq!(
                tight.scanned, wide.scanned,
                "{shape:?} seed {seed}: 扫描量应相同"
            );
            assert_eq!(
                tight.bounded, wide.bounded,
                "{shape:?} seed {seed}: 层下界剪枝计数应相同"
            );

            let mut replayed = net.clone();
            bounded.rule.apply(&mut replayed).unwrap();
            assert_eq!(replayed, bounded.net, "{shape:?} seed {seed}: 规则重放");

            let mut short = SearchStats::default();
            assert!(
                canonicalize_impl(&net, &mut short, usize::MAX, wide.nodes - 1, usize::MAX)
                    .is_err(),
                "{shape:?} seed {seed}: 节点预算少一格应报错"
            );
            let mut short = SearchStats::default();
            assert!(
                canonicalize_impl(&net, &mut short, usize::MAX, usize::MAX, wide.scanned - 1)
                    .is_err(),
                "{shape:?} seed {seed}: 扫描预算少一格应报错"
            );
        }
    }
}

#[test]
fn single_layer_budget_rejects_nine_rows_before_searching() {
    // 产品边界：9 行单层的候选数是 185_794_560，超过 `MAX_LAYER_CANDIDATES`
    // （12_000_000），`canonicalize` 明确拒绝，错误信息带层号、候选数与上限。
    // 8 行单层的 10_321_920 仍在界内，由
    // `canonicalize_accepts_eight_hidden_rows_under_budgets` 覆盖。
    let net = Net::random(&[3, 9, 2], 0).unwrap();
    let mut stats = SearchStats::default();
    let err = canonicalize_impl(
        &net,
        &mut stats,
        MAX_LAYER_CANDIDATES,
        MAX_SEARCH_NODES,
        MAX_SCAN_WORK,
    )
    .unwrap_err();
    match err {
        Error::Wire(message) => {
            assert!(
                message.contains("185794560"),
                "错误信息应带候选数：{message}"
            );
            assert!(message.contains("12000000"), "错误信息应带上限：{message}");
            assert!(message.contains("第 0 层"), "错误信息应带层号：{message}");
            assert!(
                message.contains("单层上限"),
                "错误信息应说明边界：{message}"
            );
        }
        other => panic!("单层候选超限应报 Wire 错误，实际 {other:?}"),
    }
    assert_eq!(stats.nodes, 0, "超限应在开始搜索之前拒绝");
}

#[test]
fn sibling_state_dedup_matches_exhaustive_search() {
    let row = [1, 0, -1];
    let mut weights = Vec::new();
    for _ in 0..5 {
        weights.extend_from_slice(&row);
    }
    let net = Net::new(vec![
        crate::net::Layer::new(5, 3, &weights, &[0; 5]).unwrap(),
        crate::net::Layer::new(2, 5, &[0; 10], &[0; 2]).unwrap(),
    ])
    .unwrap();

    let mut stats = SearchStats::default();
    let canonical = canonicalize_impl(
        &net,
        &mut stats,
        MAX_CANDIDATES,
        MAX_SEARCH_NODES,
        MAX_SCAN_WORK,
    )
    .unwrap();
    let exhaustive = brute_force(&net).unwrap();
    assert_eq!(canonical.net, exhaustive, "去重结果应等于全枚举");
    assert_eq!(canonical.candidates, 3840, "5 行单隐藏层轨道大小");
    assert!(canonical.deduped > 0, "重复行应触发兄弟状态去重");
}

#[test]
fn identical_hidden_rows_still_need_their_own_subtree() {
    // 负结果登记：不能用“同内容行互换得到同一层”在枚举阶段做去重。
    // `swap-adjacent-row k r` 换第 k 层第 r/r+1 行的同时，会把第 k+1 层的
    // 第 r/r+1 列一起换（`gauge.rs` 的 `SwapAdjacentRow` 分支）；同内容行让第
    // k 层逐位不变，但下一层这两列通常不同，所以两个候选得到的网络并不相同、
    // 子树不能合并。试过在 `choices_at_min_layer_key` 里按“同类行号递增”只留
    // 代表，`prefix_pruning_matches_exhaustive_search_and_actually_prunes`
    // 在 seed 15 上立刻给出不同的最小元——这里把机制钉成一个常驻测试。
    let row = [1, 0, -1];
    let mut weights = Vec::new();
    for _ in 0..6 {
        weights.extend_from_slice(&row);
    }
    let mut outgoing = Vec::new();
    for _ in 0..3 {
        outgoing.extend_from_slice(&[1, -1, 0, 1, -1, 0]);
    }
    let net = Net::new(vec![
        crate::net::Layer::new(6, 3, &weights, &[0; 6]).unwrap(),
        crate::net::Layer::new(3, 6, &outgoing, &[0; 3]).unwrap(),
        crate::net::Layer::new(2, 3, &[0; 6], &[0; 2]).unwrap(),
    ])
    .unwrap();

    let mut swapped = net.clone();
    GaugeRule::SwapAdjacentRow { layer: 0, row: 0 }
        .apply(&mut swapped)
        .unwrap();
    assert_eq!(
        net.layer(0).unwrap(),
        swapped.layer(0).unwrap(),
        "同内容行换位后本层应逐位不变"
    );
    assert_ne!(
        net.layer(1).unwrap(),
        swapped.layer(1).unwrap(),
        "下一层对应两列被一起换掉"
    );
    assert_ne!(
        net_key(&net),
        net_key(&swapped),
        "整网键因此不同，不能把这类候选当作重复而跳过"
    );
}

#[test]
fn repeated_six_row_net_is_exact_under_node_budget() {
    let row = [1, 0, -1];
    let mut weights = Vec::new();
    for _ in 0..6 {
        weights.extend_from_slice(&row);
    }
    let mut outgoing = Vec::new();
    for _ in 0..3 {
        outgoing.extend_from_slice(&[1, -1, 0, 1, -1, 0]);
    }
    let net = Net::new(vec![
        crate::net::Layer::new(6, 3, &weights, &[0; 6]).unwrap(),
        crate::net::Layer::new(3, 6, &outgoing, &[0; 3]).unwrap(),
        crate::net::Layer::new(2, 3, &[0; 6], &[0; 2]).unwrap(),
    ])
    .unwrap();

    let mut stats = SearchStats::default();
    let canonical = canonicalize_impl(
        &net,
        &mut stats,
        MAX_CANDIDATES,
        MAX_SEARCH_NODES,
        MAX_SCAN_WORK,
    )
    .unwrap();
    assert_eq!(canonical.candidates, 2_211_840);
    assert!(canonical.expanded <= MAX_SEARCH_NODES);
    assert!(
        canonical.visited < canonical.candidates,
        "重复行也要靠前缀剪枝收窄"
    );

    let mut replayed = net.clone();
    canonical.rule.apply(&mut replayed).unwrap();
    assert_eq!(replayed, canonical.net);
}

#[test]
fn symmetric_six_row_net_is_collapsed_by_state_dedup() {
    let net = Net::new(vec![
        crate::net::Layer::new(6, 3, &[0; 18], &[0; 6]).unwrap(),
        crate::net::Layer::new(3, 6, &[0; 18], &[0; 3]).unwrap(),
        crate::net::Layer::new(2, 3, &[0; 6], &[0; 2]).unwrap(),
    ])
    .unwrap();
    let mut stats = SearchStats::default();
    let canonical = canonicalize_impl(
        &net,
        &mut stats,
        MAX_CANDIDATES,
        MAX_SEARCH_NODES,
        MAX_SCAN_WORK,
    )
    .unwrap();
    assert_eq!(canonical.candidates, 2_211_840);
    assert!(canonical.deduped > 0, "全零网的兄弟分支应在进入搜索前合并");
    assert!(
        canonical.expanded < MAX_SEARCH_NODES,
        "去重后不应再撞节点预算"
    );

    let mut replayed = net.clone();
    canonical.rule.apply(&mut replayed).unwrap();
    assert_eq!(replayed, canonical.net);
}

#[test]
fn five_row_state_dedup_matches_exhaustive_search() {
    // 5 行层有 3840 个候选，超过 `DEDUP_MIN_CHOICES`，兄弟去重会启用；
    // 全零权重让同层候选落到同一个 `net_key`，因此 `deduped > 0`。
    // 3 层共 3840 * 4 * 4 = 61440 条完整路径，`brute_force` 可穷举。
    let net = Net::new(vec![
        crate::net::Layer::new(5, 2, &[0; 10], &[0; 5]).unwrap(),
        crate::net::Layer::new(2, 5, &[0; 10], &[0; 2]).unwrap(),
        crate::net::Layer::new(2, 2, &[0; 4], &[0; 2]).unwrap(),
    ])
    .unwrap();
    let mut stats = SearchStats::default();
    let canonical = canonicalize_impl(
        &net,
        &mut stats,
        MAX_CANDIDATES,
        MAX_SEARCH_NODES,
        MAX_SCAN_WORK,
    )
    .unwrap();
    assert!(canonical.deduped > 0, "5 行全零层应触发兄弟去重");
    let brute = brute_force(&net).unwrap();
    assert_eq!(
        net_key(&canonical.net),
        net_key(&brute),
        "兄弟去重后的 best 必须等于全枚举最小键"
    );
}

#[test]
fn bounded_pruned_nodes_consume_node_budget() {
    // 与 Lean `searchBestCostCountsLayer_some_used` 对拍的 Rust 锚点：层下界
    // 早退节点只扣 1 个节点、不加扫描，因此 `nodes` 必须把它们算进去。
    // 这里用零首层触发 `bounded > 0`，再以无界搜索实测的 `nodes` 为预算：
    // 恰好够就成功且 `bounded` 一致，少一格就必须报错。
    let outgoing = [1, 0, 0, 1, 1, 0, 0, 1, 0, 1, 0, 1, 0, 0, 1, 0, 1, 1];
    let net = Net::new(vec![
        crate::net::Layer::new(6, 3, &[0; 18], &[0; 6]).unwrap(),
        crate::net::Layer::new(3, 6, &outgoing, &[0; 3]).unwrap(),
        crate::net::Layer::new(2, 3, &[0; 6], &[0; 2]).unwrap(),
    ])
    .unwrap();

    let mut wide = SearchStats::default();
    let unbounded = canonicalize_impl(
        &net,
        &mut wide,
        MAX_CANDIDATES,
        MAX_SEARCH_NODES,
        MAX_SCAN_WORK,
    )
    .unwrap();
    assert!(wide.bounded > 0, "零首层应触发层下界剪枝");

    let mut tight = SearchStats::default();
    let bounded =
        canonicalize_impl(&net, &mut tight, MAX_CANDIDATES, wide.nodes, wide.scanned).unwrap();
    assert_eq!(bounded.net, unbounded.net, "预算够时结果必须一致");
    assert_eq!(tight.nodes, wide.nodes, "节点数应把层下界早退节点算进去");
    assert_eq!(tight.bounded, wide.bounded, "层下界计数应一致");
    assert_eq!(tight.scanned, wide.scanned, "层下界早退不增加扫描");

    let mut short = SearchStats::default();
    assert!(
        canonicalize_impl(
            &net,
            &mut short,
            MAX_CANDIDATES,
            wide.nodes - 1,
            wide.scanned
        )
        .is_err(),
        "少一个节点预算就必须报错，不能跳过层下界早退节点"
    );
}

#[test]
fn zero_first_layer_is_exact_under_node_budget() {
    let outgoing = [1, 0, 0, 1, 1, 0, 0, 1, 0, 1, 0, 1, 0, 0, 1, 0, 1, 1];
    let net = Net::new(vec![
        crate::net::Layer::new(6, 3, &[0; 18], &[0; 6]).unwrap(),
        crate::net::Layer::new(3, 6, &outgoing, &[0; 3]).unwrap(),
        crate::net::Layer::new(2, 3, &[0; 6], &[0; 2]).unwrap(),
    ])
    .unwrap();
    let mut stats = SearchStats::default();
    let canonical = canonicalize_impl(
        &net,
        &mut stats,
        MAX_CANDIDATES,
        MAX_SEARCH_NODES,
        MAX_SCAN_WORK,
    )
    .unwrap();
    assert_eq!(canonical.candidates, 2_211_840);
    assert!(canonical.bounded > 0, "零首层应触发层内下界剪枝");
    assert!(
        canonical.expanded < MAX_SEARCH_NODES,
        "层内下界应把搜索压回节点预算内"
    );

    let mut replayed = net.clone();
    canonical.rule.apply(&mut replayed).unwrap();
    assert_eq!(replayed, canonical.net);
}

#[test]
#[ignore = "manual six-row degenerate measurement"]
fn measure_six_row_degenerate() {
    let repeated = {
        let row = [1, 0, -1];
        let mut weights = Vec::new();
        for _ in 0..6 {
            weights.extend_from_slice(&row);
        }
        let mut outgoing = Vec::new();
        for _ in 0..3 {
            outgoing.extend_from_slice(&[1, -1, 0, 1, -1, 0]);
        }
        Net::new(vec![
            crate::net::Layer::new(6, 3, &weights, &[0; 6]).unwrap(),
            crate::net::Layer::new(3, 6, &outgoing, &[0; 3]).unwrap(),
            crate::net::Layer::new(2, 3, &[0; 6], &[0; 2]).unwrap(),
        ])
        .unwrap()
    };
    let zero = Net::new(vec![
        crate::net::Layer::new(6, 3, &[0; 18], &[0; 6]).unwrap(),
        crate::net::Layer::new(3, 6, &[0; 18], &[0; 3]).unwrap(),
        crate::net::Layer::new(2, 3, &[0; 6], &[0; 2]).unwrap(),
    ])
    .unwrap();
    let zero_first = {
        let outgoing = [1, 0, 0, 1, 1, 0, 0, 1, 0, 1, 0, 1, 0, 0, 1, 0, 1, 1];
        Net::new(vec![
            crate::net::Layer::new(6, 3, &[0; 18], &[0; 6]).unwrap(),
            crate::net::Layer::new(3, 6, &outgoing, &[0; 3]).unwrap(),
            crate::net::Layer::new(2, 3, &[0; 6], &[0; 2]).unwrap(),
        ])
        .unwrap()
    };

    for (name, net) in [
        ("repeated", repeated),
        ("zero", zero),
        ("zero-first", zero_first),
    ] {
        let mut stats = SearchStats::default();
        let started = std::time::Instant::now();
        let result = canonicalize_impl(
            &net,
            &mut stats,
            MAX_CANDIDATES,
            MAX_SEARCH_NODES,
            MAX_SCAN_WORK,
        );
        eprintln!(
            "six-row {name}: candidates={} filtered={} expanded={} visited={} pruned={} deduped={} bounded={} elapsed={:?} result={:?}",
            result.as_ref().map_or(0, |canonical| canonical.candidates),
            stats.filtered,
            stats.nodes,
            stats.leaves,
            stats.pruned,
            stats.deduped,
            stats.bounded,
            started.elapsed(),
            result.as_ref().map(|canonical| canonical.candidates)
        );
    }
}

#[test]
#[ignore = "manual seven-plus-tail measurement; bypasses per-layer candidate cap"]
fn measure_seven_plus_tail_hidden_rows() {
    for (name, arch, tail_rows) in [
        ("seven-plus-three", [3, 7, 3, 2], 3usize),
        ("seven-plus-six", [3, 7, 6, 2], 6usize),
        ("seven-plus-seven", [3, 7, 7, 2], 7usize),
    ] {
        let net = Net::random(&arch, 0).unwrap();
        let mut stats = SearchStats::default();
        let started = std::time::Instant::now();
        let result = canonicalize_impl(
            &net,
            &mut stats,
            usize::MAX,
            MAX_SEARCH_NODES,
            MAX_SCAN_WORK,
        );
        let elapsed = started.elapsed();
        eprintln!(
            "{name} seed=0: candidates={} filtered={} expanded={} visited={} pruned={} deduped={} bounded={} elapsed={:?} result={:?}",
            signed_permutation_count(7).unwrap() * signed_permutation_count(tail_rows).unwrap(),
            stats.filtered,
            stats.nodes,
            stats.leaves,
            stats.pruned,
            stats.deduped,
            stats.bounded,
            elapsed,
            result.as_ref().map(|canonical| canonical.candidates)
        );
    }
}
