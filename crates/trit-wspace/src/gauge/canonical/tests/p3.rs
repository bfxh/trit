use super::*;

#[test]
fn factoradic_rank_round_trips_at_small_sizes() {
    // 对应 Lean `permAt_surjective` / `permAt_inj` 的逆：编号 -> 置换 ->
    // `permutation_rank` 必须回到原编号。0..=8 行全编号穷举。
    for rows in 0..=8usize {
        for rank in 0..factorial(rows) {
            let perm = permutation_at(rows, rank);
            assert_eq!(
                permutation_rank(&perm),
                rank,
                "rows={rows} rank={rank} perm={perm:?}"
            );
        }
    }
}

#[test]
fn mask_bits_enumerates_all_masks_recursively() {
    // 对应 Lean `WSPGaugeIndex.allMasks_eq_map_maskBits`：`allMasks` 是
    // “低位在表头、false 在 true 前”的递归枚举，数值掩码 0..2^n 的顺序
    // 必须逐位相同。这里用独立的递归构造，不复用 canonical.rs 的位运算。
    fn reference_all_masks(n: usize) -> Vec<Vec<bool>> {
        let mut out = vec![Vec::new()];
        for _ in 0..n {
            let mut next = Vec::with_capacity(out.len() * 2);
            for bits in &out {
                let mut low = vec![false];
                low.extend_from_slice(bits);
                next.push(low);
                let mut high = vec![true];
                high.extend_from_slice(bits);
                next.push(high);
            }
            out = next;
        }
        out
    }

    for n in 0..=12usize {
        let expected = reference_all_masks(n);
        assert_eq!(expected.len(), 1usize << n);
        for (mask, bits) in expected.iter().enumerate() {
            let (_, signs) = signed_permutation_at(n, mask);
            assert_eq!(&signs, bits, "rows={n} mask={mask}");
        }
    }
}

#[test]
fn signed_candidate_index_round_trips_at_small_sizes() {
    // 对应 Lean `signedCandidate_bijective`：index 的高位是置换编号、
    // 低位是掩码。用 `permutation_rank` 和掩码重建 index，0..=6 行全编号。
    for rows in 0..=6usize {
        let masks = 1usize << rows;
        let count = factorial(rows) * masks;
        for index in 0..count {
            let (perm, signs) = signed_permutation_at(rows, index);
            let mask =
                signs.iter().enumerate().fold(
                    0usize,
                    |acc, (bit, &on)| {
                        if on { acc | (1usize << bit) } else { acc }
                    },
                );
            assert_eq!(
                permutation_rank(&perm) * masks + mask,
                index,
                "rows={rows} index={index}"
            );
        }
    }
}

