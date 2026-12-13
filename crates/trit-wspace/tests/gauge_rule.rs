//! 结构级 gauge 规则的 Rust 侧差分锚点。
//!
//! 这里不证明任意网络——只做两件事：
//! - 解析器把文本规则变成真实的结构编辑计划；
//! - 在小网络的全部三值输入上，规则执行前后的 `Net::forward` 逐点相等。
//!
//! Lean 侧的 `GaugeRule` 模型与这些规则同名、同语义；固定 XOR 向量另由
//! `scripts/wsp_gauge_align.py` 与 `GaugeDump.lean` 对齐。

use trit_wspace::gauge::{
    GaugeRule, MAX_LAYER_CANDIDATES, MAX_SCAN_WORK, MAX_SEARCH_NODES, canonicalize,
    canonicalize_with_rules, normalize, normalize_rule, normalize_rules,
};
use trit_wspace::{Layer, Net, Trit};

fn xor_net() -> Net {
    Net::new(vec![
        Layer::new(2, 2, &[-1, -1, -1, -1], &[-1, 1]).unwrap(),
        Layer::new(1, 2, &[-1, 1], &[-1]).unwrap(),
    ])
    .unwrap()
}

fn three_layer_net() -> Net {
    Net::new(vec![
        Layer::new(3, 3, &[-1, 0, 1, 0, 1, -1, 1, -1, 0], &[0, -1, 1]).unwrap(),
        Layer::new(2, 3, &[1, -1, 0, -1, 0, 1], &[1, 0]).unwrap(),
        Layer::new(1, 2, &[1, -1], &[0]).unwrap(),
    ])
    .unwrap()
}

fn all_inputs(width: usize) -> Vec<Vec<Trit>> {
    let mut inputs = vec![vec![]];
    for _ in 0..width {
        let mut next = Vec::new();
        for prefix in &inputs {
            for trit in Trit::ALL {
                let mut input = prefix.clone();
                input.push(trit);
                next.push(input);
            }
        }
        inputs = next;
    }
    inputs
}

fn assert_forward_eq(before: &Net, after: &Net, width: usize) {
    for input in all_inputs(width) {
        assert_eq!(
            before.forward(&input).unwrap(),
            after.forward(&input).unwrap(),
            "input {input:?} 上规则改变了前向"
        );
    }
}

fn apply_rule(net: &mut Net, text: &str) {
    let rule = GaugeRule::parse(text).unwrap();
    rule.check(net).unwrap();
    rule.apply(net).unwrap();
}

fn test_row_key(layer: &Layer, row: usize) -> Vec<i8> {
    let mut key: Vec<i8> = layer
        .row(row)
        .unwrap()
        .iter()
        .map(|trit| trit.to_i8())
        .collect();
    key.push(layer.bias_trit(row).unwrap().to_i8());
    key
}

fn assert_canonical(net: &Net) {
    for layer in 0..net.depth() {
        let layer_ref = net.layer(layer).unwrap();
        for row in 0..layer_ref.rows() {
            assert_eq!(
                layer_ref.scale(row),
                Some(1.0),
                "第 {layer} 层第 {row} 行 scale 未规范化"
            );
        }
    }
    for layer in 0..net.depth().saturating_sub(1) {
        let layer = net.layer(layer).unwrap();
        for row in 0..layer.rows() {
            let first = layer
                .row(row)
                .unwrap()
                .iter()
                .copied()
                .chain(std::iter::once(layer.bias_trit(row).unwrap()))
                .find(|trit| *trit != Trit::Zero);
            assert_ne!(first, Some(Trit::Neg), "第 {row} 行符号未规范");
        }
        for row in 0..layer.rows().saturating_sub(1) {
            assert!(
                test_row_key(layer, row) <= test_row_key(layer, row + 1),
                "第 {row} 行未按字典序排列"
            );
        }
    }
}

