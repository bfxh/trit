//! Nine-node three-input Boolean network for the `k3_chain` exit planes.
//!
//! Each node is a three-input truth table (`u8`, bit `4·A + 2·B + C`) wired
//! to earlier nodes or the six primary planes. Planes are evaluated in
//! `32 + 32 + 17` bit blocks covering the 81 lanes of a `TritWord`.

use crate::native::word::{LANES, Trit, TritWord};

use super::K3_ROUNDS;

/// Nodes in the Boolean network.
pub const NODES: usize = 9;
/// Block widths covering one 81-lane word: `32 + 32 + 17`.
pub const BLOCKS: [usize; 3] = [32, 32, 17];
/// Truth-table bytes of the nine nodes, read off the notes' table.
pub const BOOL_NETWORK_TABLES: [u8; NODES] = [0xE0, 0x80, 0xF8, 0xE0, 0xE0, 0xF8, 0xCA, 0xC0, 0xFC];

const PRIMARY: usize = 6;

/// Node order: `p0, a, n3, b, c, p3, n0, p4, n4`. Wire indices `0..6` are
/// `xp, xn, yp, yn, zp, zn`; `6 + i` is node `i`.
const WIRING: [[usize; 3]; NODES] = [
    [0, 3, 5],
    [1, 2, 5],
    [7, 0, 3],
    [4, 0, 1],
    [2, 6, 9],
    [10, 1, 3],
    [5, 1, 11],
    [4, 11, 11],
    [5, 8, 8],
];

/// Output planes per register in `r0, r3, r4, r5` order, as node indices:
/// `r0=(p0,n0)`, `r3=(p3,n3)`, `r4=(p4,n4)`, `r5=(n0,p0)`.
const OUTPUT_POS: [usize; 4] = [0, 5, 7, 6];
const OUTPUT_NEG: [usize; 4] = [6, 2, 8, 0];

/// Verified counts and truth tables of the Boolean network.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct BoolNetReport {
    /// Nodes evaluated (`9`).
    pub nodes: usize,
    /// Block widths used (`[32, 32, 17]`).
    pub blocks: [usize; 3],
    /// Truth-table bytes in node order.
    pub tables: [u8; NODES],
    /// Legal local inputs checked (`27`).
    pub legal_local: usize,
    /// Fixed-seed random 81-lane vectors checked (`1024`).
    pub random_vectors: usize,
    /// One-lane placed vectors checked (`2187`).
    pub placed_vectors: usize,
    /// Vectors whose four outputs differed from the 24-round chain.
    pub mismatches: usize,
}

impl BoolNetReport {
    /// Vectors replayed in `32 + 32 + 17` blocks: random plus placed
    /// (`1024 + 2187 = 3211`).
    pub fn checked(&self) -> usize {
        self.random_vectors + self.placed_vectors
    }

    /// True when every checked vector matched and the table is intact.
    pub fn passed(&self) -> bool {
        self.mismatches == 0
            && self.nodes == NODES
            && self.blocks == BLOCKS
            && self.tables == BOOL_NETWORK_TABLES
    }
}

fn truth3(table: u8, a: u32, b: u32, c: u32) -> u32 {
    let mut out = 0u32;
    for bit in 0..32u32 {
        let index = (((a >> bit) & 1) << 2) | (((b >> bit) & 1) << 1) | ((c >> bit) & 1);
        out |= u32::from((table >> index) & 1) << bit;
    }
    out
}

fn eval_block(primary: [u32; PRIMARY]) -> [u32; NODES] {
    let mut values = [0u32; PRIMARY + NODES];
    values[..PRIMARY].copy_from_slice(&primary);
    for (node, &table) in BOOL_NETWORK_TABLES.iter().enumerate() {
        let [a, b, c] = WIRING[node];
        values[PRIMARY + node] = truth3(table, values[a], values[b], values[c]);
    }
    let mut out = [0u32; NODES];
    out.copy_from_slice(&values[PRIMARY..]);
    out
}

fn eval_network(x: TritWord, y: TritWord, z: TritWord) -> [(u128, u128); 4] {
    let (xp, xn) = x.bits();
    let (yp, yn) = y.bits();
    let (zp, zn) = z.bits();
    let mut pos = [0u128; 4];
    let mut neg = [0u128; 4];
    let mut shift = 0u32;
    for width in BLOCKS {
        let mask = if width == 32 {
            u32::MAX
        } else {
            (1u32 << width) - 1
        };
        let grab = |bits: u128| ((bits >> shift) as u32) & mask;
        let nodes = eval_block([grab(xp), grab(xn), grab(yp), grab(yn), grab(zp), grab(zn)]);
        for reg in 0..4 {
            pos[reg] |= u128::from(nodes[OUTPUT_POS[reg]] & mask) << shift;
            neg[reg] |= u128::from(nodes[OUTPUT_NEG[reg]] & mask) << shift;
        }
        shift += width as u32;
    }
    std::array::from_fn(|reg| (pos[reg], neg[reg]))
}

