//! 纯主机的 AdamW 单步更新，专门给「几百到一千多个参数」的小数组用：
//! 每个投影的 scale（`s`）和 LayerNorm 的 gain/bias。
//!
//! 存在的理由：`adam.rs` 里的 `Adam` 名字像主机实现，实际是 GPU 内核——每次
//! `step` 要上传 w 和 g、派发一次、再回读新 w。一步里 6 次 scale + 4 次 LN 参数
//! 一共 10 次这样的往返，实测约 2 ms（`finish_s_all` 1.53 + `update_ln` 0.47）。
//! 这些数组总共不到一万个数，在主机上直接算就是微秒级。
//!
//! 算式与 `adam.wgsl` 严格一致：偏置修正折成有效 lr / eps（`lr_eff`、`eps_eff`），
//! 衰减项用原始 lr，逐元素顺序也与内核相同，因此结果是逐位相同的。

pub struct HostAdam {
    m: Vec<f32>,
    v: Vec<f32>,
    n: usize,
    pub lr: f32,
    pub b1: f32,
    pub b2: f32,
    pub eps: f32,
    pub wd: f32,
    t: u32,
}

impl HostAdam {
    pub fn new(n: usize, lr: f32, b1: f32, b2: f32, eps: f32, wd: f32) -> Self {
        Self {
            m: vec![0.0; n],
            v: vec![0.0; n],
            n,
            lr,
            b1,
            b2,
            eps,
            wd,
            t: 0,
        }
    }

    /// `w` 更新后的新值；`m`/`v` 就地推进。
    pub fn step(&mut self, w: &[f32], g: &[f32]) -> Vec<f32> {
        assert_eq!(w.len(), self.n, "w 长度");
        assert_eq!(g.len(), self.n, "g 长度");
        self.t += 1;
        let t = self.t as f64;
        let b1d = self.b1 as f64;
        let b2d = self.b2 as f64;
        let bc2 = (1.0 - b2d.powf(t)).sqrt();
        let lr_eff = (self.lr as f64 * bc2 / (1.0 - b1d.powf(t))) as f32;
        let eps_eff = (self.eps as f64 * bc2) as f32;
        let decay = 1.0f32 - self.lr * self.wd;
        let one = 1.0f32;
        let mut out = vec![0.0f32; self.n];
        for i in 0..self.n {
            let gr = g[i];
            let m1 = self.b1 * self.m[i] + (one - self.b1) * gr;
            let v1 = self.b2 * self.v[i] + (one - self.b2) * gr * gr;
            out[i] = w[i] * decay - lr_eff * m1 / (v1.sqrt() + eps_eff);
            self.m[i] = m1;
            self.v[i] = v1;
        }
        out
    }

    pub fn step_count(&self) -> u32 {
        self.t
    }

    pub fn reset(&mut self) {
        self.m.fill(0.0);
        self.v.fill(0.0);
        self.t = 0;
    }

    pub fn read_m(&self) -> &[f32] {
        &self.m
    }

    pub fn read_v(&self) -> &[f32] {
        &self.v
    }
    #[cfg(all(feature = "gpu", not(target_arch = "wasm32")))]
    pub(crate) fn restore(&mut self, t: u32, m: &[f32], v: &[f32]) {
        self.m.copy_from_slice(m);
        self.v.copy_from_slice(v);
        self.t = t;
    }
}
