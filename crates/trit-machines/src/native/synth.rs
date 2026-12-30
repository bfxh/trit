//! CPU-side synthesis and equivalence checking for NTVM-1 straight-line code.
//!
//! A [`Column`] is a lane-wise ternary function over the 27 rows
//! `(x, y, z) ∈ {N, Z, P}³` at row index `9·code(x) + 3·code(y) + code(z)`,
//! stored as two 27-bit planes `(pos, neg)` the same way a `TritWord` stores
//! its 81 lanes. Every lane-wise NTVM-1 instruction lifts to bit operations on
//! two columns, so one fragment is checked against all 27 inputs at once.
//!
//! The 27 unary functions on a single trit are numbered
//! `code(f(N)) + 3·code(f(Z)) + 9·code(f(P))` in `0..=26`. [`COMPOSE`] is the
//! `27 × 27` composition table (`729` bytes): `COMPOSE[g·27 + f] = g ∘ f`.

use std::collections::HashSet;

use super::asm::Op;
use super::word::{MEM_WORDS, REGS, Trit};

pub mod bound;

/// Rows in a three-input truth table: `3³`.
pub const ROWS: usize = 27;
const ROW_MASK: u32 = (1 << ROWS) - 1;

/// One lane-wise ternary function over the 27 `(x, y, z)` input rows.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
pub struct Column {
    pos: u32,
    neg: u32,
}

impl Column {
    /// The all-`Z` column.
    pub const ZERO: Self = Self { pos: 0, neg: 0 };
    /// Mask for the 27 row bits.
    pub const MASK: u32 = ROW_MASK;

    /// Build a column from two bit planes; rejects overlapping planes or bits
    /// above row 26.
    pub const fn from_bits(pos: u32, neg: u32) -> Option<Self> {
        if (pos & neg) == 0 && ((pos | neg) & !ROW_MASK) == 0 {
            Some(Self { pos, neg })
        } else {
            None
        }
    }

    /// Raw `(pos, neg)` planes.
    pub const fn bits(self) -> (u32, u32) {
        (self.pos, self.neg)
    }

    /// Check the two-plane invariant (disjoint, inside the low 27 bits).
    pub const fn is_valid(self) -> bool {
        (self.pos & self.neg) == 0 && ((self.pos | self.neg) & !ROW_MASK) == 0
    }

    /// Build from 27 rows in `9·code(x) + 3·code(y) + code(z)` order.
    pub fn from_rows(rows: &[Trit; ROWS]) -> Self {
        let mut column = Self::ZERO;
        for (row, &value) in rows.iter().enumerate() {
            match value {
                Trit::Pos => column.pos |= 1 << row,
                Trit::Neg => column.neg |= 1 << row,
                Trit::Zero => {}
            }
        }
        column
    }

    /// Evaluate `f(x, y, z)` on every row, `x` slowest and `z` fastest.
    pub fn from_fn(mut f: impl FnMut(Trit, Trit, Trit) -> Trit) -> Self {
        let mut column = Self::ZERO;
        let mut row = 0usize;
        for x in Trit::ALL {
            for y in Trit::ALL {
                for z in Trit::ALL {
                    match f(x, y, z) {
                        Trit::Pos => column.pos |= 1 << row,
                        Trit::Neg => column.neg |= 1 << row,
                        Trit::Zero => {}
                    }
                    row += 1;
                }
            }
        }
        column
    }

    /// Expand to all 27 rows.
    pub fn rows(self) -> [Trit; ROWS] {
        std::array::from_fn(|row| self.get(row))
    }

    /// Read one row.
    ///
    /// # Panics
    ///
    /// Panics if `row >= ROWS`.
    pub fn get(self, row: usize) -> Trit {
        assert!(row < ROWS, "row {row} out of range");
        let bit = 1 << row;
        if self.pos & bit != 0 {
            Trit::Pos
        } else if self.neg & bit != 0 {
            Trit::Neg
        } else {
            Trit::Zero
        }
    }

