use super::*;
mod tool_tests;
struct Rng(u64);
impl Rng {
    fn next(&mut self) -> u64 {
        self.0 ^= self.0 << 13;
        self.0 ^= self.0 >> 7;
        self.0 ^= self.0 << 17;
        self.0
    }
    fn trit(&mut self) -> Trit {
        Trit::ALL[(self.next() % 3) as usize]
    }

    fn lanes(&mut self) -> [Trit; LANES] {
        let mut lanes = [Trit::Zero; LANES];
        for slot in &mut lanes {
            *slot = self.trit();
        }
        lanes
    }
}

#[test]
fn scalar_truth_tables_match_crate_ternary() {
    assert_eq!(crate::NATIVE_LANES, LANES);
    assert_eq!(MAX_INSNS, 243);
    for a in Trit::ALL {
        assert_eq!(a.neg().ternary(), !a.ternary());
        assert_eq!(a.neg().neg(), a);
        assert_eq!(a.neg().f3(), (3 - a.f3()) % 3);
        for b in Trit::ALL {
            assert_eq!(a.and(b).ternary(), a.ternary() & b.ternary());
            assert_eq!(a.or(b).ternary(), a.ternary() | b.ternary());
            assert_eq!(a.xor(b).ternary(), a.ternary() ^ b.ternary());
            assert_eq!(a.add3(b).f3(), (a.f3() + b.f3()) % 3);
            assert_eq!(a.mul3(b).f3(), (a.f3() * b.f3()) % 3);
            assert_eq!(Trit::from_f3(a.add3(b).f3()), Some(a.add3(b)));
            assert_eq!(Trit::from_code(a.code()), Some(a));
        }
    }
}

#[test]
fn word_ops_match_lane_scalar_semantics() {
    let mut rng = Rng(0x9e37_79b9_7f4a_7c15);
    for _ in 0..64 {
        let a_lanes = rng.lanes();
        let b_lanes = rng.lanes();
        let a = TritWord::from_slice(&a_lanes);
        let b = TritWord::from_slice(&b_lanes);
        assert!(a.is_valid() && b.is_valid());
        assert_eq!(a.to_lanes(), a_lanes);
        assert_eq!(
            a.neg().to_lanes(),
            std::array::from_fn(|i| a_lanes[i].neg())
        );
        assert_eq!(
            a.and(b).to_lanes(),
            std::array::from_fn(|i| a_lanes[i].and(b_lanes[i]))
        );
        assert_eq!(
            a.or(b).to_lanes(),
            std::array::from_fn(|i| a_lanes[i].or(b_lanes[i]))
        );
        assert_eq!(
            a.xor(b).to_lanes(),
            std::array::from_fn(|i| a_lanes[i].xor(b_lanes[i]))
        );
        assert_eq!(
            a.add3(b).to_lanes(),
            std::array::from_fn(|i| a_lanes[i].add3(b_lanes[i]))
        );
        assert_eq!(
            a.mul3(b).to_lanes(),
            std::array::from_fn(|i| a_lanes[i].mul3(b_lanes[i]))
        );
        for splitter in [a.neg(), a.and(b), a.or(b), a.xor(b), a.add3(b), a.mul3(b)] {
            assert!(splitter.is_valid());
        }
        let sum = a_lanes
            .iter()
            .fold(0u32, |acc, t| (acc + u32::from(t.f3())) % 3);
        assert_eq!(a.sum3(), Trit::from_f3(sum as u8).unwrap());
        let dot = a_lanes
            .iter()
            .zip(&b_lanes)
            .fold(0u32, |acc, (x, y)| (acc + u32::from(x.mul3(*y).f3())) % 3);
        assert_eq!(a.dot3(b), Trit::from_f3(dot as u8).unwrap());
    }
}