#[test]
fn signed_permutation_enumeration_is_a_bijection_at_production_sizes() {
    // 生产边界放到 8 行后，枚举双射必须在 7、8 行上也成立：`n!·2^n` 个候选
    // 两两不同。10M 量级不再物化集合：利用枚举结构（置换字典序外层、符号
    // 掩码 `0..2^n` 内层），给每个 (置换编号, 掩码) 分配唯一槽位，用位图查重。
    for rows in [7usize, 8] {
        let fact = factorial(rows);
        let masks = 1usize << rows;
        let expected = fact * masks;
        assert_eq!(expected, signed_permutation_count(rows).unwrap());
        let mut slots = vec![false; expected];
        let mut ranks = vec![false; fact];
        let mut block_ranks: Vec<usize> = Vec::with_capacity(fact);
        let mut current_perm: Vec<usize> = Vec::new();
        let mut current_rank = 0usize;
        let mut visited = 0usize;
        for_each_signed_permutation(rows, |index, perm, signs| {
            assert_eq!(index, visited, "rows={rows} 的编号应连续");
            let mask =
                signs.iter().enumerate().fold(
                    0usize,
                    |acc, (bit, &on)| {
                        if on { acc | (1usize << bit) } else { acc }
                    },
                );
            assert_eq!(
                mask,
                index % masks,
                "rows={rows} 同一置换块内掩码应按 0..2^n 递增"
            );
            if mask == 0 {
                current_rank = permutation_rank(perm);
                assert!(current_rank < fact, "rows={rows} 置换编号应在 n! 内");
                assert!(!ranks[current_rank], "rows={rows} 置换不得重复");
                ranks[current_rank] = true;
                block_ranks.push(current_rank);
                current_perm.clear();
                current_perm.extend_from_slice(perm);
            } else {
                assert_eq!(
                    perm,
                    current_perm.as_slice(),
                    "rows={rows} 同一置换块内置换应不变"
                );
            }
            let slot = current_rank * masks + mask;
            assert!(!slots[slot], "rows={rows} 候选 (置换, 符号位) 不得重复");
            slots[slot] = true;
            visited += 1;
            Ok(())
        })
        .unwrap();
        assert_eq!(visited, expected, "rows={rows} 的候选总数应为 n!·2^n");
        assert!(
            slots.iter().all(|&seen| seen),
            "rows={rows} 的槽位应被候选填满（不遗漏）"
        );
        assert!(
            ranks.iter().all(|&seen| seen),
            "rows={rows} 的置换应覆盖全部 n! 个"
        );
        assert_eq!(block_ranks.len(), fact);

        // 抽样核对随机访问：`signed_permutation_at(index)` 必须落在编号 index
        // 对应的槽位上，而不是仅仅回到某个合法候选。
        let step = (expected / 2048).max(1);
        for index in (0..expected)
            .step_by(step)
            .chain(std::iter::once(expected - 1))
        {
            let (perm, signs) = signed_permutation_at(rows, index);
            let mask =
                signs.iter().enumerate().fold(
                    0usize,
                    |acc, (bit, &on)| {
                        if on { acc | (1usize << bit) } else { acc }
                    },
                );
            assert_eq!(mask, index % masks, "rows={rows} index={index} 掩码错位");
            assert_eq!(
                permutation_rank(&perm),
                block_ranks[index / masks],
                "rows={rows} index={index} 置换编号错位"
            );
        }
    }
}

#[test]
fn signed_permutation_enumeration_is_a_bijection() {
    // Lean `WSPGaugePerm.signedOrbit_len` 的可复算锚点：候选表大小 = n! · 2^n，
    // 且 (置换, 符号位) 整体两两不同——枚举与 `Perm × Bool^n` 等势，不重不漏。
    // 这也保证 `kept` 里的编号不会指向重复候选。
    use std::collections::BTreeSet;
    for rows in 0..=6usize {
        let mut seen: BTreeSet<(Vec<usize>, Vec<bool>)> = BTreeSet::new();
        let mut perms: BTreeSet<Vec<usize>> = BTreeSet::new();
        let mut masks: BTreeSet<Vec<bool>> = BTreeSet::new();
        let mut visited = 0usize;
        for_each_signed_permutation(rows, |_, perm, signs| {
            assert_eq!(perm.len(), rows, "rows={rows} 置换长度");
            assert_eq!(signs.len(), rows, "rows={rows} 符号位长度");
            let mut sorted = perm.to_vec();
            sorted.sort_unstable();
            assert_eq!(
                sorted,
                (0..rows).collect::<Vec<_>>(),
                "rows={rows} 置换必须覆盖每个行号"
            );
            assert!(
                seen.insert((perm.to_vec(), signs.to_vec())),
                "rows={rows} 候选 (置换, 符号位) 不得重复"
            );
            perms.insert(perm.to_vec());
            masks.insert(signs.to_vec());
            visited += 1;
            Ok(())
        })
        .unwrap();
        let expected = factorial(rows) * (1usize << rows);
        assert_eq!(visited, expected, "rows={rows} 的候选总数应为 n!·2^n");
        assert_eq!(visited, signed_permutation_count(rows).unwrap());
        assert_eq!(perms.len(), factorial(rows), "rows={rows} 置换数应为 n!");
        assert_eq!(
            masks.len(),
            1usize << rows,
            "rows={rows} 符号模式数应为 2^n"
        );
        assert_eq!(seen.len(), expected, "rows={rows} 去重后不应变少");
    }
}

