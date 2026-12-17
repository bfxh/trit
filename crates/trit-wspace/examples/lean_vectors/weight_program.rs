//! 生成 `WSPWeightProgram` 的对拍向量：步骤/程序级别、级别 `satisfies`、默认验收
//! 策略，以及 `apply_program` 在各级别/探针规则/错误路径下的真实结果。

use trit_wspace::gauge::GaugeRule;
use trit_wspace::{
    AcceptancePolicy, Behavior, CertificateLevel, Edit, Layer, LowRankGate, Net, Oracle, Patch,
    ProbeRule, ProgramStep, ReadoutEdit, Trit, WeightProgram, apply_program,
};

struct Fixture {
    name: &'static str,
    net: Net,
    steps: Vec<ProgramStep>,
    policy: AcceptancePolicy,
}

fn lean_level(level: CertificateLevel) -> &'static str {
    match level {
        CertificateLevel::Exact => "CertificateLevel.exact",
        CertificateLevel::Local => "CertificateLevel.local",
        CertificateLevel::Empirical => "CertificateLevel.empirical",
    }
}

fn lean_rule(rule: ProbeRule) -> &'static str {
    match rule {
        ProbeRule::Equal => "ProbeRule.equal",
        ProbeRule::NonRegression => "ProbeRule.nonRegression",
        ProbeRule::Improvement => "ProbeRule.improvement",
    }
}

fn lean_step(step: &ProgramStep) -> &'static str {
    match step {
        ProgramStep::Gauge(_) => "StepKind.gauge",
        ProgramStep::ReadoutEdit(_) => "StepKind.readoutEdit",
        ProgramStep::LowRankGate(_) => "StepKind.lowRankGate",
    }
}

fn lean_opt(value: Option<usize>) -> String {
    match value {
        Some(value) => format!("(some {value})"),
        None => "none".to_owned(),
    }
}

fn gauge_net() -> Net {
    Net::random(&[3, 4, 3, 2], 0).expect("gauge net")
}

fn readout_net() -> Net {
    Net::new(vec![
        Layer::new(1, 1, &[1], &[0]).expect("hidden"),
        Layer::new(1, 1, &[1], &[0]).expect("readout"),
    ])
    .expect("readout net")
}

fn readout_step(to: Trit) -> ProgramStep {
    ProgramStep::ReadoutEdit(ReadoutEdit {
        class: 0,
        feature: 0,
        to,
    })
}

fn gate_step() -> ProgramStep {
    ProgramStep::LowRankGate(LowRankGate {
        layer: 1,
        rows: vec![0],
        cols: vec![1],
        to: Trit::Pos,
    })
}

fn gate_pair() -> (Net, Net, Oracle) {
    let hidden = Layer::new(2, 2, &[1, 0, 0, 1], &[0, 0]).expect("hidden");
    let before = Net::new(vec![
        hidden.clone(),
        Layer::new(1, 2, &[1, 0], &[0]).expect("readout before"),
    ])
    .expect("before");
    let target = Net::new(vec![
        hidden,
        Layer::new(1, 2, &[1, 1], &[0]).expect("readout target"),
    ])
    .expect("target");
    let inputs = vec![
        vec![Trit::Neg, Trit::Neg],
        vec![Trit::Neg, Trit::Pos],
        vec![Trit::Pos, Trit::Neg],
        vec![Trit::Pos, Trit::Pos],
    ];
    let outputs = inputs
        .iter()
        .map(|input| target.forward(input).expect("forward"))
        .collect();
    let oracle = Oracle::new(inputs, outputs).expect("oracle");
    (before, target, oracle)
}

fn readout_oracle(outputs: [Trit; 2]) -> Oracle {
    Oracle::new(
        vec![vec![Trit::Neg], vec![Trit::Pos]],
        vec![vec![outputs[0]], vec![outputs[1]]],
    )
    .expect("readout oracle")
}

fn readout_zero_input_oracle() -> Oracle {
    Oracle::new(vec![vec![Trit::Zero]], vec![vec![Trit::Zero]]).expect("zero oracle")
}