#[test]
fn word_splat_and_short_slice_pad_high_lanes() {
    for t in Trit::ALL {
        let word = TritWord::splat(t);
        assert!(word.is_valid());
        assert!(word.to_lanes().iter().all(|&lane| lane == t));
    }
    let partial = TritWord::from_slice(&[Trit::Pos, Trit::Neg]);
    assert_eq!(partial.get(0), Trit::Pos);
    assert_eq!(partial.get(1), Trit::Neg);
    assert_eq!(partial.get(2), Trit::Zero);
    assert_eq!(partial.get(LANES - 1), Trit::Zero);
}

fn sample_program() -> Vec<Op> {
    vec![
        Op::Load { dst: 0, addr: 0 },
        Op::Load { dst: 1, addr: 1 },
        Op::Splat {
            dst: 2,
            value: Trit::Pos,
        },
        Op::Neg { dst: 3, src: 0 },
        Op::Store { src: 3, addr: 5 },
        Op::And { dst: 4, a: 0, b: 1 },
        Op::Or { dst: 5, a: 0, b: 1 },
        Op::Xor { dst: 6, a: 0, b: 1 },
        Op::Add3 { dst: 7, a: 0, b: 1 },
        Op::Mul3 { dst: 8, a: 0, b: 1 },
        Op::Store { src: 2, addr: 4 },
        Op::Sum3 { dst: 2, src: 0 },
        Op::Dot3 { dst: 3, a: 0, b: 1 },
        Op::Store { src: 3, addr: 2 },
        Op::Store { src: 4, addr: 3 },
        Op::Jmp { target: 16 },
        Op::Br3 {
            neg: 18,
            zero: 18,
            pos: 18,
        },
        Op::Splat {
            dst: 0,
            value: Trit::Neg,
        },
        Op::Halt,
    ]
}

#[test]
fn tryte_encoding_roundtrips_every_instruction() {
    let program = sample_program();
    let bytes = encode(&program).unwrap();
    assert_eq!(decode(&bytes).unwrap(), program);
    assert_eq!(encode(&[Op::Halt]).unwrap().len(), 2);
    assert_eq!(
        encode(&[Op::Br3 {
            neg: 242,
            zero: 0,
            pos: 123
        }])
        .unwrap()
        .len(),
        4
    );
    assert_eq!(
        bytes.len(),
        program
            .iter()
            .map(|op| { if matches!(op, Op::Br3 { .. }) { 4 } else { 2 } })
            .sum::<usize>()
    );
}

#[test]
fn tryte_decoder_rejects_noncanonical_input() {
    assert_eq!(decode(&[243, 0]), Err(AsmError::InvalidTryte(243)));
    assert_eq!(decode(&[13]), Err(AsmError::Truncated));
    assert_eq!(decode(&[14, 0]), Err(AsmError::InvalidOpcode(14)));
    assert_eq!(decode(&[13, 1]), Err(AsmError::NonCanonical));
    assert_eq!(decode(&[2, 3]), Err(AsmError::NonCanonical));
    assert_eq!(decode(&[38, 0, 0, 0]), Err(AsmError::NonCanonical));
    assert_eq!(decode(&[11, 0, 0]), Err(AsmError::Truncated));
    assert_eq!(decode(&[11, 0, 0, 243]), Err(AsmError::InvalidTryte(243)));
    assert_eq!(decode(&[13, 0, 13, 0, 13]), Err(AsmError::Truncated));
    assert_eq!(
        encode(&[Op::Load { dst: 9, addr: 0 }]),
        Err(AsmError::OutOfRange)
    );
    assert_eq!(
        encode(&[Op::Load { dst: 0, addr: 243 }]),
        Err(AsmError::OutOfRange)
    );
    assert_eq!(
        encode(&[Op::Jmp { target: 243 }]),
        Err(AsmError::OutOfRange)
    );
    assert_eq!(
        encode(&[Op::Br3 {
            neg: 243,
            zero: 0,
            pos: 0
        }]),
        Err(AsmError::OutOfRange)
    );
    assert_eq!(
        encode(&vec![Op::Halt; 244]),
        Err(AsmError::TooManyInstructions)
    );
    assert_eq!(
        decode(&[13, 0].repeat(244)),
        Err(AsmError::TooManyInstructions)
    );
}

