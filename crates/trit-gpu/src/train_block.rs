//! 第一位「完整 block 的 QAT 训练器」：三值前向 + 全体 Adam 反向 + 真实 loss。
//!
//! 每个投影维护一份 f32 主权重 `lat` 和一行一标量的 `s`。每步：
//! 1. `t = clip(round(lat/s), -1, 1)` 量化，`W_eff = t·s`，组 `Params` 跑前向；
//! 2. 反向拿到 `dw = ∂L/∂W_eff`（f32 GEMM）与 `ds = Σ_i dw·t`；
//! 3. 直通估计器把梯度送进主权重：`∂L/∂lat = dw·s`，`∂L/∂t = dw·s` 视作恒等；
//! 4. Adam 更新 `lat`、`s`、四个 LN 向量。
//!
//! 这是 QAT 的标准做法：前向真的走三值，梯度对量化器直通。`s` 不是超参而是可训练量，
//! 这样每个输出行自己找量化步长——早期版本把 `s` 和 `W` 绑死，loss 冲到 2.6e8，就是
//! 这个原因。

use crate::adam_dev::AdamDev;
use crate::block::DevLat;
use crate::block::{Block, Cfg, DwJob, Fwd, Grad, Params, ProjW};
use crate::host_adam::HostAdam;
use crate::matmul_wf32::Wf32Gpu;
#[cfg(not(target_arch = "wasm32"))]
mod window;
#[cfg(not(target_arch = "wasm32"))]
pub use window::{
    TrainingWindow,
    stats::{PendingCheckpoint, StatsSnapshot, StatsWindow},
};

pub struct TrainCfg {
    pub lr_w: f32,
    pub lr_s: f32,
    pub lr_ln: f32,
    pub wd: f32,
    /// 线性 warmup 步数。
    pub warmup: u32,
    /// 余弦衰减到 0 的总步数；0 表示不衰减。
    pub total_steps: u32,
}
impl Default for TrainCfg {
    fn default() -> Self {
        Self {
            lr_w: 0.02,
            lr_s: 0.01,
            lr_ln: 0.01,
            wd: 0.0,
            warmup: 0,
            total_steps: 0,
        }
    }
}
/// 第 `t` 步（从 1 起）的学习率倍率：短 warmup 线性升到 1，之后余弦降到 0。
///
/// 加这个是因为恒定学习率有个明确的坏症状：收敛到最优解附近开始振荡，
/// LN 目标 600 步 3.6e-6、900 步反而 2.3e-5。衰减把「最后一段」压住，
/// 才能把判据收紧。
pub fn lr_scale(t: u32, warmup: u32, total: u32) -> f32 {
    if total == 0 {
        return 1.0;
    }
    if t <= warmup {
        return t as f32 / warmup.max(1) as f32;
    }
    if t >= total {
        return 0.0;
    }
    let p = (t - warmup) as f32 / (total - warmup) as f32;
    0.5 * (1.0 + (std::f32::consts::PI * p).cos())
}
struct ProjState {
    queue: wgpu::Queue,
    s: Vec<f32>,
    s_buf: wgpu::Buffer,
    aw: AdamDev,
    as_: HostAdam,
    out: usize,
    in_: usize,
}

impl ProjState {
    fn new(gpu: &Wf32Gpu, lat: Vec<f32>, out: usize, in_: usize, tc: &TrainCfg) -> Option<Self> {
        // 初始步长取该行 |lat| 均值，量化后正负号基本保住
        let s: Vec<f32> = (0..out)
            .map(|j| {
                let row = &lat[j * in_..(j + 1) * in_];
                let m = row.iter().map(|v| v.abs()).sum::<f32>() / in_ as f32;
                m.max(1e-3)
            })
            .collect();
        let aw = AdamDev::new(gpu, lat.len(), tc.lr_w, 0.9, 0.999, 1e-8, tc.wd);
        aw.load(&lat);
        let s_buf = gpu.device().create_buffer(&wgpu::BufferDescriptor {
            label: Some("trainer-s"),
            size: (out * 4) as u64,
            usage: wgpu::BufferUsages::STORAGE
                | wgpu::BufferUsages::COPY_DST
                | wgpu::BufferUsages::COPY_SRC,
            mapped_at_creation: false,
        });
        gpu.queue()
            .write_buffer(&s_buf, 0, bytemuck::cast_slice(&s));
        Some(Self {
            queue: gpu.queue().clone(),
            as_: HostAdam::new(out, tc.lr_s, 0.9, 0.999, 1e-8, 0.0),
            s,
            s_buf,
            aw,
            out,
            in_,
        })
    }

