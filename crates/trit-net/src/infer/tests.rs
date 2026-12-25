use super::*;
use crate::model::{Layer, Model};

fn model(json: &str) -> Model {
    Model::from_json(json).unwrap()
}

/// 单层：out = sign(x0 + x1)。
fn sum_model() -> Model {
    model(r#"{"layers":[{"inputs":2,"outputs":1,"weights":[[1,1]],"bias":[0]}]}"#)
}

#[test]
fn binary_forward_is_sign_of_weighted_sum() {
    let model = sum_model();
    assert_eq!(
        forward(&model, &[Ternary::False, Ternary::False]).unwrap(),
        vec![Sign::Neg]
    );
    assert_eq!(
        forward(&model, &[Ternary::True, Ternary::False]).unwrap(),
        vec![Sign::Zero]
    );
    assert_eq!(
        forward(&model, &[Ternary::True, Ternary::True]).unwrap(),
        vec![Sign::Pos]
    );
}

#[test]
fn forward_rejects_unknown_with_index_instead_of_collapsing_to_zero() {
    let model = sum_model();
    assert_eq!(
        forward(&model, &[Ternary::False, Ternary::Unknown]),
        Err(ModelError::UnknownInput(1))
    );
}

#[test]
fn hand_built_invalid_model_is_rejected_instead_of_panicking() {
    // 复审 H09：outputs=1 但 weights=[] 曾让 forward 在 weights[0] 处 panic。
    let broken = Model {
        layers: vec![Layer {
            inputs: 1,
            outputs: 1,
            weights: Vec::new(),
            bias: vec![0],
        }],
    };
    assert!(matches!(
        forward(&broken, &[Ternary::True]),
        Err(ModelError::Shape { layer: 0, .. })
    ));
    assert!(matches!(
        analyze(&broken, &[Ternary::True], 4),
        Err(ModelError::Shape { layer: 0, .. })
    ));
    // 层间不衔接同样在入口拒绝，而不是在第二层索引错位。
    let disconnected = Model {
        layers: vec![
            Layer {
                inputs: 2,
                outputs: 2,
                weights: vec![vec![1, 0], vec![0, 1]],
                bias: vec![0, 0],
            },
            Layer {
                inputs: 3,
                outputs: 1,
                weights: vec![vec![1, 0, 0]],
                bias: vec![0],
            },
        ],
    };
    assert!(matches!(
        forward(&disconnected, &[Ternary::True, Ternary::True]),
        Err(ModelError::Shape { layer: 1, .. })
    ));
}

#[test]
fn ambiguous_output_carries_both_witnesses() {
    let model = sum_model();
    let analysis = analyze(&model, &[Ternary::Unknown, Ternary::Unknown], 16).unwrap();
    assert!(analysis.exact);
    assert_eq!(analysis.completions, 4);
    assert_eq!(analysis.unknown_inputs, vec![0, 1]);
    let Outcome::Ambiguous { pos, neg } = &analysis.outputs[0] else {
        panic!("期望未定，实际 {:?}", analysis.outputs[0]);
    };
    let pos = pos.as_ref().expect("应有 +1 见证");
    let neg = neg.as_ref().expect("应有 -1 见证");
    assert_eq!(pos.values, vec![Ternary::True, Ternary::True]);
    assert_eq!(neg.values, vec![Ternary::False, Ternary::False]);
    for (witness, expected) in [(pos, Sign::Pos), (neg, Sign::Neg)] {
        let mut inputs = vec![Ternary::Unknown; 2];
        for (slot, value) in inputs.iter_mut().zip(witness.values.iter()) {
            *slot = *value;
        }
        assert_eq!(forward(&model, &inputs).unwrap()[0], expected);
    }
}

#[test]
fn independent_unknown_does_not_block_a_definite_output() {
    // 输出只看 x0（权重 1,0），x1 未知也不影响。
    let model = model(r#"{"layers":[{"inputs":2,"outputs":1,"weights":[[1,0]],"bias":[0]}]}"#);
    let analysis = analyze(&model, &[Ternary::True, Ternary::Unknown], 16).unwrap();
    assert_eq!(analysis.outputs[0], Outcome::Definite(Sign::Pos));
    assert_eq!(analysis.conservative[0], Some(Sign::Pos));
}

#[test]
fn cancellation_is_exact_but_interval_is_blind() {
    // h0 = sign(x), h1 = sign(-x)，输出取 h0 + h1 恒为 0。
    let model = model(
        r#"{"layers":[
            {"inputs":1,"outputs":2,"weights":[[1],[-1]],"bias":[0,0]},
            {"inputs":2,"outputs":1,"weights":[[1,1]],"bias":[0]}
        ]}"#,
    );
    let analysis = analyze(&model, &[Ternary::Unknown], 16).unwrap();
    assert_eq!(analysis.outputs[0], Outcome::Definite(Sign::Zero));
    assert_eq!(
        analysis.conservative[0], None,
        "区间应看不见相关性，给出弃权"
    );
    assert_eq!(analysis.definite_count(), 1);
    assert_eq!(analysis.conservative_definite_count(), 0);
}

