use super::*;

#[test]
fn layer_key_lengths_match_and_prefix_order_extends() {
    // Lean `CanonicalKey` 的可复算锚点：
    // - `layerKey_length`：层键长度只由 `rows`、`cols`、行长之和、偏置长度与定长
    //   尾部（scales / bias_f32 / resid）决定，与本层取哪个轨道候选无关；
    // - `Layer.swapRowsAtAdj_keyShape` / `Layer.negateRowAt_keyShape`：换位与取反
    //   保住这两个不变量，所以“同层候选层键彼此等长”不是假设；
    // - `KeyLt.append_of_length_eq`：层键严格更大时，拼上任意后缀后的整键仍更大。
    // 这不是证明，只是把 Lean 的抽象命题在 Rust 真正用的 `layer_key` /
    // `Vec<i64>` 比较上跑一遍。
    for seed in 0u64..4 {
        let net = Net::random(&[3, 4, 3, 2], seed).unwrap();
        let layer = net.layer(1).unwrap();
        let rows = layer.rows();
        let count = signed_permutation_count(rows).unwrap();
        let expected = 2
            + layer.rows() * layer.cols()
            + layer.rows()
            + layer.scales().len()
            + layer.bias_f32().len()
            + 1;
        let keys: Vec<Vec<i64>> = (0..count)
            .step_by(7.max(count / 64))
            .map(|index| {
                let (perm, signs) = signed_permutation_at(rows, index);
                layer_key(&signed_permutation_layer(layer, &perm, &signs))
            })
            .collect();
        let key_len = keys[0].len();
        assert_eq!(
            key_len, expected,
            "seed {seed}: 层键长度应等于 2 + rows*cols + |b| + 定长尾部"
        );
        assert!(
            keys.iter().all(|key| key.len() == key_len),
            "seed {seed}: 同层候选层键应等长"
        );
        let identity: Vec<usize> = (0..rows).collect();
        let all_negated = vec![true; rows];
        assert_eq!(
            layer_key(&signed_permutation_layer(layer, &identity, &all_negated)).len(),
            key_len,
            "seed {seed}: 全行取反应保层键长度"
        );
        for left_key in &keys {
            for right_key in &keys {
                if left_key >= right_key {
                    continue;
                }
                let mut left = left_key.clone();
                left.extend_from_slice(&[0, -1, 1]);
                let mut right = right_key.clone();
                right.extend_from_slice(&[-1]);
                assert!(
                    left < right,
                    "seed {seed}: 等长层键更小，拼上任意后缀后应仍更小"
                );
            }
        }
    }
}

#[test]
fn layer_key_splits_into_trit_prefix_and_f32_tail() {
    // Lean `WSPGaugeFullKey.fullLayerKey_prefix` / `fullLayerKey_lt_iff` 的锚点：
    // 独立重算 `rows` / `cols` / 三值权重 / 三值偏置前缀，以及
    // `scales` / `bias_f32` / `resid` 尾部，断言 `layer_key` 恰为二者拼接。
    // 这样 Lean 把 f32 尾部抽成 `LayerKeyTail` 时，尾部顺序与长度有可复算依据。
    for shape in [&[3usize, 4, 3, 2][..], &[3, 5, 2][..]] {
        for seed in 0u64..4 {
            let net = Net::random(shape, seed).unwrap();
            for (layer_index, layer) in net.layers().iter().enumerate() {
                let mut prefix = vec![layer.rows() as i64, layer.cols() as i64];
                prefix.extend(layer.trits().iter().map(|&t| t.to_i8() as i64));
                prefix.extend(layer.bias().iter().map(|&t| t.to_i8() as i64));
                let mut tail: Vec<i64> = layer
                    .scales()
                    .iter()
                    .map(|&scale| scale.to_bits() as i64)
                    .collect();
                tail.extend(layer.bias_f32().iter().map(|&bias| bias.to_bits() as i64));
                tail.push(layer.is_residual() as i64);
                let mut joined = prefix;
                joined.extend(tail);
                assert_eq!(
                    layer_key(layer),
                    joined,
                    "{shape:?} seed {seed} 层 {layer_index}: 层键应等于三值前缀 ++ f32 尾部"
                );
            }
        }
    }
}

