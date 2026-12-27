//! NTVM-1 vs binary dual-rail VM vs scalar reference.
//!
//! Workloads (same inputs, same outputs asserted before timing):
//! 1. `k3_chain`: 24 rounds of K3 XOR/AND/OR/NEG over 81 lanes.
//! 2. `golay_syndrome`: 7 ternary Golay `[11,6,5]` blocks × 5 syndrome rows.
//!
//! Both bytecode VMs use the same-width host words (81 bits / 81 trits) and
//! the same `Clone`-then-`run` timing shape. The binary VM is a boolean
//! dual-rail ISA (`AND/OR/XOR/NOT/POPCNT/MOD3/MASK_IF_EQ`) — the minimal
//! binary primitives needed to express the same native operations.

use std::hint::black_box;
use std::time::Instant;

use trit_machines::native::{LANES, MEM_WORDS, Machine, Op, Trit, TritWord, encode};

const LANE_MASK: u128 = (1u128 << LANES) - 1;
const BMEM: usize = 2 * MEM_WORDS;
const BREG_N: usize = 32;
const IREG_N: usize = 8;
const ROUNDS: usize = 2000;

const T0: u8 = 23;
const T1: u8 = 24;
const T2: u8 = 25;
const T3: u8 = 26;
const T4: u8 = 27;

#[derive(Debug, Clone, Copy)]
enum BOp {
    LoadB { dst: u8, addr: u16 },
    StoreB { src: u8, addr: u16 },
    SetB { dst: u8, val: bool },
    Mov { dst: u8, src: u8 },
    And { dst: u8, a: u8, b: u8 },
    Or { dst: u8, a: u8, b: u8 },
    Xor { dst: u8, a: u8, b: u8 },
    Not { dst: u8, src: u8 },
    Popcnt { dst: u8, src: u8 },
    AddI { dst: u8, a: u8, b: u8 },
    Mod3 { dst: u8, src: u8 },
    MaskIfEq { dst: u8, src: u8, val: u8 },
    Halt,
}

#[derive(Clone)]
struct BoolVm {
    bregs: [u128; BREG_N],
    iregs: [u128; IREG_N],
    mem: [u128; BMEM],
    pc: usize,
}

impl BoolVm {
    fn new(mem: [u128; BMEM]) -> Self {
        Self {
            bregs: [0; BREG_N],
            iregs: [0; IREG_N],
            mem,
            pc: 0,
        }
    }

    fn run(&mut self, prog: &[BOp], fuel: u64) -> u64 {
        let mut steps = 0u64;
        while steps < fuel {
            let op = *prog.get(self.pc).expect("bool pc in range");
            steps += 1;
            match op {
                BOp::LoadB { dst, addr } => {
                    self.bregs[usize::from(dst)] = self.mem[usize::from(addr)];
                    self.pc += 1;
                }
                BOp::StoreB { src, addr } => {
                    self.mem[usize::from(addr)] = self.bregs[usize::from(src)];
                    self.pc += 1;
                }
                BOp::SetB { dst, val } => {
                    self.bregs[usize::from(dst)] = if val { LANE_MASK } else { 0 };
                    self.pc += 1;
                }
                BOp::Mov { dst, src } => {
                    self.bregs[usize::from(dst)] = self.bregs[usize::from(src)];
                    self.pc += 1;
                }
                BOp::And { dst, a, b } => {
                    let v = self.bregs[usize::from(a)] & self.bregs[usize::from(b)];
                    self.bregs[usize::from(dst)] = v & LANE_MASK;
                    self.pc += 1;
                }
                BOp::Or { dst, a, b } => {
                    let v = self.bregs[usize::from(a)] | self.bregs[usize::from(b)];
                    self.bregs[usize::from(dst)] = v & LANE_MASK;
                    self.pc += 1;
                }
                BOp::Xor { dst, a, b } => {
                    let v = self.bregs[usize::from(a)] ^ self.bregs[usize::from(b)];
                    self.bregs[usize::from(dst)] = v & LANE_MASK;
                    self.pc += 1;
                }
                BOp::Not { dst, src } => {
                    self.bregs[usize::from(dst)] = (!self.bregs[usize::from(src)]) & LANE_MASK;
                    self.pc += 1;
                }
                BOp::Popcnt { dst, src } => {
                    self.iregs[usize::from(dst)] =
                        u128::from(self.bregs[usize::from(src)].count_ones());
                    self.pc += 1;
                }
                BOp::AddI { dst, a, b } => {
                    self.iregs[usize::from(dst)] =
                        self.iregs[usize::from(a)] + self.iregs[usize::from(b)];
                    self.pc += 1;
                }
                BOp::Mod3 { dst, src } => {
                    self.iregs[usize::from(dst)] = self.iregs[usize::from(src)] % 3;
                    self.pc += 1;
                }
                BOp::MaskIfEq { dst, src, val } => {
                    self.bregs[usize::from(dst)] =
                        if self.iregs[usize::from(src)] == u128::from(val) {
                            LANE_MASK
                        } else {
                            0
                        };
                    self.pc += 1;
                }
                BOp::Halt => return steps,
            }
        }
        panic!("bool fuel exhausted");
    }
}

