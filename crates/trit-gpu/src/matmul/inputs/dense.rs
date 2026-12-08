//! Dense-to-packed constructor kept separate from the random generator.

use super::Inputs;

impl Inputs {
    /// Same packers and CPU oracle as `generate`, also for non-random test data.
    pub fn from_dense(m: usize, k: usize, n: usize, a: &[i32], b: &[i32]) -> Self {
        assert!(k > 0);
        assert_eq!(a.len(), m.checked_mul(k).expect("A dimensions"));
        assert_eq!(b.len(), k.checked_mul(n).expect("B dimensions"));
        let (a_pos, a_neg) = crate::pack_rows(a, k);
        let (b_pos, b_neg) = crate::pack_columns(b, k, n);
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