#[test]
fn layer_key_tail_is_constant_for_normalized_networks() {
    // Lean `WSPGaugeFullKeyScan.choicesAtMinLayerKey_kept_iff_fullKeyMinWithTail`
    // 的锚点：`normalize` 后尾部逐位恒定，完整键的 argmin 与前缀 argmin 相同，
    // 所以 `choices_at_min_layer_key` 的前缀 `kept` 可以直接用于完整键语义。
    // Lean `KeyLt.append_same_right` 的 Rust 前提：`normalize` 后 scale 全为
    // 1.0、`bias_f32` 为空、残差为假，所以同层每个候选的层键定长尾部逐位
    // 相同；于是层键的先后完全由“三值权重 + 三值偏置”前缀决定，Lean 模型
    // 忽略尾部不丢判别力。
    for shape in [&[3usize, 4, 3, 2][..], &[3, 5, 2], &[3, 4, 2]] {
        for seed in 0u64..3 {
            let base = crate::gauge::normalize(&Net::random(shape, seed).unwrap()).unwrap();
            for layer_index in 0..base.depth() - 1 {
                let layer = base.layer(layer_index).unwrap();
                assert!(
                    layer.scales().iter().all(|&scale| scale == 1.0),
                    "{shape:?} seed {seed} 层 {layer_index}: normalize 后 scale 应全为 1"
                );
                assert!(
                    layer.bias_f32().is_empty(),
                    "{shape:?} seed {seed} 层 {layer_index}: 随机网不应带 bias_f32"
                );
                assert!(!layer.is_residual(), "隐藏层不应是残差层");
                let rows = layer.rows();
                let count = signed_permutation_count(rows).unwrap();
                let prefix_len = 2 + rows * layer.cols() + rows;
                let keys: Vec<Vec<i64>> = (0..count)
                    .step_by(7.max(count / 32))
                    .map(|index| {
                        let (perm, signs) = signed_permutation_at(rows, index);
                        layer_key(&signed_permutation_layer(layer, &perm, &signs))
                    })
                    .collect();
                let tail = keys[0][prefix_len..].to_vec();
                for key in &keys {
                    assert_eq!(
                        &key[prefix_len..],
                        tail.as_slice(),
                        "{shape:?} seed {seed} 层 {layer_index}: 尾部应逐位相同"
                    );
                }
                for (index, left) in keys.iter().enumerate() {
                    for right in &keys[index + 1..] {
                        assert_eq!(
                            left.cmp(right),
                            left[..prefix_len].cmp(&right[..prefix_len]),
                            "{shape:?} seed {seed} 层 {layer_index}: 尾部相同时比较应只由前缀决定"
                        );
                    }
                }
            }
        }
    }
}

#[test]
fn normalize_rules_only_use_uniform_preserving_edits() {
    // Lean `StateSearch.RulePreservesUniform` / `applyRules_uniform` 的锚点：
    // normalize 生成的规则表只含 `SetScale { value: 1.0 }`、`NegateRow`
    // 与 `SwapAdjacentRow`。因此只要 Lean 侧证这三类规则在均匀 scale 下
    // 保持均匀，整张规则表就不会引入非 1 的 scale 读数。
    for shape in [&[3usize, 4, 3, 2][..], &[3, 5, 2], &[3, 4, 2]] {
        for seed in 0u64..3 {
            let net = Net::random(shape, seed).unwrap();
            for rule in normalize_rules(&net).unwrap() {
                match rule {
                    GaugeRule::SetScale { value, .. } => assert_eq!(
                        value, 1.0,
                        "{shape:?} seed {seed}: normalize 只应把 scale 设成 1"
                    ),
                    GaugeRule::Nop => {}
                    GaugeRule::NegateRow { layer, .. }
                    | GaugeRule::SwapAdjacentRow { layer, .. } => assert!(
                        layer + 1 < net.depth(),
                        "{shape:?} seed {seed}: 结构规则只应作用于隐藏层，实际层 {layer}"
                    ),
                    other => panic!("{shape:?} seed {seed}: normalize 不应生成规则 {other:?}"),
                }
            }
        }
    }
}

