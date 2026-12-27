//! 一个完整 transformer block：`LN1 → attn → +res → LN2 → FFN → +res`，前向 + 反向。
//!
//! ## 主机参考路径（设备权重走 resident.rs 的单次提交）
//!
//! 投影和 FFN 走 `Wf32Gpu::run_auto`（三值权重 × f32 激活），注意力走 `AttnCore`，
//! 归一化走 `LayerNorm`。三者对布局的约定不一样：
//!
//! - `run_auto` 输出 `[m][n]`，即 `[输出通道][token]`（通道主序）；
//! - `AttnCore` 要 `[head][token][dh]`（token 主序）；
//! - 矩阵乘的 B 要 `[token][输入通道]`。
//!
//! 这一版在主机上做转置，都是 memcpy 级别；等换上常驻 plan、全程留显存时，
//! 转置本身才会是瓶颈。**这是正确性骨架，不是速度版本。**
//!
//! ## 两条残差的反向顺序
//!
//! 前向是 `x1 = x + attn(ln1(x))`、`y = x1 + ffn(ln2(x1))`。反向必须从后往前：
//! 先算 FFN 段拿到 `dL/dx1`，再把 `dL/dx1` 喂给 attention 段。残差是恒等映射，
//! 所以每个残差口都是「加」，不是「覆盖」。

use crate::attn_core::AttnCore;
use crate::ln::LayerNorm;
use crate::matmul_f32_gemm::{F32GemmPlan, GemmKernel};
use crate::matmul_wf32::Wf32Gpu;
use crate::matmul_wf32_plan::Wf32Plan;
use crate::pack_rows;
use crate::qat_quant::{QuantBind, QuantDual};
use std::cell::Cell;
mod fused;
#[path = "resident.rs"]
mod resident;

#[derive(Clone, Copy)]
pub struct Cfg {
    pub tokens: usize,
    pub d_model: usize,
    pub d_ff: usize,
    pub heads: usize,
    /// 训练必须是因果的；置 false 只用于和全注意力参考对拍。
    pub causal: bool,
}

impl Cfg {
    pub fn dh(&self) -> usize {
        assert_eq!(self.d_model % self.heads, 0, "d_model 必须被 heads 整除");
        self.d_model / self.heads
    }
}

/// 一个三值投影：`[out][in]` 权重 + 每输出行一个 scale。
/// 显存里的 `lat` 与 `s` 句柄。
#[derive(Clone)]
pub struct DevLat {
    pub lat: wgpu::Buffer,
    pub s: wgpu::Buffer,
}

pub struct ProjW {
    pub w: Vec<i32>,
    pub s: Vec<f32>,
    pub out: usize,
    pub in_: usize,
    /// 主机上的主权重：给了这个就由 GPU 量化（但仍需每步上传）。
    pub lat: Option<Vec<f32>>,
    /// 显存里的主权重：给了这个就连上传都省了，`lat → 位平面` 全程不出显存。
    pub lat_dev: Option<DevLat>,
}

impl ProjW {
    /// 设备端路径：只给主权重和 scale，三值由 GPU 现场量化。
    pub fn with_lat(lat: Vec<f32>, s: Vec<f32>, out: usize, in_: usize) -> Self {
        Self {
            w: Vec::new(),
            s,
            out,
            in_,
            lat: Some(lat),
            lat_dev: None,
        }
    }

    /// 显存端路径：`lat` 就在显存里，量化内核直接读它。
    pub fn with_lat_dev(dl: DevLat, s: Vec<f32>, out: usize, in_: usize) -> Self {
        Self {
            w: Vec::new(),
            s,
            out,
            in_,
            lat: None,
            lat_dev: Some(dl),
        }
    }

    pub fn new(w: Vec<i32>, s: Vec<f32>, out: usize, in_: usize) -> Self {
        assert_eq!(w.len(), out * in_, "权重长度应为 out*in");
        assert_eq!(s.len(), out, "scale 长度应为 out");
        Self {
            w,
            s,
            out,
            in_,
            lat: None,
            lat_dev: None,
        }
    }
}

