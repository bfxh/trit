//! 最小三值 JEPA 组件：三值线性层（STE）、两层 MLP、EMA 目标编码器。
//!
//! 前向使用 absmean 风格的三值权重 `q∈{-1,0,1}` + 每行 `scale`；反向用
//! identity STE 更新 latent 权重与 scale；优化器复用 `trit-learn::opt::Adam`。

use trit_learn::opt::{Adam, Optimizer};
use trit_learn::{quantize_with_scale, scale_grad};

const MIN_SCALE: f32 = 1e-4;

/// 带 STE 的三值线性层（无偏置）。
#[derive(Clone, Debug)]
pub struct TernaryLinear {
    rows: usize,
    cols: usize,
    pub(crate) weight: Vec<f32>,
    pub(crate) scale: Vec<f32>,
    pub(crate) quantized: Vec<i8>,
    grad_weight: Vec<f32>,
    grad_scale: Vec<f32>,
}

impl TernaryLinear {
    /// 随机初始化：latent 权重 uniform[-0.35,0.35]，每行 scale=mean|w|。
    pub fn new(rows: usize, cols: usize, rng: &mut impl FnMut() -> f32) -> Self {
        assert!(rows > 0 && cols > 0);
        let mut weight = Vec::with_capacity(rows * cols);
        let mut scale = Vec::with_capacity(rows);
        for _ in 0..rows {
            let mut sum = 0.0f32;
            for _ in 0..cols {
                let w = (rng() * 2.0 - 1.0) * 0.35;
                sum += w.abs();
                weight.push(w);
            }
            scale.push((sum / cols as f32).max(MIN_SCALE));
        }
        let mut layer = Self {
            rows,
            cols,
            weight,
            scale,
            quantized: vec![0; rows * cols],
            grad_weight: vec![0.0; rows * cols],
            grad_scale: vec![0.0; rows],
        };
        layer.refresh_quantized();
        layer
    }

    /// 输出维数。
    #[must_use]
    pub fn rows(&self) -> usize {
        self.rows
    }

    /// 输入维数。
    #[must_use]
    pub fn cols(&self) -> usize {
        self.cols
    }

    /// 当前三值权重（行主序）。
    #[must_use]
    pub fn quantized(&self) -> &[i8] {
        &self.quantized
    }

    /// 当前每行 scale。
    #[must_use]
    pub fn scales(&self) -> &[f32] {
        &self.scale
    }

    pub(crate) fn refresh_quantized(&mut self) {
        for r in 0..self.rows {
            let lo = r * self.cols;
            let hi = lo + self.cols;
            let q = quantize_with_scale(&self.weight[lo..hi], self.scale[r]);
            self.quantized[lo..hi].copy_from_slice(&q);
        }
    }

    /// 单样本前向。
    #[must_use]
    pub fn forward(&self, x: &[f32]) -> Vec<f32> {
        assert_eq!(x.len(), self.cols);
        let mut out = vec![0.0f32; self.rows];
        for r in 0..self.rows {
            let lo = r * self.cols;
            let dot: f32 = self.quantized[lo..lo + self.cols]
                .iter()
                .zip(x)
                .map(|(&q, &v)| f32::from(q) * v)
                .sum();
            out[r] = self.scale[r] * dot;
        }
        out
    }

    /// 单样本反向：累积梯度并返回对输入的梯度。
    pub fn backward(&mut self, x: &[f32], grad_out: &[f32]) -> Vec<f32> {
        assert_eq!(x.len(), self.cols);
        assert_eq!(grad_out.len(), self.rows);
        let mut grad_in = vec![0.0f32; self.cols];
        for r in 0..self.rows {
            let dy = grad_out[r];
            if dy == 0.0 {
                continue;
            }
            let lo = r * self.cols;
            let q = &self.quantized[lo..lo + self.cols];
            self.grad_scale[r] += dy * scale_grad(q, x);
            for c in 0..self.cols {
                let dx = dy * self.scale[r] * f32::from(q[c]);
                grad_in[c] += dx;
                // identity STE：∂q/∂w 视为 1。
                self.grad_weight[lo + c] += dy * self.scale[r] * x[c];
            }
        }
        grad_in
    }

