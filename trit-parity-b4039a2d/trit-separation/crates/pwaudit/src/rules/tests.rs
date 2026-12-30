use super::*;

fn rules(words: &[&str], preset: Preset) -> Rules {
    Rules {
        words: words.iter().map(|s| s.to_string()).collect(),
        spec: RuleSpec::preset(preset),
        mask: None,
        order: Order::Word,
    }
}

#[test]
fn class_order_same_candidates_same_count() {
    let spec = RuleSpec::parse("variants = dict, cap\ndigit_max = 2\nyears = 1900-1901\n").unwrap();
    let mk = |order| Rules {
        words: vec!["a".to_string(), "b".to_string()],
        spec: spec.clone(),
        mask: None,
        order,
    };
    let mut word = Vec::new();
    let mut class = Vec::new();
    let nw = mk(Order::Word).for_each(|s, v| {
        word.push((s.to_string(), v));
        true
    });
    let nc = mk(Order::Class).for_each(|s, v| {
        class.push((s.to_string(), v));
        true
    });
    assert_eq!(nw, nc);
    assert_eq!(nc, spec.per_word() * 2);
    word.sort();
    class.sort();
    assert_eq!(word, class, "两种顺序的候选集合必须完全相同");
}

#[test]
fn class_order_spreads_by_rule_first() {
    let r = Rules {
        words: vec!["a".to_string(), "b".to_string()],
        spec: RuleSpec::preset(Preset::Dict),
        mask: None,
        order: Order::Class,
    };
    let mut seen = Vec::new();
    r.for_each(|s, v| {
        seen.push((s.to_string(), v));
        true
    });
    assert_eq!(seen[0], ("a".to_string(), "dict"));
    assert_eq!(seen[1], ("b".to_string(), "dict"));
    assert_eq!(seen[2], ("a".to_string(), "dict:lower"));
    assert_eq!(seen[3], ("b".to_string(), "dict:lower"));
}

#[test]
fn class_order_years_newest_first() {
    let spec = RuleSpec::parse("variants = dict\ndigit_max = 0\nyears = 1990-1992\n").unwrap();
    let r = Rules {
        words: vec!["w".to_string()],
        spec,
        mask: None,
        order: Order::Class,
    };
    let mut seen = Vec::new();
    r.for_each(|s, v| {
        seen.push((s.to_string(), v));
        true
    });
    assert_eq!(seen[1].0, "w1992");
    assert_eq!(seen[2].0, "w1991");
    assert_eq!(seen[3].0, "w1990");
}

#[test]
fn rank_order_same_candidates_same_count() {
    let mut sets = Vec::new();
    for order in [Order::Word, Order::Class, Order::Rank] {
        let r = Rules {
            words: vec!["a".to_string(), "b".to_string()],
            spec: RuleSpec::preset(Preset::Wide),
            mask: None,
            order,
        };
        let mut seen = Vec::new();
        let n = r.for_each(|s, v| {
            seen.push((s.to_string(), v));
            true
        });
        assert_eq!(n, RuleSpec::preset(Preset::Wide).per_word() * 2);
        seen.sort();
        sets.push(seen);
    }
    assert_eq!(sets[0], sets[1], "rank 与 word 的候选集合必须完全相同");
    assert_eq!(sets[1], sets[2], "rank 与 class 的候选集合必须完全相同");
}

#[test]
fn rank_matches_class_across_specs() {
    // 三个分块边界：没有数字尾巴 / 尾巴只到两位 / 满额四位 + 年份窗口。
    let specs = vec![
        RuleSpec::parse("variants = dict\ndigit_max = 0\nyears = 1990-1992\n").unwrap(),
        RuleSpec::parse("variants = dict\ndigit_max = 100\nyears = 1990-1995\n").unwrap(),
        RuleSpec::preset(Preset::Full),
    ];
    for (i, spec) in specs.into_iter().enumerate() {
        let mut sets = Vec::new();
        for order in [Order::Class, Order::Rank] {
            let r = Rules {
                words: vec!["w".to_string()],
                spec: spec.clone(),
                mask: None,
                order,
            };
            let mut seen = Vec::new();
            let n = r.for_each(|s, _| {
                seen.push(s.to_string());
                true
            });
            assert_eq!(n, spec.per_word());
            seen.sort();
            sets.push(seen);
        }
        assert_eq!(
            sets[0], sets[1],
            "第 {i} 组规格下 rank 与 class 的候选集合必须相同"
        );
    }
}

#[test]
fn rank_order_puts_short_tails_first() {
    let r = Rules {
        words: vec!["w".to_string()],
        spec: RuleSpec::preset(Preset::Wide),
        mask: None,
        order: Order::Rank,
    };
    let mut seen = Vec::new();
    r.for_each(|s, v| {
        seen.push((s.to_string(), v));
        true
    });
    let pos = |needle: &str| seen.iter().position(|(s, _)| s == needle).unwrap();
    assert_eq!(seen[7].0, "w0", "七个单串变体之后立刻是 1 位数字");
    assert!(pos("w1999") < pos("w1000"), "年份块在四位数字块之前");
    assert!(pos("w!") < pos("w1000"), "符号尾巴在四位数字之前");
    assert!(pos("w1000") < pos("w0001"), "四位数字在补零四位之前");
}