#[test]
fn normalize_rules_are_blocked_by_layer_and_phase() {
    // Lean `StateSearch.normalizeRuleListRows` 的锚点：整张表按层分块，
    // 每层先 `SetScale 1`（行号递增），再 `NegateRow`，最后
    // `SwapAdjacentRow`；输出层只有 scale，没有结构规则。
    for shape in [&[3usize, 4, 3, 2][..], &[3, 5, 2], &[3, 4, 2]] {
        for seed in 0u64..3 {
            let net = Net::random(shape, seed).unwrap();
            let rules = normalize_rules(&net).unwrap();
            let mut current_layer = 0usize;
            let mut phase = 0u8;
            let mut last_scale_row: Option<usize> = None;
            for rule in rules {
                match rule {
                    GaugeRule::SetScale { layer, row, value } => {
                        assert_eq!(value, 1.0);
                        assert!(layer >= current_layer);
                        if layer > current_layer {
                            current_layer = layer;
                            phase = 0;
                            last_scale_row = None;
                        }
                        assert_eq!(phase, 0, "scale 规则应排在本层结构规则之前");
                        if let Some(prev) = last_scale_row {
                            assert!(row > prev, "同层 scale 规则应按行号递增");
                        }
                        last_scale_row = Some(row);
                    }
                    GaugeRule::NegateRow { layer, .. } => {
                        assert!(layer >= current_layer);
                        if layer > current_layer {
                            current_layer = layer;
                            phase = 0;
                            last_scale_row = None;
                        }
                        assert!(phase <= 1, "取反规则应排在换位规则之前");
                        phase = 1;
                    }
                    GaugeRule::SwapAdjacentRow { layer, .. } => {
                        assert!(layer >= current_layer);
                        if layer > current_layer {
                            current_layer = layer;
                            last_scale_row = None;
                        }
                        phase = 2;
                    }
                    GaugeRule::Nop => {}
                    other => panic!("{shape:?} seed {seed}: normalize 不应生成规则 {other:?}"),
                }
            }
        }
    }
}

#[test]
fn normalize_rules_check_before_apply_on_evolving_net() {
    // Lean `GaugeRuleSafe.RulesSafeL` 的运行锚点：normalize 生成的每条规则
    // 都必须在当前 scratch 上通过 `check`，再事务式应用；整串执行后前向不变。
    use crate::trit::Trit;

    for shape in [&[3usize, 4, 3, 2][..], &[3, 5, 2], &[3, 4, 2]] {
        for seed in 0u64..3 {
            let net = Net::random(shape, seed).unwrap();
            let input = vec![Trit::Zero; net.layer(0).unwrap().cols()];
            let expected = net.forward(&input);
            let mut scratch = net.clone();
            for (index, rule) in normalize_rules(&net).unwrap().into_iter().enumerate() {
                rule.check(&scratch).unwrap_or_else(|err| {
                    panic!("{shape:?} seed {seed}: 第 {index} 条规则 {rule:?} 未通过 check: {err}")
                });
                rule.apply(&mut scratch).unwrap();
            }
            assert_eq!(
                scratch.forward(&input),
                expected,
                "{shape:?} seed {seed}: normalize 后前向应逐位不变"
            );
        }
    }
}

#[test]
fn levelwise_argmin_leaf_is_global_min() {
    // Lean `CanonicalKey.levelwise_argmin_not_beaten` 的锚点：把两层真实候选
    // 层键当独立维度（48 × 48 = 2304 个组合），拼出“逐层取最小层键”的叶子，
    // 断言它不被任何组合严格击败。这是抽象乘积上的锚点，不是整网
    // `canonicalize` 的穷举 oracle。
    for seed in 0u64..3 {
        let net = Net::random(&[3, 3, 3, 2], seed).unwrap();
        let keys_at = |index: usize| -> Vec<Vec<i64>> {
            let layer = net.layer(index).unwrap();
            let count = signed_permutation_count(layer.rows()).unwrap();
            (0..count)
                .map(|i| {
                    let (perm, signs) = signed_permutation_at(layer.rows(), i);
                    layer_key(&signed_permutation_layer(layer, &perm, &signs))
                })
                .collect()
        };
        let level0 = keys_at(1);
        let level1 = keys_at(2);
        let min0 = level0.iter().min().expect("层 1 至少一个候选");
        let best_suffix = level1.iter().min().expect("层 2 至少一个候选");
        let mut leaf = min0.clone();
        leaf.extend(best_suffix.iter().copied());
        for left in &level0 {
            for right in &level1 {
                let mut key = left.clone();
                key.extend(right.iter().copied());
                assert!(leaf <= key, "seed {seed}: 逐层 argmin 叶子不应被严格击败");
            }
        }
    }
}

