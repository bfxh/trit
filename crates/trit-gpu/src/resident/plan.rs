use super::Graph;
use crate::block::Block;
use wgpu::{Buffer, CommandEncoder};

impl Graph {
    pub(in crate::block::resident) fn encode_graph(
        &self,
        enc: &mut CommandEncoder,
        b: &Block<'_>,
        weights: [(&Buffer, &Buffer); 6],
        tape: bool,
    ) {
        let plans: [_; 6] = std::array::from_fn(|i| &b.proj[i].fwd);
        let fresh = b.fresh.get();
        let quant = |i: usize, enc: &mut CommandEncoder| {
            let w = weights[i];
            if fresh & (1 << i) == 0 {
                b.proj[i].qb.encode(enc, w.0, w.1);
            }
        };
        let fused = b
            .fused
            .get_or_init(|| crate::block::fused::FusedPlan::new(b));
        let parts = match (&self.qkv_epi, &self.direct, &self.ln2, &self.epi) {
            (Some(q), Some(d), Some(l), Some(e)) if !tape => Some((q, d, l, e)),
            _ => None,
        };
        if let Some((qkv, direct, ln2, epi)) = parts {
            for i in 0..6 {
                quant(i, enc);
            }
            let mut pass = enc.begin_compute_pass(&Default::default());
            fused.encode_ln1_in(&mut pass, false);
            qkv.encode_in(&mut pass);
            direct.encode_in(&mut pass);
            plans[3].encode_tiled64x32_in(&mut pass, &self.gemm);
            ln2.encode_in(&mut pass);
            epi.encode_in(&mut pass, 4);
            epi.encode_in(&mut pass, 5);
            return;
        }
        fused.encode_ln1(enc, tape);
        self.copy_qkv_acts(enc, &plans, tape);
        for (i, &plan) in plans.iter().enumerate().take(3) {
            quant(i, enc);
            self.encode_project(enc, i, plan, tape);
        }
        self.run_qkv(enc, tape);
        if tape || !self.run_direct_attn(enc) {
            fused.encode_attn(enc, &b.attn);
            self.run(enc, 0, tape);
        }
        quant(3, enc);
        self.encode_project(enc, 3, plans[3], tape);
        if tape || !self.run_ln2(enc) {
            self.run(enc, 1, tape);
            fused.encode_ln2(enc, tape);
        }
        quant(4, enc);
        self.encode_project(enc, 4, plans[4], tape);
        self.run_tail(enc, 2, tape);
        quant(5, enc);
        self.encode_project(enc, 5, plans[5], tape);
        self.run_tail(enc, 3, tape);
    }
}