    /// Lane-wise negation (swaps the two planes).
    pub const fn neg(self) -> Self {
        Self {
            pos: self.neg,
            neg: self.pos,
        }
    }

    /// Apply a binary NTVM-1 operation to two columns.
    pub fn apply(self, op: BinOp, other: Self) -> Self {
        op.apply(self, other)
    }

    /// Apply a unary function code to every row.
    pub fn map_unary(self, function: u8) -> Self {
        let rows = self.rows();
        Self::from_rows(&std::array::from_fn(|row| unary_apply(function, rows[row])))
    }
}

/// The five binary lane-wise NTVM-1 ALU operations.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Hash)]
#[repr(u8)]
pub enum BinOp {
    /// Kleene AND (`min`).
    And = 0,
    /// Kleene OR (`max`).
    Or = 1,
    /// Kleene XOR.
    Xor = 2,
    /// `F₃` addition.
    Add3 = 3,
    /// `F₃` multiplication.
    Mul3 = 4,
}

impl BinOp {
    /// All five, in candidate-number order.
    pub const ALL: [Self; 5] = [Self::And, Self::Or, Self::Xor, Self::Add3, Self::Mul3];

    /// Index in `0..5` (the digit used by [`TemplateCandidate::index`]).
    pub const fn index(self) -> usize {
        self as usize
    }

    /// Inverse of [`Self::index`] for values in `0..5`.
    pub const fn from_index(index: usize) -> Option<Self> {
        match index {
            0 => Some(Self::And),
            1 => Some(Self::Or),
            2 => Some(Self::Xor),
            3 => Some(Self::Add3),
            4 => Some(Self::Mul3),
            _ => None,
        }
    }

    /// Mnemonic used by the text assembler.
    pub const fn name(self) -> &'static str {
        match self {
            Self::And => "AND",
            Self::Or => "OR",
            Self::Xor => "XOR",
            Self::Add3 => "ADD3",
            Self::Mul3 => "MUL3",
        }
    }

    /// Lift the operation to instruction form.
    pub const fn op(self, dst: u8, a: u8, b: u8) -> Op {
        match self {
            Self::And => Op::And { dst, a, b },
            Self::Or => Op::Or { dst, a, b },
            Self::Xor => Op::Xor { dst, a, b },
            Self::Add3 => Op::Add3 { dst, a, b },
            Self::Mul3 => Op::Mul3 { dst, a, b },
        }
    }

    /// Apply the operation to two columns bit-parallel over all 27 rows.
    pub fn apply(self, a: Column, b: Column) -> Column {
        let (ap, an) = (a.pos, a.neg);
        let (bp, bn) = (b.pos, b.neg);
        let (pos, neg) = match self {
            Self::And => (ap & bp, (an | bn) & ROW_MASK),
            Self::Or => ((ap | bp) & ROW_MASK, an & bn),
            Self::Xor => {
                let known = (ap | an) & (bp | bn);
                let diff = (ap ^ bp) & ROW_MASK;
                (known & diff, known & !diff & ROW_MASK)
            }
            Self::Add3 => {
                let az = !(ap | an) & ROW_MASK;
                let bz = !(bp | bn) & ROW_MASK;
                (
                    ((an & bn) | (ap & bz) | (az & bp)) & ROW_MASK,
                    ((ap & bp) | (an & bz) | (az & bn)) & ROW_MASK,
                )
            }
            Self::Mul3 => (
                ((ap & bp) | (an & bn)) & ROW_MASK,
                ((ap & bn) | (an & bp)) & ROW_MASK,
            ),
        };
        Column { pos, neg }
    }
}

/// Number of unary functions on one trit: `3³ = 27`.
pub const UNARY_FUNCTIONS: usize = 27;
/// Bytes in [`COMPOSE`]: `27 × 27 × 1`.
pub const COMPOSE_BYTES: usize = UNARY_FUNCTIONS * UNARY_FUNCTIONS;
/// Code of the identity unary function.
pub const UNARY_IDENTITY: u8 = unary_code([Trit::Neg, Trit::Zero, Trit::Pos]);