fn rails(word: TritWord) -> (u128, u128) {
    word.bits()
}

fn bool_mem(words: &[TritWord]) -> [u128; BMEM] {
    let mut mem = [0u128; BMEM];
    for (addr, &word) in words.iter().enumerate() {
        let (pos, neg) = rails(word);
        mem[2 * addr] = pos;
        mem[2 * addr + 1] = neg;
    }
    mem
}

fn bool_word(mem: &[u128; BMEM], native_addr: usize) -> TritWord {
    let pos = mem[2 * native_addr];
    let neg = mem[2 * native_addr + 1];
    let mut lanes = [Trit::Zero; LANES];
    for (i, slot) in lanes.iter_mut().enumerate() {
        let bit = 1u128 << i;
        *slot = if pos & bit != 0 {
            Trit::Pos
        } else if neg & bit != 0 {
            Trit::Neg
        } else {
            Trit::Zero
        };
    }
    TritWord::from_slice(&lanes)
}

fn reg_pair(reg: u8) -> (u8, u8) {
    (2 * reg, 2 * reg + 1)
}

fn push_mov_if(out: &mut Vec<BOp>, dst: u8, src: u8) {
    if dst != src {
        out.push(BOp::Mov { dst, src });
    }
}

fn compile_and(out: &mut Vec<BOp>, dst: u8, a: u8, b: u8) {
    let alias = dst == a || dst == b;
    let (out_p, out_n) = if alias { (T3, T4) } else { reg_pair(dst) };
    let (a_p, a_n) = reg_pair(a);
    let (b_p, b_n) = reg_pair(b);
    out.push(BOp::And {
        dst: out_p,
        a: a_p,
        b: b_p,
    });
    out.push(BOp::Or {
        dst: out_n,
        a: a_n,
        b: b_n,
    });
    if alias {
        let (dst_p, dst_n) = reg_pair(dst);
        push_mov_if(out, dst_p, out_p);
        push_mov_if(out, dst_n, out_n);
    }
}

fn compile_or(out: &mut Vec<BOp>, dst: u8, a: u8, b: u8) {
    let alias = dst == a || dst == b;
    let (out_p, out_n) = if alias { (T3, T4) } else { reg_pair(dst) };
    let (a_p, a_n) = reg_pair(a);
    let (b_p, b_n) = reg_pair(b);
    out.push(BOp::Or {
        dst: out_p,
        a: a_p,
        b: b_p,
    });
    out.push(BOp::And {
        dst: out_n,
        a: a_n,
        b: b_n,
    });
    if alias {
        let (dst_p, dst_n) = reg_pair(dst);
        push_mov_if(out, dst_p, out_p);
        push_mov_if(out, dst_n, out_n);
    }
}

