//! Exact MOD3 on legal trits. Run: cargo run --release -p trit-mdd --example mod3_parity
//! Symbol labels follow TritMod3.val3, not Ternary::index. No K3 operations.
#![forbid(unsafe_code)]

use std::collections::HashMap;
use std::hint::black_box;
use std::time::Instant;
use trit_core::{Ternary, TriVec};

const SYMBOL: [Ternary; 3] = [Ternary::False, Ternary::True, Ternary::Unknown];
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
fn carry_word(a: u64, b: u64) -> (u64, bool) {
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
        acc += q.count_ones() as usize + usize::from(carry) + 2;
    }
    acc % 3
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

fn digits(mut word: usize, n: usize) -> Vec<Ternary> {
    (0..n)
        .map(|_| {
            let x = SYMBOL[word % 3];
            word /= 3;
            x
        })
        .collect()
}

fn check(word: &[Ternary]) {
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
}

// Two independent exact optimizers. Each mask is a parity on a packed
// dual-rail word. The constant complement only exchanges the two children.
struct Instance {
    colors: [u32; 3],
    cuts: Vec<u32>,
    separation: Vec<u64>,
    bad: u64,
}

impl Instance {
    fn new(n: usize) -> Self {
        assert!((1..=3).contains(&n));
        let mut colors = [0u32; 3];
        let mut inputs = Vec::new();
        for j in 0..3usize.pow(n as u32) {
            let mut v = j;
            let mut x = 0u32;
            let mut s = 0;
            for i in 0..n {
                let d = v % 3;
                x |= (d as u32) << (2 * i);
                s += d;
                v /= 3;
            }
            inputs.push((x, s % 3));
            colors[s % 3] |= 1 << j;
        }
        let mut bad = 0;
        for &(x, a) in &inputs {
            for &(y, b) in &inputs {
                if a != b {
                    bad |= 1u64 << (x ^ y);
                }
            }
        }
        let masks = 1u32..(1 << (2 * n));
        let cuts = masks
            .clone()
            .map(|m| {
                inputs
                    .iter()
                    .enumerate()
                    .fold(0, |w, (j, &(x, _))| w | (((x & m).count_ones() & 1) << j))
            })
            .collect();
        let separation = masks
            .clone()
            .map(|m| {
                masks
                    .clone()
                    .fold(0, |set, d| set | (u64::from((m & d).count_ones() & 1) << d))
            })
            .collect();
        Self {
            colors,
            cuts,
            separation,
            bad,
        }
    }

    // Maximum correct labels at fixed depth, including approximate trees.
    fn best(&self, s: u32, d: u32, memo: &mut HashMap<(u32, u32), u32>) -> u32 {
        let mut best = self
            .colors
            .iter()
            .map(|&c| (s & c).count_ones())
            .max()
            .unwrap();
        if d == 0 || best == s.count_ones() {
            return best;
        }
        if let Some(&v) = memo.get(&(s, d)) {
            return v;
        }
        for &q in &self.cuts {
            let l = s & q;
            if l == 0 || l == s {
                continue;
            }
            best = best.max(self.best(l, d - 1, memo) + self.best(s ^ l, d - 1, memo));
            if best == s.count_ones() {
                break;
            }
        }
        memo.insert((s, d), best);
        best
    }

    // Minimum cover of all conflicting pairs, keyed by their XOR difference.
    fn fixed(&self, s: u64, memo: &mut HashMap<u64, u32>) -> u32 {
        if s == 0 {
            return 0;
        }
        if let Some(&v) = memo.get(&s) {
            return v;
        }
        let v = self
            .separation
            .iter()
            .filter(|&&q| s & q != 0)
            .map(|&q| 1 + self.fixed(s & !q, memo))
            .min()
            .unwrap();
        memo.insert(s, v);
        v
    }
}

fn search(n: usize) -> (Vec<u32>, u32) {
    let t = Instance::new(n);
    let all = t.colors.iter().fold(0, |s, &c| s | c);
    let mut memo = HashMap::new();
    let mut hits = Vec::new();
    for d in 0..=2 * n as u32 {
        let h = t.best(all, d, &mut memo);
        assert!(3 * h <= all.count_ones() + ((1 << d) - 1) * (2 << n));
        hits.push(h);
        if h == all.count_ones() {
            break;
        }
    }
    assert_eq!(hits.last(), Some(&all.count_ones()));
    (hits, t.fixed(t.bad, &mut HashMap::new()))
}

fn random_word(n: usize, seed: &mut u64) -> Vec<Ternary> {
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

fn main() {
    for n in 1..=3 {
        let (hits, fixed) = search(n);
        assert_eq!((hits.len() - 1, fixed as usize), (n + 1, 2 * n));
        println!(
            "n={n} optimal_hits_by_depth={hits:?} adaptive={} fixed={fixed}",
            hits.len() - 1
        );
    }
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
    fn independently_optimal() {
        for n in 1..=3 {
            let (hits, fixed) = search(n);
            assert_eq!((hits.len() - 1, fixed as usize), (n + 1, 2 * n));
            assert_eq!(hits[0], 3u32.pow(n as u32 - 1));
            assert!(hits.windows(2).all(|p| p[0] <= p[1]));
        }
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