const fn trit_from_code(code: u8) -> Trit {
    match code {
        0 => Trit::Neg,
        1 => Trit::Zero,
        _ => Trit::Pos,
    }
}

const fn pow3(exp: u8) -> u8 {
    match exp {
        0 => 1,
        1 => 3,
        _ => 9,
    }
}

/// Apply unary function number `function` (`0..=26`) to one trit.
pub const fn unary_apply(function: u8, x: Trit) -> Trit {
    trit_from_code((function / pow3(x.code())) % 3)
}

/// Number of the unary function with outputs `[f(N), f(Z), f(P)]`.
pub const fn unary_code(outputs: [Trit; 3]) -> u8 {
    outputs[0].code() + 3 * outputs[1].code() + 9 * outputs[2].code()
}

const fn compose_entry(g: u8, f: u8) -> u8 {
    let mut code = 0u8;
    let mut x = 0u8;
    while x < 3 {
        let step = unary_apply(g, unary_apply(f, trit_from_code(x)));
        code += step.code() * pow3(x);
        x += 1;
    }
    code
}

const fn build_compose() -> [u8; COMPOSE_BYTES] {
    let mut table = [0u8; COMPOSE_BYTES];
    let mut g = 0usize;
    while g < UNARY_FUNCTIONS {
        let mut f = 0usize;
        while f < UNARY_FUNCTIONS {
            table[g * UNARY_FUNCTIONS + f] = compose_entry(g as u8, f as u8);
            f += 1;
        }
        g += 1;
    }
    table
}

/// `27 × 27` unary composition table, one byte per entry:
/// `COMPOSE[g·27 + f] = 编号(g ∘ f)`.
pub const COMPOSE: [u8; COMPOSE_BYTES] = build_compose();

/// Compose two unary functions: `(g ∘ f)(x) = g(f(x))`.
pub const fn compose(g: u8, f: u8) -> u8 {
    COMPOSE[g as usize * UNARY_FUNCTIONS + f as usize]
}

/// Nine unary function codes: for each fixed `(y, z)` pair at index
/// `3·code(y) + code(z)`, the transform on the single varying value `x`.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Summary([u8; 9]);

impl Summary {
    /// Identity on every `(y, z)` slice.
    pub const IDENTITY: Self = Self([UNARY_IDENTITY; 9]);

    /// Read the nine unary maps off a 27-row column.
    pub fn from_column(column: Column) -> Self {
        let rows = column.rows();
        let mut maps = [0u8; 9];
        for y in 0..3usize {
            for z in 0..3usize {
                let at = |x: usize| rows[9 * x + 3 * y + z];
                maps[3 * y + z] = unary_code([at(0), at(1), at(2)]);
            }
        }
        Self(maps)
    }

    /// Unary function code for one fixed `(y, z)` slice.
    pub fn get(self, y: Trit, z: Trit) -> u8 {
        self.0[3 * y.code() as usize + z.code() as usize]
    }

    /// Apply `self` first, then `later`.
    pub fn then(self, later: Self) -> Self {
        let mut out = [0u8; 9];
        for (slot, (&earlier, &after)) in out.iter_mut().zip(self.0.iter().zip(later.0.iter())) {
            *slot = compose(after, earlier);
        }
        Self(out)
    }

    /// Repeat the same summary `rounds` times by squaring.
    pub fn repeat(self, mut rounds: u32) -> Self {
        let mut acc = Self::IDENTITY;
        let mut base = self;
        while rounds > 0 {
            if rounds & 1 == 1 {
                acc = acc.then(base);
            }
            base = base.then(base);
            rounds >>= 1;
        }
        acc
    }

    /// Expand back to a 27-row column: `(x, y, z) → f_{y,z}(x)`.
    pub fn column(self) -> Column {
        Column::from_fn(|x, y, z| unary_apply(self.get(y, z), x))
    }
}

/// Rounds in the `k3_chain` benchmark body (after the three `LOAD`s).
pub const K3_ROUNDS: u32 = 24;