fn compile_xor(out: &mut Vec<BOp>, dst: u8, a: u8, b: u8) {
    let alias = dst == a || dst == b;
    let (out_p, out_n) = if alias { (T3, T4) } else { reg_pair(dst) };
    let (a_p, a_n) = reg_pair(a);
    let (b_p, b_n) = reg_pair(b);
    out.push(BOp::Or {
        dst: T0,
        a: a_p,
        b: a_n,
    });
    out.push(BOp::Or {
        dst: T1,
        a: b_p,
        b: b_n,
    });
    out.push(BOp::And {
        dst: T0,
        a: T0,
        b: T1,
    });
    out.push(BOp::Xor {
        dst: T1,
        a: a_p,
        b: b_p,
    });
    out.push(BOp::And {
        dst: out_p,
        a: T0,
        b: T1,
    });
    out.push(BOp::Not { dst: T2, src: T1 });
    out.push(BOp::And {
        dst: out_n,
        a: T0,
        b: T2,
    });
    if alias {
        let (dst_p, dst_n) = reg_pair(dst);
        push_mov_if(out, dst_p, out_p);
        push_mov_if(out, dst_n, out_n);
    }
}

fn compile_dot(out: &mut Vec<BOp>, dst: u8, a: u8, b: u8) {
    let (a_p, a_n) = reg_pair(a);
    let (b_p, b_n) = reg_pair(b);
    let (dst_p, dst_n) = reg_pair(dst);
    out.push(BOp::And {
        dst: T0,
        a: a_p,
        b: b_p,
    });
    out.push(BOp::And {
        dst: T1,
        a: a_n,
        b: b_n,
    });
    out.push(BOp::Or {
        dst: T0,
        a: T0,
        b: T1,
    });
    out.push(BOp::And {
        dst: T1,
        a: a_p,
        b: b_n,
    });
    out.push(BOp::And {
        dst: T2,
        a: a_n,
        b: b_p,
    });
    out.push(BOp::Or {
        dst: T1,
        a: T1,
        b: T2,
    });
    out.push(BOp::Popcnt { dst: 0, src: T0 });
    out.push(BOp::Popcnt { dst: 1, src: T1 });
    out.push(BOp::AddI { dst: 0, a: 0, b: 1 });
    out.push(BOp::AddI { dst: 0, a: 0, b: 1 });
    out.push(BOp::Mod3 { dst: 0, src: 0 });
    out.push(BOp::MaskIfEq {
        dst: dst_p,
        src: 0,
        val: 1,
    });
    out.push(BOp::MaskIfEq {
        dst: dst_n,
        src: 0,
        val: 2,
    });
}

fn compile_binary(program: &[Op]) -> Vec<BOp> {
    let mut out = Vec::new();
    for &op in program {
        match op {
            Op::Load { dst, addr } => {
                let (d_p, d_n) = reg_pair(dst);
                let addr = 2 * usize::from(addr);
                out.push(BOp::LoadB {
                    dst: d_p,
                    addr: addr as u16,
                });
                out.push(BOp::LoadB {
                    dst: d_n,
                    addr: (addr + 1) as u16,
                });
            }
            Op::Store { src, addr } => {
                let (s_p, s_n) = reg_pair(src);
                let addr = 2 * usize::from(addr);
                out.push(BOp::StoreB {
                    src: s_p,
                    addr: addr as u16,
                });
                out.push(BOp::StoreB {
                    src: s_n,
                    addr: (addr + 1) as u16,
                });
            }
            Op::Splat { dst, value } => {
                let (dst_p, dst_n) = reg_pair(dst);
                let (pos, neg) = match value {
                    Trit::Neg => (false, true),
                    Trit::Zero => (false, false),
                    Trit::Pos => (true, false),
                };
                out.push(BOp::SetB {
                    dst: dst_p,
                    val: pos,
                });
                out.push(BOp::SetB {
                    dst: dst_n,
                    val: neg,
                });
            }
            Op::Neg { dst, src } => {
                let (dst_p, dst_n) = reg_pair(dst);
                let (src_p, src_n) = reg_pair(src);
                if dst == src {
                    out.push(BOp::Xor {
                        dst: dst_p,
                        a: dst_p,
                        b: dst_n,
                    });
                    out.push(BOp::Xor {
                        dst: dst_n,
                        a: dst_p,
                        b: dst_n,
                    });
                    out.push(BOp::Xor {
                        dst: dst_p,
                        a: dst_p,
                        b: dst_n,
                    });
                } else {
                    out.push(BOp::Mov {
                        dst: dst_p,
                        src: src_n,
                    });
                    out.push(BOp::Mov {
                        dst: dst_n,
                        src: src_p,
                    });
                }
            }
            Op::And { dst, a, b } => compile_and(&mut out, dst, a, b),
            Op::Or { dst, a, b } => compile_or(&mut out, dst, a, b),
            Op::Xor { dst, a, b } => compile_xor(&mut out, dst, a, b),
            Op::Dot3 { dst, a, b } => compile_dot(&mut out, dst, a, b),
            Op::Halt => out.push(BOp::Halt),
            other => panic!("binary baseline compiler does not cover {other:?}"),
        }
    }
    out
}