#[test]
fn parses_canonical_rules_and_rejects_bad_shapes() {
    assert_eq!(GaugeRule::parse("nop").unwrap(), GaugeRule::Nop);
    assert_eq!(
        GaugeRule::parse("swap-adjacent 0").unwrap(),
        GaugeRule::SwapAdjacent { layer: 0 }
    );
    assert_eq!(
        GaugeRule::parse("swap-adjacent-row 1 2").unwrap(),
        GaugeRule::SwapAdjacentRow { layer: 1, row: 2 }
    );
    assert_eq!(
        GaugeRule::parse("negate-row 2 1").unwrap(),
        GaugeRule::NegateRow { layer: 2, row: 1 }
    );
    assert_eq!(
        GaugeRule::parse("set-scale 0 1 2.5").unwrap(),
        GaugeRule::SetScale {
            layer: 0,
            row: 1,
            value: 2.5
        }
    );
    assert_eq!(
        GaugeRule::parse("seq (swap-adjacent 0) (negate-row 0 0)").unwrap(),
        GaugeRule::Seq {
            first: Box::new(GaugeRule::SwapAdjacent { layer: 0 }),
            second: Box::new(GaugeRule::NegateRow { layer: 0, row: 0 })
        }
    );

    assert!(GaugeRule::parse("").is_err());
    assert!(GaugeRule::parse("swap-adjacent").is_err());
    assert!(GaugeRule::parse("swap-adjacent 0 extra").is_err());
    assert!(GaugeRule::parse("negate-row 0").is_err());
    assert!(GaugeRule::parse("set-scale 0 0 nope").is_err());
    assert!(GaugeRule::parse("unknown 0").is_err());
    assert!(GaugeRule::parse("seq nop nop").is_err());
    assert!(GaugeRule::parse("seq (nop)").is_err());
    assert!(GaugeRule::parse("seq (nop) (nop").is_err());
    assert!(GaugeRule::parse("seq (nop) (nop) extra").is_err());
}

#[test]
fn swap_rules_preserve_forward_on_xor() {
    let before = xor_net();
    for text in ["swap-adjacent 0", "swap-adjacent-row 0 0"] {
        let mut after = before.clone();
        apply_rule(&mut after, text);
        assert_forward_eq(&before, &after, 2);
        assert_eq!(after.arch(), before.arch());
    }
}

#[test]
fn swap_rules_preserve_forward_on_three_layers_with_row_one() {
    let before = three_layer_net();
    let mut after = before.clone();
    apply_rule(&mut after, "swap-adjacent-row 0 1");
    assert_forward_eq(&before, &after, 3);

    let mut twice = before.clone();
    apply_rule(&mut twice, "swap-adjacent-row 0 1");
    apply_rule(&mut twice, "swap-adjacent-row 0 1");
    assert_eq!(twice, before);
}

#[test]
fn negate_row_preserves_forward_and_is_an_involution() {
    let before = three_layer_net();
    let mut after = before.clone();
    apply_rule(&mut after, "negate-row 0 2");
    assert_forward_eq(&before, &after, 3);

    let mut twice = before.clone();
    apply_rule(&mut twice, "negate-row 0 2");
    apply_rule(&mut twice, "negate-row 0 2");
    assert_eq!(twice, before);
}

#[test]
fn set_scale_changes_reading_not_forward_and_last_write_wins() {
    let before = xor_net();
    let mut after = before.clone();
    apply_rule(&mut after, "set-scale 0 0 2.5");
    assert_forward_eq(&before, &after, 2);
    assert_eq!(after.layer(0).unwrap().scale(0), Some(2.5));

    apply_rule(&mut after, "set-scale 0 0 3.5");
    assert_eq!(after.layer(0).unwrap().scale(0), Some(3.5));
}

#[test]
fn invalid_rule_is_transactional_and_leaves_net_untouched() {
    let before = xor_net();
    let mut net = before.clone();
    let rule = GaugeRule::parse("negate-row 0 2").unwrap();
    assert!(rule.apply(&mut net).is_err());
    assert_eq!(net, before);

    let mut net = before.clone();
    let rule = GaugeRule::parse("set-scale 0 0 -1").unwrap();
    assert!(rule.apply(&mut net).is_err());
    assert_eq!(net, before);

    let one_layer = Net::new(vec![Layer::new(1, 2, &[1, -1], &[0]).unwrap()]).unwrap();
    let rule = GaugeRule::parse("negate-row 0 0").unwrap();
    assert!(rule.check(&one_layer).is_err());
}