#[test]
fn adjacent_swap_rules_realize_signed_permutation() {
    // Lean `WSPGaugeRuleAlg.candidateSwaps_applyNegs_eq_candidateLayer` 的可复算
    // 锚点：`signed_permutation_rules` 用相邻换位与整行取反拼出变换，应用这条
    // 规则序列得到的层必须与 `signed_permutation_layer` 直接构造的层逐位相同。
    // `WSPGaugeRuleNet.candidateRules_apply_next` 进一步给出同一序列对下一层的
    // 精确列变换（`candidateNextLayer`）。
    // 五行的形状覆盖 5!·2^5 = 3840 个候选。
    for shape in [&[3usize, 4, 3, 2][..], &[3, 5, 3, 2][..]] {
        for seed in 0u64..3 {
            let net = Net::random(shape, seed).unwrap();
            let layer = net.layer(1).unwrap();
            let rows = layer.rows();
            let count = signed_permutation_count(rows).unwrap();
            for index in 0..count {
                let (perm, signs) = signed_permutation_at(rows, index);
                let direct = signed_permutation_layer(layer, &perm, &signs);
                let mut via_rules = net.clone();
                for rule in signed_permutation_rules(1, &perm, &signs) {
                    rule.apply(&mut via_rules).unwrap();
                }
                assert_eq!(
                    via_rules.layer(1).unwrap(),
                    &direct,
                    "shape {shape:?} seed {seed} index {index}: 规则序列应复现同一层"
                );
            }
        }
    }
}

#[test]
fn signed_permutation_rules_stay_in_bounds() {
    // Lean `WSPGaugeRuleAlg.candidateSwaps_lt` / `candidateNegs_lt` 的可复算锚点：
    // 枚举 0..=6 行的全部候选，生成的 swap / negate 下标必须落在本层行数内。
    for rows in 0usize..=6 {
        let count = signed_permutation_count(rows).unwrap();
        for index in 0..count {
            let (perm, signs) = signed_permutation_at(rows, index);
            for rule in signed_permutation_rules(0, &perm, &signs) {
                match rule {
                    GaugeRule::SwapAdjacentRow { row: at, .. } => {
                        assert!(at + 1 < rows, "rows {rows} index {index}: swap {at} 越界");
                    }
                    GaugeRule::NegateRow { row: at, .. } => {
                        assert!(at < rows, "rows {rows} index {index}: negate {at} 越界");
                    }
                    other => panic!("rows {rows} index {index}: 意外规则 {other:?}"),
                }
            }
        }
    }
}

#[test]
fn candidate_rules_parse_and_check_before_apply() {
    // Lean `WSPGaugeRuleSafe.candidateRules_safeL` 的可执行锚点：候选规则列表
    // 里的每条原子规则都要能被 Rust 解析器读回，并在推进中的事务网通过
    // `GaugeRule::check`；随后 `apply` 必须成功。五行的形状覆盖
    // 5!·2^5 = 3840 个候选。
    for shape in [&[3usize, 4, 3, 2][..], &[3, 5, 3, 2][..]] {
        let net = Net::random(shape, 0).unwrap();
        let layer = 1usize;
        let rows = net.layer(layer).unwrap().rows();
        for index in 0..signed_permutation_count(rows).unwrap() {
            let (perm, signs) = signed_permutation_at(rows, index);
            let mut scratch = net.clone();
            for rule in signed_permutation_rules(layer, &perm, &signs) {
                let text = rule.to_string();
                let parsed: GaugeRule = text.parse().expect("候选规则应可解析");
                assert_eq!(
                    parsed, rule,
                    "shape {shape:?} index {index}: 规则文本往返应保持相同规则"
                );
                parsed
                    .check(&scratch)
                    .expect("候选规则应在当前事务网上通过校验");
                parsed.apply(&mut scratch).expect("候选规则应可执行");
            }
        }
    }
}