/// One scalar round of `k3_chain`: returns `(r0, r3, r4, r5)`.
pub fn k3_round(r0: Trit, r1: Trit, r2: Trit) -> (Trit, Trit, Trit, Trit) {
    let r3 = r0.xor(r1);
    let r4 = r2.and(r3);
    let r5 = r4.or(r0);
    (r5.neg(), r3, r4, r5)
}

/// The three input columns `x = r0`, `y = r1`, `z = r2` before the loop.
pub fn k3_inputs() -> [Column; 3] {
    [
        Column::from_fn(|x, _, _| x),
        Column::from_fn(|_, y, _| y),
        Column::from_fn(|_, _, z| z),
    ]
}

/// The four observable registers after `rounds` rounds of `k3_chain`.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct K3Targets {
    /// `r0` (the value finally stored to memory).
    pub r0: Column,
    /// `r3` after the last round.
    pub r3: Column,
    /// `r4` after the last round.
    pub r4: Column,
    /// `r5` after the last round.
    pub r5: Column,
}

/// Compute the round-end columns for all 27 inputs bit-parallel.
///
/// `rounds` must be at least 1 for `r3`, `r4` and `r5` to be meaningful.
pub fn k3_targets(rounds: u32) -> K3Targets {
    let [x, y, z] = k3_inputs();
    let mut r0 = x;
    let mut targets = K3Targets {
        r0,
        r3: Column::ZERO,
        r4: Column::ZERO,
        r5: Column::ZERO,
    };
    for _ in 0..rounds {
        let r3 = BinOp::Xor.apply(r0, y);
        let r4 = BinOp::And.apply(z, r3);
        let r5 = BinOp::Or.apply(r4, r0);
        r0 = r5.neg();
        targets = K3Targets { r0, r3, r4, r5 };
    }
    targets
}

/// The original four-instruction loop body.
pub fn k3_round_ops() -> [Op; 4] {
    [
        Op::Xor { dst: 3, a: 0, b: 1 },
        Op::And { dst: 4, a: 2, b: 3 },
        Op::Or { dst: 5, a: 4, b: 0 },
        Op::Neg { dst: 0, src: 5 },
    ]
}

/// The `k3_chain` benchmark program: three `LOAD`s, `4·rounds` body ops,
/// `STORE`, `HALT` (101 instructions and 202 bytes at 24 rounds).
pub fn k3_chain_program(rounds: u32) -> Vec<Op> {
    let mut program = Vec::with_capacity(6 + 4 * rounds as usize);
    program.push(Op::Load { dst: 0, addr: 0 });
    program.push(Op::Load { dst: 1, addr: 1 });
    program.push(Op::Load { dst: 2, addr: 2 });
    for _ in 0..rounds {
        program.extend(k3_round_ops());
    }
    program.push(Op::Store { src: 0, addr: 3 });
    program.push(Op::Halt);
    program
}

/// The fixed-wiring four-operation template:
/// `r3 = A(y,z); r4 = B(x,r3); r5 = C(r4,r3); r0 = D(r4,r5)`.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct TemplateCandidate {
    /// `A`: combines the fixed `y, z`.
    pub a: BinOp,
    /// `B`: combines `x` with `r3`.
    pub b: BinOp,
    /// `C`: combines `r4` with `r3`.
    pub c: BinOp,
    /// `D`: combines `r4` with `r5` into `r0`.
    pub d: BinOp,
}

/// Four template outputs in register order.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct TemplateOutputs {
    /// `r3 = A(y, z)`.
    pub r3: Column,
    /// `r4 = B(x, r3)`.
    pub r4: Column,
    /// `r5 = C(r4, r3)`.
    pub r5: Column,
    /// `r0 = D(r4, r5)`.
    pub r0: Column,
}

impl TemplateCandidate {
    /// `5⁴ = 625` candidates.
    pub const COUNT: usize = 625;