#[test]
fn seq_matches_sequential_application_and_is_atomic() {
    let before = three_layer_net();
    let text = "seq (swap-adjacent-row 0 1) (negate-row 0 2)";
    let rule = GaugeRule::parse(text).unwrap();

    let mut composed = before.clone();
    rule.apply(&mut composed).unwrap();

    let mut sequential = before.clone();
    apply_rule(&mut sequential, "swap-adjacent-row 0 1");
    apply_rule(&mut sequential, "negate-row 0 2");

    assert_eq!(composed, sequential);
    assert_forward_eq(&before, &composed, 3);

    let mut twice = before.clone();
    apply_rule(&mut twice, "seq (negate-row 0 2) (negate-row 0 2)");
    assert_eq!(twice, before);

    let mut untouched = before.clone();
    let invalid = GaugeRule::parse("seq (swap-adjacent-row 0 1) (negate-row 0 3)").unwrap();
    assert!(invalid.apply(&mut untouched).is_err());
    assert_eq!(untouched, before);
}

fn sweep_rule_texts() -> Vec<String> {
    let mut rules = vec!["swap-adjacent 0".to_string()];
    for row in 0..2 {
        rules.push(format!("swap-adjacent-row 0 {row}"));
    }
    for row in 0..3 {
        rules.push(format!("negate-row 0 {row}"));
    }
    for row in 0..3 {
        rules.push(format!("set-scale 0 {row} 2.5"));
    }
    rules.push("swap-adjacent 1".to_string());
    rules.push("swap-adjacent-row 1 0".to_string());
    for row in 0..2 {
        rules.push(format!("negate-row 1 {row}"));
    }
    for row in 0..2 {
        rules.push(format!("set-scale 1 {row} 0.5"));
    }
    rules.push("seq (swap-adjacent-row 0 1) (negate-row 0 2)".to_string());
    rules.push("seq (negate-row 0 0) (set-scale 0 1 0.5)".to_string());
    rules.push("seq (swap-adjacent 1) (negate-row 1 0)".to_string());
    rules
}

#[test]
fn all_valid_sweep_positions_preserve_forward() {
    let before = three_layer_net();
    for text in sweep_rule_texts() {
        let mut net = before.clone();
        let rule = GaugeRule::parse(&text).unwrap();
        rule.check(&net).unwrap();
        rule.apply(&mut net).unwrap();
        assert_forward_eq(&before, &net, 3);
    }
}

#[test]
fn nested_seq_is_associative_on_network_effect() {
    let before = three_layer_net();
    let left_text = "seq (seq (swap-adjacent-row 0 1) (negate-row 0 2)) (set-scale 0 0 4.0)";
    let right_text = "seq (swap-adjacent-row 0 1) (seq (negate-row 0 2) (set-scale 0 0 4.0))";

    let mut left = before.clone();
    GaugeRule::parse(left_text)
        .unwrap()
        .apply(&mut left)
        .unwrap();
    let mut right = before.clone();
    GaugeRule::parse(right_text)
        .unwrap()
        .apply(&mut right)
        .unwrap();

    assert_eq!(left, right);
    assert_forward_eq(&before, &left, 3);
}

#[test]
fn repeated_structural_rules_round_trip_weights() {
    let before = three_layer_net();
    for text in [
        "swap-adjacent 0",
        "swap-adjacent-row 0 1",
        "negate-row 0 2",
        "set-scale 0 1 4.0",
    ] {
        let mut net = before.clone();
        apply_rule(&mut net, text);
        assert_ne!(net, before, "规则 `{text}` 应实际改权重/scale");
    }
}

#[test]
fn normalize_canonicalizes_three_layer_net_and_is_idempotent() {
    let before = three_layer_net();
    let rules = normalize_rules(&before).unwrap();
    assert!(!rules.is_empty(), "固定三层网应产生规范化规则");

    let after = normalize(&before).unwrap();
    assert_forward_eq(&before, &after, 3);
    assert_canonical(&after);
    assert!(
        normalize_rules(&after).unwrap().is_empty(),
        "规范形再规范化不应再产生规则"
    );

    let composed = normalize_rule(&before).unwrap();
    let parsed = GaugeRule::parse(&composed.to_string()).unwrap();
    let mut via_rule = before.clone();
    parsed.apply(&mut via_rule).unwrap();
    assert_eq!(via_rule, after, "折叠规则与逐条规范化应落到同一网络");
}