fn k3_program() -> Vec<Op> {
    let mut prog = vec![
        Op::Load { dst: 0, addr: 0 },
        Op::Load { dst: 1, addr: 1 },
        Op::Load { dst: 2, addr: 2 },
    ];
    for _ in 0..24 {
        prog.push(Op::Xor { dst: 3, a: 0, b: 1 });
        prog.push(Op::And { dst: 4, a: 2, b: 3 });
        prog.push(Op::Or { dst: 5, a: 4, b: 0 });
        prog.push(Op::Neg { dst: 0, src: 5 });
    }
    prog.push(Op::Store { src: 0, addr: 3 });
    prog.push(Op::Halt);
    prog
}

fn k3_scalar(x: &[Trit; LANES], y: &[Trit; LANES], z: &[Trit; LANES]) -> [Trit; LANES] {
    let mut out = [Trit::Zero; LANES];
    for i in 0..LANES {
        let (mut r0, r1, r2) = (x[i], y[i], z[i]);
        for _ in 0..24 {
            let r3 = r0.xor(r1);
            let r4 = r2.and(r3);
            let r5 = r4.or(r0);
            r0 = r5.neg();
        }
        out[i] = r0;
    }
    out
}

const GOLAY_B: [[u8; 5]; 6] = [
    [2, 2, 1, 2, 0],
    [0, 2, 2, 1, 2],
    [2, 2, 0, 1, 1],
    [1, 0, 1, 1, 1],
    [1, 2, 2, 2, 1],
    [1, 2, 1, 0, 2],
];

fn trit_f3(v: u8) -> Trit {
    match v % 3 {
        0 => Trit::Zero,
        1 => Trit::Pos,
        _ => Trit::Neg,
    }
}

fn golay_h() -> [[u8; 11]; 5] {
    let mut h = [[0u8; 11]; 5];
    for t in 0..5 {
        for i in 0..6 {
            h[t][i] = (3 - GOLAY_B[i][t]) % 3;
        }
        h[t][6 + t] = 1;
    }
    h
}

fn golay_scalar(input: &[Trit; LANES], h: &[[u8; 11]; 5]) -> [Trit; 35] {
    let mut out = [Trit::Zero; 35];
    for block in 0..7 {
        for row in 0..5 {
            let mut sum = 0u8;
            for i in 0..11 {
                let x = input[block * 11 + i].f3();
                sum = (sum + h[row][i] * x) % 3;
            }
            out[block * 5 + row] = trit_f3(sum);
        }
    }
    out
}

fn golay_workload() -> (Vec<Op>, Vec<TritWord>, [Trit; LANES], [[u8; 11]; 5]) {
    let h = golay_h();
    let mut state = 0x9e37_79b9_7f4a_7c15u64;
    let mut input = [Trit::Zero; LANES];
    for slot in &mut input[..77] {
        state ^= state << 13;
        state ^= state >> 7;
        state ^= state << 17;
        *slot = Trit::ALL[(state % 3) as usize];
    }
    let mut mem = vec![TritWord::ZERO; MEM_WORDS];
    mem[35] = TritWord::from_slice(&input);
    let mut prog = Vec::new();
    for block in 0..7u8 {
        for row in 0..5u8 {
            let idx = usize::from(block) * 5 + usize::from(row);
            let mut lanes = [Trit::Zero; LANES];
            for i in 0..11 {
                lanes[usize::from(block) * 11 + i] = trit_f3(h[usize::from(row)][i]);
            }
            mem[idx] = TritWord::from_slice(&lanes);
            prog.push(Op::Load {
                dst: 1,
                addr: idx as u8,
            });
            prog.push(Op::Load { dst: 2, addr: 35 });
            prog.push(Op::Dot3 { dst: 3, a: 1, b: 2 });
            prog.push(Op::Store {
                src: 3,
                addr: (36 + idx) as u8,
            });
        }
    }
    prog.push(Op::Halt);
    (prog, mem, input, h)
}