    fn zero_grad(&mut self) {
        self.grad_weight.fill(0.0);
        self.grad_scale.fill(0.0);
    }

    fn update(&mut self, w_opt: &mut Adam, s_opt: &mut Adam) {
        w_opt.step(&mut self.weight, &self.grad_weight);
        s_opt.step(&mut self.scale, &self.grad_scale);
        for s in &mut self.scale {
            *s = s.max(MIN_SCALE);
        }
        self.refresh_quantized();
    }

    fn ema_from(&mut self, online: &Self, decay: f32) {
        assert_eq!((self.rows, self.cols), (online.rows, online.cols));
        for (dst, &src) in self.weight.iter_mut().zip(&online.weight) {
            *dst = decay * *dst + (1.0 - decay) * src;
        }
        for (dst, &src) in self.scale.iter_mut().zip(&online.scale) {
            *dst = (decay * *dst + (1.0 - decay) * src).max(MIN_SCALE);
        }
        self.refresh_quantized();
    }
}

/// 全连接 MLP：每层 `tanh(linear(x))`。
#[derive(Clone, Debug)]
pub struct Mlp {
    pub(crate) layers: Vec<TernaryLinear>,
    inputs: Vec<Vec<f32>>,
    outputs: Vec<Vec<f32>>,
}

impl Mlp {
    /// 按 `dims = [in, hidden..., out]` 构建。
    pub fn new(dims: &[usize], rng: &mut impl FnMut() -> f32) -> Self {
        assert!(dims.len() >= 2);
        let layers = dims
            .windows(2)
            .map(|w| TernaryLinear::new(w[1], w[0], rng))
            .collect();
        Self {
            layers,
            inputs: Vec::new(),
            outputs: Vec::new(),
        }
    }

    /// 输出维数。
    #[must_use]
    pub fn out_dim(&self) -> usize {
        self.layers.last().map_or(0, TernaryLinear::rows)
    }

    /// 单样本前向（缓存反向所需的输入/输出）。
    pub fn forward(&mut self, x: &[f32]) -> Vec<f32> {
        self.inputs.clear();
        self.outputs.clear();
        let mut cur = x.to_vec();
        for layer in &self.layers {
            let pre = layer.forward(&cur);
            let post: Vec<f32> = pre.iter().map(|v| v.tanh()).collect();
            self.inputs.push(cur);
            self.outputs.push(post.clone());
            cur = post;
        }
        cur
    }

    /// 反向：返回对输入的梯度；逐层累积权重/scale 梯度。
    pub fn backward(&mut self, grad_out: &[f32]) -> Vec<f32> {
        let mut g = grad_out.to_vec();
        for i in (0..self.layers.len()).rev() {
            let post = &self.outputs[i];
            let mut gpre = vec![0.0f32; g.len()];
            for (j, &gj) in g.iter().enumerate() {
                let t = post[j];
                gpre[j] = gj * (1.0 - t * t);
            }
            g = self.layers[i].backward(&self.inputs[i], &gpre);
        }
        g
    }

    fn zero_grad(&mut self) {
        for layer in &mut self.layers {
            layer.zero_grad();
        }
    }

    /// 用各层 Adam 状态更新权重与 scale。
    pub fn step(&mut self, opts: &mut MlpOpt) {
        for (i, layer) in self.layers.iter_mut().enumerate() {
            layer.update(&mut opts.weight[i], &mut opts.scale[i]);
        }
        self.zero_grad();
    }

    /// EMA 同步（`self <- decay·self + (1-decay)·online`）。
    pub fn ema_from(&mut self, online: &Self, decay: f32) {
        assert_eq!(self.layers.len(), online.layers.len());
        for (dst, src) in self.layers.iter_mut().zip(&online.layers) {
            dst.ema_from(src, decay);
        }
    }
}

/// 每层两个 Adam（latent 权重与 scale 各一个）。
#[derive(Clone)]
pub struct MlpOpt {
    pub(crate) weight: Vec<Adam>,
    pub(crate) scale: Vec<Adam>,
}