    fn to_proj(&self) -> ProjW {
        // `lat` 在显存里，交给量化内核直接读。
        ProjW::with_lat_dev(
            DevLat {
                lat: self.aw.w_buffer().clone(),
                s: self.s_buf.clone(),
            },
            self.s.clone(),
            self.out,
            self.in_,
        )
    }

    /// 把「按行乘 scale → Adam 原地更新」写进调用者的 encoder（不 submit）。
    ///
    /// 六个投影共用一次提交：原来每个投影一次 submit+poll，光固定开销就是 0.6 ms。
    fn encode_apply(&mut self, enc: &mut wgpu::CommandEncoder, dw: &[f32]) {
        let mut dlat = vec![0.0f32; self.aw.len()];
        for j in 0..self.out {
            let sj = self.s[j];
            for i in 0..self.in_ {
                dlat[j * self.in_ + i] = dw[j * self.in_ + i] * sj;
            }
        }
        self.aw.encode_step(enc, &dlat);
    }

    /// 显存版：`src` 是 dW 内核的输出，`g ← src·s` 与 Adam 都编进同一个 encoder。
    fn encode_apply_dev(&mut self, enc: &mut wgpu::CommandEncoder, src: &wgpu::Buffer) {
        let k = self.in_;
        self.aw.encode_step_scaled(enc, src, &self.s_buf, k);
    }

    /// `s` 仍在主机上走 Adam（它同时要喂 `Block` 的算术，留在主机反而省一次回读）。
    fn finish_s(&mut self, ds: &[f32]) {
        self.s = self.as_.step(&self.s, ds);
        self.queue
            .write_buffer(&self.s_buf, 0, bytemuck::cast_slice(&self.s));
    }
}
pub struct Trainer<'g> {
    upd_prof: Vec<(&'static str, f64)>,
    pub cfg: Cfg,
    proj: [ProjState; 6],
    gain1: Vec<f32>,
    bias1: Vec<f32>,
    gain2: Vec<f32>,
    bias2: Vec<f32>,
    a_g1: HostAdam,
    a_b1: HostAdam,
    a_g2: HostAdam,
    a_b2: HostAdam,
    block: Block<'g>,
    device: wgpu::Device,
    queue: wgpu::Queue,
    steps: u32,
    cfg_train: (f32, f32, f32, u32, u32),
    /// 最近一次 dW→Adam 提交。提交后主机可以准备下一批输入，再按需等待。
    update_submission: Option<wgpu::SubmissionIndex>,
}

fn rnd(seed: &mut u64, n: usize, scale: f32) -> Vec<f32> {
    (0..n)
        .map(|_| {
            let mut x = *seed;
            x ^= x << 13;
            x ^= x >> 7;
            x ^= x << 17;
            *seed = x;
            ((x >> 11) as f64 / (1u64 << 53) as f64 * 2.0 - 1.0) as f32 * scale
        })
        .collect()
}

impl<'g> Trainer<'g> {
    pub fn new(gpu: &'g Wf32Gpu, cfg: Cfg, tc: &TrainCfg, seed: u64) -> Option<Self> {
        let mut s = seed;
        let d = cfg.d_model;
        let f = cfg.d_ff;
        let proj = [
            ProjState::new(gpu, rnd(&mut s, d * d, 1.0), d, d, tc)?,
            ProjState::new(gpu, rnd(&mut s, d * d, 1.0), d, d, tc)?,
            ProjState::new(gpu, rnd(&mut s, d * d, 1.0), d, d, tc)?,
            ProjState::new(gpu, rnd(&mut s, d * d, 1.0), d, d, tc)?,
            ProjState::new(gpu, rnd(&mut s, f * d, 1.0), f, d, tc)?,
            ProjState::new(gpu, rnd(&mut s, d * f, 1.0), d, f, tc)?,
        ];
        let gain1 = vec![1.0f32; d];
        let bias1 = vec![0.0f32; d];
        let gain2 = vec![1.0f32; d];
        let bias2 = vec![0.0f32; d];

        let a_g1 = HostAdam::new(d, tc.lr_ln, 0.9, 0.999, 1e-8, 0.0);
        let a_b1 = HostAdam::new(d, tc.lr_ln, 0.9, 0.999, 1e-8, 0.0);
        let a_g2 = HostAdam::new(d, tc.lr_ln, 0.9, 0.999, 1e-8, 0.0);
        let a_b2 = HostAdam::new(d, tc.lr_ln, 0.9, 0.999, 1e-8, 0.0);

        let p0 = Params {
            wq: proj[0].to_proj(),
            wk: proj[1].to_proj(),
            wv: proj[2].to_proj(),
            wo: proj[3].to_proj(),
            w1: proj[4].to_proj(),
            w3: proj[5].to_proj(),
            gain1: gain1.clone(),
            bias1: bias1.clone(),
            gain2: gain2.clone(),
            bias2: bias2.clone(),
        };
        let block = Block::new(gpu, cfg, &p0)?;

        Some(Self {
            upd_prof: Vec::new(),
            cfg,
            proj,
            gain1,
            bias1,
            gain2,
            bias2,
            a_g1,
            a_b1,
            a_g2,
            a_b2,
            block,
            device: gpu.device().clone(),
            queue: gpu.queue().clone(),
            steps: 0,
            cfg_train: (tc.lr_w, tc.lr_s, tc.lr_ln, tc.warmup, tc.total_steps),
            update_submission: None,
        })
    }