pub struct Params {
    pub wq: ProjW,
    pub wk: ProjW,
    pub wv: ProjW,
    pub wo: ProjW,
    /// 升维：`[d_ff][d_model]`
    pub w1: ProjW,
    /// 降维：`[d_model][d_ff]`
    pub w3: ProjW,
    pub gain1: Vec<f32>,
    pub bias1: Vec<f32>,
    pub gain2: Vec<f32>,
    pub bias2: Vec<f32>,
}

/// 前向存下的中间量。反向全靠它们，字段公开——测试要拿去做差分。
pub struct Fwd {
    /// `[T][D]` LN1 输出
    pub ln1: Vec<f32>,
    /// `[D][T]` 三组投影，未乘 scale
    pub q_pre: Vec<f32>,
    pub k_pre: Vec<f32>,
    pub v_pre: Vec<f32>,
    /// `[D][T]` 注意力输出，通道主序
    pub attn: Vec<f32>,
    /// `[D][T]` O 投影，未乘 scale
    pub o_pre: Vec<f32>,
    /// `[T][D]` 第一条残差之后
    pub x1: Vec<f32>,
    /// `[T][D]` LN2 输出
    pub ln2: Vec<f32>,
    /// `[F][T]` FFN 升维，未乘 scale
    pub f1_pre: Vec<f32>,
    /// `[F][T]` relu 之后
    pub h: Vec<f32>,
    /// `[D][T]` FFN 降维，未乘 scale
    pub f3_pre: Vec<f32>,
    /// `[T][D]` FFN 分支输出（乘过 scale，未加残差）
    pub ffn: Vec<f32>,
    /// `[T][D]` 最终输出
    pub y: Vec<f32>,
}

pub struct Grad {
    pub dx: Vec<f32>,
    pub dwq: Vec<f32>,
    pub dwk: Vec<f32>,
    pub dwv: Vec<f32>,
    pub dwo: Vec<f32>,
    pub dw1: Vec<f32>,
    pub dw3: Vec<f32>,
    pub dsq: Vec<f32>,
    pub dsk: Vec<f32>,
    pub dsv: Vec<f32>,
    pub dso: Vec<f32>,
    pub ds1: Vec<f32>,
    pub ds3: Vec<f32>,
    /// LayerNorm parameter gradients, indexed by layer (LN1, LN2).
    pub dgain: [Vec<f32>; 2],
    pub dbias: [Vec<f32>; 2],
}

/// 一个常驻的 WF32 计划，按 `(m, k)` 认领。`n` 恒等于 `cfg.tokens`。
///
/// 形状相同的多个投影可以**共用一个计划**：每次调用都会把权重和激活重新写进同一批
/// 缓冲再同步跑完，调用之间没有重叠，所以没有串味风险。`(D,D)` 四个投影、`(F,D)`
/// 和 `(D,F)` 各一个，一共只要三个计划。
struct PlanSlot<'g> {
    shape: (usize, usize),
    plan: Wf32Plan<'g>,
}

/// dW 用的常驻 f32 GEMM，按 `(m, n, k)` 认领。同样是「形状相同就共用一个」。
///
/// 之前这里用的是 `F32Gemm`——那是个**自带 device** 的一次性入口（文件注释里写着
/// 「训练循环请用 F32GemmPlan」）。也就是说 6 次 dW 全跑在第二个 GPU 设备上、
/// 每次新建 4 个缓冲。改用同设备的常驻 plan 之后，反向从 3.07 ms 掉到 2.29 ms。
struct GemmSlot<'g> {
    shape: (usize, usize, usize),
    plan: F32GemmPlan<'g>,
}

/// 设备端量化的派发器，按 `(out, in_)` 认领。一次派发同时写两组位平面：
/// 正序那组喂前向计划，转置那组喂反向计划（`dX = Wᵀ·dY` 用的就是它）。
/// 这样主机侧既不用量化、不用打包，也不用为了反向再转置一遍权重。
struct QuantSlot<'g> {
    shape: (usize, usize),
    q: QuantDual<'g>,
}