#[test]
fn normalize_is_forward_invariant_and_idempotent_on_random_nets() {
    for seed in 0..16 {
        let before = Net::random(&[3, 4, 3, 2], seed).unwrap();
        let after = normalize(&before).unwrap();
        assert_forward_eq(&before, &after, 3);
        assert_canonical(&after);
        assert!(
            normalize_rules(&after).unwrap().is_empty(),
            "seed {seed} 的规范形不再产生规则"
        );
    }
}

#[test]
fn normalize_rejects_residual_layers() {
    let net = Net::new(vec![
        Layer::new(2, 2, &[1, 0, 0, 1], &[0, 0]).unwrap().residual(),
        Layer::new(1, 2, &[1, -1], &[0]).unwrap(),
    ])
    .unwrap();
    assert!(normalize(&net).is_err());
    assert!(normalize_rules(&net).is_err());
}

fn normalize_after_rule(net: &Net, text: &str) -> Net {
    let mut transformed = net.clone();
    apply_rule(&mut transformed, text);
    normalize(&transformed).unwrap()
}

fn canonicalize_after_rule(net: &Net, text: &str) -> Net {
    let mut transformed = net.clone();
    apply_rule(&mut transformed, text);
    canonicalize(&transformed).unwrap()
}

fn has_duplicate_hidden_rows(net: &Net) -> bool {
    for layer in 0..net.depth().saturating_sub(1) {
        let layer_ref = net.layer(layer).unwrap();
        let mut keys: Vec<Vec<i8>> = (0..layer_ref.rows())
            .map(|row| test_row_key(layer_ref, row))
            .collect();
        keys.sort();
        if keys.windows(2).any(|window| window[0] == window[1]) {
            return true;
        }
    }
    false
}

fn has_zero_hidden_row(net: &Net) -> bool {
    for layer in 0..net.depth().saturating_sub(1) {
        let layer_ref = net.layer(layer).unwrap();
        for row in 0..layer_ref.rows() {
            let first = layer_ref
                .row(row)
                .unwrap()
                .iter()
                .copied()
                .chain(std::iter::once(layer_ref.bias_trit(row).unwrap()))
                .find(|trit| *trit != Trit::Zero);
            if first.is_none() {
                return true;
            }
        }
    }
    false
}

fn has_degenerate_hidden_rows(net: &Net) -> bool {
    has_duplicate_hidden_rows(net) || has_zero_hidden_row(net)
}

#[test]
fn normalize_is_invariant_under_single_gauge_rules() {
    let before = three_layer_net();
    let base = normalize(&before).unwrap();
    for text in [
        "swap-adjacent 0",
        "swap-adjacent-row 0 0",
        "swap-adjacent-row 0 1",
        "negate-row 0 0",
        "negate-row 0 2",
        "set-scale 0 0 2.5",
        "set-scale 1 1 0.5",
        "set-scale 2 0 3.0",
    ] {
        assert_eq!(normalize_after_rule(&before, text), base, "规则 `{text}`");
    }
}

#[test]
fn normalize_is_invariant_under_gauge_rules_on_random_nets() {
    for seed in 0..32 {
        let before = Net::random(&[3, 4, 3, 2], seed).unwrap();
        let base = normalize(&before).unwrap();
        let mut texts = Vec::new();

        for layer in 0..before.depth() {
            let rows = before.layer(layer).unwrap().rows();
            for row in 0..rows {
                texts.push(format!("set-scale {layer} {row} 1.5"));
            }
            if layer + 1 == before.depth() {
                continue;
            }
            for row in 0..rows.saturating_sub(1) {
                texts.push(format!("swap-adjacent-row {layer} {row}"));
            }
            for row in 0..rows {
                texts.push(format!("negate-row {layer} {row}"));
            }
            texts.push(format!("swap-adjacent {layer}"));
        }

        for text in texts {
            let after = normalize_after_rule(&before, &text);
            assert_forward_eq(&base, &after, 3);
            if !has_degenerate_hidden_rows(&before) && !has_degenerate_hidden_rows(&base) {
                assert_eq!(after, base, "seed {seed} 规则 `{text}`");
            }
        }
    }
}

