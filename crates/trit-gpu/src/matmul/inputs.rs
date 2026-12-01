//! 确定性随机矩阵、双导轨打包、CPU 期望值与 f32 转置视图。

use crate::{pack_columns, pack_rows};

pub struct Inputs {
    pub m: usize,
    pub n: usize,
    pub k: usize,
    pub words: usize,
    pub a_pos: Vec<u32>,
    pub a_neg: Vec<u32>,
    pub b_pos: Vec<u32>,
    pub b_neg: Vec<u32>,
    pub expected: Vec<i64>,
    pub fa: Vec<f32>,
    pub fb: Vec<f32>,
}

impl Inputs {
    pub fn generate(m: usize, k: usize, n: usize) -> Self {
        let mut state = 0x9E37_79B9_7F4A_7C15u64;
        let mut next = || {
            state ^= state << 13;
            state ^= state >> 7;
            state ^= state << 17;
            (state % 3) as i32 - 1
        };
        let a: Vec<i32> = (0..m * k).map(|_| next()).collect();
        let b: Vec<i32> = (0..k * n).map(|_| next()).collect();
        Self::from_dense(m, k, n, &a, &b)
    }
    /// Same packers and CPU oracle as `generate`, also for non-random test data.
    pub fn from_dense(m: usize, k: usize, n: usize, a: &[i32], b: &[i32]) -> Self {
        assert!(k > 0);
        assert_eq!(a.len(), m.checked_mul(k).expect("A dimensions"));
        assert_eq!(b.len(), k.checked_mul(n).expect("B dimensions"));
        let (a_pos, a_neg) = pack_rows(a, k);
        let (b_pos, b_neg) = pack_columns(b, k, n);
        let expected = crate::matmul_words(m, n, &a_pos, &a_neg, &b_pos, &b_neg);
        let words = k.div_ceil(crate::TRITS_PER_WORD);
        let mut fa: Vec<f32> = a.iter().map(|v| *v as f32).collect();
        let mut fb: Vec<f32> = Vec::with_capacity(n * k);
        for col in 0..n {
            for row in 0..k {
                fb.push(b[row * n + col] as f32);
            }
        }
        // vec4 视图要求绑定尺寸是 16 字节的倍数，小矩阵（如 1×1×1）必须补齐。
        fa.resize(fa.len().next_multiple_of(4), 0.0);
        fb.resize(fb.len().next_multiple_of(4), 0.0);
        Self {
            m,
            n,
            k,
            words,
            a_pos,
            a_neg,
            b_pos,
            b_neg,
            expected,
            fa,
            fb,
        }
    }
}
