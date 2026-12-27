//! E4.12 非线性条件残差先验：共享 tanh 隐层、按 mode 输出均值与对角 log 方差。

use super::super::net::Dense;

const PRIOR_HIDDEN: usize = 16;
const PRIOR_LV_MIN: f32 = -4.0;
const PRIOR_LV_MAX: f32 = 2.0;

pub(super) struct PriorMlp {
    d1: Dense,
    d2: Dense,
    modes: usize,
    r_dim: usize,
}

impl PriorMlp {
    pub(super) fn new(fd: usize, modes: usize, r_dim: usize, seed: u64) -> Self {
        Self {
            d1: Dense::new(PRIOR_HIDDEN, fd, seed ^ 0xE4AC_3001),
            d2: Dense::new(modes * 2 * r_dim, PRIOR_HIDDEN, seed ^ 0xE4AC_3002),
            modes,
            r_dim,
        }
    }

    fn hidden(&self, f: &[f32]) -> Vec<f32> {
        self.d1.forward(f).into_iter().map(|v| v.tanh()).collect()
    }

    /// 返回展平的 `[mode][r]` 均值与 log 方差（log 方差已限幅）。
    pub(super) fn components(&self, f: &[f32]) -> (Vec<f32>, Vec<f32>) {
        let h = self.hidden(f);
        let out = self.d2.forward(&h);
        let mut means = vec![0.0f32; self.modes * self.r_dim];
        let mut lvs = vec![0.0f32; self.modes * self.r_dim];
        for k in 0..self.modes {
            let base = k * 2 * self.r_dim;
            for d in 0..self.r_dim {
                means[k * self.r_dim + d] = out[base + d];
                lvs[k * self.r_dim + d] =
                    out[base + self.r_dim + d].clamp(PRIOR_LV_MIN, PRIOR_LV_MAX);
            }
        }
        (means, lvs)
    }

    /// 反传 KL 对均值与 log 方差的梯度；触及 log 方差限幅的输出梯度置零。
    pub(super) fn backward(&mut self, f: &[f32], dmeans: &[f32], dlvs: &[f32], lr: f32, step: u32) {
        let h = self.hidden(f);
        let out = self.d2.forward(&h);
        let mut dout = vec![0.0f32; self.modes * 2 * self.r_dim];
        for k in 0..self.modes {
            for d in 0..self.r_dim {
                let idx = k * self.r_dim + d;
                dout[k * 2 * self.r_dim + d] = dmeans[idx];
                let lv_idx = k * 2 * self.r_dim + self.r_dim + d;
                let raw = out[lv_idx];
                if raw > PRIOR_LV_MIN && raw < PRIOR_LV_MAX {
                    dout[lv_idx] = dlvs[idx];
                }
            }
        }
        let dh_lin = self.d2.backward(&h, &dout, lr, step);
        let dh: Vec<f32> = dh_lin
            .iter()
            .zip(&h)
            .map(|(g, hv)| g * (1.0 - hv * hv))
            .collect();
        self.d1.backward(f, &dh, lr, step);
    }
}