#[test]
fn normalize_exact_invariance_has_degenerate_row_counterexamples() {
    let duplicate = Net::random(&[3, 4, 3, 2], 20).unwrap();
    assert!(
        has_duplicate_hidden_rows(&duplicate),
        "seed 20 应含重复隐藏行"
    );
    let base = normalize(&duplicate).unwrap();
    let after = normalize_after_rule(&duplicate, "swap-adjacent-row 0 2");
    assert_ne!(after, base, "重复行让精确规范形不唯一");
    assert_forward_eq(&base, &after, 3);

    let zero = Net::random(&[3, 4, 3, 2], 25).unwrap();
    assert!(has_zero_hidden_row(&zero), "seed 25 应含全零隐藏行");
    let base = normalize(&zero).unwrap();
    let after = normalize_after_rule(&zero, "negate-row 0 0");
    assert_ne!(after, base, "全零行使符号规范形不唯一");
    assert_forward_eq(&base, &after, 3);
}

#[test]
fn canonicalize_is_exact_on_degenerate_rows() {
    for (seed, text) in [(20, "swap-adjacent-row 0 2"), (25, "negate-row 0 0")] {
        let before = Net::random(&[3, 4, 3, 2], seed).unwrap();
        let base = canonicalize(&before).unwrap();
        let after = canonicalize_after_rule(&before, text);
        assert_eq!(after, base, "seed {seed} 的规范形应逐位相等");
        assert_forward_eq(&base, &after, 3);
        assert_eq!(canonicalize(&base).unwrap(), base, "规范形应幂等");

        let canonical = canonicalize_with_rules(&before).unwrap();
        let mut replayed = before.clone();
        canonical.rule.apply(&mut replayed).unwrap();
        assert_eq!(
            replayed, canonical.net,
            "seed {seed} 的退化轨道也应能由规则重放"
        );
    }
}

#[test]
fn canonicalize_with_rules_replays_the_exact_canonical_net() {
    for seed in 0u64..8 {
        let before = Net::random(&[3, 4, 3, 2], seed).unwrap();
        let canonical = canonicalize_with_rules(&before).unwrap();
        assert_eq!(
            canonical.net,
            canonicalize(&before).unwrap(),
            "seed {seed} 的规则版与网版规范形应一致"
        );

        let mut replayed = before.clone();
        canonical.rule.apply(&mut replayed).unwrap();
        assert_eq!(replayed, canonical.net, "seed {seed} 规则应逐位重放规范网");
        assert_forward_eq(&before, &replayed, 3);

        let reparsed = GaugeRule::parse(&canonical.rule.to_string()).unwrap();
        assert_eq!(reparsed, canonical.rule, "seed {seed} 规则文本应可往返");
        let mut replayed_from_text = before.clone();
        reparsed.apply(&mut replayed_from_text).unwrap();
        assert_eq!(replayed_from_text, canonical.net);
    }

    let before = three_layer_net();
    let canonical = canonicalize_with_rules(&before).unwrap();
    let mut replayed = before.clone();
    canonical.rule.apply(&mut replayed).unwrap();
    assert_eq!(replayed, canonical.net);
    assert_eq!(canonical.net, canonicalize(&before).unwrap());
}

#[test]
fn canonicalize_handles_five_hidden_rows_with_pruning() {
    let before = Net::random(&[3, 5, 3, 2], 0).unwrap();
    let canonical = canonicalize_with_rules(&before).unwrap();

    assert_eq!(canonical.candidates, 184_320);
    assert!(canonical.filtered > 0, "5 行网应有候选被逐层最小键过滤");
    assert!(
        canonical.filtered + canonical.pruned > 0,
        "轨道应被过滤或剪枝收窄"
    );
    assert!(
        canonical.visited < canonical.candidates,
        "不应访问全部叶节点"
    );

    let mut replayed = before.clone();
    canonical.rule.apply(&mut replayed).unwrap();
    assert_eq!(replayed, canonical.net);
    assert_forward_eq(&before, &canonical.net, 3);
}

#[test]
fn canonicalize_accepts_six_hidden_rows_under_node_budget() {
    let before = Net::random(&[3, 6, 3, 2], 0).unwrap();
    let canonical = canonicalize_with_rules(&before).unwrap();

    assert_eq!(canonical.candidates, 2_211_840);
    assert!(canonical.expanded < MAX_SEARCH_NODES, "节点预算应留有余量");
    assert!(canonical.pruned > 0);
    assert!(canonical.visited < canonical.candidates);

    let mut replayed = before.clone();
    canonical.rule.apply(&mut replayed).unwrap();
    assert_eq!(replayed, canonical.net);
    assert_forward_eq(&before, &canonical.net, 3);
}

