//! `Layer` 的只读访问与撤销专用写回（从 `net.rs` 拆出，控制单文件行数）。

use super::Layer;

impl Layer {
    /// 原始 f32 偏置；空表示没有保存幅度。
    #[must_use]
    pub fn bias_f32(&self) -> &[f32] {
        &self.bias_f32
    }

    /// 每行 scale。
    #[must_use]
    pub fn scales(&self) -> &[f32] {
        &self.scales
    }

    /// 撤销专用：写回被 [`Layer::set_bias`] 清掉的原始 f32 偏置。
    /// 值来自同一层此前的 `bias_f32`，因此已经过有限性校验。
    pub(crate) fn restore_bias_f32(&mut self, values: Vec<f32>) {
        self.bias_f32 = values;
    }
}
