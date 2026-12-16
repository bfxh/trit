//! 漂移门阈值参数解析（从 `mod.rs` 拆出，避免单文件越过职责面台账上限）。

use super::types::DriftLimits;

/// 解析一段漂移门阈值参数（从 `netsec_cli` 拆出）；返回首个非阈值参数下标。
/// 调用方按段循环，即可支持阈值与位置参数交错出现。
pub fn parse_limits(
    args: &[String],
    mut index: usize,
    limits: &mut DriftLimits,
) -> Result<usize, String> {
    while let Some(flag) = args.get(index) {
        match flag.as_str() {
            "--require-feature-hist" => limits.require_feature_hist = true,
            "--max-fpr-delta"
            | "--max-tpr-delta"
            | "--max-abstain-delta"
            | "--max-feature-delta" => {
                index += 1;
                let raw = args.get(index).ok_or_else(|| format!("{flag} 缺少参数"))?;
                let value: f64 = raw.parse().map_err(|_| format!("{flag} 不是数字"))?;
                match flag.as_str() {
                    "--max-fpr-delta" => limits.max_fpr_delta = value,
                    "--max-tpr-delta" => limits.max_tpr_delta = value,
                    "--max-feature-delta" => limits.max_feature_delta = value,
                    _ => limits.max_abstain_delta = value,
                }
            }
            other if other.starts_with("--") => return Err(format!("未知参数 {other}")),
            _ => break,
        }
        index += 1;
    }
    Ok(index)
}