#[test]
fn canonicalize_accepts_seven_hidden_rows_under_node_budget() {
    let before = Net::random(&[3, 7, 2], 0).unwrap();
    let canonical = canonicalize_with_rules(&before).unwrap();

    assert_eq!(canonical.candidates, 645_120);
    assert!(
        canonical.filtered > 0,
        "根层过滤应跳过首层键不是最小值的候选"
    );
    assert!(canonical.expanded < MAX_SEARCH_NODES, "节点预算应留有余量");
    assert!(canonical.visited < canonical.candidates);

    let mut replayed = before.clone();
    canonical.rule.apply(&mut replayed).unwrap();
    assert_eq!(replayed, canonical.net);
    assert_forward_eq(&before, &canonical.net, 3);
}

#[test]
fn canonicalize_accepts_seven_plus_three_hidden_rows_under_node_budget() {
    let before = Net::random(&[3, 7, 3, 2], 0).unwrap();
    let canonical = canonicalize_with_rules(&before).unwrap();

    assert_eq!(canonical.candidates, 30_965_760);
    assert!(
        canonical.candidates > MAX_LAYER_CANDIDATES,
        "总候选数可以超过单层上限"
    );
    assert!(canonical.filtered > 0);
    assert!(canonical.expanded < MAX_SEARCH_NODES, "节点预算应留有余量");
    assert!(canonical.visited < canonical.candidates);

    let mut replayed = before.clone();
    canonical.rule.apply(&mut replayed).unwrap();
    assert_eq!(replayed, canonical.net);
    assert_forward_eq(&before, &canonical.net, 3);
}

#[test]
fn canonicalize_accepts_seven_plus_six_hidden_rows_under_node_budget() {
    let before = Net::random(&[3, 7, 6, 2], 0).unwrap();
    let canonical = canonicalize_with_rules(&before).unwrap();

    assert_eq!(canonical.candidates, 29_727_129_600);
    assert!(
        canonical.candidates > MAX_LAYER_CANDIDATES,
        "总候选数可以超过单层上限"
    );
    assert!(canonical.filtered > 0);
    assert!(canonical.expanded < MAX_SEARCH_NODES, "节点预算应留有余量");
    assert!(canonical.visited < canonical.candidates);

    let mut replayed = before.clone();
    canonical.rule.apply(&mut replayed).unwrap();
    assert_eq!(replayed, canonical.net);
    assert_forward_eq(&before, &canonical.net, 3);
}

#[test]
fn canonicalize_accepts_seven_plus_seven_hidden_rows_under_node_budget() {
    let before = Net::random(&[3, 7, 7, 2], 0).unwrap();
    let canonical = canonicalize_with_rules(&before).unwrap();

    assert_eq!(canonical.candidates, 416_179_814_400);
    assert!(
        canonical.filtered > canonical.expanded,
        "过滤应吃掉绝大多数候选"
    );
    assert!(canonical.expanded < MAX_SEARCH_NODES, "节点预算应留有余量");
    assert!(canonical.visited < canonical.candidates);

    let mut replayed = before.clone();
    canonical.rule.apply(&mut replayed).unwrap();
    assert_eq!(replayed, canonical.net);
    assert_forward_eq(&before, &canonical.net, 3);
}

#[test]
fn canonicalize_is_invariant_under_single_gauge_rules() {
    let before = three_layer_net();
    let base = canonicalize(&before).unwrap();
    for text in [
        "swap-adjacent 0",
        "swap-adjacent-row 0 0",
        "negate-row 0 0",
        "set-scale 0 0 2.5",
        "set-scale 2 0 3.0",
        "seq (swap-adjacent 1) (negate-row 1 0)",
    ] {
        assert_eq!(
            canonicalize_after_rule(&before, text),
            base,
            "规则 `{text}`"
        );
    }
    assert_eq!(canonicalize(&base).unwrap(), base, "规范形应幂等");
}

#[test]
fn canonicalize_is_forward_invariant_on_random_nets() {
    for seed in 0u64..16 {
        let before = Net::random(&[3, 4, 3, 2], seed).unwrap();
        let base = canonicalize(&before).unwrap();
        assert_forward_eq(&before, &base, 3);
        assert_eq!(canonicalize(&base).unwrap(), base, "seed {seed} 应幂等");

        for text in [
            format!("swap-adjacent-row 0 {}", seed % 3),
            format!("negate-row 1 {}", seed % 3),
            "swap-adjacent 0".to_string(),
        ] {
            let after = canonicalize_after_rule(&before, &text);
            assert_eq!(after, base, "seed {seed} 规则 `{text}`");
        }
    }
}

