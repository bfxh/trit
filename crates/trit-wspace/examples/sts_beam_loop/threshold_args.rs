//! `--eval-thresholds` 与 `--expand` 的参数校验。

use crate::cli::Args;

const MAX_EXPAND: usize = 4096;

pub(super) fn validate(args: &Args) {
    assert!(
        args.expand == 0 || (1..=MAX_EXPAND).contains(&args.expand),
        "--expand 只支持 0（全候选）或 1..={MAX_EXPAND}"
    );
    validate_eval_thresholds(&args.eval_thresholds);
}

fn validate_eval_thresholds(values: &[f32]) {
    assert!(values.len() <= 64, "--eval-thresholds 最多 64 个阈值");
    for &threshold in values {
        assert!(
            threshold.is_finite() && threshold > 0.0 && threshold <= 1.0,
            "--eval-thresholds 必须在 (0, 1] 内"
        );
    }
}

#[cfg(test)]
mod tests {
    use super::validate_eval_thresholds;

    #[test]
    fn eval_thresholds_are_bounded() {
        validate_eval_thresholds(&[0.4, 0.5, 0.6]);
        assert!(std::panic::catch_unwind(|| validate_eval_thresholds(&[0.0])).is_err());
        assert!(std::panic::catch_unwind(|| validate_eval_thresholds(&[1.1])).is_err());
        assert!(std::panic::catch_unwind(|| validate_eval_thresholds(&[f32::NAN])).is_err());
    }
}
