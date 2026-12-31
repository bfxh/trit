//! Tests for the CPU synthesis and equivalence module.

use super::bound::{LayerRow, lower_bound};
use super::*;
use crate::native::{MEM_WORDS, Machine, REGS, TritWord, encode};

fn word(column: Column) -> TritWord {
    TritWord::from_slice(&column.rows())
}

fn hex(bytes: &[u8]) -> String {
    use std::fmt::Write as _;
    let mut out = String::new();
    for byte in bytes {
        write!(out, "{byte:02x}").expect("hex format");
    }
    out
}

#[test]
fn unary_composition_table_is_a_closed_27_function_monoid() {
    assert_eq!(COMPOSE.len(), 729);
    assert_eq!(UNARY_FUNCTIONS, 27);
    assert_eq!(UNARY_IDENTITY, 21);
    for function in 0..27u8 {
        let outputs = Trit::ALL.map(|x| unary_apply(function, x));
        assert_eq!(unary_code(outputs), function);
        assert_eq!(compose(function, UNARY_IDENTITY), function);
        assert_eq!(compose(UNARY_IDENTITY, function), function);
    }
    for g in 0..27u8 {
        for f in 0..27u8 {
            for h in 0..27u8 {
                assert_eq!(compose(h, compose(g, f)), compose(compose(h, g), f));
            }
        }
    }
}

#[test]
fn summary_squaring_reproduces_the_24_round_column() {
    let one_round = Summary::from_column(k3_targets(1).r0);
    assert_eq!(one_round.repeat(2).column(), k3_targets(2).r0);
    assert_eq!(one_round.repeat(23).column(), k3_targets(23).r0);
    assert_eq!(one_round.repeat(24).column(), k3_targets(24).r0);
    assert_eq!(one_round.repeat(0).column(), k3_inputs()[0]);
    assert_eq!(one_round.then(one_round), one_round.repeat(2));
}

#[test]
fn k3_target_bitplanes_match_the_notes() {
    let targets = k3_targets(K3_ROUNDS);
    assert_eq!(targets.r0.bits(), (0x013c_0000, 0x0400_014f));
    assert_eq!(targets.r3.bits(), (0x0500_0107, 0x001c_0040));
    assert_eq!(targets.r4.bits(), (0x0400_0104, 0x013c_9249));
    assert_eq!(targets.r5.bits(), (0x0400_014f, 0x013c_0000));
    assert!(targets.r0.is_valid() && targets.r3.is_valid());
    assert!(targets.r4.is_valid() && targets.r5.is_valid());
    assert_eq!(k3_chain_program(K3_ROUNDS).len(), 101);
    assert_eq!(encode(&k3_chain_program(K3_ROUNDS)).unwrap().len(), 202);
}

#[test]
fn template_search_reproduces_the_625_candidate_table() {
    let search = search_template();
    assert_eq!(search.tested, 625);
    assert_eq!(search.distinct_outputs, 379);
    assert_eq!(search.round23_hits, vec![102, 110]);
    assert_eq!(search.round24_hits, vec![52, 60]);
    assert!(search.four_output_hits.is_empty());
    assert_eq!(search.appended_last_round_hits, vec![102, 110]);

    let displayed = TemplateCandidate::from_index(110).expect("candidate 110");
    assert_eq!(displayed.index(), 110);
    assert_eq!(
        [displayed.a, displayed.b, displayed.c, displayed.d],
        [BinOp::And, BinOp::Mul3, BinOp::Xor, BinOp::And]
    );
    let other = TemplateCandidate::from_index(102).expect("candidate 102");
    assert_eq!(
        [other.a, other.b, other.c, other.d],
        [BinOp::And, BinOp::Mul3, BinOp::And, BinOp::Xor]
    );
    let output_only = TemplateCandidate::from_index(60).expect("candidate 60");
    assert_eq!(
        [output_only.a, output_only.b, output_only.c, output_only.d],
        [BinOp::And, BinOp::Xor, BinOp::Xor, BinOp::And]
    );
    assert!(TemplateCandidate::from_index(625).is_none());
}

#[test]
fn thirteen_instruction_candidate_is_equivalent_on_all_27_rows() {
    let candidate = k3_candidate_13();
    assert_eq!(candidate.len(), 13);
    let bytes = encode(&candidate).unwrap();
    assert_eq!(bytes.len(), 26);
    assert_eq!(
        hex(&bytes),
        "00001b0136025513741b8d1f04315709701d8c04030501030d00"
    );
    let report = verify_k3(&candidate).unwrap();
    assert!(report.full(), "{report:?}");

    let [x, y, z] = k3_inputs().map(word);
    let original_program = k3_chain_program(K3_ROUNDS);
    let mut original = Machine::new();
    original.set_mem(0, x);
    original.set_mem(1, y);
    original.set_mem(2, z);
    let original_report = original.run(&original_program, 101).unwrap();
    assert_eq!(original_report.steps, 101);
    assert_eq!(original_report.flag, Trit::Zero);

    let mut trial = Machine::new();
    trial.set_mem(0, x);
    trial.set_mem(1, y);
    trial.set_mem(2, z);
    let trial_report = trial.run(&candidate, 13).unwrap();
    assert_eq!(trial_report.steps, 13);
    assert_eq!(trial_report.flag, Trit::Zero);
    for index in 0..REGS {
        assert_eq!(original.reg(index), trial.reg(index), "r{index}");
    }
    for addr in 0..MEM_WORDS {
        assert_eq!(original.mem(addr), trial.mem(addr), "mem[{addr}]");
    }
}

