//! `sts_beam_loop` 报告的公共 JSON 构造。

use serde_json::{Map, Value, json};

use crate::cli::Args;
use crate::data::metrics;
use crate::search::State;

pub(crate) fn config(args: &Args, cv_folds: Option<usize>) -> Value {
    let mut map = Map::new();
    map.insert("rounds".to_string(), json!(args.rounds));
    map.insert("beam_width".to_string(), json!(args.beam_width));
    map.insert("horizon".to_string(), json!(args.horizon));
    map.insert("expand".to_string(), json!(args.expand));
    map.insert("ranker".to_string(), json!(args.ranker));
    map.insert("guard_keep".to_string(), json!(args.guard_keep));
    map.insert("guard_penalty".to_string(), json!(args.guard_penalty));
    map.insert(
        "guard_margin_penalty".to_string(),
        json!(args.guard_margin_penalty),
    );
    map.insert("train_ratio".to_string(), json!(args.train_ratio));
    if let Some(folds) = cv_folds {
        map.insert("cv_folds".to_string(), json!(folds));
    }
    map.insert("episodes".to_string(), json!(args.episodes));
    map.insert("policy_seed".to_string(), json!(args.policy_seed));
    Value::Object(map)
}

#[allow(clippy::too_many_arguments)]
pub(crate) fn round_entry(
    round: usize,
    applied: Vec<Value>,
    before_cost: f64,
    before_selection: f64,
    state: &State,
    evals: usize,
    rejects: usize,
    eval_sets: &[(&str, &[usize])],
    before_exact: &[bool],
    after_exact: &[bool],
    want: &[bool],
    round_ms: f64,
) -> Value {
    let mut entry = Map::new();
    entry.insert("round".to_string(), json!(round));
    entry.insert("edits".to_string(), Value::Array(applied));
    entry.insert("search_cost_before_fast".to_string(), json!(before_cost));
    entry.insert("search_cost_after_fast".to_string(), json!(state.cost));
    entry.insert(
        "search_selection_before_fast".to_string(),
        json!(before_selection),
    );
    entry.insert(
        "search_selection_after_fast".to_string(),
        json!(state.selection_cost),
    );
    entry.insert("search_wrong_after_fast".to_string(), json!(state.wrong));
    entry.insert("oracle_evals".to_string(), json!(evals));
    entry.insert("guard_rejects".to_string(), json!(rejects));
    entry.insert(
        "guard_regressions".to_string(),
        json!(state.guard_regressions),
    );
    entry.insert("guard_margin_risk".to_string(), json!(state.guard_risk));
    for &(label, indices) in eval_sets {
        let before = metrics(before_exact, want, indices);
        let after = metrics(after_exact, want, indices);
        let delta = after["wrong"].as_u64().unwrap_or(0) as i64
            - before["wrong"].as_u64().unwrap_or(0) as i64;
        entry.insert(label.to_string(), after);
        entry.insert(format!("{label}_wrong_delta"), json!(delta));
    }
    entry.insert("round_ms".to_string(), json!(round_ms));
    Value::Object(entry)
}
