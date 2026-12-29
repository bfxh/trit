//! 多步 rollout 报告结构与 horizon 常量。

/// 固定评估的 rollout 步数。
pub const ROLLOUT_HORIZONS: [usize; 6] = [1, 2, 4, 8, 16, 32];

/// 多步 rollout 报告（所有 R² 都在归一化状态空间、测试集滑窗上计算）。
#[derive(Clone, Debug)]
pub struct RolloutReport {
    /// 预测步数。
    pub horizons: Vec<usize>,
    /// JEPA 递归潜空间 rollout：`z_h = g^h(e(x_t))`，用一步读出解码。
    pub jepa: Vec<f64>,
    /// JEPA 正式分支 rollout：h=16/32 在 validation 上比较主 predictor
    /// 与 jump16/jump32，赢者进入正式分支；其余 horizon 走主 predictor。
    /// 全部用同一个一步读出解码。
    pub jepa_branch: Vec<f64>,
    /// JEPA 主 rollout 的逐 horizon calibrated 读出：每个 horizon 在 train/val
    /// 上单独拟合岭读出（val 只用于选正则），test 评估；不使用测试集拟合。
    pub jepa_calibrated: Vec<f64>,
    /// validation 是否选择了 jump16 作为 h16 分支。
    pub branch_jump16: bool,
    /// validation 是否选择了 jump32 作为 h32 分支。
    pub branch_jump32: bool,
    /// JEPA 单步但有真实状态输入（teacher forcing），用于多步误差归因。
    pub jepa_teacher: Vec<f64>,
    /// 状态空间线性岭回归自回归：`x_{t+h} = A^h x_t`（A 在 train 拟合）。
    pub ridge_rollout: Vec<f64>,
    /// 常数 persist。
    pub persist: Vec<f64>,
    /// 初速度 linear-extrap：`x_t + h·(x_t - x_{t-1})`。
    pub linear_extrap: Vec<f64>,
}