fn measure_prepared<S, P, R>(rounds: usize, mut prepare: P, mut run: R) -> f64
where
    P: FnMut() -> S,
    R: FnMut(&mut S) -> u64,
{
    for _ in 0..(rounds / 16).max(1) {
        let mut state = prepare();
        black_box(run(&mut state));
    }
    let mut samples = [0.0f64; 5];
    for sample in &mut samples {
        let mut states: Vec<S> = (0..rounds).map(|_| prepare()).collect();
        let start = Instant::now();
        let mut acc = 0u64;
        for state in &mut states {
            acc = acc.rotate_left(7) ^ run(state);
        }
        let elapsed = start.elapsed().as_nanos() as f64;
        black_box(acc);
        *sample = elapsed / rounds as f64;
    }
    samples.sort_by(|a, b| a.partial_cmp(b).expect("finite timing"));
    samples[2]
}

#[allow(clippy::too_many_arguments)]
fn report(
    name: &str,
    native_steps: u64,
    binary_steps: u64,
    native_bytes: usize,
    binary_bytes: usize,
    native_ns: f64,
    binary_ns: f64,
    scalar_ns: f64,
) {
    println!(
        "{name}: native_steps={native_steps} binary_steps={binary_steps} \
         native_bytes={native_bytes} binary_bytes={binary_bytes} \
         native_ns={native_ns:.1} binary_vm_ns={binary_ns:.1} scalar_ns={scalar_ns:.1} \
         vs_binary={:.2}x vs_scalar={:.2}x",
        binary_ns / native_ns,
        scalar_ns / native_ns
    );
}