    /// Candidate number `125·A + 25·B + 5·C + D`.
    pub const fn index(self) -> u16 {
        (125 * self.a.index() + 25 * self.b.index() + 5 * self.c.index() + self.d.index()) as u16
    }

    /// Inverse of [`Self::index`].
    pub fn from_index(index: u16) -> Option<Self> {
        if usize::from(index) >= Self::COUNT {
            return None;
        }
        let index = usize::from(index);
        Some(Self {
            a: BinOp::from_index(index / 125)?,
            b: BinOp::from_index((index / 25) % 5)?,
            c: BinOp::from_index((index / 5) % 5)?,
            d: BinOp::from_index(index % 5)?,
        })
    }

    /// Evaluate the template on all 27 rows.
    pub fn evaluate(self, [x, y, z]: [Column; 3]) -> TemplateOutputs {
        let r3 = self.a.apply(y, z);
        let r4 = self.b.apply(x, r3);
        let r5 = self.c.apply(r4, r3);
        let r0 = self.d.apply(r4, r5);
        TemplateOutputs { r3, r4, r5, r0 }
    }

    /// The four instructions as `r3, r4, r5, r0` writes.
    pub const fn block(self) -> [Op; 4] {
        [
            self.a.op(3, 1, 2),
            self.b.op(4, 0, 3),
            self.c.op(5, 4, 3),
            self.d.op(0, 4, 5),
        ]
    }

    /// Three `LOAD`s + this block + `STORE r0,[3]` + `HALT`: nine instructions.
    pub fn program(self) -> Vec<Op> {
        let mut program = k3_loads();
        program.extend(self.block());
        program.push(Op::Store { src: 0, addr: 3 });
        program.push(Op::Halt);
        program
    }

    /// Three `LOAD`s + this block + the original last round + store and halt:
    /// thirteen instructions.
    pub fn program_with_final_round(self) -> Vec<Op> {
        let mut program = k3_loads();
        program.extend(self.block());
        program.extend(k3_round_ops());
        program.push(Op::Store { src: 0, addr: 3 });
        program.push(Op::Halt);
        program
    }
}

fn k3_loads() -> Vec<Op> {
    vec![
        Op::Load { dst: 0, addr: 0 },
        Op::Load { dst: 1, addr: 1 },
        Op::Load { dst: 2, addr: 2 },
    ]
}

/// Results of enumerating all 625 fixed-wiring candidates.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct TemplateSearch {
    /// Candidates evaluated (`625`).
    pub tested: usize,
    /// Distinct `r0` output columns over all candidates (`379`).
    pub distinct_outputs: usize,
    /// Candidates whose `r0` equals the round-23 `r0` (`[102, 110]`).
    pub round23_hits: Vec<u16>,
    /// Candidates whose `r0` equals the round-24 `r0` (`[52, 60]`).
    pub round24_hits: Vec<u16>,
    /// Candidates that already match all four round-24 registers (none).
    pub four_output_hits: Vec<u16>,
    /// Candidates whose block followed by the original last round matches all
    /// four registers (`[102, 110]`).
    pub appended_last_round_hits: Vec<u16>,
}

fn column_key(column: Column) -> u64 {
    let (pos, neg) = column.bits();
    u64::from(pos) | (u64::from(neg) << 27)
}

