//! Graph 的运行/尾段调度入口（从 graph.rs 拆出，给 W3 split-K 接入腾出行数预算）。

use super::Graph;
use super::epilogue::Epilogue;
use wgpu::{CommandEncoder, ComputePass};

impl Graph {
    pub(in crate::block::resident) fn scales(&self) -> &[wgpu::Buffer] {
        &self.scales
    }

    pub(super) fn run(&self, enc: &mut CommandEncoder, i: usize, tape: bool) {
        let (save, lean, groups) = &self.steps[i];
        let mut pass = enc.begin_compute_pass(&Default::default());
        pass.set_pipeline(&self.pipe);
        pass.set_bind_group(0, if tape { save } else { lean }, &[]);
        pass.dispatch_workgroups(*groups, 1, 1);
    }

    pub(super) fn run_direct_attn(&self, enc: &mut CommandEncoder) -> bool {
        let d = self.direct.as_ref();
        d.is_some_and(|d| self.qkv_epi.is_some() || d.encode(enc))
    }

    pub(super) fn run_ln2(&self, enc: &mut CommandEncoder) -> bool {
        self.ln2.as_ref().is_some_and(|l| l.encode(enc))
    }

    pub(super) fn encode_tail(&self, pass: &mut ComputePass<'_>, epi: &Epilogue) {
        epi.encode_in(pass, 4);
        if let Some(w3) = &self.w3_split {
            w3.encode_in(pass);
        } else {
            epi.encode_in(pass, 5);
        }
    }
}
