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
    weight: Vec<f32>,
    scale: Vec<f32>,
    quantized: Vec<i8>,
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

    fn refresh_quantized(&mut self) {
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
    layers: Vec<TernaryLinear>,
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
    weight: Vec<Adam>,
    scale: Vec<Adam>,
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
    weight: Vec<f32>,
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

/// 训练超参数。
#[derive(Clone, Debug)]
pub struct TrainConfig {
    /// 隐藏层宽度。
    pub hidden: usize,
    /// 潜空间维数。
    pub latent: usize,
    /// 训练轮数。
    pub epochs: usize,
    /// batch 大小。
    pub batch_size: usize,
    /// Adam 学习率（权重与 scale 共用）。
    pub lr: f32,
    /// EMA 目标编码器衰减。
    pub ema_decay: f32,
    /// 方差防坍塌项权重。
    pub var_weight: f32,
    /// 方差下界 margin。
    pub var_margin: f32,
    /// 协方差（VICReg 去相关）项权重；0 关闭。
    pub cov_weight: f32,
    /// scheduled sampling 最大教师强制概率（按 epoch 线性升温）；0 关闭。
    pub scheduled_sampling: f32,
    /// rollout 课程学习：按 epoch 从短 horizon 逐步升到配置的 horizon。
    pub curriculum: bool,
    /// 残差预测器 `g(z) = z + mlp(z)`；0 关闭时保持旧行为。
    pub residual_predictor: bool,
    /// 长 horizon 指数衰减：>0 时 h<=4 保持 K=4 等权，h>4 每步乘以
    /// `decay^(h-4)`；0 时沿用旧的 `weight/(K-1)` 平均权重。
    pub horizon_decay: f32,
    /// 长 horizon 多项式衰减指数 p：>0 时 h<=4 保持 K=4 等权，h>4 按
    /// `(4/h)^p` 平滑衰减；优先级高于 `horizon_decay`，0 关闭。
    pub horizon_power: f32,
    /// 多 horizon 线性读出辅助损失权重（对 h=1..K 的 rollout latent
    /// 各训练一个线性读出到对应状态）；0 关闭。
    pub readout_weight: f32,
    /// 共享固定线性读出辅助损失权重：一个 `LinearHead` 在所有 h=1..K 上
    /// 监督解码到对应状态，训练完保存在 `Jepa::joint_readout` 可直接评测；
    /// 0 关闭。
    pub fixed_readout_weight: f32,
    /// 固定共享读出中 h>=16 项的额外权重倍数（默认 1.0）；用于把固定读出
    /// 的能力从 h8 向 h16 推。
    pub fixed_readout_h16_scale: f32,
    /// 是否只在最后 25% epoch 才启用 `fixed_readout_h16_scale`（避免早期长程
    /// 梯度拖垮短 horizon）。
    pub fixed_readout_tail_only: bool,
    /// 独立 h16 线性读出辅助损失权重：与共享固定 head 隔离，只用 h16 的
    /// rollout latent 监督解码到 h16 状态；0 关闭。
    pub h16_readout_weight: f32,
    /// 独立 h16 跳跃预测器（z0 -> 16 步后的 target latent，stop-gradient，
    /// 不干扰短 horizon predictor）的损失权重；0 关闭。
    pub jump16_weight: f32,
    /// 跳跃预测器额外对齐固定一步读出（target 空间 ridge：target_latent(y)->y）
    /// 的状态 MSE 权重；0 关闭。
    pub jump16_readout_weight: f32,
    /// 跳跃预测器额外对齐**主 rollout 一步读出**
    /// （`predict(encode(x_t)) -> y_next` 的 ridge）的状态 MSE 权重；0 关闭。
    pub jump16_main_readout_weight: f32,
    /// 跳跃预测器是否使用残差输出 `z0 + mlp(z0)`（贴近主 latent 空间）。
    pub jump16_residual: bool,
    /// 独立 h32 跳跃预测器（z0 -> 32 步后的 target latent）的损失权重；0 关闭。
    pub jump32_weight: f32,
    /// h32 跳跃器对齐 target 空间固定一步读出的权重。
    pub jump32_readout_weight: f32,
    /// h32 跳跃器对齐主 rollout 一步读出的权重。
    pub jump32_main_readout_weight: f32,
    /// h32 跳跃器是否使用残差输出 `z0 + mlp(z0)`。
    pub jump32_residual: bool,
    /// 是否对 encoder/predictor/target 的 latent 做 L2 单位归一化，
    /// 防止多步 rollout 的尺度漂移；0 关闭保持旧行为。
    pub latent_norm: bool,
    /// 初始化/打乱种子。
    pub seed: u64,
}

impl TrainConfig {
    /// 面向小轨迹数据集的默认值。
    #[must_use]
    pub fn default_for(_input_dim: usize) -> Self {
        Self {
            hidden: 24,
            latent: 8,
            epochs: 80,
            batch_size: 64,
            lr: 0.01,
            ema_decay: 0.99,
            var_weight: 1.0,
            var_margin: 0.5,
            cov_weight: 0.0,
            scheduled_sampling: 0.0,
            curriculum: false,
            residual_predictor: false,
            horizon_decay: 0.0,
            horizon_power: 0.0,
            readout_weight: 0.0,
            fixed_readout_weight: 0.0,
            fixed_readout_h16_scale: 1.0,
            fixed_readout_tail_only: false,
            h16_readout_weight: 0.0,
            jump16_weight: 0.0,
            jump16_readout_weight: 0.0,
            jump16_main_readout_weight: 0.0,
            jump16_residual: false,
            jump32_weight: 0.0,
            jump32_readout_weight: 0.0,
            jump32_main_readout_weight: 0.0,
            jump32_residual: false,
            latent_norm: false,
            seed: 0x5EED_1234_ABCD_0001,
        }
    }
}

/// JEPA 模型：在线编码器 + EMA 目标编码器 + 潜空间预测器。
#[derive(Clone)]
pub struct Jepa {
    /// 在线编码器 `e(x_t)`。
    pub encoder: Mlp,
    /// EMA 目标编码器 `e_bar(x_{t+1})`。
    pub target: Mlp,
    /// 预测器 `g(z_t)`。
    pub predictor: Mlp,
    /// 是否为残差预测器 `z + predictor(z)`。
    pub residual_predictor: bool,
    /// 共享固定线性读出；仅当训练了 `fixed_readout_weight` 时为 `Some`。
    pub joint_readout: Option<LinearHead>,
    /// 独立 h16 线性读出；仅当训练了 `h16_readout_weight` 时为 `Some`。
    pub h16_readout: Option<LinearHead>,
    /// 独立 h16 跳跃预测器；仅当训练了 `jump16_weight` 时为 `Some`。
    pub jump16: Option<Mlp>,
    /// 独立 h32 跳跃预测器；仅当训练了 `jump32_weight` 时为 `Some`。
    pub jump32: Option<Mlp>,
    /// 是否对 latent 做 L2 单位归一化。
    pub latent_norm: bool,
    norm_encode_n: f32,
    norm_encode_y: Vec<f32>,
    norm_predict_n: f32,
    norm_predict_y: Vec<f32>,
}

impl Jepa {
    /// 初始化三部分网络；目标编码器从在线编码器复制。
    #[must_use]
    pub fn new(input_dim: usize, cfg: &TrainConfig) -> Self {
        let mut rng = SplitMix::new(cfg.seed);
        let mut next = || rng.unit_f32();
        let encoder = Mlp::new(&[input_dim, cfg.hidden, cfg.latent], &mut next);
        let predictor = Mlp::new(&[cfg.latent, cfg.hidden, cfg.latent], &mut next);
        let target = encoder.clone();
        Self {
            encoder,
            target,
            predictor,
            residual_predictor: cfg.residual_predictor,
            joint_readout: None,
            h16_readout: None,
            jump16: None,
            jump32: None,
            latent_norm: cfg.latent_norm,
            norm_encode_n: 1.0,
            norm_encode_y: Vec::new(),
            norm_predict_n: 1.0,
            norm_predict_y: Vec::new(),
        }
    }

    /// 编码输入（latent_norm 打开时做 L2 归一化并缓存归一化统计供反向）。
    pub fn encode(&mut self, x: &[f32]) -> Vec<f32> {
        let z = self.encoder.forward(x);
        if self.latent_norm {
            let (y, n) = l2_normalize(&z);
            self.norm_encode_n = n;
            self.norm_encode_y = y.clone();
            y
        } else {
            z
        }
    }

    /// 对 `encode` 的输出梯度反传到 encoder，返回对输入的梯度。
    pub fn encode_backward(&mut self, grad_out: &[f32]) -> Vec<f32> {
        let g = if self.latent_norm {
            l2_norm_backward(grad_out, self.norm_encode_n, &self.norm_encode_y)
        } else {
            grad_out.to_vec()
        };
        self.encoder.backward(&g)
    }

    /// 目标编码器输出（latent_norm 打开时同样做 L2 归一化，无梯度）。
    pub fn target_latent(&mut self, x: &[f32]) -> Vec<f32> {
        let z = self.target.forward(x);
        if self.latent_norm {
            l2_normalize(&z).0
        } else {
            z
        }
    }

    /// 一步潜空间预测 `g(z)`（缓存预测器输入供反向使用）。
    pub fn predict(&mut self, z: &[f32]) -> Vec<f32> {
        let delta = self.predictor.forward(z);
        let out: Vec<f32> = if self.residual_predictor {
            delta.iter().zip(z).map(|(&d, &x)| d + x).collect()
        } else {
            delta
        };
        if self.latent_norm {
            let (y, n) = l2_normalize(&out);
            self.norm_predict_n = n;
            self.norm_predict_y = y.clone();
            y
        } else {
            out
        }
    }

    /// 对上一步 `predict` 的输出梯度做预测器反向，返回对输入的梯度。
    pub fn predictor_backward(&mut self, grad_out: &[f32]) -> Vec<f32> {
        let g_raw = if self.latent_norm {
            l2_norm_backward(grad_out, self.norm_predict_n, &self.norm_predict_y)
        } else {
            grad_out.to_vec()
        };
        let mut g_in = self.predictor.backward(&g_raw);
        if self.residual_predictor {
            for (dst, &g) in g_in.iter_mut().zip(&g_raw) {
                *dst += g;
            }
        }
        g_in
    }

    /// 测试用：目标 latent 与预测 latent 的余弦。
    pub fn latent_cos(&mut self, x: &[f32], y: &[f32]) -> f32 {
        let z = self.encode(x);
        let z_hat = self.predict(&z);
        let z_tgt = self.target_latent(y);
        cosine(&z_hat, &z_tgt)
    }
}

/// L2 归一化，返回 `(单位向量, 归一化前的模长)`。
fn l2_normalize(v: &[f32]) -> (Vec<f32>, f32) {
    let n = v.iter().map(|x| x * x).sum::<f32>().sqrt().max(1e-8);
    (v.iter().map(|&x| x / n).collect(), n)
}

/// `y = x / ||x||` 的反向：`dx = (g - y (g·y)) / n`。
fn l2_norm_backward(g: &[f32], n: f32, y: &[f32]) -> Vec<f32> {
    let inv = 1.0 / n.max(1e-8);
    let dot: f32 = g.iter().zip(y).map(|(&g, &y)| g * y).sum();
    g.iter()
        .zip(y)
        .map(|(&g, &y)| (g - y * dot) * inv)
        .collect()
}

fn cosine(a: &[f32], b: &[f32]) -> f32 {
    let dot: f32 = a.iter().zip(b).map(|(&x, &y)| x * y).sum();
    let na: f32 = a.iter().map(|x| x * x).sum::<f32>().sqrt();
    let nb: f32 = b.iter().map(|x| x * x).sum::<f32>().sqrt();
    dot / (na * nb + 1e-8)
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

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn l2_norm_backward_matches_finite_difference() {
        let x = [0.3f32, -0.7, 0.2];
        let (y, n) = l2_normalize(&x);
        let g = [0.5f32, -0.2, 0.8];
        let dx = l2_norm_backward(&g, n, &y);
        let h = 1e-4;
        for i in 0..3 {
            let mut xp = x;
            let mut xm = x;
            xp[i] += h;
            xm[i] -= h;
            let (yp, _) = l2_normalize(&xp);
            let (ym, _) = l2_normalize(&xm);
            let lp: f32 = g.iter().zip(&yp).map(|(&g, &v)| g * v).sum();
            let lm: f32 = g.iter().zip(&ym).map(|(&g, &v)| g * v).sum();
            let numeric = (lp - lm) / (2.0 * h);
            assert!(
                (dx[i] - numeric).abs() < 1e-3,
                "i={i} dx={} num={numeric}",
                dx[i]
            );
        }
    }

    #[test]
    fn ternary_linear_matches_manual_quantized_forward() {
        let mut rng = SplitMix::new(7);
        let mut next = || rng.unit_f32();
        let mut layer = TernaryLinear::new(2, 3, &mut next);
        layer.scale = vec![1.0, 1.0];
        layer.weight = vec![2.0, -0.2, 0.1, -1.1, 0.9, 0.49];
        layer.refresh_quantized();
        let x = [1.0, 2.0, -1.0];
        let y = layer.forward(&x);
        // row0 q=[-1?] depends on rounding: 2.0->1, -0.2->0, 0.1->0 => dot=1
        assert!((y[0] - 1.0).abs() < 1e-6, "y0={}", y[0]);
        // row1: -1.1->-1, 0.9->1, 0.49->0 => -1+2=1
        assert!((y[1] - 1.0).abs() < 1e-6, "y1={}", y[1]);
    }

    #[test]
    fn ema_moves_target_toward_online() {
        let cfg = TrainConfig::default_for(3);
        let model = Jepa::new(3, &cfg);
        let mut target = model.encoder.clone();
        let mut online = model.encoder.clone();
        online.layers[0].weight[0] += 1.0;
        let before = target.layers[0].weight[0];
        target.ema_from(&online, 0.5);
        let after = target.layers[0].weight[0];
        assert!(after > before && after < online.layers[0].weight[0]);
    }

    #[test]
    fn mlp_backward_shapes_match() {
        let mut rng = SplitMix::new(9);
        let mut next = || rng.unit_f32();
        let mut mlp = Mlp::new(&[3, 5, 2], &mut next);
        let out = mlp.forward(&[0.1, -0.2, 0.3]);
        assert_eq!(out.len(), 2);
        let grad_in = mlp.backward(&[1.0, -1.0]);
        assert_eq!(grad_in.len(), 3);
    }
}
