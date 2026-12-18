//! softplus 的分段幂基多项式实现（控制 `softplus.rs` 行数）。

const S0: f32 = f32::from_bits(0x3F00_0000);
const O0: f32 = f32::from_bits(0xBF80_0000);
const P0: [f32; 8] = [
    f32::from_bits(0x3E01_F858),
    f32::from_bits(0xBE74_1C58),
    f32::from_bits(0x3E57_2C79),
    f32::from_bits(0xBDDA_DAA6),
    f32::from_bits(0x3CCE_098F),
    f32::from_bits(0x3BD5_D862),
    f32::from_bits(0xBBD7_62FE),
    f32::from_bits(0x3AA1_A4A4),
];

const S1: f32 = f32::from_bits(0x3EAA_AAAB);
const O1: f32 = f32::from_bits(0xC015_5555);
const P1: [f32; 7] = [
    f32::from_bits(0x3A6E_BA79),
    f32::from_bits(0xBB35_7A36),
    f32::from_bits(0x3B87_250F),
    f32::from_bits(0xBB77_1695),
    f32::from_bits(0x3B3E_1DEE),
    f32::from_bits(0xBB23_8D83),
    f32::from_bits(0x3A97_E326),
];

const S2: f32 = f32::from_bits(0x3E4C_CCCD);
const O2: f32 = f32::from_bits(0xC040_0000);
const P2: [f32; 5] = [
    f32::from_bits(0x351F_F648),
    f32::from_bits(0x3624_E446),
    f32::from_bits(0xB5FA_D333),
    f32::from_bits(0xB7BA_B2B4),
    f32::from_bits(0x37BF_8B41),
];

fn horner(coeffs: &[f32], u: f32) -> f32 {
    let mut acc = coeffs[coeffs.len() - 1];
    let mut i = coeffs.len() - 1;
    while i > 0 {
        i -= 1;
        let prod = acc * u;
        acc = prod + coeffs[i];
    }
    acc
}

pub(super) fn softplus(value: f32) -> f32 {
    if value > 20.0 {
        return value;
    }
    if value.is_nan() {
        return f32::from_bits(0x7FC0_0000);
    }
    if value < -20.0 {
        return 0.0;
    }
    let t = value.abs();
    let g = if t <= 4.0 {
        horner(&P0, t * S0 + O0)
    } else if t <= 10.0 {
        horner(&P1, t * S1 + O1)
    } else {
        horner(&P2, t * S2 + O2)
    };
    if value < 0.0 {
        g
    } else {
        let prod = g + value;
        prod
    }
}

/// 测试 / Lean 向量生成用：`repair` 的确定性 softplus 近似。
#[doc(hidden)]
pub fn softplus_reference(value: f32) -> f32 {
    softplus(value)
}
