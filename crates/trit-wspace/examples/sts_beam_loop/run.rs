//! `sts_beam_loop` 的单次搜索循环（单切分与 CV fold 共用）。

use std::time::Instant;

use crate::cli::Args;
use crate::data::{Loaded, judge};
use crate::policy::{Ranker, Rng};
use crate::report::round_entry;
use crate::search::{Ctx, State, initial_state, plan_round};
use serde_json::{Value, json};
use trit_wspace::learned::rl::RlPolicy;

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
        args.guard_penalty,
        args.guard_margin_penalty,
        args.guard_terminal_zero,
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
        let before_selection = state.selection_cost;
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
        if next.selection_cost >= before_selection - 1e-12 || next.steps.len() == before_steps {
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
        rounds.push(round_entry(
            round + 1,
            applied,
            before_cost,
            before_selection,
            &state,
            evals,
            rejects,
            eval_sets,
            &before_exact,
            &after_exact,
            &data.want,
            round_started.elapsed().as_secs_f64() * 1000.0,
        ));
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