/// 一个「还没算的 dW」：反向时只把 `(dY, X)` 记下来，GEMM 交给调用者按需编码。
///
/// 这样 dW 的结果可以直接留在显存里被 `dlat = dw·s` 消费，主机既不用回读
/// 那 `out×in` 个 f32，也不用再把它们传回来（D=512 一步各 6 MB）。
pub struct DwJob {
    /// 对应 `Trainer` 里的投影下标：0..=3 是 q/k/v/o，4 是 w1，5 是 w3。
    pub idx: usize,
    pub dy: Vec<f32>,
    pub x: Vec<f32>,
    pub out: usize,
    pub in_: usize,
    /// 为真表示 `dy`/`x` 已经就地传进了这个投影的 GEMM 槽，`dy`/`x` 是空的，
    /// 编码时不要再传一遍。
    pub staged: bool,
}

pub struct Block<'g> {
    graph: std::cell::OnceCell<resident::Graph>,
    fused: std::cell::OnceCell<fused::FusedPlan<'g>>,
    gpu: &'g Wf32Gpu,
    ln1: LayerNorm<'g>,
    ln2: LayerNorm<'g>,
    attn: AttnCore<'g>,
    cfg: Cfg,
    dw_plans: Vec<GemmSlot<'g>>,
    /// 每个投影一份专属 dW 计划。共用计划会踩「一次提交里多次 `write_buffer`」的坑：
    /// 写入都在提交前落地，GPU 只能看到最后一份 `(dY, X)`。
    dw_jobs: Vec<GemmSlot<'g>>,
    fwd_plans: Vec<PlanSlot<'g>>,
    bwd_plans: Vec<PlanSlot<'g>>,
    quant: Vec<QuantSlot<'g>>,
    quant_bind: Vec<QuantSlot2<'g>>,
    /// 每个投影一套专属显存链路，下标 0..3 = q/k/v/o，4 = w1，5 = w3。
    proj: Vec<ProjSlot<'g>>,
    /// 本步内哪些投影的位平面已经量化过（bit i 对应下标 i）。
    fresh: Cell<u32>,
    bwd_prof: std::cell::RefCell<Vec<(&'static str, f64)>>,
    /// `mm_t` 累计：0 转置打包 / 1 上传 / 2 编码提交 / 3 回读总 / 4..7 回读三段。
    mt_prof: std::cell::RefCell<[f64; 8]>,
}

struct QuantSlot2<'g> {
    shape: (usize, usize),
    q: QuantBind<'g>,
}

/// 一个投影的整条显存链路：自己的前向计划、自己的转置（反向）计划、自己的量化绑定。
///
/// 必须按投影分开而不是按形状共用：q/k/v/o 同为 `(D, D)`，共用一份位平面时
/// 里面只装得下最后装进去的那套权重，所以反向每个 `mm_t` 都得重新量化一次
/// （6 次提交 + 6 次往返）。分开之后，前向量化好的转置平面在反向可以直接用，
/// 一步只量化一次。
struct ProjSlot<'g> {
    shape: (usize, usize),
    fwd: Wf32Plan<'g>,
    bwd: Wf32Plan<'g>,
    qb: QuantBind<'g>,
}

fn dim_major_to_heads(src: &[f32], dim: usize, tok: usize, heads: usize) -> Vec<f32> {
    let dh = dim / heads;
    let mut out = vec![0f32; heads * tok * dh];
    for h in 0..heads {
        for t in 0..tok {
            for i in 0..dh {
                out[(h * tok + t) * dh + i] = src[(h * dh + i) * tok + t];
            }
        }
    }
    out
}

fn heads_to_dim_major(src: &[f32], dim: usize, tok: usize, heads: usize) -> Vec<f32> {
    let dh = dim / heads;
    let mut out = vec![0f32; dim * tok];
    for h in 0..heads {
        for t in 0..tok {
            for i in 0..dh {
                out[(h * dh + i) * tok + t] = src[(h * tok + t) * dh + i];
            }
        }
    }
    out
}

/// `[dim][tok]` → `[tok][dim]`
fn t_tr(src: &[f32], dim: usize, tok: usize) -> Vec<f32> {
    let mut out = vec![0f32; tok * dim];
    for i in 0..dim {
        for t in 0..tok {
            out[t * dim + i] = src[i * tok + t];
        }
    }
    out
}

