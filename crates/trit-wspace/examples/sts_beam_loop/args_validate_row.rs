//! 行级结构编辑的参数约束。
use crate::cli::Args;
pub(crate) fn validate(args: &Args) {
    assert!(
        args.edit_space != "row" || args.guard_penalty == 0.0 && args.guard_margin_penalty == 0.0,
        "--edit-space row 暂不支持软惩罚"
    );
}
#[cfg(test)]
mod tests {
    use super::validate;
    use crate::cli::Args;
    #[test]
    fn row_edit_rejects_soft_penalty() {
        let mut args = Args::default();
        args.edit_space = "row".to_string();
        validate(&args);
        args.guard_penalty = 0.1;
        assert!(std::panic::catch_unwind(|| validate(&args)).is_err());
    }
}
