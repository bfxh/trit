//! `args_validate` 的参数约束单测。

use crate::args_validate::validate;
use crate::cli::Args;

fn base_args() -> Args {
    Args {
        pairs: "p.json".to_string(),
        safetensors: "m.safetensors".to_string(),
        query: "q".to_string(),
        threshold: 0.5,
        rounds: 8,
        beam_width: 4,
        horizon: 2,
        expand: 256,
        ranker: "policy".to_string(),
        train_ratio: 4,
        cv_folds: 0,
        seed: 7,
        episodes: 8000,
        policy_seed: 7,
        objective: "margin".to_string(),
        guard_keep: "off".to_string(),
        guard_penalty: 0.0,
        guard_margin_penalty: 0.0,
        guard_terminal_zero: false,
        eval_pairs: None,
        out: None,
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