fn gauge_probe(net: &Net) -> Oracle {
    Oracle::sampled_behavior(net, net.input_dim(), 16, 7).expect("gauge probe")
}

fn apply_step(net: &mut Net, step: &ProgramStep) -> bool {
    match step {
        ProgramStep::Gauge(rule) => rule.apply(net).is_ok(),
        ProgramStep::ReadoutEdit(edit) => {
            let Some(layer) = net.layers().len().checked_sub(1) else {
                return false;
            };
            let Some(output) = net.layer(layer) else {
                return false;
            };
            if edit.class >= output.rows() || edit.feature >= output.cols() {
                return false;
            }
            Patch::new(vec![Edit::SetTrit {
                layer,
                row: edit.class,
                col: edit.feature,
                to: edit.to,
            }])
            .apply(net)
            .is_ok()
        }
        ProgramStep::LowRankGate(gate) => {
            let Some(layer) = net.layer(gate.layer) else {
                return false;
            };
            if gate.rows.is_empty() || gate.cols.is_empty() {
                return false;
            }
            if gate.rows.iter().any(|&row| row >= layer.rows())
                || gate.cols.iter().any(|&col| col >= layer.cols())
            {
                return false;
            }
            let mut edits = Vec::new();
            for &row in &gate.rows {
                for &col in &gate.cols {
                    edits.push(Edit::SetTrit {
                        layer: gate.layer,
                        row,
                        col,
                        to: gate.to,
                    });
                }
            }
            Patch::new(edits).apply(net).is_ok()
        }
    }
}

fn observe(
    before: &Net,
    program: &WeightProgram,
    policy: &AcceptancePolicy,
) -> Option<(bool, Option<usize>, Option<usize>, bool)> {
    let mut candidate = before.clone();
    for step in program.steps() {
        if !apply_step(&mut candidate, step) {
            return None;
        }
    }
    let Some(probe) = policy.probe.as_ref() else {
        return Some((true, None, None, false));
    };
    let forward_before = Behavior::of(before, probe).ok()?;
    let forward_after = Behavior::of(&candidate, probe).ok()?;
    let loss_before = probe.loss(before).ok()?;
    let loss_after = probe.loss(&candidate).ok()?;
    Some((
        true,
        Some(loss_before),
        Some(loss_after),
        forward_before == forward_after,
    ))
}

fn level_rows() -> String {
    let programs = [
        ("empty", Vec::new()),
        ("gauge_only", vec![ProgramStep::Gauge(GaugeRule::Nop)]),
        ("readout_only", vec![readout_step(Trit::Neg)]),
        ("low_rank_only", vec![gate_step()]),
        (
            "gauge_plus_readout",
            vec![ProgramStep::Gauge(GaugeRule::Nop), readout_step(Trit::Neg)],
        ),
        (
            "gauge_plus_gate",
            vec![ProgramStep::Gauge(GaugeRule::Nop), gate_step()],
        ),
        (
            "all_three",
            vec![
                ProgramStep::Gauge(GaugeRule::Nop),
                readout_step(Trit::Neg),
                gate_step(),
            ],
        ),
    ];
    programs
        .iter()
        .map(|(name, steps)| {
            let program = WeightProgram::new(*name, steps.clone());
            let kinds = steps.iter().map(lean_step).collect::<Vec<_>>().join(", ");
            format!(
                "  {{ name := \"{}\", steps := [{}], expected := {} }}",
                name,
                kinds,
                lean_level(program.level())
            )
        })
        .collect::<Vec<_>>()
        .join(",\n")
}

fn satisfies_rows() -> String {
    let levels = [
        CertificateLevel::Exact,
        CertificateLevel::Local,
        CertificateLevel::Empirical,
    ];
    let names = ["exact", "local", "empirical"];
    let mut rows = Vec::new();
    for (index, level) in levels.iter().enumerate() {
        for (index_req, required) in levels.iter().enumerate() {
            rows.push(format!(
                "  {{ name := \"{}_satisfies_{}\", level := {}, required := {}, expected := {} }}",
                names[index],
                names[index_req],
                lean_level(*level),
                lean_level(*required),
                level.satisfies(*required)
            ));
        }
    }
    rows.join(",\n")
}