/// B 的口径与 `layer_parity` 一致：`[batch][k]` → 列主序、每列补到 `words*32`。
fn columns(vals: &[f32], batch: usize, k: usize) -> Vec<f32> {
    let stride = k.div_ceil(32) * 32;
    let mut out = vec![0f32; batch * stride];
    for c in 0..batch {
        for r in 0..k {
            out[c * stride + r] = vals[c * k + r];
        }
    }
    out
}

/// `t_tr` 之后再 `columns` 的那两趟合成一趟：`src` 是 `[dim][tok]`，直接写
/// 打包后的 B。原先先在主机上转置出一个 `[tok][dim]` 再逐行搬，白跑一遍内存。
fn columns_t(src: &[f32], dim: usize, tok: usize) -> Vec<f32> {
    let stride = dim.div_ceil(32) * 32;
    let mut out = vec![0f32; tok * stride];
    // 分块转置。逐元素的 `out[c*stride + r] = src[r*tok + c]`（c 在内层）是
    // 262 KB 输出上的纯散写：同一个 cache line 要被 32 个 r 轮流写 32 遍，
    // 写流量放大 32 倍，实测 0.20 ms/次。按 32×32 分块后，一次搬一个 tile：
    // 写连续 128 B、读的行只碰 32 条 line 且整块复用，实测降到 0.05 ms/次。
    const B: usize = 32;
    let mut r0 = 0;
    while r0 < dim {
        let r1 = (r0 + B).min(dim);
        let mut c0 = 0;
        while c0 < tok {
            let c1 = (c0 + B).min(tok);
            for c in c0..c1 {
                let dst = c * stride;
                for r in r0..r1 {
                    out[dst + r] = src[r * tok + c];
                }
            }
            c0 = c1;
        }
        r0 = r1;
    }
    out
}

impl<'g> Block<'g> {
    pub fn new(gpu: &'g Wf32Gpu, cfg: Cfg, p: &Params) -> Option<Self> {
        let (d, f) = (cfg.d_model, cfg.d_ff);
        assert_eq!(p.wq.out, d);
        assert_eq!(p.wq.in_, d);
        assert_eq!(p.w1.out, f);
        assert_eq!(p.w1.in_, d);
        assert_eq!(p.w3.out, d);
        assert_eq!(p.w3.in_, f);
        assert_eq!(p.gain1.len(), d);
        assert_eq!(p.gain2.len(), d);
        assert!(cfg.tokens > 0);
        let ln1 = LayerNorm::new(gpu.device(), gpu.queue(), cfg.tokens, d);
        let ln2 = LayerNorm::new(gpu.device(), gpu.queue(), cfg.tokens, d);
        let mut attn = AttnCore::new(gpu.device(), gpu.queue(), cfg.heads, cfg.tokens, cfg.dh());
        attn.set_causal(cfg.causal);

        // 三个形状各建一份常驻计划，权重/激活零初始化，之后每步原地覆写。
        let mk = |out: usize, in_: usize| -> Wf32Plan<'_> {
            let words = in_.div_ceil(32);
            let zeros_w = vec![0u32; out * words];
            let zeros_b = vec![0f32; cfg.tokens * words * 32];
            Wf32Plan::new(gpu, out, cfg.tokens, in_, &zeros_w, &zeros_w, &zeros_b)
        };
        let shapes = [(d, d), (f, d), (d, f)];
        let fwd_plans: Vec<PlanSlot> = shapes
            .iter()
            .map(|&(o, i)| PlanSlot {
                shape: (o, i),
                plan: mk(o, i),
            })
            .collect();
        let bwd_plans: Vec<PlanSlot> = shapes
            .iter()
            .map(|&(o, i)| PlanSlot {
                shape: (i, o),
                plan: mk(i, o),
            })
            .collect();

        // dW：每形状一个常驻 plan，建在与 weight/激活同一个 device 上。
        let t = cfg.tokens;
        let dw_plans = [(d, d, t), (f, d, t), (d, f, t)]
            .iter()
            .map(|&(m, n, k)| GemmSlot {
                shape: (m, n, k),
                plan: F32GemmPlan::new(gpu, m, n, k),
            })
            .collect();