    pub fn params(&self) -> Params {
        Params {
            wq: self.proj[0].to_proj(),
            wk: self.proj[1].to_proj(),
            wv: self.proj[2].to_proj(),
            wo: self.proj[3].to_proj(),
            w1: self.proj[4].to_proj(),
            w3: self.proj[5].to_proj(),
            gain1: self.gain1.clone(),
            bias1: self.bias1.clone(),
            gain2: self.gain2.clone(),
            bias2: self.bias2.clone(),
        }
    }

    /// 参数个数：三值位 + 步长 + LN。
    pub fn param_count(&self) -> (usize, usize, usize) {
        let mut tern = 0;
        let mut sc = 0;
        for p in &self.proj {
            tern += p.aw.len();
            sc += p.s.len();
        }
        let ln = self.gain1.len() + self.bias1.len() + self.gain2.len() + self.bias2.len();
        (tern, sc, ln)
    }

    pub fn steps(&self) -> u32 {
        self.steps
    }

    pub fn forward(&self, x: &[f32]) -> Fwd {
        let p = self.params();
        self.block.forward(x, &p)
    }

    fn finish_s_all(&mut self, g: &Grad) {
        self.proj[0].finish_s(&g.dsq);
        self.proj[1].finish_s(&g.dsk);
        self.proj[2].finish_s(&g.dsv);
        self.proj[3].finish_s(&g.dso);
        self.proj[4].finish_s(&g.ds1);
        self.proj[5].finish_s(&g.ds3);
    }

