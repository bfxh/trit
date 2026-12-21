//! 帧校验 `checksum` 的加速实现：预计算 6 路 m-序列权重，分周期累加。
//!
//! `Trit` 的平衡值 `{-1,0,1}` 与标准位 `{0,1,2}` 模 3 同余，因此内层直接
//! 用有符号 trit 累加，末尾再 `rem_euclid(3)`。每 728 trit（m-序列周期）
//! 归约一次，既去掉逐 trit 取模，又保证任意长度都不会溢出累加器。

use crate::trit::Trit;

/// m-序列周期（GF(3) 上 6 次本原多项式的阶 3⁶−1）。
pub(super) const SEQ_LEN: usize = 728;

/// GF(3) m-序列：`f(x) = x^6 + x^5 + 2`，`s_t = -(s_{t-1} + 2·s_{t-6})`，
/// 初始状态 `(1,0,0,0,0,0)`。任一相位的 6×6 Hankel 子阵非奇异（Krylov）。
const fn build_seq() -> [u8; SEQ_LEN] {
    let mut s = [0u8; SEQ_LEN];
    s[0] = 1;
    let mut t = 6;
    while t < SEQ_LEN {
        let v = (s[t - 1] + 2 * s[t - 6]) % 3;
        s[t] = (3 - v) % 3;
        t += 1;
    }
    s
}

pub(super) const SEQ: [u8; SEQ_LEN] = build_seq();

/// 每个相位 `i` 的 6 路权重 `[s(i+j)]_{j<6}`（`i+j` 回绕到周期内）。
const fn build_weights() -> [[u8; 6]; SEQ_LEN] {
    let mut w = [[0u8; 6]; SEQ_LEN];
    let mut i = 0;
    while i < SEQ_LEN {
        let mut j = 0;
        while j < 6 {
            let idx = if i + j >= SEQ_LEN {
                i + j - SEQ_LEN
            } else {
                i + j
            };
            w[i][j] = SEQ[idx];
            j += 1;
        }
        i += 1;
    }
    w
}

static CHECK_WEIGHTS: [[u8; 6]; SEQ_LEN] = build_weights();

/// 帧校验：6 个 m-序列移位加权和（标准位域 mod 3）。
pub(super) fn checksum(trits: &[Trit]) -> [u8; super::CHECK_TRITS] {
    let mut out = [0u8; super::CHECK_TRITS];
    for chunk in trits.chunks(SEQ_LEN) {
        let mut acc = [0i32; super::CHECK_TRITS];
        for (i, &t) in chunk.iter().enumerate() {
            let v = i32::from(t.get());
            let w = &CHECK_WEIGHTS[i];
            acc[0] += i32::from(w[0]) * v;
            acc[1] += i32::from(w[1]) * v;
            acc[2] += i32::from(w[2]) * v;
            acc[3] += i32::from(w[3]) * v;
            acc[4] += i32::from(w[4]) * v;
            acc[5] += i32::from(w[5]) * v;
        }
        for (slot, add) in out.iter_mut().zip(acc) {
            *slot = (i32::from(*slot) + add).rem_euclid(3) as u8;
        }
    }
    out
}

#[cfg(test)]
mod tests;
