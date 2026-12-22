//! DARE 散列选择：splitmix64 对 `(seed, layer, row, col)` 稳态散列。

pub(crate) fn keep(seed: u64, layer: usize, row: usize, col: usize, rate: f32) -> bool {
    let mixed = seed
        ^ (layer as u64).wrapping_mul(0x9E37_79B9_7F4A_7C15)
        ^ (row as u64).wrapping_mul(0xD1B5_4A32_D192_ED03)
        ^ (col as u64).wrapping_mul(0x94D0_49BB_1331_11EB);
    let hash = splitmix64(mixed);
    let unit = (hash >> 11) as f64 / 9_007_199_254_740_992.0;
    unit >= f64::from(rate)
}

fn splitmix64(mut z: u64) -> u64 {
    z = z.wrapping_add(0x9E37_79B9_7F4A_7C15);
    z = (z ^ (z >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
    z = (z ^ (z >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
    z ^ (z >> 31)
}
