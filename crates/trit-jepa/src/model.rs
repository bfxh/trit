//! 最小三值 JEPA 组件：三值线性层（STE）、两层 MLP、EMA 目标编码器。
//!
//! 前向使用 absmean 风格的三值权重 `q∈{-1,0,1}` + 每行 `scale`；反向用
//! identity STE 更新 latent 权重与 scale；优化器复用 `trit-learn::opt::Adam`。

mod config;
mod jepa;
mod nn;

pub use config::{ReadoutCfg, RolloutCfg, TrainConfig};
pub use jepa::Jepa;
pub use nn::{LinearHead, Mlp, MlpOpt, SplitMix, TernaryLinear};

#[cfg(test)]
pub(crate) use jepa::{l2_norm_backward, l2_normalize};

#[cfg(test)]
mod tests;