#[test]
fn machine_runs_encoded_program_and_matches_scalar_results() {
    let mut rng = Rng(0x1234_5678_9abc_def1);
    let a_lanes = rng.lanes();
    let b_lanes = rng.lanes();
    let a = TritWord::from_slice(&a_lanes);
    let b = TritWord::from_slice(&b_lanes);
    let program = sample_program();
    let bytes = encode(&program).unwrap();
    let decoded = decode(&bytes).unwrap();

    let mut machine = Machine::new();
    machine.set_mem(0, a);
    machine.set_mem(1, b);
    let report = machine.run(&decoded, 64).unwrap();

    assert!(report.halted);
    assert_eq!(report.steps, 18);
    assert_eq!(machine.mem(5), a.neg());
    assert_eq!(machine.reg(2), TritWord::splat(a.sum3()));
    assert_eq!(machine.reg(4), a.and(b));
    assert_eq!(machine.reg(5), a.or(b));
    assert_eq!(machine.reg(6), a.xor(b));
    assert_eq!(machine.reg(7), a.add3(b));
    assert_eq!(machine.reg(8), a.mul3(b));
    assert_eq!(machine.mem(4), TritWord::splat(Trit::Pos));
    assert_eq!(machine.reg(3), TritWord::splat(a.dot3(b)));
    assert_eq!(report.flag, a.dot3(b));
    assert_eq!(machine.mem(2), TritWord::splat(a.dot3(b)));
    assert_eq!(machine.mem(3), a.and(b));
}

#[test]
fn br3_takes_each_of_three_targets() {
    let program = [
        Op::Load { dst: 0, addr: 0 },
        Op::Sum3 { dst: 1, src: 0 },
        Op::Br3 {
            neg: 3,
            zero: 5,
            pos: 7,
        },
        Op::Splat {
            dst: 2,
            value: Trit::Neg,
        },
        Op::Jmp { target: 9 },
        Op::Splat {
            dst: 2,
            value: Trit::Zero,
        },
        Op::Jmp { target: 9 },
        Op::Splat {
            dst: 2,
            value: Trit::Pos,
        },
        Op::Jmp { target: 9 },
        Op::Halt,
    ];
    for target in Trit::ALL {
        let mut machine = Machine::new();
        machine.set_mem(0, TritWord::from_slice(&[target]));
        let report = machine.run(&program, 16).unwrap();
        assert_eq!(report.steps, 6);
        assert_eq!(report.flag, target);
        assert_eq!(machine.reg(2), TritWord::splat(target));
    }
}

#[test]
fn machine_faults_fail_closed() {
    let mut machine = Machine::new();
    assert_eq!(machine.run(&[], 8), Err(Fault::PcOutOfBounds));
    assert_eq!(
        machine.run(&[Op::Jmp { target: 4 }], 8),
        Err(Fault::PcOutOfBounds)
    );
    assert_eq!(
        machine.run(&[Op::Jmp { target: 0 }], 8),
        Err(Fault::StepLimit)
    );
    assert_eq!(
        machine.run(&[Op::Load { dst: 9, addr: 0 }], 8),
        Err(Fault::RegisterOutOfRange)
    );
    assert_eq!(
        machine.run(&[Op::Load { dst: 0, addr: 243 }], 8),
        Err(Fault::AddressOutOfRange)
    );
    assert_eq!(
        machine.run(&[Op::Store { src: 0, addr: 255 }], 8),
        Err(Fault::AddressOutOfRange)
    );
    assert_eq!(
        machine.run(
            &[Op::Splat {
                dst: 0,
                value: Trit::Pos
            }],
            8
        ),
        Err(Fault::PcOutOfBounds)
    );
    assert_eq!(
        machine.run(
            &[
                Op::Splat {
                    dst: 0,
                    value: Trit::Pos
                },
                Op::Sum3 { dst: 1, src: 0 },
                Op::Br3 {
                    neg: 9,
                    zero: 9,
                    pos: 9
                },
            ],
            8
        ),
        Err(Fault::PcOutOfBounds)
    );
}
