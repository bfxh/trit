use super::*;
use crate::gf3::digit;

/// 改动前的逐 trit 取模参考实现，作为语义对照。
fn reference(trits: &[Trit]) -> [u8; 6] {
    let mut out = [0u8; 6];
    for (i, &t) in trits.iter().enumerate() {
        let d = digit(t) as usize;
        if d == 0 {
            continue;
        }
        for (j, slot) in out.iter_mut().enumerate() {
            *slot = ((*slot as usize + SEQ[(i + j) % SEQ_LEN] as usize * d) % 3) as u8;
        }
    }
    out
}

fn random_trits(len: usize, seed: u64) -> Vec<Trit> {
    let mut x = seed;
    (0..len)
        .map(|_| {
            x ^= x << 13;
            x ^= x >> 7;
            x ^= x << 17;
            match x % 3 {
                0 => Trit::ZERO,
                1 => Trit::POS,
                _ => Trit::NEG,
            }
        })
        .collect()
}

#[test]
fn checksum_matches_scalar_reference_exhaustively_for_short_words() {
    for len in 0..=8 {
        for raw in 0..3usize.pow(len as u32) {
            let mut v = raw;
            let mut trits = Vec::with_capacity(len);
            for _ in 0..len {
                trits.push(match v % 3 {
                    0 => Trit::ZERO,
                    1 => Trit::POS,
                    _ => Trit::NEG,
                });
                v /= 3;
            }
            assert_eq!(checksum(&trits), reference(&trits), "len {len} raw {raw}");
        }
    }
}

#[test]
fn checksum_matches_scalar_reference_across_period_boundaries() {
    for len in [
        0usize, 1, 5, 6, 7, 63, 100, 727, 728, 729, 1455, 1456, 1457, 5000,
    ] {
        for seed in [0xA5A5_1234_5678_9ABCu64, 0x0F0F_DEAD_BEEF_0001] {
            let trits = random_trits(len, seed ^ len as u64);
            assert_eq!(
                checksum(&trits),
                reference(&trits),
                "len {len} seed {seed:#x}"
            );
        }
    }
}

#[test]
fn checksum_on_six_trits_is_a_bijection() {
    let mut seen = std::collections::HashSet::new();
    for raw in 0..3usize.pow(6) {
        let mut v = raw;
        let mut trits = Vec::with_capacity(6);
        for _ in 0..6 {
            trits.push(match v % 3 {
                0 => Trit::ZERO,
                1 => Trit::POS,
                _ => Trit::NEG,
            });
            v /= 3;
        }
        let out = checksum(&trits);
        assert!(seen.insert(out), "6 位窗校验输出碰撞: {out:?}");
    }
    assert_eq!(seen.len(), 3usize.pow(6));
}