fn main() {
    // 1. K3 gate chain on 81 lanes.
    let mut state = 0x1234_5678_9abc_def1u64;
    let mut next_trit = || {
        state ^= state << 13;
        state ^= state >> 7;
        state ^= state << 17;
        Trit::ALL[(state % 3) as usize]
    };
    let mut x_lanes = [Trit::Zero; LANES];
    let mut y_lanes = [Trit::Zero; LANES];
    let mut z_lanes = [Trit::Zero; LANES];
    for i in 0..LANES {
        x_lanes[i] = next_trit();
        y_lanes[i] = next_trit();
        z_lanes[i] = next_trit();
    }
    let k3_prog = k3_program();
    let k3_bytes = encode(&k3_prog).expect("k3 program encodes");
    assert_eq!(
        trit_machines::native::decode(&k3_bytes).expect("k3 decode"),
        k3_prog
    );
    let k3_bin = compile_binary(&k3_prog);

    let mut k3_base = Machine::new();
    k3_base.set_mem(0, TritWord::from_slice(&x_lanes));
    k3_base.set_mem(1, TritWord::from_slice(&y_lanes));
    k3_base.set_mem(2, TritWord::from_slice(&z_lanes));
    let mut k3_check = k3_base.clone();
    let k3_report = k3_check.run(&k3_prog, 500).expect("k3 native run");
    let k3_native_out = k3_check.mem(3);
    let k3_scalar_out = k3_scalar(&x_lanes, &y_lanes, &z_lanes);
    assert_eq!(k3_native_out, TritWord::from_slice(&k3_scalar_out));
    assert_eq!(k3_report.steps, k3_prog.len() as u64);

    let k3_mem: [TritWord; MEM_WORDS] = {
        let mut mem = [TritWord::ZERO; MEM_WORDS];
        mem[0] = TritWord::from_slice(&x_lanes);
        mem[1] = TritWord::from_slice(&y_lanes);
        mem[2] = TritWord::from_slice(&z_lanes);
        mem
    };
    let k3_vm_base = BoolVm::new(bool_mem(&k3_mem));
    let mut k3_vm_check = k3_vm_base.clone();
    let k3_bin_report = k3_vm_check.run(&k3_bin, 5000);
    assert_eq!(k3_bin_report, k3_bin.len() as u64);
    assert_eq!(bool_word(&k3_vm_check.mem, 3), k3_native_out);

    let k3_native_ns = measure_prepared(
        ROUNDS,
        || k3_base.clone(),
        |machine| {
            let program = black_box(k3_prog.as_slice());
            let report = machine.run(program, 500).expect("k3 native");
            black_box(machine.memory());
            black_box(machine.flag());
            let (pos, neg) = machine.mem(3).bits();
            report.steps ^ (pos as u64) ^ ((neg as u64).rotate_left(11))
        },
    );
    let k3_binary_ns = measure_prepared(
        ROUNDS,
        || k3_vm_base.clone(),
        |vm| {
            let program = black_box(k3_bin.as_slice());
            let steps = vm.run(program, 5000);
            black_box(&vm.mem);
            steps ^ (vm.mem[6] as u64) ^ ((vm.mem[7] as u64).rotate_left(11))
        },
    );
    let k3_scalar_ns = measure_prepared(
        ROUNDS,
        || (),
        |()| {
            let out = k3_scalar(
                black_box(&x_lanes),
                black_box(&y_lanes),
                black_box(&z_lanes),
            );
            black_box(out);
            u64::from(out[0].code())
        },
    );
    report(
        "k3_chain",
        k3_report.steps,
        k3_bin_report,
        k3_bytes.len(),
        k3_bin.len() * 4,
        k3_native_ns,
        k3_binary_ns,
        k3_scalar_ns,
    );

    // 2. Ternary Golay [11,6,5] syndrome batch: 7 blocks × 5 rows.
    let (golay_prog, golay_mem_vec, golay_input, h) = golay_workload();
    let golay_bytes = encode(&golay_prog).expect("golay program encodes");
    assert_eq!(
        trit_machines::native::decode(&golay_bytes).expect("golay decode"),
        golay_prog
    );
    let golay_bin = compile_binary(&golay_prog);
    let expected = golay_scalar(&golay_input, &h);

    let mut golay_base = Machine::new();
    let mut golay_mem = [TritWord::ZERO; MEM_WORDS];
    for (addr, &word) in golay_mem_vec.iter().enumerate() {
        golay_base.set_mem(addr, word);
        golay_mem[addr] = word;
    }
    let mut golay_check = golay_base.clone();
    let golay_report = golay_check.run(&golay_prog, 500).expect("golay native run");
    assert_eq!(golay_report.steps, golay_prog.len() as u64);
    for (k, &want) in expected.iter().enumerate() {
        let got = golay_check.mem(36 + k);
        assert!(got.to_lanes().iter().all(|&t| t == want));
    }

    let golay_vm_base = BoolVm::new(bool_mem(&golay_mem));
    let mut golay_vm_check = golay_vm_base.clone();
    let golay_bin_report = golay_vm_check.run(&golay_bin, 5000);
    assert_eq!(golay_bin_report, golay_bin.len() as u64);
    for k in 0..35 {
        assert_eq!(
            bool_word(&golay_vm_check.mem, 36 + k),
            golay_check.mem(36 + k)
        );
    }

    let golay_native_ns = measure_prepared(
        ROUNDS,
        || golay_base.clone(),
        |machine| {
            let program = black_box(golay_prog.as_slice());
            let report = machine.run(program, 500).expect("golay native");
            black_box(machine.memory());
            black_box(machine.flag());
            let mut acc = report.steps;
            for k in 0..35 {
                let (pos, neg) = machine.mem(36 + k).bits();
                acc ^= (pos as u64) ^ ((neg as u64).rotate_left(11));
            }
            acc
        },
    );
    let golay_binary_ns = measure_prepared(
        ROUNDS,
        || golay_vm_base.clone(),
        |vm| {
            let program = black_box(golay_bin.as_slice());
            let mut acc = vm.run(program, 5000);
            black_box(&vm.mem);
            for k in 0..35 {
                acc ^= (vm.mem[2 * (36 + k)] ^ vm.mem[2 * (36 + k) + 1]) as u64;
            }
            acc
        },
    );
    let golay_scalar_ns = measure_prepared(
        ROUNDS,
        || (),
        |()| {
            let out = golay_scalar(black_box(&golay_input), black_box(&h));
            black_box(out);
            u64::from(out[0].code())
        },
    );
    report(
        "golay_syndrome",
        golay_report.steps,
        golay_bin_report,
        golay_bytes.len(),
        golay_bin.len() * 4,
        golay_native_ns,
        golay_binary_ns,
        golay_scalar_ns,
    );
}