        // 每个形状一个量化派发器，绑的是两份计划自己的权重位平面（克隆的是句柄）。
        let quant: Vec<QuantSlot> = shapes
            .iter()
            .map(|&(o, i)| {
                let fp = fwd_plans.iter().find(|s| s.shape == (o, i)).unwrap();
                let bp = bwd_plans.iter().find(|s| s.shape == (i, o)).unwrap();
                let (fp_pos, fp_neg) = fp.plan.weight_buffers();
                let (bp_pos, bp_neg) = bp.plan.weight_buffers();
                QuantSlot {
                    shape: (o, i),
                    q: QuantDual::into_buffers(
                        gpu,
                        o,
                        i,
                        fp_pos.clone(),
                        fp_neg.clone(),
                        bp_pos.clone(),
                        bp_neg.clone(),
                    ),
                }
            })
            .collect();

        let quant_bind: Vec<QuantSlot2> = shapes
            .iter()
            .map(|&(o, i)| {
                let fp = fwd_plans.iter().find(|s| s.shape == (o, i)).unwrap();
                let bp = bwd_plans.iter().find(|s| s.shape == (i, o)).unwrap();
                let (fp_pos, fp_neg) = fp.plan.weight_buffers();
                let (bp_pos, bp_neg) = bp.plan.weight_buffers();
                QuantSlot2 {
                    shape: (o, i),
                    q: QuantBind::new(
                        gpu,
                        o,
                        i,
                        fp_pos.clone(),
                        fp_neg.clone(),
                        bp_pos.clone(),
                        bp_neg.clone(),
                    ),
                }
            })
            .collect();

        let dw_jobs = [(d, d), (d, d), (d, d), (d, d), (f, d), (d, f)]
            .iter()
            .map(|&(m, k)| GemmSlot {
                shape: (m, k, t),
                plan: F32GemmPlan::new(gpu, m, k, t),
            })
            .collect();
        let proj: Vec<ProjSlot> = [(d, d), (d, d), (d, d), (d, d), (f, d), (d, f)]
            .iter()
            .map(|&(o, i)| {
                let fwd = mk(o, i);
                let bwd = mk(i, o);
                let (fp_pos, fp_neg) = fwd.weight_buffers();
                let (bp_pos, bp_neg) = bwd.weight_buffers();
                ProjSlot {
                    shape: (o, i),
                    qb: QuantBind::new(
                        gpu,
                        o,
                        i,
                        fp_pos.clone(),
                        fp_neg.clone(),
                        bp_pos.clone(),
                        bp_neg.clone(),
                    ),
                    fwd,
                    bwd,
                }
            })
            .collect();