impl MlpOpt {
    /// 为 `model` 的每一层建立优化器状态。
    #[must_use]
    pub fn new(model: &Mlp, lr: f32) -> Self {
        let n = model.layers.len();
        Self {
            weight: (0..n).map(|_| Adam::new(lr)).collect(),
            scale: (0..n).map(|_| Adam::new(lr)).collect(),
        }
    }
}

/// 线性读出：`state_hat = W·z + b`。用于固定一步/共享多 horizon 读出
/// （作为训练辅助损失时，权重通过普通梯度回传到 latent）。
#[derive(Clone, Debug)]
pub struct LinearHead {
    rows: usize,
    cols: usize,
    pub(crate) weight: Vec<f32>,
    bias: Vec<f32>,
    grad_weight: Vec<f32>,
    grad_bias: Vec<f32>,
    last_input: Vec<f32>,
    w_opt: Adam,
    b_opt: Adam,
}

impl LinearHead {
    /// 随机初始化线性读出。
    pub fn new(rows: usize, cols: usize, lr: f32, rng: &mut impl FnMut() -> f32) -> Self {
        let mut weight = Vec::with_capacity(rows * cols);
        for _ in 0..rows * cols {
            weight.push((rng() * 2.0 - 1.0) * 0.2);
        }
        Self {
            rows,
            cols,
            weight,
            bias: vec![0.0; rows],
            grad_weight: vec![0.0; rows * cols],
            grad_bias: vec![0.0; rows],
            last_input: Vec::new(),
            w_opt: Adam::new(lr),
            b_opt: Adam::new(lr),
        }
    }

    /// 只读前向（评测用）。
    #[must_use]
    pub fn predict(&self, x: &[f32]) -> Vec<f32> {
        assert_eq!(x.len(), self.cols);
        (0..self.rows)
            .map(|d| {
                let row = &self.weight[d * self.cols..(d + 1) * self.cols];
                let dot: f32 = row.iter().zip(x).map(|(&w, &v)| w * v).sum();
                dot + self.bias[d]
            })
            .collect()
    }

    /// 前向并缓存输入（训练用）。
    pub fn forward(&mut self, x: &[f32]) -> Vec<f32> {
        self.last_input.clear();
        self.last_input.extend_from_slice(x);
        self.predict(x)
    }

    /// 反向：返回对输入的梯度，并累积权重/偏置梯度。
    pub fn backward(&mut self, grad_out: &[f32]) -> Vec<f32> {
        let mut grad_in = vec![0.0f32; self.cols];
        for d in 0..self.rows {
            let g = grad_out[d];
            self.grad_bias[d] += g;
            for c in 0..self.cols {
                self.grad_weight[d * self.cols + c] += g * self.last_input[c];
                grad_in[c] += g * self.weight[d * self.cols + c];
            }
        }
        grad_in
    }

    /// 用累计梯度更新参数并清零梯度。
    pub fn step(&mut self) {
        self.w_opt.step(&mut self.weight, &self.grad_weight);
        self.b_opt.step(&mut self.bias, &self.grad_bias);
        self.grad_weight.fill(0.0);
        self.grad_bias.fill(0.0);
    }
}

/// 训练/评测用确定性 PRNG。
pub struct SplitMix(pub u64);

impl SplitMix {
    /// 新建。
    pub fn new(seed: u64) -> Self {
        Self(seed)
    }

    /// 下一个 u64。
    pub fn next_u64(&mut self) -> u64 {
        self.0 = self.0.wrapping_add(0x9E37_79B9_7F4A_7C15);
        let mut z = self.0;
        z = (z ^ (z >> 30)).wrapping_mul(0xBF58_476D_1CE4_E5B9);
        z = (z ^ (z >> 27)).wrapping_mul(0x94D0_49BB_1331_11EB);
        z ^ (z >> 31)
    }

    /// [0,1) f32。
    pub fn unit_f32(&mut self) -> f32 {
        ((self.next_u64() >> 40) as f32) / ((1u32 << 24) as f32)
    }

    /// 洗牌。
    pub fn shuffle<T>(&mut self, items: &mut [T]) {
        for i in (1..items.len()).rev() {
            let j = (self.next_u64() as usize) % (i + 1);
            items.swap(i, j);
        }
    }
}
