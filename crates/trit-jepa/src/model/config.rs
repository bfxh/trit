//! 训练超参数（`TrainConfig`）及其职责分组：基础训练 / rollout / 读出与跳跃器。

/// rollout 稳定化与正则化超参数。
#[derive(Clone, Debug)]
pub struct RolloutCfg {
    /// EMA 目标编码器衰减。
    pub ema_decay: f32,
    /// 方差下界 margin。
    pub var_margin: f32,
    /// 协方差（VICReg 去相关）项权重；0 关闭。
    pub cov_weight: f32,
    /// scheduled sampling 最大教师强制概率（按 epoch 线性升温）；0 关闭。
    pub scheduled_sampling: f32,
    /// rollout 课程学习：按 epoch 从短 horizon 逐步升到配置的 horizon。
    pub curriculum: bool,
    /// 残差预测器 `g(z) = z + mlp(z)`；0 关闭时保持旧行为。
    pub residual_predictor: bool,
    /// 长 horizon 指数衰减；0 时沿用旧的 `weight/(K-1)` 平均权重。
    pub horizon_decay: f32,
    /// 长 horizon 多项式衰减指数 p；0 关闭。
    pub horizon_power: f32,
    /// 是否对 encoder/predictor/target 的 latent 做 L2 单位归一化。
    pub latent_norm: bool,
}

/// 多 horizon 读出、固定读出与 jump16/jump32 跳跃器超参数。
#[derive(Clone, Debug)]
pub struct ReadoutCfg {
    /// 多 horizon 线性读出辅助损失权重。
    pub readout_weight: f32,
    /// 共享固定线性读出辅助损失权重。
    pub fixed_readout_weight: f32,
    /// 固定共享读出中 h>=16 项的额外权重倍数。
    pub fixed_readout_h16_scale: f32,
    /// 是否只在最后 25% epoch 才启用 `fixed_readout_h16_scale`。
    pub fixed_readout_tail_only: bool,
    /// 独立 h16 线性读出辅助损失权重。
    pub h16_readout_weight: f32,
    /// 独立 h16 跳跃预测器损失权重。
    pub jump16_weight: f32,
    /// 跳跃预测器对齐 target 空间固定一步读出的权重。
    pub jump16_readout_weight: f32,
    /// 跳跃预测器对齐主 rollout 一步读出的权重。
    pub jump16_main_readout_weight: f32,
    /// 跳跃预测器是否使用残差输出 `z0 + mlp(z0)`。
    pub jump16_residual: bool,
    /// 独立 h32 跳跃预测器损失权重。
    pub jump32_weight: f32,
    /// h32 跳跃器对齐 target 空间固定一步读出的权重。
    pub jump32_readout_weight: f32,
    /// h32 跳跃器对齐主 rollout 一步读出的权重。
    pub jump32_main_readout_weight: f32,
    /// h32 跳跃器是否使用残差输出 `z0 + mlp(z0)`。
    pub jump32_residual: bool,
}

/// 训练超参数。
#[derive(Clone, Debug)]
pub struct TrainConfig {
    /// 隐藏层宽度。
    pub hidden: usize,
    /// 潜空间维数。
    pub latent: usize,
    /// 训练轮数。
    pub epochs: usize,
    /// batch 大小。
    pub batch_size: usize,
    /// Adam 学习率。
    pub lr: f32,
    /// 方差防坍塌项权重。
    pub var_weight: f32,
    /// 初始化/打乱种子。
    pub seed: u64,
    /// rollout 稳定化与正则化配置。
    pub rollout: RolloutCfg,
    /// 读出与跳跃器配置。
    pub readout: ReadoutCfg,
}

impl TrainConfig {
    /// 面向小轨迹数据集的默认值。
    #[must_use]
    pub fn default_for(_input_dim: usize) -> Self {
        Self {
            hidden: 24,
            latent: 8,
            epochs: 80,
            batch_size: 64,
            lr: 0.01,
            var_weight: 1.0,
            seed: 0x5EED_1234_ABCD_0001,
            rollout: RolloutCfg {
                ema_decay: 0.99,
                var_margin: 0.5,
                cov_weight: 0.0,
                scheduled_sampling: 0.0,
                curriculum: false,
                residual_predictor: false,
                horizon_decay: 0.0,
                horizon_power: 0.0,
                latent_norm: false,
            },
            readout: ReadoutCfg {
                readout_weight: 0.0,
                fixed_readout_weight: 0.0,
                fixed_readout_h16_scale: 1.0,
                fixed_readout_tail_only: false,
                h16_readout_weight: 0.0,
                jump16_weight: 0.0,
                jump16_readout_weight: 0.0,
                jump16_main_readout_weight: 0.0,
                jump16_residual: false,
                jump32_weight: 0.0,
                jump32_readout_weight: 0.0,
                jump32_main_readout_weight: 0.0,
                jump32_residual: false,
            },
        }
    }
}
