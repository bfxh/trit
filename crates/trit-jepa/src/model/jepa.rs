use super::config::TrainConfig;
use super::nn::{LinearHead, Mlp, SplitMix};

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
            residual_predictor: cfg.rollout.residual_predictor,
            joint_readout: None,
            h16_readout: None,
            jump16: None,
            jump32: None,
            latent_norm: cfg.rollout.latent_norm,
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
pub(crate) fn l2_normalize(v: &[f32]) -> (Vec<f32>, f32) {
    let n = v.iter().map(|x| x * x).sum::<f32>().sqrt().max(1e-8);
    (v.iter().map(|&x| x / n).collect(), n)
}

/// `y = x / ||x||` 的反向：`dx = (g - y (g·y)) / n`。
pub(crate) fn l2_norm_backward(g: &[f32], n: f32, y: &[f32]) -> Vec<f32> {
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