/// Enumerate the 625 fixed-wiring candidates against the 24-round chain.
pub fn search_template() -> TemplateSearch {
    let inputs = k3_inputs();
    let round23 = k3_targets(23);
    let round24 = k3_targets(K3_ROUNDS);
    let y = inputs[1];
    let z = inputs[2];
    let mut distinct: HashSet<u64> = HashSet::new();
    let mut search = TemplateSearch {
        tested: 0,
        distinct_outputs: 0,
        round23_hits: Vec::new(),
        round24_hits: Vec::new(),
        four_output_hits: Vec::new(),
        appended_last_round_hits: Vec::new(),
    };
    for index in 0..TemplateCandidate::COUNT as u16 {
        let Some(candidate) = TemplateCandidate::from_index(index) else {
            continue;
        };
        search.tested += 1;
        let out = candidate.evaluate(inputs);
        distinct.insert(column_key(out.r0));
        if out.r0 == round23.r0 {
            search.round23_hits.push(index);
        }
        if out.r0 == round24.r0 {
            search.round24_hits.push(index);
        }
        if out.r0 == round24.r0
            && out.r3 == round24.r3
            && out.r4 == round24.r4
            && out.r5 == round24.r5
        {
            search.four_output_hits.push(index);
        }
        let last_r3 = BinOp::Xor.apply(out.r0, y);
        let last_r4 = BinOp::And.apply(z, last_r3);
        let last_r5 = BinOp::Or.apply(last_r4, out.r0);
        let last_r0 = last_r5.neg();
        if last_r0 == round24.r0
            && last_r3 == round24.r3
            && last_r4 == round24.r4
            && last_r5 == round24.r5
        {
            search.appended_last_round_hits.push(index);
        }
    }
    search.distinct_outputs = distinct.len();
    search
}

/// The 13-instruction replacement: the round-23 block `(AND, MUL3, XOR, AND)`
/// followed by the original last round.
pub fn k3_candidate_13() -> Vec<Op> {
    TemplateCandidate::from_index(110)
        .expect("candidate 110 exists")
        .program_with_final_round()
}

/// The 9-instruction output-only variant: block `(AND, XOR, XOR, AND)` writes
/// the round-24 `r0` directly (`r3, r4, r5` are not preserved).
pub fn k3_candidate_9() -> Vec<Op> {
    TemplateCandidate::from_index(60)
        .expect("candidate 60 exists")
        .program()
}

/// Failure of the independent column-level simulator.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum ColumnFault {
    /// Program counter ran past the instruction list.
    PcOutOfBounds,
    /// A register operand is outside `0..9`.
    RegisterOutOfRange,
    /// A memory operand is outside `0..243`.
    AddressOutOfRange,
    /// The simulator only covers lane-wise straight-line instructions.
    UnsupportedOp,
}

/// Result of a complete straight-line column run.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ColumnRun {
    /// Final vector registers.
    pub regs: [Column; REGS],
    /// Final data memory.
    pub mem: [Column; MEM_WORDS],
    /// Fetched instructions, including `HALT`.
    pub steps: u64,
}

fn check_reg(index: u8) -> Result<usize, ColumnFault> {
    let index = usize::from(index);
    if index < REGS {
        Ok(index)
    } else {
        Err(ColumnFault::RegisterOutOfRange)
    }
}

fn check_addr(index: u8) -> Result<usize, ColumnFault> {
    let index = usize::from(index);
    if index < MEM_WORDS {
        Ok(index)
    } else {
        Err(ColumnFault::AddressOutOfRange)
    }
}

fn splat_column(value: Trit) -> Column {
    Column::from_fn(|_, _, _| value)
}

