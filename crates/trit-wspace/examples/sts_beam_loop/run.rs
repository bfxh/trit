//! `sts_beam_loop` 的单次搜索循环（单切分与 CV fold 共用）。

use std::time::Instant;

use serde_json::{Map, Value, json};
use trit_wspace::learned::rl::RlPolicy;

use crate::cli::Args;
use crate::data::{Loaded, judge, metrics};
use crate::policy::{Ranker, Rng};
use crate::search::{Ctx, State, initial_state, plan_round};

pub(crate) struct RunOutcome {
    pub(crate) state: State,
    pub(crate) rounds: Vec<Value>,
    pub(crate) base_cost: f64,
    pub(crate) base_wrong: usize,
    pub(crate) base_guard_regressions: usize,
    pub(crate) oracle_evals: usize,
    pub(crate) guard_rejects: usize,
    pub(crate) final_pred: Vec<bool>,
}

#[allow(clippy::too_many_arguments)]
pub(crate) fn run_search(
    data: &Loaded,
    args: &Args,
    policy: &RlPolicy,
    ranker: Ranker,
    search_rng: &mut Rng,
    objective: &[usize],
    guard_pairs: Vec<(usize, usize, bool)>,
    eval_sets: &[(&str, &[usize])],
) -> RunOutcome {
    let ctx = Ctx::new(
        data.xi.clone(),
        data.pairs.clone(),
        data.want.clone(),
        objective,
        data.rows,
        data.cols,
        args.threshold,
        &args.objective,
        &data.base_net,
        guard_pairs,
    );
    let mut state = initial_state(data.base_net.clone(), &ctx);
    let base_cost = state.cost;
    let base_wrong = state.wrong;
    let base_guard_regressions = state.guard_regressions;
    let mut oracle_evals = 0usize;
    let mut guard_rejects = 0usize;
    let mut before_exact = data.base_pred.clone();
    let mut rounds = Vec::new();
    for round in 0..args.rounds {
        let round_started = Instant::now();
        let before_steps = state.steps.len();
        let before_cost = state.cost;
        let (next, evals, rejects) = plan_round(
            &state,
            &ctx,
            policy,
            ranker,
            search_rng,
            args.beam_width,
            args.horizon,
            args.expand,
            args.guard_keep != "off",
        );
        oracle_evals += evals;
        guard_rejects += rejects;
        if next.cost >= before_cost - 1e-12 || next.steps.len() == before_steps {
            break;
        }
        let applied: Vec<Value> = next.steps[before_steps..]
            .iter()
            .map(|step| {
                json!({
                    "row": step.row,
                    "col": step.col,
                    "from": step.from,
                    "to": step.to,
                    "policy_score": step.score,
                })
            })
            .collect();
        state = next;
        let after_exact = judge(&state.net, &data.pairs, &data.sentences, args.threshold);
        let mut entry = Map::new();
        entry.insert("round".to_string(), json!(round + 1));
        entry.insert("edits".to_string(), Value::Array(applied));
        entry.insert("search_cost_before_fast".to_string(), json!(before_cost));
        entry.insert("search_cost_after_fast".to_string(), json!(state.cost));
        entry.insert("search_wrong_after_fast".to_string(), json!(state.wrong));
        entry.insert("oracle_evals".to_string(), json!(evals));
        entry.insert("guard_rejects".to_string(), json!(rejects));
        entry.insert(
            "guard_regressions".to_string(),
            json!(state.guard_regressions),
        );
        for &(label, indices) in eval_sets {
            let before = metrics(&before_exact, &data.want, indices);
            let after = metrics(&after_exact, &data.want, indices);
            let delta = after["wrong"].as_u64().unwrap_or(0) as i64
                - before["wrong"].as_u64().unwrap_or(0) as i64;
            entry.insert(label.to_string(), after);
            entry.insert(format!("{label}_wrong_delta"), json!(delta));
        }
        entry.insert(
            "round_ms".to_string(),
            json!(round_started.elapsed().as_secs_f64() * 1000.0),
        );
        rounds.push(Value::Object(entry));
        before_exact = after_exact;
    }
    let final_pred = judge(&state.net, &data.pairs, &data.sentences, args.threshold);
    RunOutcome {
        state,
        rounds,
        base_cost,
        base_wrong,
        base_guard_regressions,
        oracle_evals,
        guard_rejects,
        final_pred,
    }
}