    /// 反向给出的 dW 有两种形态：回读过的（`jobs` 为空）和留在显存的。
    /// 后者按 `GEMM → 乘 s → Adam` 编进一个 encoder，一次提交走完六个投影。
    fn apply_collected(&mut self, g: &Grad, jobs: Vec<DwJob>) {
        use std::time::Instant;
        self.block.begin_step(); // 更新前先标记位平面过期
        if jobs.is_empty() {
            self.apply_all(g);
            return;
        }
        // 试过「整步拼成一块 4 MB 暂存区、一次 write_buffer + 12 条设备内拷贝」：
        // 拼包 0.8 + 上传 0.19 + 拷贝编码 0.04 + submit 0.15 = 1.2 ms，
        // 但整段从 3.3 涨到 7.0 ms —— 大块 write_buffer 会等队列把上一步（约 10 ms
        // 的反向）腾出暂存区，反而更糟。逐投影 upload 更快，保持原样。
        let t0 = Instant::now();
        let mut enc = self
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        for job in &jobs {
            let buf = match self.block.encode_dw(&mut enc, job) {
                Some(b) => b,
                None => continue,
            };
            self.proj[job.idx].encode_apply_dev(&mut enc, buf);
        }
        let t_enc = Instant::now();
        self.update_submission = Some(self.queue.submit([enc.finish()]));
        let t_sub = Instant::now();
        self.finish_s_all(g);
        let t_fin = Instant::now();
        self.update_ln(g);
        let t_ln = Instant::now();
        let ms = |x: Instant, y: Instant| y.duration_since(x).as_secs_f64() * 1e3;
        self.upd_prof = vec![
            ("dW上传+编码", ms(t0, t_enc)),
            ("submit", ms(t_enc, t_sub)),
            ("finish_s_all", ms(t_sub, t_fin)),
            ("update_ln", ms(t_fin, t_ln)),
        ];
    }
    /// 最近一次更新段的分段耗时（诊断用）。
    /// 暴露 block，给探针读反向的分段耗时。
    pub fn block(&self) -> &Block<'g> {
        &self.block
    }

    pub fn update_stages(&self) -> Vec<(&'static str, f64)> {
        self.upd_prof.clone()
    }

    /// 最近一次 GPU 权重更新是否仍在队列中。
    pub fn update_pending(&self) -> bool {
        self.update_submission.is_some()
    }

    /// 等待最近一次 dW→Adam 提交完成。准备下一批主机输入时可以延后调用。
    pub fn wait_update(&mut self) {
        if let Some(index) = self.update_submission.take() {
            self.device
                .poll(wgpu::PollType::Wait {
                    submission_index: Some(index),
                    timeout: None,
                })
                .expect("train update poll");
        }
    }

    fn apply_all(&mut self, g: &Grad) {
        let dvs: [&[f32]; 6] = [&g.dwq, &g.dwk, &g.dwv, &g.dwo, &g.dw1, &g.dw3];
        let mut enc = self
            .device
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        for i in 0..6 {
            self.proj[i].encode_apply(&mut enc, dvs[i]);
        }
        self.update_submission = Some(self.queue.submit([enc.finish()]));
        self.finish_s_all(g);
        self.update_ln(g);
    }

    /// LayerNorm 的 4 组参数（主机 Adam）。两条更新路径都要走这一步。
    fn update_ln(&mut self, g: &Grad) {
        self.gain1 = self.a_g1.step(&self.gain1, &g.dgain[0]);
        self.bias1 = self.a_b1.step(&self.bias1, &g.dbias[0]);
        self.gain2 = self.a_g2.step(&self.gain2, &g.dgain[1]);
        self.bias2 = self.a_b2.step(&self.bias2, &g.dbias[1]);
    }

    /// 一步：均方误差 `L = Σ(y-target)² / (T·D)`，返回 (L, y)。
    /// 当前学习率（三个），考虑 warmup 与衰减。
    pub fn lrs(&self) -> (f32, f32, f32) {
        let (w, s, l, warm, total) = self.cfg_train;
        let k = lr_scale(self.steps + 1, warm, total);
        (w * k, s * k, l * k)
    }

    fn sync_lr(&mut self) {
        let (w, s, l) = self.lrs();
        for p in &mut self.proj {
            p.aw.lr = w;
            p.as_.lr = s;
        }
        self.a_g1.lr = l;
        self.a_b1.lr = l;
        self.a_g2.lr = l;
        self.a_b2.lr = l;
    }

    pub fn train_step(&mut self, x: &[f32], target: &[f32]) -> (f32, Vec<f32>) {
        self.sync_lr();
        // 新的一步：上一步更新过权重，所有投影的位平面都过期了。
        self.block.begin_step();
        let p = self.params();
        let f = self.block.forward(x, &p);
        let n = self.cfg.tokens * self.cfg.d_model;
        let mut loss = 0.0f32;
        let mut dy = vec![0.0f32; n];
        for i in 0..n {
            let d = f.y[i] - target[i];
            loss += d * d;
            dy[i] = 2.0 * d / n as f32;
        }
        loss /= n as f32;
        let (g, jobs) = self.block.backward_collect(&f, &p, &dy);
        self.apply_collected(&g, jobs);
        self.steps += 1;
        (loss, f.y)
    }

    /// 分四段计时的单步：组参数（含量化）/ 前向 / 反向 / 更新。
    /// 用于回答「8 ms 花在哪」，正常训练不要用。
    pub fn step_timed(&mut self, x: &[f32], target: &[f32]) -> (f32, [f64; 4]) {
        use std::time::Instant;
        self.sync_lr();
        self.block.begin_step();
        let t0 = Instant::now();
        let p = self.params();
        let t1 = Instant::now();
        let f = self.block.forward(x, &p);
        let t2 = Instant::now();
        let n = self.cfg.tokens * self.cfg.d_model;
        let mut loss = 0.0f32;
        let mut dy = vec![0.0f32; n];
        for i in 0..n {
            let d = f.y[i] - target[i];
            loss += d * d;
            dy[i] = 2.0 * d / n as f32;
        }
        loss /= n as f32;
        let (g, jobs) = self.block.backward_collect(&f, &p, &dy);
        let t3 = Instant::now();
        self.apply_collected(&g, jobs);
        let t4 = Instant::now();
        self.steps += 1;
        let ms = |a: Instant, b: Instant| a.duration_since(b).as_secs_f64() * 1e3;
        (loss, [ms(t1, t0), ms(t2, t1), ms(t3, t2), ms(t4, t3)])
    }
    /// 前向分段计时（诊断用）。
    pub fn forward_stages(&self, x: &[f32]) -> (Fwd, Vec<(&'static str, f64)>) {
        let p = self.params();
        self.block.forward_stages(x, &p)
    }

    /// 只评不求导。
    pub fn eval(&self, x: &[f32], target: &[f32]) -> f32 {
        let y = self.block.infer(x, &self.params());
        let n = self.cfg.tokens * self.cfg.d_model;
        let mut l = 0.0f32;
        for i in 0..n {
            let d = y[i] - target[i];
            l += d * d;
        }
        l / n as f32
    }
}
#[cfg(not(target_arch = "wasm32"))]
mod small;