#[test]
fn canonicalize_is_invariant_under_combined_gauge_rules() {
    for seed in 0u64..8 {
        let before = Net::random(&[3, 4, 3, 2], seed).unwrap();
        let base = canonicalize(&before).unwrap();
        let mut transformed = before.clone();
        for layer in 0..before.depth().saturating_sub(1) {
            let rows = before.layer(layer).unwrap().rows();
            for row in 0..rows {
                if (seed as usize + layer + row) % 2 == 1 {
                    apply_rule(&mut transformed, &format!("negate-row {layer} {row}"));
                }
            }
            if (seed as usize + layer).is_multiple_of(2) {
                apply_rule(&mut transformed, &format!("swap-adjacent {layer}"));
            }
        }
        let after = canonicalize(&transformed).unwrap();
        assert_eq!(after, base, "seed {seed} 的复合 gauge 变换应落回同一代表");
    }
}

#[test]
fn canonicalize_rejects_too_many_candidates() {
    // 9 行单层的候选数是 9! · 2^9 = 185_794_560，超过单层上限，必须明确报错。
    let net = Net::new(vec![
        Layer::new(9, 2, &[0; 18], &[0; 9]).unwrap(),
        Layer::new(1, 9, &[0; 9], &[0]).unwrap(),
    ])
    .unwrap();
    assert!(canonicalize(&net).is_err());
}

#[test]
#[ignore = "manual degenerate eight-row acceptance; 13.8 s in debug, 1.4 s in release"]
fn canonicalize_accepts_degenerate_eight_hidden_rows_under_budgets() {
    // 退化网：8 条隐藏行完全相同，输出层列不对称（最坏情况，兄弟去重只能合并
    // 一部分）。实测 release 约 1.37 秒，瓶颈是根层扫满 10_321_920 个候选；
    // 这里确认生产预算下仍成功、规则重放逐位一致。
    let row = [1i8, 0, -1];
    let weights: Vec<i8> = (0..8).flat_map(|_| row).collect();
    let out_weights: Vec<i8> = (0..16).map(|i| [1i8, 0, -1][(i * 7 + 1) % 3]).collect();
    let before = Net::new(vec![
        Layer::new(8, 3, &weights, &[0; 8]).unwrap(),
        Layer::new(2, 8, &out_weights, &[0; 2]).unwrap(),
    ])
    .unwrap();
    let canonical = canonicalize_with_rules(&before).unwrap();

    assert_eq!(canonical.candidates, 10_321_920);
    assert!(canonical.scanned <= MAX_SCAN_WORK, "扫描量应在预算内");
    assert!(canonical.expanded < MAX_SEARCH_NODES, "节点预算应留有余量");
    assert!(canonical.deduped > 0, "退化网应命中兄弟去重");

    let mut replayed = before.clone();
    canonical.rule.apply(&mut replayed).unwrap();
    assert_eq!(replayed, canonical.net);
    assert_forward_eq(&before, &canonical.net, 3);
}

#[test]
fn canonicalize_accepts_eight_hidden_rows_under_budgets() {
    // 8 行单层 10_321_920 个候选：候选按编号惰性生成，不再整层物化，
    // 因此这一档在单层上限与扫描预算内可算。
    let before = Net::random(&[3, 8, 2], 0).unwrap();
    let canonical = canonicalize_with_rules(&before).unwrap();

    assert_eq!(canonical.candidates, 10_321_920);
    assert!(
        canonical.candidates <= MAX_LAYER_CANDIDATES,
        "8 行应在单层上限内"
    );
    assert!(canonical.scanned <= MAX_SCAN_WORK, "扫描量应在预算内");
    assert!(
        canonical.filtered > canonical.expanded,
        "过滤应吃掉绝大多数候选"
    );
    assert!(canonical.expanded < MAX_SEARCH_NODES, "节点预算应留有余量");

    let mut replayed = before.clone();
    canonical.rule.apply(&mut replayed).unwrap();
    assert_eq!(replayed, canonical.net);
    assert_forward_eq(&before, &canonical.net, 3);
}
