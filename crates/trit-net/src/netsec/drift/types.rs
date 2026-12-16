//! 漂移门的数据形状（从 `drift.rs` 拆出，避免单文件越过职责面台账上限）。

use serde::{Deserialize, Serialize};

/// 校准报告里本门消费的字段（`calibrate --json` 的 `bands` 数组元素）。
#[derive(Debug, Clone, PartialEq, Deserialize)]
pub struct BandReading {
    /// 弃权带宽度（对账键）。
    pub band: f64,
    /// 误报率。
    pub fpr: f64,
    /// 检出率。
    pub tpr: f64,
    /// 弃权率。
    pub abstain: f64,
    /// 逐特征三值分布（`[False, Unknown, True]` 占比）。旧基线缺这个字段时
    /// 逐特征归因不可用，只做 band 级读数对账（见 [`DriftVerdict::feature_attribution`]）。
    #[serde(default)]
    pub feature_hist: Option<Vec<[f64; 3]>>,
}

/// 整份校准读数（只取 `bands`，其余字段忽略——向前兼容）。
#[derive(Debug, Clone, PartialEq, Deserialize)]
pub struct CalibrationReport {
    /// 逐 band 读数。
    pub bands: Vec<BandReading>,
}

/// 阈值配置；三个方向各自独立，负值/NaN 一律拒绝（fail-closed）。
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct DriftLimits {
    /// FPR 允许的最大上升。
    pub max_fpr_delta: f64,
    /// TPR 允许的最大下降。
    pub max_tpr_delta: f64,
    /// 弃权允许的最大上升。
    pub max_abstain_delta: f64,
    /// 单特征三值占比允许的最大变化（逐特征归因阈值）。
    pub max_feature_delta: f64,
    /// 是否要求基线必须带逐特征读数（`true` 时缺失即红；默认 `false` 仅标记不可用）。
    pub require_feature_hist: bool,
}

impl Default for DriftLimits {
    fn default() -> Self {
        Self {
            max_fpr_delta: 0.1,
            max_tpr_delta: 0.1,
            max_abstain_delta: 0.2,
            max_feature_delta: 0.1,
            require_feature_hist: false,
        }
    }
}

/// 单个特征的漂移条目（逐特征归因的输出）。
#[derive(Debug, Clone, PartialEq, Serialize)]
pub struct FeatureShift {
    /// 特征下标（对应 `flow::NAMES`）。
    pub feature: usize,
    /// 三值状态：`F` / `X` / `T`。
    pub state: &'static str,
    /// 当前占比 − 基线占比（绝对值超阈值才记录）。
    pub delta: f64,
}

/// 单个 band 的对账结果。
#[derive(Debug, Clone, PartialEq, Serialize)]
pub struct BandDelta {
    /// 弃权带宽度。
    pub band: f64,
    /// 当前 FPR − 基线 FPR（正 = 变坏）。
    pub dfpr: f64,
    /// 当前 TPR − 基线 TPR（负 = 变坏）。
    pub dtpr: f64,
    /// 当前弃权 − 基线弃权（正 = 变坏）。
    pub dabstain: f64,
    /// 触红的理由（空 = 该 band 绿）。
    pub reasons: Vec<String>,
    /// 逐特征超阈值的漂移（空 = 无特征级漂移；基线缺读数时也为空）。
    pub feature_shifts: Vec<FeatureShift>,
}

/// 漂移门的完整判决。
#[derive(Debug, Clone, PartialEq, Serialize)]
pub struct DriftVerdict {
    /// 总判决：`green` / `red`。
    pub verdict: &'static str,
    /// 逐 band 对账（按 band 升序）。
    pub bands: Vec<BandDelta>,
    /// 结构性红（缺 band / 多 band / 解析失败 / 阈值非法）的理由。
    pub structural: Vec<String>,
    /// 逐特征归因可用性：`ok`（基线与当前都带逐特征读数）/
    /// `unavailable`（基线或当前缺 `feature_hist`，只做 band 级对账）。
    pub feature_attribution: &'static str,
}