#[test]
fn nine_instruction_candidate_keeps_only_the_output() {
    let candidate = k3_candidate_9();
    assert_eq!(candidate.len(), 9);
    assert_eq!(encode(&candidate).unwrap().len(), 18);
    let report = verify_k3(&candidate).unwrap();
    assert!(report.output_only(), "{report:?}");
    assert!(!report.full());
    assert!(report.preserved);
    assert_eq!(
        (report.r0, report.r3, report.r4, report.r5),
        (true, false, false, false)
    );

    let [x, y, z] = k3_inputs();
    let memory = [x, y, z];
    let original = run_columns(&k3_chain_program(K3_ROUNDS), &memory).unwrap();
    let trial = run_columns(&candidate, &memory).unwrap();
    let changed_rows = (0..ROWS)
        .filter(|&row| (3..=5).any(|reg| original.regs[reg].get(row) != trial.regs[reg].get(row)))
        .count();
    assert_eq!(changed_rows, 18);
    for row in 0..ROWS {
        assert_eq!(original.mem[3].get(row), trial.mem[3].get(row));
    }
}

#[test]
fn two_round_program_passes_memory_but_fails_the_register_check() {
    let decoy = k3_chain_program(2);
    assert_eq!(decoy.len(), 13);
    let report = verify_k3(&decoy).unwrap();
    assert!(report.output_only(), "{report:?}");
    assert!(!report.full());
    assert!(!report.r3 && report.r4 && report.r5);

    let row = 25; // (x, y, z) = (P, P, Z)
    let round2 = k3_targets(2);
    let round24 = k3_targets(K3_ROUNDS);
    assert_eq!(round24.r0.get(row), Trit::Zero);
    assert_eq!(round24.r3.get(row), Trit::Zero);
    assert_eq!(round2.r0.get(row), Trit::Zero);
    assert_eq!(round2.r3.get(row), Trit::Pos);
}

#[test]
fn sum3_observer_criterion_counts_81_accepted_unary_pairs() {
    let unary_columns: Vec<Column> = (0..27u8)
        .map(|function| Column::from_fn(|x, _, _| unary_apply(function, x)))
        .collect();
    let mut accepted = 0usize;
    let mut mismatches = 0usize;
    let mut identical = 0usize;
    for f in 0..27usize {
        for g in 0..27usize {
            if f == g {
                identical += 1;
            }
            let criterion = sum3_equivalent(unary_columns[f], unary_columns[g]);
            let brute = (0..=81usize).all(|n_neg| {
                (0..=(81 - n_neg)).all(|n_zero| {
                    let n_pos = 81 - n_neg - n_zero;
                    let sum = |function: u8| {
                        (n_neg * usize::from(unary_apply(function, Trit::Neg).f3())
                            + n_zero * usize::from(unary_apply(function, Trit::Zero).f3())
                            + n_pos * usize::from(unary_apply(function, Trit::Pos).f3()))
                            % 3
                    };
                    sum(f as u8) == sum(g as u8)
                })
            });
            if brute != criterion {
                mismatches += 1;
            }
            if brute {
                accepted += 1;
            }
        }
    }
    assert_eq!(mismatches, 0);
    assert_eq!(accepted, 81);
    assert_eq!(identical, 27);
    assert_eq!(accepted - identical, 54);
}

#[test]
fn column_simulator_rejects_lane_reducing_ops_and_bad_operands() {
    assert_eq!(
        run_columns(&[Op::Sum3 { dst: 0, src: 0 }], &[]),
        Err(ColumnFault::UnsupportedOp)
    );
    assert_eq!(
        run_columns(&[Op::Load { dst: 9, addr: 0 }], &[]),
        Err(ColumnFault::RegisterOutOfRange)
    );
    assert_eq!(
        run_columns(&[Op::Store { src: 0, addr: 243 }], &[]),
        Err(ColumnFault::AddressOutOfRange)
    );
    assert_eq!(
        run_columns(&[Op::Load { dst: 0, addr: 0 }], &[]),
        Err(ColumnFault::PcOutOfBounds)
    );
    assert!(Column::from_bits(1, 1).is_none());
    assert!(Column::from_bits(1 << 27, 0).is_none());
    assert!(Column::from_bits(1, 2).is_some());
}

#[test]
fn lower_bound_enumeration_matches_the_notes() {
    let report = lower_bound();
    assert_eq!(
        report.layers,
        [
            LayerRow {
                new_values: 0,
                states: 1,
                functions: 6,
                target_hits: 0,
            },
            LayerRow {
                new_values: 1,
                states: 36,
                functions: 42,
                target_hits: 0,
            },
            LayerRow {
                new_values: 2,
                states: 1212,
                functions: 470,
                target_hits: 0,
            },
            LayerRow {
                new_values: 3,
                states: 45468,
                functions: 6471,
                target_hits: 0,
            },
        ]
    );
    assert_eq!(report.closure_by_mask.iter().sum::<usize>(), 45468);
    assert_eq!(report.closure_by_mask[0], 45454);
    assert_eq!(report.closure_by_mask[0b0100], 6);
    assert_eq!(report.closure_by_mask[0b1101], 8);
    assert_eq!(report.closure_by_mask[0b1111], 0);
    assert_eq!(report.distinct_pairs, 84961);
    assert_eq!(report.pair_evaluations, 424805);
    assert_eq!(report.target_pairs, 9);
    assert_eq!(report.states_hit_by_target_pairs, 14);
}
