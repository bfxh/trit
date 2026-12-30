//! Exact MOD3 on legal trits. Run: cargo run --release -p trit-mdd --example mod3_parity
//! Symbol labels follow TritMod3.val3, not Ternary::index. No K3 operations.
#![forbid(unsafe_code)]
pub(crate) mod mod3_search;
use std::hint::black_box;
use std::time::Instant;
use trit_core::{Ternary, TriVec};
pub(crate) const SYMBOL: [Ternary; 3] = [Ternary::False, Ternary::True, Ternary::Unknown];
const ODD: u64 = 0xaaaa_aaaa_aaaa_aaaa;
fn residue(x: &[Ternary]) -> usize {
    x.iter().fold(0, |s, t| {
        (s + match t {
            Ternary::False => 0,
            Ternary::True => 1,
            Ternary::Unknown => 2,
        }) % 3
    })
}
// Physical implementation of the single F3 probe: two binary reductions.
fn planes(x: &TriVec) -> usize {
    let count = |xs: &[u64]| xs.iter().map(|v| v.count_ones() as usize).sum::<usize>();
    (count(x.ones()) % 3 + 2 * (x.unknowns().map_or(0, count) % 3)) % 3
}
// Reset the transducer per 64-bit word. Trailing zeros contribute nothing.
pub(crate) fn carry_word(a: u64, b: u64) -> (u64, bool) {
    debug_assert_eq!(a & b, 0);
    let g = !a & (b ^ ODD);
    let (sum, carry) = (a | g).overflowing_add(g);
    (sum ^ ODD, carry)
}
fn packed(x: &TriVec) -> usize {
    let b = x.unknowns();
    let mut acc = 0usize;
    for (j, &a) in x.ones().iter().enumerate() {
        let (q, carry) = carry_word(a, b.map_or(0, |bs| bs[j]));
        // q.popcount() + carry - 64  (mod 3).
        acc = (acc + q.count_ones() as usize + usize::from(carry) + 2) % 3;
    }
    acc
}
// The protocol sees only one answer per invocation; it cannot inspect a trit.
// Each query is a constant XOR at most three rail bits at adjacent sites.
#[derive(Clone, Copy, Debug, Eq, PartialEq)]
enum Hidden {
    Start,
    IsZero,
    NotTwo,
}
fn protocol(n: usize, mut ask: impl FnMut(usize, Hidden) -> bool) -> usize {
    if n == 0 {
        return 0;
    }
    let mut state = Hidden::Start;
    let mut changes = 0;
    for i in 0..n {
        if ask(i, state) {
            state = Hidden::NotTwo;
        } else {
            changes += 1;
            state = Hidden::IsZero;
        }
    }
    (2 * (changes % 3) + usize::from(ask(n, state))) % 3
}
fn oracle(x: &TriVec, i: usize, h: Hidden) -> bool {
    let a = |j: usize| (x.ones()[j / 64] >> (j % 64)) & 1 != 0;
    let b = |j: usize| {
        x.unknowns()
            .is_some_and(|b| (b[j / 64] >> (j % 64)) & 1 != 0)
    };
    let t = match h {
        Hidden::Start => false,
        Hidden::IsZero => !(a(i - 1) ^ b(i - 1)),
        Hidden::NotTwo => !b(i - 1),
    };
    t ^ (i < x.len() && a(i))
}
fn adaptive(x: &TriVec) -> usize {
    protocol(x.len(), |i, h| oracle(x, i, h))
}
fn two_round(x: &TriVec) -> (usize, usize) {
    let a = |j: usize| x.ones()[j / 64] & (1 << (j % 64)) != 0;
    let b = |j: usize| {
        x.unknowns()
            .is_some_and(|bits| bits[j / 64] & (1 << (j % 64)) != 0)
    };
    let first: Vec<_> = (0..x.len() / 2).map(|i| a(2 * i) ^ a(2 * i + 1)).collect();
    let mut cost = first.len();
    let mut total = 0;
    for (i, bit) in first.into_iter().enumerate() {
        let pair = if bit {
            cost += 1;
            if b(2 * i) ^ b(2 * i + 1) { 0 } else { 1 }
        } else {
            cost += 2;
            match (b(2 * i), a(2 * i) ^ b(2 * i + 1)) {
                (false, false) => 0,
                (true, true) => 1,
                _ => 2,
            }
        };
        total = (total + pair) % 3;
    }
    if !x.len().is_multiple_of(2) {
        let last = x.len() - 1;
        cost += 2;
        total = (total + usize::from(a(last)) + 2 * usize::from(b(last))) % 3;
    }
    (total, cost)
}
fn digits(mut word: usize, n: usize) -> Vec<Ternary> {
    (0..n)
        .map(|_| {
            let x = SYMBOL[word % 3];
            word /= 3;
            x
        })
        .collect()
}
pub(crate) fn check(word: &[Ternary]) {
    let x = TriVec::from_ternary(word);
    let y = residue(word);
    let mut probes = 0;
    let z = protocol(word.len(), |i, h| {
        assert_eq!(i, probes);
        probes += 1;
        oracle(&x, i, h)
    });
    assert_eq!(probes, if word.is_empty() { 0 } else { word.len() + 1 });
    assert_eq!((z, packed(&x), planes(&x)), (y, y, y));
    let (twice, queries) = two_round(&x);
    assert_eq!(twice, y);
    assert!(queries <= 3 * word.len().div_euclid(2) + 2 * (word.len() % 2));
}
pub(crate) fn random_word(n: usize, seed: &mut u64) -> Vec<Ternary> {
    (0..n)
        .map(|_| {
            *seed ^= *seed << 13;
            *seed ^= *seed >> 7;
            *seed ^= *seed << 17;
            SYMBOL[(*seed % 3) as usize]
        })
        .collect()
}
fn sweep() -> usize {
    let mut cases = 0;
    for n in 0..=11 {
        for j in 0..3usize.pow(n as u32) {
            check(&digits(j, n));
            cases += 1;
        }
    }
    cases
}
fn bench(n: usize) {
    let word = random_word(n, &mut 0x59e1_349a_ee35_2601);
    check(&word);
    let x = TriVec::from_ternary(&word);
    let kernels: [fn(&TriVec) -> usize; 3] = [planes, packed, adaptive];
    let mut rounds = [[0.0; 3]; 9];
    for (r, times) in rounds.iter_mut().enumerate() {
        for j in 0..3 {
            let k = (j + r) % 3;
            let f = kernels[k];
            let size = if k == 2 { 1 << 20 } else { 1 << 26 };
            let reps = (size / n).max(2);
            black_box(f(black_box(&x)));
            let start = Instant::now();
            for _ in 0..reps {
                black_box(f(black_box(&x)));
            }
            times[k] = start.elapsed().as_secs_f64() * 1e9 / (reps * n) as f64;
        }
    }
    let median = |i: usize| {
        let mut t = rounds.map(|times| times[i]);
        t.sort_by(f64::total_cmp);
        t[4]
    };
    let (a, b, c) = (median(0), median(1), median(2));
    println!(
        "n={n} residue={} ns/trit planes={a:.5} packed={b:.5} adaptive={c:.5} planes/packed={:.3}",
        residue(&word),
        a / b
    );
}
pub(crate) fn main() {
    mod3_search::main();
    println!("verified={} legal words (n=0..11)", sweep());
    for n in [64, 4096, 65537, 1_048_576] {
        bench(n);
    }
}
#[cfg(test)]
mod tests {
    use super::*;
    #[test]
    fn legal_domain() {
        assert_eq!(sweep(), 265_720);
    }
    #[test]
    fn invalid_extension_counterexample() {
        // n=1, c=1. Full ANF coefficient = XOR of all truth-table values.
        let zero = [false, true, false, false];
        let rail = [false, true, false, true];
        assert_eq!(&rail[..3], &zero[..3]);
        let top = |f: [bool; 4]| f.into_iter().fold(false, |x, y| x ^ y);
        assert!(top(zero));
        assert!(!top(rail));
    }
    #[test]
    fn padded_blocks_and_extremes() {
        let mut seed = 0x74cd_ef09_31a5_9bad;
        for n in [
            1, 2, 31, 32, 63, 64, 65, 127, 128, 129, 1023, 1024, 1025, 65537,
        ] {
            for t in SYMBOL {
                check(&vec![t; n]);
            }
            for j in [0, n / 2, n - 1] {
                for t in &SYMBOL[1..] {
                    let mut v = vec![SYMBOL[0]; n];
                    v[j] = *t;
                    check(&v);
                }
            }
            for period in 2..=3 {
                check(&(0..n).map(|i| SYMBOL[i % period]).collect::<Vec<_>>());
            }
            for _ in 0..16 {
                check(&random_word(n, &mut seed));
            }
        }
        check(&random_word(1_000_003, &mut seed));
    }
    #[test]
    fn two_round_query_cost_and_empty_input() {
        assert_eq!(two_round(&TriVec::from_ternary(&[])), (0, 0));
        for n in [2, 4, 64, 128] {
            let x = TriVec::from_ternary(&vec![Ternary::False; n]);
            assert_eq!(two_round(&x), (0, 3 * n / 2));
        }
    }
    #[test]
    fn every_response_matches_the_full_adder() {
        let mut seed = 0x3637_5269_cfc8_9b17;
        for _ in 0..10_000 {
            let x = TriVec::from_ternary(&random_word(64, &mut seed));
            let (q, carry) = carry_word(x.ones()[0], x.unknowns().map_or(0, |b| b[0]));
            let z = protocol(64, |i, h| {
                let a = oracle(&x, i, h);
                assert_eq!(a, if i == 64 { carry } else { (q >> i) & 1 == 1 });
                a
            });
            assert_eq!(z, planes(&x));
        }
    }
}