#[test]
fn layer_filter_keeps_exactly_the_minimal_candidates() {
    // Lean `CanonicalKey.exists_argmin` / `searchOk_singleton`、
    // `WSPGaugeChoice.keptByMinKey_iff_fullKeyMin`、
    // `WSPGaugeScan.scanChoices_kept_iff_fullKeyMin` 与
    // `WSPGaugeInlineScan.scanChoicesAllowed_with_rowPrefilter_kept_iff_fullKeyMin`
    // 的可复算锚点：非空、等长的候选层里 argmin 一定存在，所以逐层最小键过滤
    // 不会把一层剪空。这里对生产用的 `choices_at_min_layer_key` 断言 kept 恰是
    // 达到最小层键的全部候选编号（非空且不多不少），并核对 skipped 与 kept
    // 的长度互补；生产循环本身是“allowed=false 就 continue”的内联版本。
    for shape in [&[3usize, 4, 3, 2][..], &[3, 5, 3, 2][..]] {
        for seed in 0u64..4 {
            let net = Net::random(shape, seed).unwrap();
            for index in 1..shape.len() - 1 {
                let layer = net.layer(index).unwrap();
                let rows = layer.rows();
                let count = signed_permutation_count(rows).unwrap();
                let keys: Vec<Vec<i64>> = (0..count)
                    .map(|i| {
                        let (perm, signs) = signed_permutation_at(rows, i);
                        layer_key(&signed_permutation_layer(layer, &perm, &signs))
                    })
                    .collect();
                let best = keys.iter().min().expect("候选数非零").clone();
                let expected: Vec<usize> = (0..count).filter(|&i| keys[i] == best).collect();
                let (kept, skipped) = choices_at_min_layer_key(layer, rows);
                assert!(
                    !kept.is_empty(),
                    "shape {shape:?} seed {seed} layer {index}: 剪空"
                );
                assert_eq!(
                    kept, expected,
                    "shape {shape:?} seed {seed} layer {index}: kept 应恰为最小键集合"
                );
                // Lean `WSPGaugeInlineScan.choicesAtMinLayerKey_skipped` 的锚点：
                // `skipped` 精确补足候选总数，包含通过预筛但键非最小的候选。
                assert_eq!(
                    skipped,
                    count - kept.len(),
                    "shape {shape:?} seed {seed} layer {index}: skipped 应补足候选总数"
                );
            }
        }
    }
}