fn policy_rows() -> String {
    let rows = [
        ("policy_exact", AcceptancePolicy::exact(), "Policy.exact"),
        ("policy_local", AcceptancePolicy::local(), "Policy.local"),
        (
            "policy_empirical",
            AcceptancePolicy::empirical(readout_zero_input_oracle()),
            "Policy.empirical",
        ),
    ];
    rows.iter()
        .map(|(name, policy, expected)| {
            format!(
                "  {{ name := \"{}\", require := {}, hasProbe := {}, rule := {}, expected := {} }}",
                name,
                lean_level(policy.require),
                policy.probe.is_some(),
                lean_rule(policy.probe_rule),
                expected
            )
        })
        .collect::<Vec<_>>()
        .join(",\n")
}

fn fixtures() -> Vec<Fixture> {
    let gauge = gauge_net();
    let gauge_probe = gauge_probe(&gauge);
    let readout = readout_net();
    let (gate_before, gate_target, gate_probe) = gate_pair();
    let gate_before_probe = Oracle::new(
        vec![
            vec![Trit::Neg, Trit::Neg],
            vec![Trit::Neg, Trit::Pos],
            vec![Trit::Pos, Trit::Neg],
            vec![Trit::Pos, Trit::Pos],
        ],
        vec![
            vec![Trit::Neg],
            vec![Trit::Neg],
            vec![Trit::Pos],
            vec![Trit::Pos],
        ],
    )
    .expect("before oracle");
    let zero_oracle = readout_oracle([Trit::Zero, Trit::Zero]);
    let identity_oracle = readout_oracle([Trit::Neg, Trit::Pos]);
    let negation_oracle = readout_oracle([Trit::Pos, Trit::Neg]);
    let zero_input = readout_zero_input_oracle();
    let bad_probe =
        Oracle::new(vec![vec![Trit::Neg, Trit::Pos]], vec![vec![Trit::Neg]]).expect("bad probe");
    let mixed_policy = AcceptancePolicy::empirical(gate_probe.clone());
    vec![
        Fixture {
            name: "gauge_exact_no_probe",
            net: gauge.clone(),
            steps: vec![ProgramStep::Gauge(GaugeRule::Nop)],
            policy: AcceptancePolicy::exact(),
        },
        Fixture {
            name: "gauge_exact_with_probe",
            net: gauge.clone(),
            steps: vec![ProgramStep::Gauge(GaugeRule::SwapAdjacent { layer: 0 })],
            policy: AcceptancePolicy::exact().with_probe(gauge_probe.clone()),
        },
        Fixture {
            name: "gauge_local_requirement",
            net: gauge.clone(),
            steps: vec![ProgramStep::Gauge(GaugeRule::Nop)],
            policy: AcceptancePolicy::local(),
        },
        Fixture {
            name: "gauge_invalid_step_error",
            net: gauge.clone(),
            steps: vec![ProgramStep::Gauge(GaugeRule::NegateRow {
                layer: 99,
                row: 0,
            })],
            policy: AcceptancePolicy::exact(),
        },
        Fixture {
            name: "empty_program_exact",
            net: readout.clone(),
            steps: Vec::new(),
            policy: AcceptancePolicy::exact(),
        },
        Fixture {
            name: "readout_local_no_probe",
            net: readout.clone(),
            steps: vec![readout_step(Trit::Neg)],
            policy: AcceptancePolicy::local(),
        },
        Fixture {
            name: "readout_exact_policy_rejected",
            net: readout.clone(),
            steps: vec![readout_step(Trit::Neg)],
            policy: AcceptancePolicy::exact(),
        },
        Fixture {
            name: "readout_local_probe_regression",
            net: readout.clone(),
            steps: vec![readout_step(Trit::Neg)],
            policy: AcceptancePolicy::local().with_probe(identity_oracle.clone()),
        },
        Fixture {
            name: "readout_local_probe_nonregression",
            net: readout.clone(),
            steps: vec![readout_step(Trit::Neg)],
            policy: AcceptancePolicy::local().with_probe(zero_oracle),
        },
        Fixture {
            name: "readout_local_probe_forward_equal",
            net: readout.clone(),
            steps: vec![readout_step(Trit::Neg)],
            policy: AcceptancePolicy::local().with_probe(zero_input.clone()),
        },
        Fixture {
            name: "readout_exact_probe_forward_changed",
            net: readout.clone(),
            steps: vec![readout_step(Trit::Neg)],
            policy: AcceptancePolicy::exact().with_probe(identity_oracle),
        },
        Fixture {
            name: "readout_custom_exact_nonregression",
            net: readout.clone(),
            steps: vec![readout_step(Trit::Neg)],
            policy: AcceptancePolicy {
                require: CertificateLevel::Exact,
                probe: Some(negation_oracle),
                probe_rule: ProbeRule::NonRegression,
            },
        },
        Fixture {
            name: "readout_custom_empirical_no_probe",
            net: readout.clone(),
            steps: vec![readout_step(Trit::Neg)],
            policy: AcceptancePolicy {
                require: CertificateLevel::Empirical,
                probe: None,
                probe_rule: ProbeRule::Equal,
            },
        },
        Fixture {
            name: "readout_out_of_bounds_error",
            net: readout.clone(),
            steps: vec![ProgramStep::ReadoutEdit(ReadoutEdit {
                class: 2,
                feature: 0,
                to: Trit::Pos,
            })],
            policy: AcceptancePolicy::local(),
        },
        Fixture {
            name: "readout_probe_dimension_mismatch_error",
            net: readout.clone(),
            steps: vec![readout_step(Trit::Neg)],
            policy: AcceptancePolicy::local().with_probe(bad_probe),
        },
        Fixture {
            name: "gate_empirical_improves",
            net: gate_before.clone(),
            steps: vec![gate_step()],
            policy: AcceptancePolicy::empirical(gate_probe.clone()),
        },
        Fixture {
            name: "gate_empirical_no_improvement",
            net: gate_target.clone(),
            steps: vec![gate_step()],
            policy: AcceptancePolicy::empirical(gate_probe.clone()),
        },
        Fixture {
            name: "gate_empirical_probe_regresses",
            net: gate_before.clone(),
            steps: vec![gate_step()],
            policy: AcceptancePolicy::empirical(gate_before_probe),
        },
        Fixture {
            name: "gate_local_no_probe",
            net: gate_before.clone(),
            steps: vec![gate_step()],
            policy: AcceptancePolicy::local(),
        },
        Fixture {
            name: "gate_local_with_probe_rejected_level",
            net: gate_before.clone(),
            steps: vec![gate_step()],
            policy: AcceptancePolicy::local().with_probe(gate_probe),
        },
        Fixture {
            name: "mixed_program_weakest_level",
            net: gate_before.clone(),
            steps: vec![ProgramStep::Gauge(GaugeRule::Nop), gate_step()],
            policy: mixed_policy,
        },
        Fixture {
            name: "gate_empty_rows_error",
            net: gate_target,
            steps: vec![ProgramStep::LowRankGate(LowRankGate {
                layer: 1,
                rows: Vec::new(),
                cols: vec![1],
                to: Trit::Pos,
            })],
            policy: AcceptancePolicy::local(),
        },
    ]
}

