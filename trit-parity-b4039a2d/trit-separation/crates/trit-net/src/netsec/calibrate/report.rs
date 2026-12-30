//! 单个弃权带的读数（从 `calibrate.rs` 拆出，避免单文件越过职责面台账上限）。

/// 单个弃权带的读数。
#[derive(Debug, Clone)]
pub struct BandReport {
    /// 弃权带宽度。
    pub band: f64,
    /// 判 `X` 的分位下界。
    pub low_q: f64,
    /// 判 `X` 的分位上界。
    pub high_q: f64,
    /// 训练集样本数。
    pub train: usize,
    /// 测试集样本数。
    pub test: usize,
    /// 测试集攻击样本数。
    pub attack: usize,
    /// 给出确定结论的比例。
    pub coverage: f64,
    /// 弃权比例。
    pub abstain: f64,
    /// 已判样本里的误报率。
    pub fpr: f64,
    /// 已判攻击里的检出率。
    pub tpr: f64,
    /// 已判阳性里的精确率。
    pub precision: f64,
    /// 已判样本的准确率。
    pub accuracy: f64,
    /// 真阳性。
    pub tp: usize,
    /// 假阳性。
    pub fp: usize,
    /// 真阴性。
    pub tn: usize,
    /// 假阴性（判成良性）。
    pub fn_: usize,
    /// 攻击样本的弃权率。
    pub attack_abstain: f64,
    /// 良性样本的弃权率。
    pub benign_abstain: f64,
    /// 训练集最后一轮的全批损失。
    pub train_loss: f64,
    /// 导出后的三值模型在训练集上的精度。
    pub train_accuracy: f64,
    /// 影子（未量化）模型在训练集上的精度。
    pub shadow_accuracy: f64,
    /// 逐特征三值分布：`feature_hist[i] = [False 占比, Unknown 占比, True 占比]`。
    ///
    /// 这是漂移门的**逐特征归因**输入：band 级读数（FPR/TPR/弃权）只说明"变坏了"，
    /// 这里才能指向"哪个特征的三值分布漂了"。分母是该 band 的测试样本数。
    pub feature_hist: Vec<[f64; 3]>,
}
