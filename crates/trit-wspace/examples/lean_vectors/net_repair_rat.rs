//! `net_repair_vectors.rs` 的 f32→有理数辅助（夹具值很小，不会溢出 u128）。

fn gcd(mut a: u128, mut b: u128) -> u128 {
    while b != 0 {
        let t = a % b;
        a = b;
        b = t;
    }
    a.max(1)
}

/// 把夹具里的 f32 精确转成既约有理数。
pub fn f32_rat(x: f32) -> (i64, i64) {
    if x == 0.0 {
        return (0, 1);
    }
    let bits = x.to_bits();
    let sign: i128 = if (bits >> 31) != 0 { -1 } else { 1 };
    let exp = ((bits >> 23) & 0xff) as i32;
    let frac = (bits & 0x7f_ffff) as u128;
    let (mut num, exp2): (u128, i32) = if exp == 0 {
        (frac, -149)
    } else {
        ((1u128 << 23) | frac, exp - 127 - 23)
    };
    let mut den: u128 = 1;
    if exp2 >= 0 {
        num = num
            .checked_shl(exp2 as u32)
            .expect("fixture shift overflow");
    } else {
        den = 1u128
            .checked_shl((-exp2) as u32)
            .expect("fixture shift overflow");
    }
    let g = gcd(num, den);
    num /= g;
    den /= g;
    ((sign * num as i128) as i64, den as i64)
}