#[test]
fn candidate_layer_gather_matches_production_transform() {
    // Lean `WSPGaugeCandidate.signedLayer` / `candidateLayer` 的可复算锚点：
    // 按“输出第 r 行取源层第 perm[r] 行、signs[r] 决定整行取反”独立物化
    // 候选层，和生产 `signed_permutation_layer`（逐步 swap + negate）逐位对拍。
    // 这里不调用 `signed_permutation_layer` 的内部逻辑，只共享编号复原。
    for shape in [&[3usize, 4, 3, 2][..], &[3, 5, 3, 2][..]] {
        for seed in 0u64..3 {
            let net = Net::random(shape, seed).unwrap();
            for layer_index in 0..shape.len() - 1 {
                let layer = net.layer(layer_index).unwrap();
                let rows = layer.rows();
                let cols = layer.cols();
                let count = signed_permutation_count(rows).unwrap();
                for index in 0..count {
                    let (perm, signs) = signed_permutation_at(rows, index);
                    let mut weights = Vec::with_capacity(rows * cols);
                    let mut bias = Vec::with_capacity(rows);
                    let mut scales = Vec::with_capacity(rows);
                    for target in 0..rows {
                        let source = perm[target];
                        let row = layer.row(source).expect("perm 应覆盖每个行号");
                        for &trit in row {
                            let signed = if signs[target] { trit.neg() } else { trit };
                            weights.push(signed.to_i8());
                        }
                        let b = layer.bias()[source];
                        bias.push(if signs[target] { b.neg() } else { b }.to_i8());
                        scales.push(layer.scales()[source]);
                    }
                    let gathered = Layer::with_scales(rows, cols, &weights, &bias, scales).unwrap();
                    let production = signed_permutation_layer(layer, &perm, &signs);
                    assert_eq!(
                        gathered, production,
                        "shape {shape:?} seed {seed} layer {layer_index} index {index}: \
                             直接按 perm/signs 物化应与生产变换逐位相同"
                    );
                }
            }
        }
    }
}

#[test]
fn signed_candidate_zero_is_the_identity_transform() {
    // Lean `WSPGaugeCandidate.candidateLayer_zero` 的可复算锚点：编号 0 是
    // 恒等置换 + 全 false 掩码，作用到任意层应逐位回到原层（含 scale）。
    for rows in 0..=8usize {
        let (perm, signs) = signed_permutation_at(rows, 0);
        assert_eq!(perm, (0..rows).collect::<Vec<_>>(), "rows={rows}");
        assert!(signs.iter().all(|&sign| !sign), "rows={rows}");
    }
    for shape in [&[3usize, 4, 3, 2][..], &[3, 5, 3, 2][..]] {
        for seed in 0u64..3 {
            let net = Net::random(shape, seed).unwrap();
            for layer_index in 0..shape.len() - 1 {
                let layer = net.layer(layer_index).unwrap();
                let identity: Vec<usize> = (0..layer.rows()).collect();
                let no_signs = vec![false; layer.rows()];
                assert_eq!(
                    signed_permutation_layer(layer, &identity, &no_signs),
                    *layer,
                    "shape {shape:?} seed {seed} layer {layer_index}: 编号 0 应不动层"
                );
            }
        }
    }
}

