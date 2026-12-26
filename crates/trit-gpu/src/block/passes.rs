//! 分段参考前向、训练反向和梯度收集。
use super::*;

impl Block<'_> {
    pub fn forward(&self, x: &[f32], p: &Params) -> Fwd {
        self.resident_forward(x, p)
            .unwrap_or_else(|| self.forward_impl(x, p, None))
    }

    /// 前向分段计时（诊断用，正常训练别调）。
    pub fn forward_stages(&self, x: &[f32], p: &Params) -> (Fwd, Vec<(&'static str, f64)>) {
        let mut v = Vec::new();
        let f = self.forward_impl(x, p, Some(&mut v));
        (f, v)
    }

    pub(super) fn forward_impl(
        &self,
        x: &[f32],
        p: &Params,
        tm: Option<&mut Vec<(&'static str, f64)>>,
    ) -> Fwd {
        use std::time::Instant;
        let mut tm = tm;
        let mut t0 = Instant::now();
        macro_rules! lap {
            ($name:expr) => {
                if let Some(v) = tm.as_mut() {
                    let now = Instant::now();
                    v.push(($name, now.duration_since(t0).as_secs_f64() * 1e3));
                    t0 = now;
                }
            };
        }
        let (t, d, f, h) = (
            self.cfg.tokens,
            self.cfg.d_model,
            self.cfg.d_ff,
            self.cfg.heads,
        );
        assert_eq!(x.len(), t * d);

        // ---- 子层 1：LN1 → QKV → 注意力 → O 投影 ----
        let ln1 = self.ln1.forward(x, &p.gain1, &p.bias1);
        lap!("ln1");
        // q/k/v 的三个 B 完全相同（同一个 ln1、同一个 in_），打包一次就够了。
        let b_ln1 = columns(&ln1, t, d);
        // 三个投影各有专属 `ProjSlot`（P9-65 起），位平面与计划槽不再共用，
        // 所以能合成一次提交。（P9-65 那时 `fwd_plans`/`quant_bind` 按形状查表，
        // 三次 `set_weights` 只有最后一份生效，q、k 拿 wv 的权重算——那个前提
        // 已经不存在了。）
        let [q_pre, k_pre, v_pre] = match self.mm3_b([&p.wq, &p.wk, &p.wv], &b_ln1) {
            Some(r) => r,
            None => [
                self.mm_b(0, &p.wq, &b_ln1),
                self.mm_b(1, &p.wk, &b_ln1),
                self.mm_b(2, &p.wv, &b_ln1),
            ],
        };
        lap!("qkv");
        let q = {
            let mut v = q_pre.clone();
            Self::scale_rows(&mut v, d, t, &p.wq.s);
            v
        };
        let k = {
            let mut v = k_pre.clone();
            Self::scale_rows(&mut v, d, t, &p.wk.s);
            v
        };
        let v = {
            let mut v = v_pre.clone();
            Self::scale_rows(&mut v, d, t, &p.wv.s);
            v
        };
        lap!("scale");
        let oh = self.attn.forward(
            &dim_major_to_heads(&q, d, t, h),
            &dim_major_to_heads(&k, d, t, h),
            &dim_major_to_heads(&v, d, t, h),
        );
        lap!("attn");
        let attn = heads_to_dim_major(&oh, d, t, h);
        let o_pre = self.mm_b(3, &p.wo, &columns_t(&attn, d, t));
        lap!("o");
        let mut attn_out = vec![0f32; t * d];
        for tt in 0..t {
            for j in 0..d {
                attn_out[tt * d + j] = o_pre[j * t + tt] * p.wo.s[j];
            }
        }
        let x1: Vec<f32> = (0..t * d).map(|i| x[i] + attn_out[i]).collect();
        lap!("res1");

        // ---- 子层 2：LN2 → 升维 → relu → 降维 ----
        let ln2 = self.ln2.forward(&x1, &p.gain2, &p.bias2);
        lap!("ln2");
        let f1_pre = self.mm(4, &p.w1, &ln2);
        lap!("w1");
        let mut f1s = f1_pre.clone();
        Self::scale_rows(&mut f1s, f, t, &p.w1.s);
        let hs: Vec<f32> = f1s.iter().map(|&e| e.max(0.0)).collect();
        let f3_pre = self.mm_b(5, &p.w3, &columns_t(&hs, f, t));
        lap!("w3");
        let mut ffn = vec![0f32; t * d];
        for tt in 0..t {
            for j in 0..d {
                ffn[tt * d + j] = f3_pre[j * t + tt] * p.w3.s[j];
            }
        }
        let y: Vec<f32> = (0..t * d).map(|i| x1[i] + ffn[i]).collect();
        if let Some(v) = tm.as_mut() {
            v.push(("ffn_tail", t0.elapsed().as_secs_f64() * 1e3));
        }

        Fwd {
            ln1,
            q_pre,
            k_pre,
            v_pre,
            attn,
            o_pre,
            x1,
            ln2,
            f1_pre,
            h: hs,
            f3_pre,
            ffn,
            y,
        }
    }

    /// `dy` 是损失对 `y` 的梯度，长度 `T*D`。
    pub fn backward(&self, f: &Fwd, p: &Params, dy: &[f32]) -> Grad {
        self.backward_impl(f, p, dy, None)
    }

    /// 反向，但把 6 个 dW 的 GEMM 推迟：返回 `(Grad, 待算的 dW 清单)`。
    /// 清单里每个条目用 [`Block::encode_dw`] 编码，结果留在显存。
    pub fn backward_collect(&self, f: &Fwd, p: &Params, dy: &[f32]) -> (Grad, Vec<DwJob>) {
        let mut jobs = Vec::with_capacity(6);
        let g = self.backward_impl(f, p, dy, Some(&mut jobs));
        (g, jobs)
    }

    /// 把一个 [`DwJob`] 的 GEMM 编进 `enc`，返回它的输出缓冲（不回读）。
    pub fn encode_dw(&self, enc: &mut wgpu::CommandEncoder, job: &DwJob) -> Option<&wgpu::Buffer> {
        let s = self.dw_jobs.get(job.idx)?;
        debug_assert_eq!(s.shape, (job.out, job.in_, self.cfg.tokens));
        if !job.staged {
            s.plan.upload(&job.dy, &job.x);
        }
        s.plan.encode_only(enc, GemmKernel::Tiled);
        Some(s.plan.out_buffer())
    }

    /// dW 的 A/B 缓冲句柄：调用者可以把整步的 `dy`/`x` 一次上传到暂存区，
    /// 再用设备内拷贝分发进来（省掉十几次 `write_buffer` 的每次固定开销）。
    pub fn dw_buffers(&self, idx: usize) -> Option<(&wgpu::Buffer, &wgpu::Buffer)> {
        let s = self.dw_jobs.get(idx)?;
        Some((s.plan.a_buffer(), s.plan.b_buffer()))
    }

    /// 只编码 GEMM 派发，假设 A/B 已经拷好。
    pub fn encode_dw_only(&self, enc: &mut wgpu::CommandEncoder, idx: usize) {
        if let Some(s) = self.dw_jobs.get(idx) {
            s.plan.encode_only(enc, GemmKernel::Tiled);
        }
    }

    /// 该投影 dW 的输出缓冲（留在显存里给 `row_scale` 消费）。
    pub fn dw_out(&self, idx: usize) -> Option<&wgpu::Buffer> {
        Some(self.dw_jobs.get(idx)?.plan.out_buffer())
    }

    /// 回读一个 [`DwJob`] 的结果（对拍用；训练循环不回读）。
    pub fn read_dw(&self, job: &DwJob) -> Option<Vec<f32>> {
        let s = self.dw_jobs.get(job.idx)?;
        Some(s.plan.read_out())
    }

    fn backward_impl(
        &self,
        f: &Fwd,
        p: &Params,
        dy: &[f32],
        collect: Option<&mut Vec<DwJob>>,
    ) -> Grad {
        let (t, d, ff, nh) = (
            self.cfg.tokens,
            self.cfg.d_model,
            self.cfg.d_ff,
            self.cfg.heads,
        );
        assert_eq!(dy.len(), t * d);
        let mut col = collect;
        // 分段归因：反向 10 ms 一直是黑盒，先量清楚是主机侧的转置/逐元素循环在吃
        // 时间，还是六个 mm_t 的往返在吃时间。
        let mut __p: Vec<(&'static str, f64)> = Vec::new();
        let mut __t = std::time::Instant::now();
        macro_rules! lap {
            ($n:expr) => {{
                let now = std::time::Instant::now();
                __p.push(($n, now.duration_since(__t).as_secs_f64() * 1e3));
                __t = now;
            }};
        }
        // 显存路径：只要这个形状的计划在，就把 GEMM 记成待办，主机不碰 dW。
        macro_rules! dw {
            ($idx:expr, $dy:expr, $x:expr, $out:expr, $in_:expr) => {{
                match col.as_mut() {
                    Some(v) => {
                        // 就地写进这个投影的 GEMM 槽：`dy`/`x` 都是本层的临时数组，
                        // 出了作用域就没了。早先的做法是先 `to_vec()` 复制进 DwJob、
                        // 再由 apply 上传——同一份 3.1 MB 传两遍，复制那一遍白花 1.4 ms
                        // （P9-70 实测）。DwJob 现在只留一个下标。
                        let slot = &self.dw_jobs[$idx];
                        debug_assert_eq!(slot.shape, ($out, $in_, self.cfg.tokens));
                        slot.plan.upload($dy, $x);
                        v.push(DwJob {
                            idx: $idx,
                            dy: Vec::new(),
                            x: Vec::new(),
                            out: $out,
                            in_: $in_,
                            staged: true,
                        });
                        Vec::new()
                    }
                    _ => self.mm_dw($dy, $x, $out, $in_),
                }
            }};
        }

        // ================= 子层 2 反向（FFN） =================
        let mut dy_dt = vec![0f32; d * t]; // [D][T]
        for j in 0..d {
            for tt in 0..t {
                dy_dt[j * t + tt] = dy[tt * d + j];
            }
        }
        let ds3 = Self::ds_of(&dy_dt, &f.f3_pre, d, t);
        let mut df3 = vec![0f32; d * t];
        for j in 0..d {
            for tt in 0..t {
                df3[j * t + tt] = dy_dt[j * t + tt] * p.w3.s[j];
            }
        }
        lap!("FFN 转置+ds3+df3");
        let dw3 = dw!(5, &df3, &t_tr(&f.h, ff, t), d, ff);
        lap!("FFN dw3");
        let dh = self.mm_t(5, &p.w3, &df3); // [F][T]
        lap!("FFN mm_t(5)");
        // relu 的掩码：h 已经是 relu 后的值，h>0 才有梯度
        let mut df1s = vec![0f32; ff * t];
        for i in 0..ff * t {
            df1s[i] = if f.h[i] > 0.0 { dh[i] } else { 0.0 };
        }
        let ds1 = Self::ds_of(&df1s, &f.f1_pre, ff, t);
        let mut df1 = vec![0f32; ff * t];
        for k in 0..ff {
            for tt in 0..t {
                df1[k * t + tt] = df1s[k * t + tt] * p.w1.s[k];
            }
        }
        lap!("FFN relu+ds1+df1");
        let dw1 = dw!(4, &df1, &f.ln2, ff, d);
        lap!("FFN dw1");
        let dln2 = self.mm_t(4, &p.w1, &df1); // [D][T]
        lap!("FFN mm_t(4)");
        let dln2_t = t_tr(&dln2, d, t);
        let (dln2_x, dgain2, dbias2) = self.ln2.backward(&dln2_t);
        // 第二条残差：dL/dx1 = dy + dLN2 回传
        let dx1: Vec<f32> = (0..t * d).map(|i| dy[i] + dln2_x[i]).collect();
        lap!("FFN ln2.bwd+dx1");

        // ================= 子层 1 反向（attention） =================
        let mut dx1_dt = vec![0f32; d * t];
        for j in 0..d {
            for tt in 0..t {
                dx1_dt[j * t + tt] = dx1[tt * d + j];
            }
        }
        let dso = Self::ds_of(&dx1_dt, &f.o_pre, d, t);
        let mut do_pre = vec![0f32; d * t];
        for j in 0..d {
            for tt in 0..t {
                do_pre[j * t + tt] = dx1_dt[j * t + tt] * p.wo.s[j];
            }
        }
        lap!("ATT dx1_dt+dso+dopre");
        let attn_rows = t_tr(&f.attn, d, t);
        let dwo = dw!(3, &do_pre, &attn_rows, d, d);
        lap!("ATT dwo");
        let dattn = self.mm_t(3, &p.wo, &do_pre);
        lap!("ATT mm_t(3)");

        let (dqh, dkh, dvh) = self.attn.backward(&dim_major_to_heads(&dattn, d, t, nh));
        let dq = heads_to_dim_major(&dqh, d, t, nh);
        let dk = heads_to_dim_major(&dkh, d, t, nh);
        let dv = heads_to_dim_major(&dvh, d, t, nh);
        lap!("ATT attn.bwd+heads");

        let dsq = Self::ds_of(&dq, &f.q_pre, d, t);
        let dsk = Self::ds_of(&dk, &f.k_pre, d, t);
        let dsv = Self::ds_of(&dv, &f.v_pre, d, t);

        let unscale = |gs: &[f32], s: &[f32]| -> Vec<f32> {
            let mut g = gs.to_vec();
            Self::scale_rows(&mut g, d, t, s);
            g
        };
        let dq_pre = unscale(&dq, &p.wq.s);
        let dk_pre = unscale(&dk, &p.wk.s);
        let dv_pre = unscale(&dv, &p.wv.s);

        lap!("ATT ds_qkv+unscale");
        let dwq = dw!(0, &dq_pre, &f.ln1, d, d);
        let dwk = dw!(1, &dk_pre, &f.ln1, d, d);
        let dwv = dw!(2, &dv_pre, &f.ln1, d, d);
        lap!("ATT dwqkv");

        // q/k/v 合批：一次提交、一次 poll。槽不齐时退回三条串行。
        let dln1 = match self.mm_t3([(&p.wq, &dq_pre), (&p.wk, &dk_pre), (&p.wv, &dv_pre)]) {
            Some(v) => v,
            None => {
                let mut acc = self.mm_t(0, &p.wq, &dq_pre);
                for (dst, src) in acc.iter_mut().zip(self.mm_t(1, &p.wk, &dk_pre)) {
                    *dst += src;
                }
                for (dst, src) in acc.iter_mut().zip(self.mm_t(2, &p.wv, &dv_pre)) {
                    *dst += src;
                }
                acc
            }
        };
        lap!("ATT mm_t qkv");
        let dln1_t = t_tr(&dln1, d, t);
        let (dln1_x, dgain1, dbias1) = self.ln1.backward(&dln1_t);
        // 第一条残差
        let dx: Vec<f32> = (0..t * d).map(|i| dx1[i] + dln1_x[i]).collect();

        lap!("ATT ln1.bwd+dx");
        *self.bwd_prof.borrow_mut() = __p;
        Grad {
            dx,
            dwq,
            dwk,
            dwv,
            dwo,
            dw1,
            dw3,
            dsq,
            dsk,
            dsv,
            dso,
            ds1,
            ds3,
            dgain1,
            dbias1,
            dgain2,
            dbias2,
        }
    }
}
