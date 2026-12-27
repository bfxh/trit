//! `Net::state_key`：修补搜索去重用的无损状态键。
//!
//! 布局固定为：层数 `u64` 小端，随后每层依次写 `rows` `u64` 小端、`cols`
//! `u64` 小端、`resid` 一字节、逐 trit 的 `to_i8() as u8`（`-1 → 255`、`0 → 0`、
//! `1 → 1`）以及逐偏置的同编码。`scale` 属于正标量规范自由度，故意不写入。
//!
//! 由于每层字段宽度固定、trit 编码单射，键相等当且仅当层数、逐层形状、
//! `resid` 与三值权重/偏置逐位相同，不再有 64 位哈希碰撞误删状态的风险。

use super::super::Net;

impl Net {
    /// 无损行为状态键；与 `state_hash` 覆盖同一组行为字段，但无碰撞。
    #[must_use]
    pub fn state_key(&self) -> Vec<u8> {
        let mut out = Vec::new();
        out.extend_from_slice(&(self.layers.len() as u64).to_le_bytes());
        for layer in &self.layers {
            out.extend_from_slice(&(layer.rows as u64).to_le_bytes());
            out.extend_from_slice(&(layer.cols as u64).to_le_bytes());
            out.push(u8::from(layer.resid));
            out.extend(layer.trits.iter().map(|trit| trit.to_i8() as u8));
            out.extend(layer.bias.iter().map(|trit| trit.to_i8() as u8));
        }
        out
    }
}