#[test]
fn column_permutation_changes_kept_set() {
    // 负结果登记：不能按“层号 + 行数”跨父节点缓存 kept 编号表。
    // 父节点的行置换会在子层上诱导列置换（`swap-adjacent-row k r` 同时换
    // 第 k+1 层的第 r/r+1 列），而 kept 是全轨道层键取最小后的编号集合；
    // 层键是行主序的位置序列，列序一变比较顺序就变，集合随之改变。这里对
    // 4×3 双隐层网把第 1 层整体左右翻转，逐种子检验集合确实变了。
    // 正确的缓存键只能是层内容的纯函数（内容相同才可复用），而不同父节点
    // 的层内容通常不同，命中率对非退化网接近零。
    let mut changed = 0;
    for seed in 0u64..6 {
        let net = Net::random(&[3, 4, 3, 2], seed).unwrap();
        let layer = net.layer(1).unwrap();
        let rows = layer.rows();
        let cols = layer.cols();
        let (kept, _) = choices_at_min_layer_key(layer, rows);

        let mut weights = Vec::with_capacity(rows * cols);
        for row in 0..rows {
            let source = layer.row(row).unwrap();
            for col in 0..cols {
                weights.push(source[cols - 1 - col].to_i8());
            }
        }
        let bias: Vec<i8> = layer.bias().iter().map(|trit| trit.to_i8()).collect();
        let flipped = Layer::new(rows, cols, &weights, &bias).unwrap();
        let (kept_flipped, _) = choices_at_min_layer_key(&flipped, rows);
        if kept != kept_flipped {
            changed += 1;
        }
    }
    assert_eq!(
        changed, 6,
        "6 个种子的 kept 集合都应在列置换后改变；若这里失败，说明“按层号缓存”\
             的前提可能成立，需要重新评估"
    );
}

#[test]
#[ignore = "manual seven-row exhaustive oracle; 645_120 leaf candidates"]
fn seven_row_root_filter_matches_exhaustive() {
    let net = Net::random(&[3, 7, 2], 0).unwrap();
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
    assert_eq!(canonical.net, exhaustive, "逐层最小键过滤必须与全枚举一致");
}

