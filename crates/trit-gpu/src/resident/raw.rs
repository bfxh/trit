//! 原生 Vulkan 常驻命令缓冲的安全桥接：只收集 wgpu 资源引用交给 `trit-gpu-raw`。

use super::Graph;
use crate::block::{Block, Params, ProjW};

pub(crate) struct Raw {
    inner: trit_gpu_raw::RawInfer,
}

impl Raw {
    pub(crate) fn new(b: &Block<'_>, g: &Graph) -> Option<Self> {
        if g.qkv_epi.is_none()
            || g.direct.is_none()
            || g.ln2.is_none()
            || g.epi.is_none()
            || g.o_ln2.is_none()
            || g.w3_split.is_none()
        {
            return None;
        }
        let ln1 = [
            &b.ln1.x,
            &b.ln1.gain,
            &b.ln1.bias,
            &b.ln1.xh,
            &b.ln1.rstd,
            &b.ln1.y,
        ];
        let proj = std::array::from_fn(|i| {
            let (ap, an) = b.proj[i].fwd.weight_buffers();
            trit_gpu_raw::ProjBuf {
                ap,
                an,
                b: b.proj[i].fwd.b_buffer(),
            }
        });
        let scales = std::array::from_fn(|i| &g.scales[i]);
        let cfg = trit_gpu_raw::RawCfg {
            instance: &b.gpu.instance,
            device: &b.gpu.device,
            tokens: b.cfg.tokens as u32,
            d: b.cfg.d_model as u32,
            f: b.cfg.d_ff as u32,
            dh: b.cfg.dh() as u32,
            bh: b.attn.bh as u32,
            attn: trit_gpu_raw::AttnShape {
                seq: b.attn.seq as u32,
                attn_d: b.attn.d as u32,
                causal: b.attn.causal,
                attn_scale: b.attn.scale,
            },
            ln1,
            ln2_x: &b.ln2.x,
            ln2_gain: &b.ln2.gain,
            ln2_bias: &b.ln2.bias,
            qkv_out: [&b.attn.q, &b.attn.k, &b.attn.v],
            proj,
            scales,
        };
        trit_gpu_raw::RawInfer::new(&cfg).map(|inner| Self { inner })
    }
    pub(crate) fn infer(
        &mut self,
        b: &Block<'_>,
        _g: &Graph,
        weights: [&ProjW; 6],
        p: &Params,
        x: &[f32],
        into: Option<&mut Vec<f32>>,
    ) -> Option<Vec<Vec<f32>>> {
        let scales = [
            weights[0].s.as_slice(),
            weights[1].s.as_slice(),
            weights[2].s.as_slice(),
            weights[3].s.as_slice(),
            weights[4].s.as_slice(),
            weights[5].s.as_slice(),
        ];
        let lns = [
            p.gain1.as_slice(),
            p.bias1.as_slice(),
            p.gain2.as_slice(),
            p.bias2.as_slice(),
        ];
        self.inner
            .infer(&b.gpu.queue, &b.gpu.device, scales, lns, x, into)
    }
}

impl Graph {
    pub(in crate::block::resident) fn raw_forward(
        &self,
        b: &Block<'_>,
        weights: [&ProjW; 6],
        p: &Params,
        x: &[f32],
        tape: bool,
        into: Option<&mut Vec<f32>>,
    ) -> Option<Vec<Vec<f32>>> {
        if tape || b.fresh.get() != 0b111111 {
            return None;
        }
        self.raw
            .as_ref()?
            .borrow_mut()
            .infer(b, self, weights, p, x, into)
    }
}
