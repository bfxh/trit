#![forbid(unsafe_code)]
extern crate compiled;
use compiled::{ENTRY, Output};

fn verify(a: u64, b: u64) {
    let out = ENTRY(a, b);
    let stripe = 0xaaaa_aaaa_aaaa_aaaau128;
    let g = u128::from(!a) & (u128::from(b) ^ stripe);
    let sum = (u128::from(a) | g) + g;
    assert_eq!(out.word, sum as u64 ^ stripe as u64);
    assert_eq!(out.carry, sum >= 1u128 << 64);
}

fn next(seed: &mut u64) -> u64 {
    *seed ^= *seed << 13;
    *seed ^= *seed >> 7;
    *seed ^= *seed << 17;
    *seed
}

fn main() {
    assert_eq!(std::mem::size_of::<Output>(), 16);
    assert_eq!(std::mem::align_of::<Output>(), 8);
    assert_eq!(std::mem::offset_of!(Output, word), 0);
    assert_eq!(std::mem::offset_of!(Output, carry), 8);
    for (a, b) in [
        (0, 0),
        (u64::MAX, 0),
        (0, u64::MAX),
        (u64::MAX, u64::MAX),
        (0xaaaa_aaaa_aaaa_aaaa, 0x5555_5555_5555_5555),
        (0x5555_5555_5555_5555, 0xaaaa_aaaa_aaaa_aaaa),
        (1 << 63, 0),
        (0, 1 << 63),
    ] {
        verify(a, b);
    }
    let mut seed = 0xac58_b813_e279_61d5;
    for _ in 0..10_000 {
        let a = next(&mut seed);
        let b = next(&mut seed);
        verify(a, b);
    }
    println!("native_cases=10008 output_size=16 output_align=8 word_offset=0 carry_offset=8");
}