        Some(Self {
            graph: std::cell::OnceCell::new(),
            fused: std::cell::OnceCell::new(),
            gpu,
            ln1,
            ln2,
            attn,
            cfg,
            dw_plans,
            dw_jobs,
            fwd_plans,
            bwd_plans,
            quant,
            quant_bind,
            proj,
            fresh: Cell::new(0),
            bwd_prof: std::cell::RefCell::new(Vec::new()),
            mt_prof: std::cell::RefCell::new([0.0; 8]),
        })
    }

    /// `[T][in]` → `[out][T]`，未乘 scale。
    fn mm(&self, idx: usize, pw: &ProjW, x: &[f32]) -> Vec<f32> {
        let b = columns(x, self.cfg.tokens, pw.in_);
        self.mm_b(idx, pw, &b)
    }

    /// 一步开始：所有投影的位平面都视为过期（权重会被 Adam 就地改）。
    /// `mm_t` 的四段累计耗时（毫秒）：转置打包 / 上传 / 编码提交 / 回读。
    pub fn mt_stages(&self) -> [f64; 8] {
        *self.mt_prof.borrow()
    }

    /// 把 `mm_t` 的累计计数清零。
    pub fn mt_reset(&self) {
        *self.mt_prof.borrow_mut() = [0.0; 8];
    }

    /// 上一次反向的分段耗时（毫秒），用于 `scale_probe` 归因。
    pub fn bwd_stages(&self) -> Vec<(&'static str, f64)> {
        self.bwd_prof.borrow().clone()
    }

    pub fn begin_step(&self) {
        self.fresh.set(0);
    }

    /// q/k/v 三次投影共用同一份激活，且各有专属槽：编进一次提交、只等一次。
    /// 行与行之间没有交互，所以与逐个调用逐位等价。
    fn mm3_b(&self, ps: [&ProjW; 3], b: &[f32]) -> Option<[Vec<f32>; 3]> {
        let mut enc = self
            .gpu
            .device()
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        // Q/K/V consume the same normalized input. Upload once, then fan it out
        // in the command stream instead of issuing three host-to-device writes.
        for (i, pw) in ps.iter().enumerate() {
            let dl = pw.lat_dev.as_ref()?;
            let s = self.proj.get(i)?;
            if s.shape != (pw.out, pw.in_) {
                return None;
            }
            if i == 0 {
                s.fwd.set_activations(b);
            } else {
                let src = &self.proj[0].fwd;
                enc.copy_buffer_to_buffer(
                    src.b_buffer(),
                    0,
                    s.fwd.b_buffer(),
                    0,
                    src.b_buffer().size(),
                );
            }
            s.qb.encode(&mut enc, &dl.lat, &dl.s);
            s.fwd.encode_run(&mut enc);
            s.fwd.encode_readback(&mut enc);
        }
        self.gpu.queue().submit([enc.finish()]);
        self.fresh.set(self.fresh.get() | 0b111);
        // 派发已经是一次提交，回读也别各来一次：三个 staging 各自只发起映射，
        // 一次 poll，再分别取。原先三次 `read_back_pub()` 等于又补了三次
        // submit + 三次等待（P9-72 在反向侧量过，每次约 0.13 ms）。
        let planes = [&self.proj[0].fwd, &self.proj[1].fwd, &self.proj[2].fwd];
        for pl in &planes {
            pl.begin_map();
        }
        self.gpu
            .device()
            .poll(wgpu::PollType::wait_indefinitely())
            .expect("poll 前向 qkv 回读");
        Some([
            planes[0].finish_map(),
            planes[1].finish_map(),
            planes[2].finish_map(),
        ])
    }

    /// 已经打包好的 `B` 直接算——q/k/v 共用同一个 `ln1`，没必要各打包一次。
    fn mm_b(&self, idx: usize, pw: &ProjW, b: &[f32]) -> Vec<f32> {
        // 专属槽：量化 + 矩阵乘 + 回读编进一次提交，且位平面不会被别的投影覆盖。
        if let Some(dl) = &pw.lat_dev
            && let Some(s) = self.proj.get(idx).filter(|s| s.shape == (pw.out, pw.in_))
        {
            let mut enc = self
                .gpu
                .device()
                .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
            s.fwd.set_activations(b);
            s.qb.encode(&mut enc, &dl.lat, &dl.s);
            s.fwd.encode_run(&mut enc);
            s.fwd.encode_readback(&mut enc);
            self.gpu.queue().submit([enc.finish()]);
            self.fresh.set(self.fresh.get() | (1 << idx));
            return s.fwd.read_back();
        }
        // 显存端路径：lat 就在显存里，量化内核直接读，主机零拷贝。
        if let Some(dl) = &pw.lat_dev
            && let (Some(qs), Some(ps)) = (
                self.quant_bind.iter().find(|s| s.shape == (pw.out, pw.in_)),
                self.fwd_plans.iter().find(|s| s.shape == (pw.out, pw.in_)),
            )
        {
            let mut enc = self
                .gpu
                .device()
                .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
            // 量化与矩阵乘合进一次提交：原先量化单独 submit，紧接着 run 又
            // 一次 submit+poll，等于每个投影白付一次往返。
            ps.plan.set_activations(b);
            qs.q.encode(&mut enc, &dl.lat, &dl.s);
            ps.plan.encode_run(&mut enc);
            ps.plan.encode_readback(&mut enc);
            self.gpu.queue().submit([enc.finish()]);
            return ps.plan.read_back();
        }
        // 设备端路径：量化在 GPU 上做，主机一个权重都不碰。
        if let Some(lat) = &pw.lat
            && let (Some(qs), Some(ps)) = (
                self.quant.iter().find(|s| s.shape == (pw.out, pw.in_)),
                self.fwd_plans.iter().find(|s| s.shape == (pw.out, pw.in_)),
            )
        {
            ps.plan.set_activations(b);
            qs.q.dispatch(lat, &pw.s);
            return ps.plan.run(None);
        }
        let (pos, neg) = pack_rows(&pw.w, pw.in_);
        match self.fwd_plans.iter().find(|s| s.shape == (pw.out, pw.in_)) {
            Some(s) => {
                s.plan.set_weights(&pos, &neg);
                s.plan.set_activations(b);
                s.plan.run(None)
            }
            None => self
                .gpu
                .run_auto(pw.out, self.cfg.tokens, pw.in_, &pos, &neg, b),
        }
    }

    /// 反向的 dX：`Wᵀ · dY`。`dy` 是 `[out][T]`，返回 `[in][T]`。
    /// q/k/v 三个形状相同的反向投影：三次派发编进**一次提交**，三个 staging 各自
    /// `begin_map`、只 `poll` 一次，再分别取。
    ///
    /// 为什么值得：`mm_t` 每次的「映射+等」实测 0.22 ms，其中内核只占 0.09，其余是队列
    /// 延迟与等待的固定开销；三个独立投影合批后这部分只付一次。数值不变——每个投影
    /// 仍是各自的内核与各自的 staging，主机的累加顺序也没动。
    fn mm_t3(&self, tri: [(&ProjW, &[f32]); 3]) -> Option<Vec<f32>> {
        let toks = self.cfg.tokens;
        let mut plans = Vec::with_capacity(3);
        let mut enc = self
            .gpu
            .device()
            .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
        for (idx, (pw, dy)) in tri.iter().enumerate() {
            let dl = pw.lat_dev.as_ref()?;
            let s = self.proj.get(idx)?;
            if s.shape != (pw.out, pw.in_) {
                return None;
            }
            let fresh = self.fresh.get() & (1 << idx) != 0;
            if !fresh {
                s.qb.encode(&mut enc, &dl.lat, &dl.s);
            }
            let b = columns_t(dy, pw.out, toks);
            s.bwd.set_activations(&b);
            s.bwd.encode_run(&mut enc);
            s.bwd.encode_readback(&mut enc);
            plans.push(&s.bwd);
        }
        self.gpu.queue().submit([enc.finish()]);
        for p in &plans {
            p.begin_map();
        }
        self.gpu
            .device()
            .poll(wgpu::PollType::wait_indefinitely())
            .expect("poll 批量回读");
        // 顺序必须与串行路径一致：(q + k) + o，逐位相同。
        let mut it = plans.iter().map(|p| p.finish_map());
        let mut acc = it.next()?;
        for part in it {
            for (dst, src) in acc.iter_mut().zip(part) {
                *dst += src;
            }
        }
        Some(acc)
    }

    fn mm_t(&self, idx: usize, pw: &ProjW, dy: &[f32]) -> Vec<f32> {
        let toks = self.cfg.tokens;
        // 专属槽：本步前向已经量化过这个投影，转置平面就在那里，直接拿来用。
        if let (Some(dl), Some(s)) = (&pw.lat_dev, self.proj.get(idx))
            && s.shape == (pw.out, pw.in_)
        {
            let fresh = self.fresh.get() & (1 << idx) != 0;
            let t0 = std::time::Instant::now();
            let b = columns_t(dy, pw.out, toks);
            let t1 = std::time::Instant::now();
            let mut enc = self
                .gpu
                .device()
                .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
            if !fresh {
                s.qb.encode(&mut enc, &dl.lat, &dl.s);
            }
            s.bwd.set_activations(&b);
            let t2 = std::time::Instant::now();
            s.bwd.encode_run(&mut enc);
            s.bwd.encode_readback(&mut enc);
            self.gpu.queue().submit([enc.finish()]);
            let t3 = std::time::Instant::now();
            let (out, rbs) = s.bwd.read_back_split();
            let t4 = std::time::Instant::now();
            {
                let mut q = self.mt_prof.borrow_mut();
                q[0] += t1.duration_since(t0).as_secs_f64() * 1e3;
                q[1] += t2.duration_since(t1).as_secs_f64() * 1e3;
                q[2] += t3.duration_since(t2).as_secs_f64() * 1e3;
                q[3] += t4.duration_since(t3).as_secs_f64() * 1e3;
                for i in 0..3 {
                    q[4 + i] += rbs[i];
                }
            }
            return out;
        }
        // 原先 `t_tr` 先摊出一个 `[T][out]`，再 `columns` 搬成列主序 —— 两个
        // 上百 KB 的临时 Vec、两趟内存。`columns_t` 一趟直接写出打包后的 B。
        let b = columns_t(dy, pw.out, toks);
        // 显存端路径：转置位平面也由同一次量化写好。
        if let Some(dl) = &pw.lat_dev
            && let (Some(qs), Some(ps)) = (
                self.quant_bind.iter().find(|s| s.shape == (pw.out, pw.in_)),
                self.bwd_plans.iter().find(|s| s.shape == (pw.in_, pw.out)),
            )
        {
            // 位平面按形状共用，四个投影轮流往里装自己的权重；前向结束时里面
            // 装的是最后一个投影（wo）的权重，所以这里必须重新量化，不能跳过。
            let mut enc = self
                .gpu
                .device()
                .create_command_encoder(&wgpu::CommandEncoderDescriptor { label: None });
            qs.q.encode(&mut enc, &dl.lat, &dl.s);
            self.gpu.queue().submit([enc.finish()]);
            ps.plan.set_activations(&b);
            return ps.plan.run(None);
        }
        // 设备端路径：转置位平面已经由前向那次量化一起写好，这里连转置都不用做。
        if let Some(lat) = &pw.lat
            && let (Some(qs), Some(ps)) = (
                self.quant.iter().find(|s| s.shape == (pw.out, pw.in_)),
                self.bwd_plans.iter().find(|s| s.shape == (pw.in_, pw.out)),
            )
        {
            qs.q.dispatch(lat, &pw.s);
            ps.plan.set_activations(&b);
            return ps.plan.run(None);
        }
        let mut wt = vec![0i32; pw.in_ * pw.out];
        for j in 0..pw.out {
            for i in 0..pw.in_ {
                wt[i * pw.out + j] = pw.w[j * pw.in_ + i];
            }
        }
        let (pos, neg) = pack_rows(&wt, pw.out);
        match self.bwd_plans.iter().find(|s| s.shape == (pw.in_, pw.out)) {
            Some(s) => {
                s.plan.set_weights(&pos, &neg);
                s.plan.set_activations(&b);
                s.plan.run(None)
            }
            None => self.gpu.run_auto(pw.in_, toks, pw.out, &pos, &neg, &b),
        }
    }

    /// dW：`dY · Xᵀ`。`dy` 是 `[out][T] = [m][k]`，`x` 是 `[T][in] = [k][n]`。
    fn mm_dw(&self, dy: &[f32], x: &[f32], out: usize, in_: usize) -> Vec<f32> {
        let key = (out, in_, self.cfg.tokens);
        match self.dw_plans.iter().find(|s| s.shape == key) {
            Some(s) => s.plan.run_kernel(dy, x, GemmKernel::Tiled),
            None => {
                let p = F32GemmPlan::new(self.gpu, out, in_, self.cfg.tokens);
                p.run_kernel(dy, x, GemmKernel::Tiled)
            }
        }
    }

    /// 每行乘一个 scale（`v` 是 `[rows][T]`）。
    fn scale_rows(v: &mut [f32], rows: usize, tok: usize, s: &[f32]) {
        for j in 0..rows {
            for t in 0..tok {
                v[j * tok + t] *= s[j];
            }
        }
    }

    /// `∂L/∂s[j] = Σ_t d_scaled[j][t] · pre[j][t]`。
    /// **必须用缩放空间的梯度**配 pre：`q = pre·s`，用折回未缩放空间的梯度会多乘一次 s。
    fn ds_of(d_scaled: &[f32], pre: &[f32], rows: usize, tok: usize) -> Vec<f32> {
        let mut s = vec![0f32; rows];
        for j in 0..rows {
            let mut acc = 0f32;
            for t in 0..tok {
                acc += d_scaled[j * tok + t] * pre[j * tok + t];
            }
            s[j] = acc;
        }
        s
    }
}

mod passes;
#[cfg(not(target_arch = "wasm32"))]
pub(crate) mod training;