#[test]
fn first_row_prefilter_never_drops_the_minimum() {
    // Lean `WSPCanonicalKey.first_row_filter_excludes_candidate` /
    // `WSPGaugeFilterScan.firstRowMin_strict_of_not` /
    // `scanChoices_with_firstRowPrefilter_kept_iff_fullKeyMin` 的可复算锚点：
    // 预筛用“首行行号 × 符号位”的行键（`rows × 2` 个组合）取最小，只放行达到
    // 这个最小行键的候选。这里独立重算行键（不复用生产预筛代码），断言凡是被
    // 预筛丢掉的候选，其层键都严格大于全局最小层键，因而丢掉它们不改变最小元。
    let mut disallowed_total = 0usize;
    for shape in [&[3usize, 4, 3, 2][..], &[3, 5, 3, 2][..]] {
        for seed in 0u64..4 {
            let net = Net::random(shape, seed).unwrap();
            for layer_index in 1..shape.len() - 1 {
                let layer = net.layer(layer_index).unwrap();
                let rows = layer.rows();
                let count = signed_permutation_count(rows).unwrap();
                let row_keys: Vec<Vec<i8>> = (0..rows)
                    .flat_map(|row| {
                        let weights = layer.row(row).expect("行号已检查");
                        (0..2usize).map(move |sign| {
                            weights
                                .iter()
                                .map(|trit| {
                                    let signed = if sign == 1 { trit.neg() } else { *trit };
                                    signed.to_i8()
                                })
                                .collect::<Vec<i8>>()
                        })
                    })
                    .collect();
                let best_row = row_keys.iter().min().expect("至少一行").clone();
                let keys: Vec<Vec<i64>> = (0..count)
                    .map(|i| {
                        let (perm, signs) = signed_permutation_at(rows, i);
                        layer_key(&signed_permutation_layer(layer, &perm, &signs))
                    })
                    .collect();
                let best = keys.iter().min().expect("候选数非零").clone();
                let (kept, _) = choices_at_min_layer_key(layer, rows);
                assert!(
                    !kept.is_empty(),
                    "shape {shape:?} seed {seed} layer {layer_index}: 最小元集合不应为空"
                );
                assert_eq!(
                    best_row.iter().map(|&v| i64::from(v)).collect::<Vec<_>>(),
                    keys[kept[0]][2..2 + layer.cols()].to_vec(),
                    "shape {shape:?} seed {seed} layer {layer_index}: 行键表最小值应与候选首行键表最小值一致"
                );
                let is_allowed = |index: usize| {
                    let (perm, signs) = signed_permutation_at(rows, index);
                    row_keys[perm[0] * 2 + usize::from(signs[0])] == best_row
                };
                for (index, key) in keys.iter().enumerate().take(count) {
                    if !is_allowed(index) {
                        disallowed_total += 1;
                        assert!(
                            *key > best,
                            "shape {shape:?} seed {seed} layer {layer_index}: 被预筛丢掉的候选不应达到最小层键"
                        );
                        assert!(
                            !kept.contains(&index),
                            "shape {shape:?} seed {seed} layer {layer_index}: kept 不应含被预筛丢掉的编号"
                        );
                    }
                }
                assert!(
                    kept.iter().all(|&index| is_allowed(index)),
                    "shape {shape:?} seed {seed} layer {layer_index}: kept 必须全部通过预筛"
                );
            }
        }
    }
    assert!(
        disallowed_total > 0,
        "预筛夹具必须真的丢掉过候选，否则锚点是空的"
    );
}

#[test]
fn layer_lower_bound_is_the_true_minimum_and_prunes_nothing_smaller() {
    // Lean `WSPCanonicalKey.layer_lower_bound_excludes_candidate` /
    // `layer_lower_bound_excludes_full_key` 与
    // `WSPGaugeChoice.candidateMinKey_isLayerLowerBound` /
    // `candidateMinKey_prunes` 的可复算锚点：`min_layer_key` 必须
    // 等于本层全部候选层键的最小值（下界确为下界）；再取一个等长、末位减一的
    // `best`（严格更小），断言每个候选层键都严格大于 `best`——所以
    // `layer_lower_bound > best_layer` 时剪掉整棵子树不可能丢掉更小的整键。
    // `WSPCanonicalSearch.sound_ofKeys` 把这个下界直接构造成搜索树的 `Sound`。
    let mut checked = 0usize;
    for shape in [&[3usize, 4, 2][..], &[3, 5, 2][..]] {
        for seed in 0u64..4 {
            let net = Net::random(shape, seed).unwrap();
            for layer_index in 0..shape.len() - 1 {
                let layer = net.layer(layer_index).unwrap();
                let rows = layer.rows();
                let count = signed_permutation_count(rows).unwrap();
                let keys: Vec<Vec<i64>> = (0..count)
                    .map(|index| {
                        let (perm, signs) = signed_permutation_at(rows, index);
                        layer_key(&signed_permutation_layer(layer, &perm, &signs))
                    })
                    .collect();
                let bound = min_layer_key(layer, rows, count);
                assert_eq!(
                    &bound,
                    keys.iter().min().expect("候选数非零"),
                    "shape {shape:?} seed {seed} layer {layer_index}: 下界应是真实最小值"
                );
                let mut best = bound.clone();
                *best.last_mut().expect("层键非空") -= 1;
                assert!(best < bound, "末位减一应严格更小");
                for (index, key) in keys.iter().enumerate() {
                    assert!(
                        best < *key,
                        "shape {shape:?} seed {seed} layer {layer_index}: \
                             更小的 best 应严格小于候选 {index}"
                    );
                    checked += 1;
                }
            }
        }
    }
    assert!(checked > 0, "锚点必须真的比过候选，否则是空的");
}