#[test]
#[ignore = "manual seven-row measurement; current node budget may reject"]
fn measure_seven_hidden_rows() {
    for seed in 0u64..8 {
        let net = Net::random(&[3, 7, 2], seed).unwrap();
        let mut stats = SearchStats::default();
        let started = std::time::Instant::now();
        let result = canonicalize_impl(
            &net,
            &mut stats,
            MAX_CANDIDATES,
            MAX_SEARCH_NODES,
            MAX_SCAN_WORK,
        );
        let elapsed = started.elapsed();

        eprintln!(
            "seven-row seed={seed}: candidates={} scanned={} filtered={} expanded={} visited={} pruned={} deduped={} bounded={} elapsed={:?} result={:?}",
            signed_permutation_count(7).unwrap(),
            stats.scanned,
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

#[test]
#[ignore = "manual degenerate eight-row measurement; bypasses per-layer candidate cap"]
fn measure_degenerate_eight_hidden_rows() {
    // 退化网：8 条隐藏行完全相同。行置换不改变隐藏层本身，但会把下一层的
    // 列一起换——输出层若列对称（全零）就整网相同，兄弟去重能合并；若输出层
    // 列不对称，候选网两两不同，去重帮不上忙。两种都测，用来决定 8 行退化网
    // 是接受秒级还是收紧边界。
    let row = [1i8, 0, -1];
    for (name, out_weights) in [
        ("symmetric", vec![0i8; 16]),
        (
            "asymmetric",
            (0..16)
                .map(|i| [1i8, 0, -1][(i * 7 + 1) % 3])
                .collect::<Vec<i8>>(),
        ),
    ] {
        let weights: Vec<i8> = (0..8).flat_map(|_| row).collect();
        let net = Net::new(vec![
            crate::net::Layer::new(8, 3, &weights, &[0; 8]).unwrap(),
            crate::net::Layer::new(2, 8, &out_weights, &[0; 2]).unwrap(),
        ])
        .unwrap();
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
            "degenerate-eight {name}: candidates={} scanned={} filtered={} expanded={} visited={} pruned={} deduped={} bounded={} elapsed={:?} result={:?}",
            signed_permutation_count(8).unwrap(),
            stats.scanned,
            stats.filtered,
            stats.nodes,
            stats.leaves,
            stats.pruned,
            stats.deduped,
            stats.bounded,
            elapsed,
            result.as_ref().map(|canonical| canonical.candidates)
        );
        let canonical = result.unwrap();
        let mut replayed = net.clone();
        canonical.rule.apply(&mut replayed).unwrap();
        assert_eq!(replayed, canonical.net, "{name}: 规则重放应逐位一致");
    }
}

#[test]
#[ignore = "manual eight-row orbit check; about 4 s in release"]
fn canonical_form_is_orbit_invariant_at_eight_rows() {
    // 生产刚放开的 8 行网：同一 gauge 轨道必须落到逐位相同的最小代表，
    // 且规范形幂等。小网的同类断言在 `canonicalize_is_invariant_*` 里，
    // 这里只把它抬到 10_321_920 个候选的规模上跑一遍。
    let base = Net::random(&[3, 8, 2], 0).unwrap();
    let canonical = canonicalize(&base).unwrap();

    let again = canonicalize(&canonical).unwrap();
    assert_eq!(again, canonical, "8 行规范网应幂等");

    let mut moved = base.clone();
    for rule in [
        GaugeRule::SwapAdjacentRow { layer: 0, row: 2 },
        GaugeRule::NegateRow { layer: 0, row: 5 },
        GaugeRule::SetScale {
            layer: 0,
            row: 1,
            value: 2.5,
        },
        GaugeRule::SwapAdjacentRow { layer: 0, row: 6 },
    ] {
        rule.apply(&mut moved).unwrap();
    }
    assert_ne!(moved, base, "变换应实际改变表示");
    let other = canonicalize(&moved).unwrap();
    assert_eq!(other, canonical, "同一 gauge 轨道应落到逐位相同的最小代表");
}

#[test]
#[ignore = "manual eight-row single-layer measurement; bypasses per-layer candidate cap"]
fn measure_eight_hidden_rows() {
    // 惰性编号让 8 行层（10_321_920 个候选）不再需要物化，这里测它是否
    // 在扫描预算内真的可算：4 个随机网 + 规则重放。
    for seed in 0u64..4 {
        let net = Net::random(&[3, 8, 2], seed).unwrap();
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
            "eight-row seed={seed}: candidates={} scanned={} filtered={} expanded={} visited={} pruned={} deduped={} bounded={} elapsed={:?} result={:?}",
            signed_permutation_count(8).unwrap(),
            stats.scanned,
            stats.filtered,
            stats.nodes,
            stats.leaves,
            stats.pruned,
            stats.deduped,
            stats.bounded,
            elapsed,
            result.as_ref().map(|canonical| canonical.candidates)
        );
        let canonical = result.unwrap();
        let mut replayed = net.clone();
        canonical.rule.apply(&mut replayed).unwrap();
        assert_eq!(replayed, canonical.net, "seed {seed} 规则重放应逐位一致");
    }
}

#[test]
#[ignore = "manual six-row measurement; bypasses MAX_CANDIDATES"]
fn measure_six_hidden_rows() {
    // 仅用于测量：故意绕开生产候选上限，不代表 canonicalize 已接受这一规模。
    for seed in 0u64..8 {
        let net = Net::random(&[3, 6, 3, 2], seed).unwrap();
        let mut stats = SearchStats::default();
        let started = std::time::Instant::now();
        let result =
            canonicalize_impl(&net, &mut stats, usize::MAX, usize::MAX, usize::MAX).unwrap();
        let elapsed = started.elapsed();

        eprintln!(
            "six-row seed={seed}: candidates={} filtered={} expanded={} visited={} pruned={} deduped={} bounded={} elapsed={:?}",
            result.candidates,
            result.filtered,
            result.expanded,
            result.visited,
            result.pruned,
            result.deduped,
            result.bounded,
            elapsed
        );

        let mut replayed = net.clone();
        result.rule.apply(&mut replayed).unwrap();
        assert_eq!(replayed, result.net);
    }
}