fn acceptance_rows() -> String {
    fixtures()
        .iter()
        .map(|fixture| {
            let program = WeightProgram::new(fixture.name, fixture.steps.clone());
            let before = fixture.net.clone();
            let mut actual = before.clone();
            let expected = match apply_program(&mut actual, &program, &fixture.policy) {
                Err(_) => "ProgramOutcome.error",
                Ok(report) if report.accepted => "ProgramOutcome.accepted",
                Ok(report) if report.certificate.is_some() => "ProgramOutcome.rejectedSome",
                Ok(_) => "ProgramOutcome.rejectedNone",
            };
            let observation = observe(&before, &program, &fixture.policy);
            let (apply_ok, loss_before, loss_after, forward_equal) = match observation {
                Some((true, before, after, equal)) => (true, before, after, equal),
                _ => (false, None, None, false),
            };
            format!(
                "  {{ name := \"{}\", applyOk := {}, level := {}, hasProbe := {}, \
                 rule := {}, forwardEqual := {}, lossBefore := {}, lossAfter := {}, \
                 require := {}, expected := {} }}",
                fixture.name,
                apply_ok,
                lean_level(program.level()),
                fixture.policy.probe.is_some(),
                lean_rule(fixture.policy.probe_rule),
                forward_equal,
                lean_opt(loss_before),
                lean_opt(loss_after),
                lean_level(fixture.policy.require),
                expected
            )
        })
        .collect::<Vec<_>>()
        .join(",\n")
}

