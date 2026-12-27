//! 常驻前向图里的融合内核接线：LayerNorm+投影打包（`ln_proj`）与融合 attention（`attn_fused`）。
//!
//! 缓冲全部与 `Block` 现有字段共享：`ln1/ln2` 直接写自己的 `y/xh/rstd`（保证反向用到同一份
//! 统计量），并直接写 `proj[0]/proj[4]` 的 `b_buffer`；融合 attention 直接读写 `AttnCore`
//! 的 `q/k/v/p/o`，反向照旧读 `p`。`seq > 1024` 时 attention 自动回退到 `AttnCore` 三派发。
use super::Block;
use crate::attn_core::AttnCore;
use crate::attn_fused::{FUSED_MAX_SEQ, FusedAttn, FusedAttnConfig, FusedForward};
use crate::ln_proj::LnProjPack;
use crate::matmul_wf32::Wf32Gpu;
/// 首次前向惰性构建；持有 `'g` 的 `Wf32Gpu` 引用与共享缓冲句柄（clone 仅引用计数）。
pub(super) struct FusedPlan<'g> {
    lnp1: LnProjPack<'g>,
    lnp2: LnProjPack<'g>,
    attn: Option<FusedAttn<'g>>,
}
impl<'g> FusedPlan<'g> {
    pub(super) fn new(b: &Block<'g>) -> Self {
        let gpu: &'g Wf32Gpu = b.gpu;
        let rows = b.cfg.tokens;
        let d = b.cfg.d_model;
        let lnp1 = LnProjPack::shared(
            gpu,
            rows,
            d,
            &b.ln1.x,
            &b.ln1.gain,
            &b.ln1.bias,
            &b.ln1.xh,
            &b.ln1.rstd,
            &b.ln1.y,
            b.proj[0].fwd.b_buffer(),
        );
        let lnp2 = LnProjPack::shared(
            gpu,
            rows,
            d,
            &b.ln2.x,
            &b.ln2.gain,
            &b.ln2.bias,
            &b.ln2.xh,
            &b.ln2.rstd,
            &b.ln2.y,
            b.proj[4].fwd.b_buffer(),
        );
        let a = &b.attn;
        let attn = (a.seq <= FUSED_MAX_SEQ).then(|| {
            FusedAttn::shared(
                gpu,
                FusedAttnConfig {
                    bh: a.bh,
                    seq: a.seq,
                    d: a.d,
                    causal: a.causal,
                    row_stride: a.row_stride,
                    bh_stride: a.bh_stride,
                    scale: a.scale,
                },
                &a.q,
                &a.k,
                &a.v,
                &a.p,
                &a.o,
            )
        });
        Self { lnp1, lnp2, attn }
    }
    /// LN1 + 打包到 `proj[0]` 激活缓冲（替代 `ln1.encode_loaded` + bridge op0）。
    pub(super) fn encode_ln1(&self, enc: &mut wgpu::CommandEncoder, tape: bool) {
        self.lnp1.encode_aux(enc, tape);
    }

    pub(super) fn encode_ln1_in(&self, pass: &mut wgpu::ComputePass<'_>, tape: bool) {
        self.lnp1.encode_aux_in(pass, tape);
    }

    /// LN2 + 打包到 `proj[4]` 激活缓冲（替代 `ln2.encode_loaded` + bridge op6）。
    pub(super) fn encode_ln2(&self, enc: &mut wgpu::CommandEncoder, tape: bool) {
        self.lnp2.encode_aux(enc, tape);
    }

    /// 融合 attention 前向（2 派发，不写 S）；超出 seq 上限时回退 `AttnCore`。
    pub(super) fn encode_attn(&self, enc: &mut wgpu::CommandEncoder, fallback: &AttnCore<'_>) {
        match &self.attn {
            Some(f) => f.encode(enc, FusedForward::ScoreSoftmaxOut),
            None => fallback.encode_forward(enc),
        }
    }
}