fn chain_words(x: TritWord, y: TritWord, z: TritWord) -> [TritWord; 4] {
    let mut r0 = x;
    let mut r3 = TritWord::ZERO;
    let mut r4 = TritWord::ZERO;
    let mut r5 = TritWord::ZERO;
    for _ in 0..K3_ROUNDS {
        r3 = r0.xor(y);
        r4 = z.and(r3);
        r5 = r4.or(r0);
        r0 = r5.neg();
    }
    [r0, r3, r4, r5]
}

struct SplitMix64(u64);

impl SplitMix64 {
    fn next(&mut self) -> u64 {
        self.0 = self.0.wrapping_add(0x9E37_79B9_7F4A_7C15);
        let mut z = self.0;
        z = (z ^ (z >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
        z ^ (z >> 31)
    }

    fn trit(&mut self) -> Trit {
        match self.next() % 3 {
            0 => Trit::Neg,
            1 => Trit::Zero,
            _ => Trit::Pos,
        }
    }
}

fn random_word(rng: &mut SplitMix64) -> TritWord {
    let mut lanes = [Trit::Zero; LANES];
    for lane in &mut lanes {
        *lane = rng.trit();
    }
    TritWord::from_slice(&lanes)
}

fn placed_word(value: Trit, lane: usize) -> TritWord {
    let mut lanes = [Trit::Zero; LANES];
    lanes[lane] = value;
    TritWord::from_slice(&lanes)
}

fn differs(original: [TritWord; 4], got: [(u128, u128); 4]) -> bool {
    original
        .iter()
        .zip(got.iter())
        .any(|(word, planes)| word.bits() != *planes)
}

/// Replay the nine-node Boolean network against the 24-round chain over the
/// 27 legal local inputs, 1,024 fixed-seed random 81-lane vectors and 2,187
/// vectors with one lane placed and the rest `Z`.
pub fn verify_bool_network() -> BoolNetReport {
    let mut mismatches = 0usize;
    let mut legal_local = 0usize;
    for x in Trit::ALL {
        for y in Trit::ALL {
            for z in Trit::ALL {
                let words = [TritWord::splat(x), TritWord::splat(y), TritWord::splat(z)];
                if differs(
                    chain_words(words[0], words[1], words[2]),
                    eval_network(words[0], words[1], words[2]),
                ) {
                    mismatches += 1;
                }
                legal_local += 1;
            }
        }
    }
    let mut rng = SplitMix64(0x9E37_79B9_7F4A_7C15);
    for _ in 0..1_024 {
        let (x, y, z) = (
            random_word(&mut rng),
            random_word(&mut rng),
            random_word(&mut rng),
        );
        if differs(chain_words(x, y, z), eval_network(x, y, z)) {
            mismatches += 1;
        }
    }
    let mut placed_vectors = 0usize;
    for x in Trit::ALL {
        for y in Trit::ALL {
            for z in Trit::ALL {
                for lane in 0..LANES {
                    let (xw, yw, zw) = (
                        placed_word(x, lane),
                        placed_word(y, lane),
                        placed_word(z, lane),
                    );
                    if differs(chain_words(xw, yw, zw), eval_network(xw, yw, zw)) {
                        mismatches += 1;
                    }
                    placed_vectors += 1;
                }
            }
        }
    }
    BoolNetReport {
        nodes: NODES,
        blocks: BLOCKS,
        tables: BOOL_NETWORK_TABLES,
        legal_local,
        random_vectors: 1_024,
        placed_vectors,
        mismatches,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn formula_tables() -> [u8; NODES] {
        let a = 0xF0u8;
        let b = 0xCCu8;
        let c = 0xAAu8;
        [
            a & (b | c),
            a & b & c,
            a | (b & c),
            a & (b | c),
            a & (b | c),
            a | (b & c),
            (a & b) | (!a & c),
            a & b,
            a | b,
        ]
    }

    #[test]
    fn truth_table_bytes_match_the_documented_formulas() {
        assert_eq!(BOOL_NETWORK_TABLES, formula_tables());
        assert_eq!(
            BOOL_NETWORK_TABLES,
            [0xE0, 0x80, 0xF8, 0xE0, 0xE0, 0xF8, 0xCA, 0xC0, 0xFC]
        );
        assert_eq!(BLOCKS.iter().sum::<usize>(), LANES);
    }

    #[test]
    fn boolean_network_matches_the_chain_on_all_3211_vectors() {
        let report = verify_bool_network();
        assert_eq!(report.nodes, 9);
        assert_eq!(report.blocks, [32, 32, 17]);
        assert_eq!(report.tables, BOOL_NETWORK_TABLES);
        assert_eq!(report.legal_local, 27);
        assert_eq!(report.random_vectors, 1024);
        assert_eq!(report.placed_vectors, 2187);
        assert_eq!(report.checked(), 3211);
        assert_eq!(report.mismatches, 0);
        assert!(report.passed());
    }
}