#[test]
fn budget_is_inclusive() {
    // 4 个补全、预算正好 4：必须真的枚举，而不是差一判成超预算。
    let model = sum_model();
    let analysis = analyze(&model, &[Ternary::Unknown, Ternary::Unknown], 4).unwrap();
    assert!(analysis.exact);
    assert_eq!(analysis.completions, 4);
}

#[test]
fn over_budget_reports_exceeded_without_lying() {
    let model = sum_model();
    let analysis = analyze(&model, &[Ternary::Unknown, Ternary::Unknown], 3).unwrap();
    assert!(!analysis.exact);
    assert_eq!(analysis.completions, 0);
    assert_eq!(analysis.outputs[0], Outcome::BudgetExceeded);
}

#[test]
fn wrong_input_count_is_rejected() {
    let model = sum_model();
    assert!(analyze(&model, &[Ternary::True], 16).is_err());
    assert!(forward(&model, &[Ternary::True]).is_err());
}

#[test]
fn model_validation_rejects_bad_weights() {
    assert!(Model::from_json(r#"{"layers":[]}"#).is_err());
    assert!(
        Model::from_json(r#"{"layers":[{"inputs":1,"outputs":1,"weights":[[2]],"bias":[0]}]}"#)
            .is_err()
    );
    assert!(
        Model::from_json(
            r#"{"layers":[
                {"inputs":2,"outputs":1,"weights":[[1,1]],"bias":[0]},
                {"inputs":3,"outputs":1,"weights":[[1,1,1]],"bias":[0]}
            ]}"#
        )
        .is_err()
    );
}

#[test]
fn negative_weight_interval_spans_for_unknown_input() {
    // w=-1、输入 X：端点项是 (w*lows, w*highs) = (+1, -1)，区间 [-1,+1] 应弃权。
    // 下界不取端点最小值（或取错端点）会把区间折成单点。
    let model = model(r#"{"layers":[{"inputs":1,"outputs":1,"weights":[[-1]],"bias":[0]}]}"#);
    let analysis = analyze(&model, &[Ternary::Unknown], 4).unwrap();
    assert_eq!(analysis.conservative[0], None);
}

#[test]
fn conservative_interval_never_contradicts_exact() {
    // 随机小网络对拍：精确枚举判「确定」的输出，保守区间要么同号、要么弃权。
    // 区间只许比真值宽——min/max 端点取反、符号压缩写错都会在这里翻车。
    struct Rng(u64);
    impl Rng {
        fn next(&mut self) -> u64 {
            self.0 ^= self.0 << 13;
            self.0 ^= self.0 >> 7;
            self.0 ^= self.0 << 17;
            self.0
        }
    }
    let layer = |rng: &mut Rng, inputs: usize, outputs: usize| Layer {
        inputs,
        outputs,
        weights: (0..outputs)
            .map(|_| (0..inputs).map(|_| (rng.next() % 3) as i8 - 1).collect())
            .collect(),
        bias: (0..outputs).map(|_| (rng.next() % 3) as i8 - 1).collect(),
    };
    for seed in 1..=40u64 {
        let mut rng = Rng(seed | 1);
        let model = Model {
            layers: vec![layer(&mut rng, 3, 3), layer(&mut rng, 3, 1)],
        };
        let values: Vec<Ternary> = (0..3)
            .map(|_| match rng.next() % 3 {
                0 => Ternary::False,
                1 => Ternary::True,
                _ => Ternary::Unknown,
            })
            .collect();
        let analysis = analyze(&model, &values, 64).unwrap();
        assert!(analysis.exact, "3 个输入内必在预算内");
        for (output, outcome) in analysis.outputs.iter().enumerate() {
            if let Outcome::Definite(sign) = outcome
                && let Some(conserved) = analysis.conservative[output]
            {
                assert_eq!(conserved, *sign, "seed={seed} output={output}");
            }
        }
    }
}