#[test]
fn factoradic_unrank_matches_lean_model_at_small_sizes() {
    // 期望值由 Lean `WSPGaugeIndex.permAt` 直接 `#eval` 得到，不是本函数算的：
    // 这条锚点把 Rust `permutation_at` 的 factoradic 路径与 Lean 模型逐位对上。
    let cases: &[(usize, usize, &[usize])] = &[
        (3, 0, &[0, 1, 2]),
        (3, 1, &[0, 2, 1]),
        (3, 2, &[1, 0, 2]),
        (3, 3, &[1, 2, 0]),
        (3, 4, &[2, 0, 1]),
        (3, 5, &[2, 1, 0]),
        (4, 0, &[0, 1, 2, 3]),
        (4, 1, &[0, 1, 3, 2]),
        (4, 2, &[0, 2, 1, 3]),
        (4, 3, &[0, 2, 3, 1]),
        (4, 4, &[0, 3, 1, 2]),
        (4, 5, &[0, 3, 2, 1]),
        (4, 6, &[1, 0, 2, 3]),
        (4, 7, &[1, 0, 3, 2]),
        (4, 8, &[1, 2, 0, 3]),
        (4, 9, &[1, 2, 3, 0]),
        (4, 10, &[1, 3, 0, 2]),
        (4, 11, &[1, 3, 2, 0]),
        (4, 12, &[2, 0, 1, 3]),
        (4, 13, &[2, 0, 3, 1]),
        (4, 14, &[2, 1, 0, 3]),
        (4, 15, &[2, 1, 3, 0]),
        (4, 16, &[2, 3, 0, 1]),
        (4, 17, &[2, 3, 1, 0]),
        (4, 18, &[3, 0, 1, 2]),
        (4, 19, &[3, 0, 2, 1]),
        (4, 20, &[3, 1, 0, 2]),
        (4, 21, &[3, 1, 2, 0]),
        (4, 22, &[3, 2, 0, 1]),
        (4, 23, &[3, 2, 1, 0]),
        (5, 0, &[0, 1, 2, 3, 4]),
        (5, 1, &[0, 1, 2, 4, 3]),
        (5, 2, &[0, 1, 3, 2, 4]),
        (5, 23, &[0, 4, 3, 2, 1]),
        (5, 59, &[2, 1, 4, 3, 0]),
        (5, 60, &[2, 3, 0, 1, 4]),
        (5, 119, &[4, 3, 2, 1, 0]),
    ];
    for &(rows, rank, expected) in cases {
        assert_eq!(
            permutation_at(rows, rank).as_slice(),
            expected,
            "rows={rows} rank={rank}"
        );
    }
}

#[test]
fn factoradic_unrank_is_strictly_lexicographic() {
    // 对应 Lean `WSPGaugeIndex.permAt_lex_strict`：编号越大，置换在字典序中
    // 越靠后；并且 `next_permutation` 正好从第 r 个走到第 r+1 个。0..=8 行
    // 全编号穷举，8 行也只有 40320 个，不是抽样。
    for rows in 0..=8usize {
        let count = factorial(rows);
        let mut previous: Option<Vec<usize>> = None;
        for rank in 0..count {
            let current = permutation_at(rows, rank);
            if let Some(prev) = previous {
                assert!(
                    prev < current,
                    "rows={rows} rank={rank}: {prev:?} 不小于 {current:?}"
                );
                let mut successor = prev;
                assert!(next_permutation(&mut successor), "rows={rows} rank={rank}");
                assert_eq!(successor, current, "rows={rows} rank={rank}");
            }
            previous = Some(current);
        }
    }
}
