#![crate_type = "lib"]

#[inline(never)]
#[unsafe(no_mangle)]
pub fn count_ones_probe(x: u64) -> u32 {
    std::hint::black_box(x).count_ones()
}

#[inline(never)]
#[unsafe(no_mangle)]
pub fn opt_map_or_probe(o: Option<u64>, d: u64) -> u64 {
    std::hint::black_box(o).map_or(d, |x| x.wrapping_mul(3))
}

#[inline(never)]
#[unsafe(no_mangle)]
pub fn opt_is_none_or_probe(o: Option<u64>) -> bool {
    std::hint::black_box(o).is_none_or(|x| x == 7)
}

#[inline(never)]
#[unsafe(no_mangle)]
pub fn res_unwrap_or_else_probe(r: Result<u64, u64>) -> u64 {
    std::hint::black_box(r).unwrap_or_else(|e| e.wrapping_add(1))
}

#[inline(never)]
#[unsafe(no_mangle)]
pub fn slice_all_probe(s: &[u64]) -> bool {
    std::hint::black_box(s).iter().all(|&w| w != 0)
}
