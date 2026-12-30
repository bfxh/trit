#![feature(core_intrinsics)]

// Arithmetic semantics differential check in official Miri for the exact MIR operations found in
// Round 26 real inlined MIR: `AddWithOverflow` + overflow flag check (Sum closure) vs release wrapping `Add`
// (release `while` loop). NOTE: `count_unknowns` itself cannot reach 2^64 sum overflow on physical RAM
// (needs >= 2^58 words), so this tests the exact arithmetic primitives under Miri rather than a 2^58-word slice.
fn main() {
    let acc: usize = usize::MAX - 9; // 2^64 - 10
    let inc: usize = 64;             // popcount of 0xFFFF_FFFF_FFFF_FFFF, u32 extended to usize
    let (sum, ovf) = core::intrinsics::add_with_overflow(acc, inc);
    assert!(ovf, "AddWithOverflow overflow flag must be true on 2^64 - 10 + 64");
    assert_eq!(sum, 54usize, "wrapped bit-level sum of AddWithOverflow is 54");

    // Release profile in Miri: overflow checks are OFF (per Miri profile warning), so plain `+` wraps.
    let wrapped_plain_add: usize = acc + inc;
    assert_eq!(wrapped_plain_add, 54usize, "release plain Add must wrap to 54");

    // Non-overflow control: flag false and exact sum.
    let (s2, o2) = core::intrinsics::add_with_overflow(10usize, 64usize);
    assert!(!o2 && s2 == 74usize);

    println!("MIRI_OVERFLOW_ARITH_PASS acc={} inc={} add_with_overflow=({}, {}) release_plus_wrap={} (non_overflow: ({}, {}))",
        acc, inc, sum, ovf, wrapped_plain_add, s2, o2);
}
