pub(crate) use crate::args_parse::args_parse_gen::structural_args::config;
use crate::data::metrics;
use crate::search::State;
use serde_json::{Map, Value, json};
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
    let mut put = |key: &str, value: Value| {
        entry.insert(key.to_string(), value);
    };
    put("round", json!(round));
    put("edits", Value::Array(applied));
    put("search_cost_before_fast", json!(before_cost));
    put("search_cost_after_fast", json!(state.cost));
    put("search_selection_before_fast", json!(before_selection));
    put("search_selection_after_fast", json!(state.selection_cost));
    put("search_wrong_after_fast", json!(state.wrong));
    put("oracle_evals", json!(evals));
    put("guard_rejects", json!(rejects));
    put("guard_regressions", json!(state.guard_regressions));
    put("guard_margin_risk", json!(state.guard_risk));
    for &(label, indices) in eval_sets {
        let before = metrics(before_exact, want, indices);
        let after = metrics(after_exact, want, indices);
        let delta = after["wrong"].as_u64().unwrap_or(0) as i64
            - before["wrong"].as_u64().unwrap_or(0) as i64;
        put(label, after);
        put(&format!("{label}_wrong_delta"), json!(delta));
    }
    put("round_ms", json!(round_ms));
    Value::Object(entry)
}
