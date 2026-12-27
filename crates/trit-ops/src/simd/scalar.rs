//! 非 x86_64 的标量回退。
//!
//! 语义与 `imp` 逐项一致（`row_dot_mask` 的按位加减、`row_dot_q4` 的 nibble 顺序
//! 都与 AVX2 版相同），只是没有向量化。x86_64 上也有测试拿它和 AVX2 版对拍，
//! 所以这里的正确性不依赖「在 ARM 上跑一遍」。

/// f16 -> f32（IEEE 754 binary16 → binary32）。
pub(super) fn f16_to_f32(h: u16) -> f32 {
    let sign = if h & 0x8000 != 0 { -1.0 } else { 1.0 };
    let exp = ((h >> 10) & 0x1f) as i32;
    let frac = (h & 0x3ff) as f32;
    let v = match exp {
        0 => frac * 2f32.powi(-24),
        31 if frac == 0.0 => f32::INFINITY,
        31 => f32::NAN,
        _ => (1.0 + frac / 1024.0) * 2f32.powi(exp - 15),
    };
    sign * v
}

/// 双导轨行 × f32 激活（标量）。
///
/// # Safety
/// `x` 长度至少 `pos.len() * 64`；调用方负责补零。
pub unsafe fn row_dot_mask(pos: &[u64], neg: &[u64], x: &[f32]) -> f32 {
    let mut acc = 0.0f32;
    for (b, (&p, &n)) in pos.iter().zip(neg).enumerate() {
        let base = b * 64;
        for k in 0..64 {
            let bit = 1u64 << k;
            if p & bit != 0 {
                acc += x[base + k];
            } else if n & bit != 0 {
                acc -= x[base + k];
            }
        }
    }
    acc
}

/// 双导轨行 × f32 激活（两行）。
///
/// # Safety
/// 同 [`row_dot_mask`]。
pub unsafe fn row_dot_mask2(
    pos_a: &[u64],
    neg_a: &[u64],
    pos_b: &[u64],
    neg_b: &[u64],
    x: &[f32],
) -> (f32, f32) {
    (row_dot_mask(pos_a, neg_a, x), row_dot_mask(pos_b, neg_b, x))
}

/// f32 行 × f32 激活（标量基线）。
///
/// # Safety
/// `w` 与 `x` 等长。
pub unsafe fn row_dot_f32(w: &[f32], x: &[f32]) -> f32 {
    // 显式从 +0.0 累加：空行返回 +0.0，与 AVX2 的 `hsum(0)` 位一致。
    // `iter::sum` 的空和是 -0.0，会让空行在 ARM 回退与 x86 上符号位不同。
    let mut acc = 0.0f32;
    for (a, b) in w.iter().zip(x) {
        acc += a * b;
    }
    acc
}

/// f16 行 × f32 激活（标量基线）。
///
/// # Safety
/// `w` 与 `x` 等长。
pub unsafe fn row_dot_f16(w: &[u16], x: &[f32]) -> f32 {
    // 同 `row_dot_f32`：空行符号位与 AVX2 路径保持一致。
    let mut acc = 0.0f32;
    for (&h, &xv) in w.iter().zip(x) {
        acc += f16_to_f32(h) * xv;
    }
    acc
}

/// Q4_0 行 × Q8 激活（标量基线，整数点积）。
///
/// 每块 18 字节：2 字节 f16 scale + 16 字节 nibble；激活每 32 个一个 scale。
///
/// # Safety
/// `w` 覆盖 `dx.len()` 个块；`qx` 至少 `dx.len() * 32`。
pub unsafe fn row_dot_q4(w: &[u8], qx: &[i8], dx: &[f32]) -> f32 {
    let mut acc = 0.0f32;
    for (b, &d_act) in dx.iter().enumerate() {
        let base = b * 18;
        let dw = f16_to_f32(u16::from_le_bytes([w[base], w[base + 1]]));
        let mut dot = 0i32;
        for i in 0..16 {
            let byte = w[base + 2 + i] as i32;
            let lo = (byte & 0x0f) - 8;
            let hi = ((byte >> 4) & 0x0f) - 8;
            dot += qx[b * 32 + i] as i32 * lo;
            dot += qx[b * 32 + 16 + i] as i32 * hi;
        }
        acc += dot as f32 * (dw * d_act);
    }
    acc
}
