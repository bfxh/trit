//! Memory-safety and thread-safety guarantees for the NTVM-1 synthesis path.
//!
//! The crate is `#![forbid(unsafe_code)]`, so the host path has no unchecked
//! memory access. These tests pin the runtime boundary (malformed operands
//! fault instead of indexing out of bounds) and the sharing contract
//! (`QuickTable` is immutable and `Send + Sync`; each run borrows its own
//! `Machine`, so concurrent runs share no mutable state).

use std::thread;

use trit_machines::native::synth::bool_net::{BoolNetReport, verify_bool_network};
use trit_machines::native::synth::quick::QuickTable;
use trit_machines::native::synth::{K3_ROUNDS, k3_chain_program};
use trit_machines::native::{Fault, Machine, Op, RunReport, Trit, TritWord};

fn assert_send_sync<T: Send + Sync>() {}

#[test]
fn shared_tables_and_reports_are_send_and_sync() {
    assert_send_sync::<QuickTable>();
    assert_send_sync::<BoolNetReport>();
    assert_send_sync::<Machine>();
}

fn seeded(x: Trit, y: Trit, z: Trit) -> Machine {
    let mut machine = Machine::new();
    machine.set_mem(0, TritWord::splat(x));
    machine.set_mem(1, TritWord::splat(y));
    machine.set_mem(2, TritWord::splat(z));
    machine
}

#[test]
fn quick_table_is_safe_when_shared_across_threads() {
    let program = k3_chain_program(K3_ROUNDS);
    let table = QuickTable::for_k3_chain(&program).expect("quick table");
    let (program, table) = (&program, &table);
    thread::scope(|scope| {
        let handles: Vec<_> = (0..8)
            .map(|_| {
                scope.spawn(move || {
                    for x in Trit::ALL {
                        for y in Trit::ALL {
                            for z in Trit::ALL {
                                let mut fast = seeded(x, y, z);
                                let mut slow = seeded(x, y, z);
                                let got: Result<RunReport, Fault> =
                                    table.run(&mut fast, program, 101);
                                let expected = slow.run(program, 101);
                                assert_eq!(got, expected);
                                assert_eq!(fast, slow);
                            }
                        }
                    }
                    verify_bool_network().passed()
                })
            })
            .collect();
        for handle in handles {
            assert!(handle.join().expect("worker panicked"));
        }
    });
}

#[test]
fn malformed_operands_and_entry_ranges_fail_closed_without_panicking() {
    let ops = [
        (
            Op::Load {
                dst: 0,
                addr: u8::MAX,
            },
            Fault::AddressOutOfRange,
        ),
        (
            Op::Store {
                src: 0,
                addr: u8::MAX,
            },
            Fault::AddressOutOfRange,
        ),
        (
            Op::Splat {
                dst: u8::MAX,
                value: Trit::Pos,
            },
            Fault::RegisterOutOfRange,
        ),
        (
            Op::Neg {
                dst: 0,
                src: u8::MAX,
            },
            Fault::RegisterOutOfRange,
        ),
        (Op::Jmp { target: 1 }, Fault::PcOutOfBounds),
        (
            Op::Br3 {
                neg: 0,
                zero: u8::MAX,
                pos: 0,
            },
            Fault::PcOutOfBounds,
        ),
    ];
    for (op, expected) in ops {
        let mut machine = Machine::new();
        assert_eq!(machine.run(&[op], 4), Err(expected), "op={op:?}");
    }
    let mut empty = Machine::new();
    assert_eq!(empty.run(&[], 1), Err(Fault::PcOutOfBounds));

    let program = [
        Op::Splat {
            dst: 0,
            value: Trit::Pos,
        },
        Op::Halt,
    ];
    let replacement = [Op::Splat {
        dst: 0,
        value: Trit::Zero,
    }];
    let mut table = QuickTable::default();
    assert!(!table.insert(&program, usize::MAX, 1, &replacement));
    assert!(!table.insert(&program, 0, usize::MAX, &replacement));
    assert!(!table.insert(&program, 0, program.len() + 1, &replacement));
    assert!(!table.insert(
        &program,
        0,
        1,
        &[Op::Neg {
            dst: 0,
            src: u8::MAX
        }]
    ));
    assert!(table.entries().is_empty());
}