#[test]
fn wide_preset_counts_and_expansions() {
    let spec = RuleSpec::preset(Preset::Wide);
    assert_eq!(spec.variants.len(), 10);
    assert_eq!(spec.per_word(), 7 + 11 + 110 + 10_000 + 10_000 + 200);
    let r = Rules {
        words: vec!["w".to_string()],
        spec: spec.clone(),
        mask: None,
        order: Order::Word,
    };
    let mut n = 0u64;
    r.for_each(|_, _| {
        n += 1;
        true
    });
    assert_eq!(n, spec.per_word());
}

#[test]
fn expansion_variants_emit_expected_families() {
    let spec =
        RuleSpec::parse("variants = symbol, sep, pad4\ndigit_max = 0\nyears = off\n").unwrap();
    let r = Rules {
        words: vec!["ab".to_string()],
        spec: spec.clone(),
        mask: None,
        order: Order::Word,
    };
    let mut by_via = std::collections::HashMap::new();
    let n = r.for_each(|_, v| {
        *by_via.entry(v).or_insert(0u64) += 1;
        true
    });
    assert_eq!(n, 11 + 110 + 10_000);
    assert_eq!(by_via.get("rule:symbol"), Some(&11));
    assert_eq!(by_via.get("rule:sep"), Some(&110));
    assert_eq!(by_via.get("rule:pad4"), Some(&10_000));
}

#[test]
fn count_matches_estimate_dict_only() {
    let r = rules(&["alpha", "beta", "gamma"], Preset::Dict);
    assert_eq!(r.estimate(), 3 * 7);
}

#[test]
fn count_matches_estimate_basic() {
    let r = rules(&["alpha", "beta"], Preset::Basic);
    let mut n = 0u64;
    r.for_each(|_, _| {
        n += 1;
        true
    });
    assert_eq!(n, r.estimate());
    assert_eq!(n, 2 * (7 + 100));
}

#[test]
fn count_matches_estimate_full() {
    let r = rules(&["x"], Preset::Full);
    assert_eq!(r.estimate(), 7 + 10_000 + 200);
}

#[test]
fn preset_specs_match_presets() {
    for p in [Preset::Dict, Preset::Basic, Preset::Full] {
        let s = RuleSpec::preset(p);
        assert_eq!(s.variants.len(), 7);
        assert_eq!(s.per_word(), rules(&["w"], p).estimate());
        let _ = p.name();
    }
}

#[test]
fn rules_file_full_equals_preset_full() {
    let text = "variants = dict, lower, upper, cap, rev, dup, leet\n\
                    digit_max = 10000\n\
                    years = 1900-2099\n";
    let spec = RuleSpec::parse(text).unwrap();
    assert_eq!(spec, RuleSpec::preset(Preset::Full));
    assert_eq!(spec.per_word(), 7 + 10_000 + 200);
}

#[test]
fn rules_file_defaults_and_off() {
    let spec = RuleSpec::parse("# 空文件也合法\nyears = off\n").unwrap();
    assert_eq!(spec.variants.len(), 7);
    assert_eq!(spec.digits.max, 100);
    assert_eq!(spec.years, None);
}

#[test]
fn rules_file_rejects_bad_input() {
    assert!(RuleSpec::parse("bogus = 1\n").is_err());
    assert!(RuleSpec::parse("variants = dict, nope\n").is_err());
    assert!(RuleSpec::parse("variants = dict, dict\n").is_err());
    assert!(RuleSpec::parse("years = 2099-1900\n").is_err());
    assert!(RuleSpec::parse("years = 1900\n").is_err());
    assert!(RuleSpec::parse("digit_max = -1\n").is_err());
    assert!(RuleSpec::parse("digit_max = 10000001\n").is_err());
    assert!(RuleSpec::parse("variants = dict\nvariants = cap\n").is_err());
}

#[test]
fn custom_spec_generation_respects_switch() {
    let spec = RuleSpec::parse("variants = dict, cap\ndigit_max = 3\nyears = 1900-1901\n").unwrap();
    let r = Rules {
        words: vec!["ab".to_string()],
        spec: spec.clone(),
        mask: None,
        order: Order::Word,
    };
    let mut seen = Vec::new();
    let n = r.for_each(|s, via| {
        seen.push((s.to_string(), via));
        true
    });
    assert_eq!(n, spec.per_word());
    assert_eq!(seen[0].1, "dict");
    assert_eq!(seen[1].1, "dict:cap");
    assert_eq!(seen[2].1, "rule:digits");
    assert_eq!(seen[2].0, "ab0");
    assert_eq!(seen[3].0, "ab1");
    assert_eq!(seen[4].0, "ab2");
    assert_eq!(seen[5].0, "ab1900");
    assert_eq!(seen[6].0, "ab1901");
}

#[test]
fn mask_space_math() {
    assert_eq!(mask_space("?l?l?d?d"), Some(26 * 26 * 10 * 10));
    assert_eq!(mask_space("?d?d"), Some(100));
    assert_eq!(mask_space("abc?"), None);
}

#[test]
fn mask_enumeration_is_complete() {
    let mut buf = String::new();
    let mut f = |s: &str, _| {
        buf.push_str(s);
        buf.push(',');
        true
    };
    let tries = mask_for_each("?d?d", &mut f);
    assert_eq!(tries, 100);
    assert!(buf.starts_with("00,01,"));
}