/// 生成 `WeightProgram` 协议向量段。
pub fn render() -> String {
    format!(
        "\nsection WeightProgramVectors\n\n\
         open TritFormal.WSP\n\
         open TritFormal.WSP.WeightProgram\n\n\
         structure LevelSatisfiesCase where\n  name : String\n  level : CertificateLevel\n  required : CertificateLevel\n  expected : Bool\n  deriving DecidableEq\n\n\
         def LevelSatisfiesCase.agree (c : LevelSatisfiesCase) : Bool :=\n  \
         decide (c.level.satisfies c.required = c.expected)\n\n\
         def levelSatisfiesCases : List LevelSatisfiesCase := [\n{}\n]\n\n\
         structure ProgramLevelCase where\n  name : String\n  steps : List StepKind\n  expected : CertificateLevel\n  deriving DecidableEq\n\n\
         def ProgramLevelCase.agree (c : ProgramLevelCase) : Bool :=\n  \
         decide (programLevel c.steps = c.expected)\n\n\
         def programLevelCases : List ProgramLevelCase := [\n{}\n]\n\n\
         structure PolicyCase where\n  name : String\n  require : CertificateLevel\n  hasProbe : Bool\n  rule : ProbeRule\n  expected : Policy\n  deriving DecidableEq\n\n\
         def PolicyCase.agree (c : PolicyCase) : Bool :=\n  \
         decide (({{ require := c.require, hasProbe := c.hasProbe, rule := c.rule }} : Policy) = c.expected)\n\n\
         def policyCases : List PolicyCase := [\n{}\n]\n\n\
         structure AcceptanceCase where\n  name : String\n  applyOk : Bool\n  level : CertificateLevel\n  hasProbe : Bool\n  rule : ProbeRule\n  forwardEqual : Bool\n  lossBefore : Option Nat\n  lossAfter : Option Nat\n  require : CertificateLevel\n  expected : ProgramOutcome\n  deriving DecidableEq\n\n\
         def AcceptanceCase.agree (c : AcceptanceCase) : Bool :=\n  \
         decide (acceptanceModel c.applyOk c.level c.hasProbe c.rule c.forwardEqual\n    c.lossBefore c.lossAfter c.require = c.expected)\n\n\
         def acceptanceCases : List AcceptanceCase := [\n{}\n]\n\n\
         theorem level_satisfies_agree : levelSatisfiesCases.all LevelSatisfiesCase.agree = true := by decide\n\n\
         theorem program_level_agree : programLevelCases.all ProgramLevelCase.agree = true := by decide\n\n\
         theorem policy_default_agree : policyCases.all PolicyCase.agree = true := by decide\n\n\
         theorem acceptance_agree : acceptanceCases.all AcceptanceCase.agree = true := by decide\n\n\
         end WeightProgramVectors\n",
        satisfies_rows(),
        level_rows(),
        policy_rows(),
        acceptance_rows()
    )
}
