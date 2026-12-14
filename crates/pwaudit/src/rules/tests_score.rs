use super::*;

#[test]
fn score_model_parse_rejects_bad_input() {
    assert!(ScoreModel::parse_weights("d1 = 1.0\nv:cap = 0.5\n").is_ok());
    assert!(ScoreModel::parse_weights("nope = 1.0\n").is_err());
    assert!(ScoreModel::parse_weights("d1 = -1\n").is_err());
    assert!(ScoreModel::parse_weights("d1 = NaN\n").is_err());
    let f = ScoreModel::parse_freq("alpha\t3\nbeta 5\n# 注释\n");
    assert_eq!(f.get("alpha"), Some(&3));
    assert_eq!(f.get("beta"), Some(&5));
}

#[test]
fn scored_order_same_candidates_and_respects_weights() {
    let mut model = ScoreModel::default();
    model.weights.insert("d1".to_string(), 5.0);
    model.freq.insert("b".to_string(), 9);
    let spec = RuleSpec::preset(Preset::Wide);
    let r = Rules {
        words: vec!["a".to_string(), "b".to_string()],
        spec: spec.clone(),
        mask: None,
        order: Order::Score,
    };
    let mut seen = Vec::new();
    let n = r.for_each_scored(
        &mut |s, v| {
            seen.push((s.to_string(), v));
            true
        },
        &model,
    );
    assert_eq!(n, spec.per_word() * 2);
    assert_eq!(seen[0].0, "b0", "权重最高的 d1 块先走，块内 b 频率高");

    let mut scored: Vec<String> = seen.iter().map(|(s, _)| s.clone()).collect();
    scored.sort();
    let c = Rules {
        words: vec!["a".to_string(), "b".to_string()],
        spec,
        mask: None,
        order: Order::Class,
    };
    let mut class = Vec::new();
    c.for_each(|s, _| {
        class.push(s.to_string());
        true
    });
    class.sort();
    assert_eq!(scored, class, "打分排序的候选集合必须与 class 相同");
}
