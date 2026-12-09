//! 结构级 gauge 规则的 Rust 侧差分锚点。
//!
//! 这里不证明任意网络——只做两件事：
//! - 解析器把文本规则变成真实的结构编辑计划；
//! - 在小网络的全部三值输入上，规则执行前后的 `Net::forward` 逐点相等。
//!
//! Lean 侧的 `GaugeRule` 模型与这些规则同名、同语义；固定 XOR 向量另由
//! `scripts/wsp_gauge_align.py` 与 `GaugeDump.lean` 对齐。

use trit_wspace::gauge::{normalize, normalize_rule, normalize_rules, GaugeRule};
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

fn test_row_key(layer: &Layer, row: usize) -> (Vec<i8>, u32) {
    let mut key: Vec<i8> = layer
        .row(row)
        .unwrap()
        .iter()
        .map(|trit| trit.to_i8())
        .collect();
    key.push(layer.bias_trit(row).unwrap().to_i8());
    (key, layer.scale(row).unwrap().to_bits())
}

fn assert_canonical(net: &Net) {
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
