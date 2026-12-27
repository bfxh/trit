//! 推理入口：复用输出缓冲的 `infer_into` 与带 tape 的 `resident_forward`。

use crate::block::{Block, Fwd, Params};

impl Block<'_> {
    /// 复用调用方输出缓冲的推理快路径：稳态不再为 256KB 输出分配/缺页。
    pub fn infer_into(&self, x: &[f32], p: &Params, out: &mut Vec<f32>) {
        if self.resident_into(x, p, false, Some(out)).is_some() {
            return;
        }
        *out = self.forward_impl(x, p, None).y;
    }

    pub(crate) fn resident_forward(&self, x: &[f32], p: &Params) -> Option<Fwd> {
        let [
            ln1,
            q_pre,
            k_pre,
            v_pre,
            attn,
            o_pre,
            x1,
            ln2,
            f1_pre,
            h,
            f3_pre,
            ffn,
            y,
        ] = self.resident(x, p, true)?.try_into().ok()?;
        Some(Fwd {
            ln1,
            q_pre,
            k_pre,
            v_pre,
            attn,
            o_pre,
            x1,
            ln2,
            f1_pre,
            h,
            f3_pre,
            ffn,
            y,
        })
    }
}
