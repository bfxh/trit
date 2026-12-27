//! Rust ↔ Lean model anchors for `TritFormal.MachinesRefines`
//! (VM operators/straight-line stack, CA rule index/step, graded config defaults,
//! SNN validation/state sizing).

use trit_core::value::Ternary;
use trit_machines::ca::{self, Rule};
use trit_machines::graded::{self, GradeConfig};
use trit_machines::snn::{self, Network, NetworkError, State};
use trit_machines::vm::{self, Limits, Op};

fn digits_1000() -> [Ternary; 7] {
    let mut rest = 1000usize;
    let mut out = [Ternary::False; 7];
    for slot in &mut out {
        *slot = match rest % 3 {
            0 => Ternary::False,
            1 => Ternary::Unknown,
            _ => Ternary::True,
        };
        rest /= 3;
    }
    out
}

#[test]
fn vm_operators_and_straight_programs_refine_model() {
    let limits = Limits::default();
    let xor = vm::run(
        &[
            Op::Push(Ternary::True),
            Op::Push(Ternary::False),
            Op::Xor,
            Op::Halt,
        ],
        limits,
    );
    assert_eq!(xor.verdict(), Some(Ternary::True));
    assert_eq!(xor.outputs.get(&Ternary::True), Some(&1));

    let and_unknown = vm::run(
        &[
            Op::Push(Ternary::True),
            Op::Push(Ternary::Unknown),
            Op::And,
            Op::Halt,
        ],
        limits,
    );
    assert_eq!(and_unknown.verdict(), Some(Ternary::Unknown));

    let dup_not = vm::run(
        &[Op::Push(Ternary::Unknown), Op::Dup, Op::Or, Op::Halt],
        limits,
    );
    assert_eq!(dup_not.verdict(), Some(Ternary::Unknown));
}

#[test]
fn ca_rule_index_and_step_refine_model() {
    let rule = Rule::from_index(1000).expect("1000 < 2187");
    assert_eq!(rule.0, digits_1000());
    assert!(Rule::from_index(2187).is_none());

    let dead = Rule([Ternary::False; 7]);
    let cells = [
        Ternary::True,
        Ternary::Unknown,
        Ternary::False,
        Ternary::True,
    ];
    let next = ca::step(&dead, &cells);
    assert_eq!(next, vec![Ternary::False; 4]);

    let all_true = Rule([Ternary::True; 7]);
    assert_eq!(ca::step(&all_true, &cells), vec![Ternary::True; 4]);

    let run = ca::run(&all_true, 9, 5).expect("legal budget");
    assert_eq!(run.period, Some(1));
    assert_eq!(run.density, 1.0);
    assert_eq!(run.cells.len(), 9);
}

#[test]
fn graded_defaults_and_config_validation_refine_model() {
    let config = GradeConfig::default();
    assert_eq!(config.seeds, 4);
    assert_eq!(config.groups, 2);
    assert_eq!(config.probe_ticks, 8);
    assert_eq!(config.exchange_ticks, 4);
    assert_eq!(config.wait_ticks, 4);
    assert_eq!(config.rounds, 16);
    assert_eq!(config.quorum, 3);
    assert_eq!(config.drive, 2);
    assert!(config.reinforce);

    let network = Network {
        weights: vec![vec![0; 2]; 2],
        threshold: 1,
        decay: (1, 1),
        refractory: 0,
    };
    let err = graded::run(&network, &config).expect_err("seeds 4 > neurons 2");
    assert!(matches!(err, NetworkError::Config(_)));
}

#[test]
fn snn_sized_state_and_stats_denominator_refine_model() {
    let network = Network {
        weights: vec![vec![0]],
        threshold: 1,
        decay: (1, 1),
        refractory: 0,
    };
    network.validate().expect("1x1 zero network is valid");

    let start = State {
        membrane: vec![],
        refractory: vec![],
        spikes: vec![],
    };
    let run = snn::simulate_with_input_from(&network, &start, 2, |_, _| 0)
        .expect("short state is zero-padded");
    assert_eq!(run.state.membrane.len(), 1);
    assert_eq!(run.state.refractory.len(), 1);
    assert_eq!(run.state.spikes.len(), 1);

    let stats = run.stats;
    assert_eq!(stats.ticks, 2);
    assert_eq!(stats.spikes_per_neuron_tick(0), 0.0);
    assert_eq!(stats.spikes_per_neuron_tick(1), 0.0);

    let bad_shape = Network {
        weights: vec![vec![0, 0], vec![0]],
        threshold: 1,
        decay: (1, 1),
        refractory: 0,
    };
    let err = bad_shape.validate().expect_err("ragged matrix");
    assert!(matches!(err, NetworkError::Shape { .. }));
}
