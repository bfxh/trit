//! 确定性随机矩阵、双导轨打包、CPU 期望值与 f32 转置视图。

mod dense;

pub struct Inputs {
    pub m: usize,
    pub n: usize,
    pub k: usize,
    /// 每行占多少个 32 位字。
    pub words: usize,
    pub a_pos: Vec<u32>,
    pub a_neg: Vec<u32>,
    pub b_pos: Vec<u32>,
    pub b_neg: Vec<u32>,
    /// CPU 位并行镜像（三值整数结果）。
    pub expected: Vec<i64>,
    /// A 的 f32 展开（vec4 视图要求长度是 4 的倍数，尾部补零）。
    pub fa: Vec<f32>,
    /// B 的转置 f32 展开（同上，补齐）。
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
        let shape = crate::matmul::MatmulShape::checked(m, k, n);
        let a: Vec<i32> = (0..shape.a_elems).map(|_| next()).collect();
        let b: Vec<i32> = (0..shape.b_elems).map(|_| next()).collect();
        Self::from_dense(m, k, n, &a, &b)
    }
}
