//! `args_validate` 的参数约束单测。

use crate::args_validate::validate;
use crate::cli::Args;

fn base_args() -> Args {
    Args {
        pairs: "p.json".to_string(),
        safetensors: "m.safetensors".to_string(),
        query: "q".to_string(),
        ..Args::default()
    }
}

#[test]
fn terminal_zero_and_eval_pairs_are_guarded() {
    let mut args = base_args();
    args.guard_keep = "train".to_string();
    args.guard_terminal_zero = true;
    validate(&args);
    args.guard_keep = "off".to_string();
    assert!(std::panic::catch_unwind(|| validate(&args)).is_err());
    let mut args = base_args();
    args.cv_folds = 5;
    args.eval_pairs = Some("eval.json".to_string());
    assert!(std::panic::catch_unwind(|| validate(&args)).is_err());
}

#[test]
fn edit_space_and_pair_pool_are_validated() {
    let mut args = base_args();
    args.guard_keep = "train".to_string();
    args.edit_space = "pair".to_string();
    args.guard_penalty = 0.1;
    assert!(std::panic::catch_unwind(|| validate(&args)).is_err());
    args.guard_penalty = 0.0;
    validate(&args);
    args.edit_space = "unknown".to_string();
    assert!(std::panic::catch_unwind(|| validate(&args)).is_err());
}