/// Evaluate a lane-wise straight-line program over all 27 input rows.
///
/// Only `LOAD`, `STORE`, `SPLAT`, `NEG` and the five binary operations are
/// accepted; `DOT3`, `SUM3`, `BR3` and `JMP` fail with
/// [`ColumnFault::UnsupportedOp`] instead of guessing cross-lane behaviour.
pub fn run_columns(ops: &[Op], memory: &[Column]) -> Result<ColumnRun, ColumnFault> {
    let mut regs = [Column::ZERO; REGS];
    let mut mem = [Column::ZERO; MEM_WORDS];
    for (slot, &value) in mem.iter_mut().zip(memory) {
        *slot = value;
    }
    let mut pc = 0usize;
    let mut steps = 0u64;
    loop {
        let Some(&op) = ops.get(pc) else {
            return Err(ColumnFault::PcOutOfBounds);
        };
        steps += 1;
        match op {
            Op::Load { dst, addr } => {
                regs[check_reg(dst)?] = mem[check_addr(addr)?];
                pc += 1;
            }
            Op::Store { src, addr } => {
                mem[check_addr(addr)?] = regs[check_reg(src)?];
                pc += 1;
            }
            Op::Splat { dst, value } => {
                regs[check_reg(dst)?] = splat_column(value);
                pc += 1;
            }
            Op::Neg { dst, src } => {
                regs[check_reg(dst)?] = regs[check_reg(src)?].neg();
                pc += 1;
            }
            Op::And { dst, a, b }
            | Op::Or { dst, a, b }
            | Op::Xor { dst, a, b }
            | Op::Add3 { dst, a, b }
            | Op::Mul3 { dst, a, b } => {
                let op = match op {
                    Op::And { .. } => BinOp::And,
                    Op::Or { .. } => BinOp::Or,
                    Op::Xor { .. } => BinOp::Xor,
                    Op::Add3 { .. } => BinOp::Add3,
                    _ => BinOp::Mul3,
                };
                let (dst, a, b) = (check_reg(dst)?, check_reg(a)?, check_reg(b)?);
                regs[dst] = op.apply(regs[a], regs[b]);
                pc += 1;
            }
            Op::Dot3 { .. } | Op::Sum3 { .. } | Op::Br3 { .. } | Op::Jmp { .. } => {
                return Err(ColumnFault::UnsupportedOp);
            }
            Op::Halt => return Ok(ColumnRun { regs, mem, steps }),
        }
    }
}

/// Which observed outputs of the 24-round chain a candidate reproduces on all
/// 27 input rows.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct K3Equivalence {
    /// `r0` matches on all 27 rows.
    pub r0: bool,
    /// `r3` matches on all 27 rows.
    pub r3: bool,
    /// `r4` matches on all 27 rows.
    pub r4: bool,
    /// `r5` matches on all 27 rows.
    pub r5: bool,
    /// `mem[3]` matches on all 27 rows.
    pub memory: bool,
    /// Every register outside `{0,3,4,5}` and every memory word outside
    /// address 3 still match the original run.
    pub preserved: bool,
}

impl K3Equivalence {
    /// All four registers, `mem[3]` and the untouched state match.
    pub fn full(self) -> bool {
        self.r0 && self.r3 && self.r4 && self.r5 && self.memory && self.preserved
    }

    /// Only the visible result (`mem[3]`, and with it `r0`) matches.
    pub fn output_only(self) -> bool {
        self.r0 && self.memory
    }
}

/// Compare a candidate program against the 24-round `k3_chain` on all 27
/// input rows, starting from fresh zero registers with `x, y, z` in memory
/// addresses 0, 1, 2.
pub fn verify_k3(candidate: &[Op]) -> Result<K3Equivalence, ColumnFault> {
    let [x, y, z] = k3_inputs();
    let memory = [x, y, z];
    let original = run_columns(&k3_chain_program(K3_ROUNDS), &memory)?;
    let trial = run_columns(candidate, &memory)?;
    let preserved = (0..REGS)
        .filter(|index| !matches!(index, 0 | 3 | 4 | 5))
        .all(|index| original.regs[index] == trial.regs[index])
        && (0..MEM_WORDS)
            .filter(|addr| *addr != 3)
            .all(|addr| original.mem[addr] == trial.mem[addr]);
    Ok(K3Equivalence {
        r0: original.regs[0] == trial.regs[0],
        r3: original.regs[3] == trial.regs[3],
        r4: original.regs[4] == trial.regs[4],
        r5: original.regs[5] == trial.regs[5],
        memory: original.mem[3] == trial.mem[3],
        preserved,
    })
}

/// Whether two lane-wise columns are interchangeable under a `SUM3` observer:
/// their per-row `F₃` difference is one constant on every row.
pub fn sum3_equivalent(a: Column, b: Column) -> bool {
    let (a_rows, b_rows) = (a.rows(), b.rows());
    let delta = |row: usize| (a_rows[row].f3() + 3 - b_rows[row].f3()) % 3;
    let first = delta(0);
    (1..ROWS).all(|row| delta(row) == first)
}

#[cfg(test)]
mod tests;
