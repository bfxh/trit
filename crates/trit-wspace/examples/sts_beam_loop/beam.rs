//! `sts_beam_loop` 的束搜索规划器（支持单坐标、仅偏置与双坐标联合编辑）。
use std::cmp::Ordering;
use std::collections::BinaryHeap;

use crate::features::{Scored, top_candidates};
use crate::guard_soft;
use crate::math::{predicted_positive, sign};
use crate::policy::{Ranker, Rng};
use crate::search::{Action, Change, Ctx, State, apply_action, eval_candidate};
use trit_wspace::learned::rl::RlPolicy;

#[derive(Clone)]
struct Child {
    parent: usize,
    action: Action,
    score: f32,
    policy_sum: f32,
    cost: f64,
    steps: usize,
}

fn action_key(action: &Action) -> (usize, usize, i8, usize, usize, i8) {
    let first = action.first;
    let second = action.second.unwrap_or(first);
    (
        first.row, first.col, first.to, second.row, second.col, second.to,
    )
}

fn child_better(a: &Child, b: &Child) -> bool {
    match a.cost.total_cmp(&b.cost) {
        Ordering::Less => return true,
        Ordering::Greater => return false,
        Ordering::Equal => {}
    }
    match b.policy_sum.total_cmp(&a.policy_sum) {
        Ordering::Less => return true,
        Ordering::Greater => return false,
        Ordering::Equal => {}
    }
    match a.steps.cmp(&b.steps) {
        Ordering::Less => return true,
        Ordering::Greater => return false,
        Ordering::Equal => {}
    }
    (a.parent, action_key(&a.action)) < (b.parent, action_key(&b.action))
}

fn child_cmp(a: &Child, b: &Child) -> Ordering {
    if child_better(a, b) {
        Ordering::Less
    } else if child_better(b, a) {
        Ordering::Greater
    } else {
        Ordering::Equal
    }
}

struct WorstChild(Child);

impl PartialEq for WorstChild {
    fn eq(&self, other: &Self) -> bool {
        child_cmp(&self.0, &other.0) == Ordering::Equal
    }
}
impl Eq for WorstChild {}
impl Ord for WorstChild {
    fn cmp(&self, other: &Self) -> Ordering {
        child_cmp(&other.0, &self.0)
    }
}
impl PartialOrd for WorstChild {
    fn partial_cmp(&self, other: &Self) -> Option<Ordering> {
        Some(self.cmp(other))
    }
}

fn cutoff_of(heap: &BinaryHeap<WorstChild>, beam_width: usize) -> f64 {
    if heap.len() < beam_width {
        f64::INFINITY
    } else {
        heap.peek().map_or(f64::INFINITY, |worst| worst.0.cost)
    }
}

fn push_child(heap: &mut BinaryHeap<WorstChild>, beam_width: usize, child: Child) {
    if heap.len() < beam_width {
        heap.push(WorstChild(child));
    } else if let Some(worst) = heap.peek()
        && child_better(&child, &worst.0)
    {
        heap.pop();
        heap.push(WorstChild(child));
    }
}

#[allow(clippy::too_many_arguments)]
fn pair_terms(
    state: &State,
    ctx: &Ctx,
    first: Change,
    second: Change,
    a: usize,
    b: usize,
    base_dot: i64,
    base_na: i64,
    base_nb: i64,
) -> (i64, i64, i64) {
    let width = ctx.width;
    let d1 = i32::from(first.to - first.from);
    let d2 = i32::from(second.to - second.from);
    if first.row == second.row {
        let row = first.row;
        let pa = state.pre[a * width + row];
        let pb = state.pre[b * width + row];
        let oa = sign(pa);
        let ob = sign(pb);
        let na =
            sign(pa + d1 * i32::from(ctx.xi[a][first.col]) + d2 * i32::from(ctx.xi[a][second.col]));
        let nb =
            sign(pb + d1 * i32::from(ctx.xi[b][first.col]) + d2 * i32::from(ctx.xi[b][second.col]));
        let ndot = base_dot - i64::from(oa * ob) + i64::from(na * nb);
        let nna = base_na - i64::from(oa * oa) + i64::from(na * na);
        let nnb = base_nb - i64::from(ob * ob) + i64::from(nb * nb);
        return (ndot, nna, nnb);
    }
    let r1 = first.row;
    let r2 = second.row;
    let o1a = sign(state.pre[a * width + r1]);
    let o1b = sign(state.pre[b * width + r1]);
    let o2a = sign(state.pre[a * width + r2]);
    let o2b = sign(state.pre[b * width + r2]);
    let n1a = sign(state.pre[a * width + r1] + d1 * i32::from(ctx.xi[a][first.col]));
    let n1b = sign(state.pre[b * width + r1] + d1 * i32::from(ctx.xi[b][first.col]));
    let n2a = sign(state.pre[a * width + r2] + d2 * i32::from(ctx.xi[a][second.col]));
    let n2b = sign(state.pre[b * width + r2] + d2 * i32::from(ctx.xi[b][second.col]));
    let ndot = base_dot - i64::from(o1a * o1b) + i64::from(n1a * n1b) - i64::from(o2a * o2b)
        + i64::from(n2a * n2b);
    let nna = base_na - i64::from(o1a * o1a) + i64::from(n1a * n1a) - i64::from(o2a * o2a)
        + i64::from(n2a * n2a);
    let nnb = base_nb - i64::from(o1b * o1b) + i64::from(n1b * n1b) - i64::from(o2b * o2b)
        + i64::from(n2b * n2b);
    (ndot, nna, nnb)
}

fn eval_pair_cost(state: &State, ctx: &Ctx, first: Change, second: Change, cutoff: f64) -> f64 {
    let mut cost = 0.0f64;
    for (k, &(a, b, _)) in ctx.tr_pairs.iter().enumerate() {
        let (ndot, nna, nnb) = pair_terms(
            state,
            ctx,
            first,
            second,
            a,
            b,
            state.dots[k],
            state.na2[k],
            state.nb2[k],
        );
        if ctx.misclass {
            if predicted_positive(ndot, nna, nnb, ctx.threshold_sq) != ctx.train_want[k] {
                cost += 1.0;
            }
        } else {
            cost += ctx.pair_cost(k, ndot, nna, nnb);
        }
        if cost > cutoff {
            return cost;
        }
    }
    cost
}

fn pair_guard_allows(state: &State, ctx: &Ctx, first: Change, second: Change) -> bool {
    for (k, &(a, b, want)) in state.guard.pairs.iter().enumerate() {
        let (ndot, nna, nnb) = pair_terms(
            state,
            ctx,
            first,
            second,
            a,
            b,
            state.guard.dots[k],
            state.guard.na2[k],
            state.guard.nb2[k],
        );
        if predicted_positive(ndot, nna, nnb, state.guard.threshold_sq) != want {
            return false;
        }
    }
    true
}

fn single_action(state: &State, ctx: &Ctx, cand: Scored) -> Action {
    let old = ctx.old_value(&state.net, cand.row, cand.col);
    Action {
        first: Change {
            row: cand.row,
            col: cand.col,
            from: old,
            to: cand.new,
            bias: cand.col == ctx.cols,
        },
        second: None,
    }
}

fn pair_action(state: &State, ctx: &Ctx, first: Scored, second: Scored) -> (Change, Change) {
    let old_first = ctx.old_value(&state.net, first.row, first.col);
    let old_second = ctx.old_value(&state.net, second.row, second.col);
    (
        Change {
            row: first.row,
            col: first.col,
            from: old_first,
            to: first.new,
            bias: false,
        },
        Change {
            row: second.row,
            col: second.col,
            from: old_second,
            to: second.new,
            bias: false,
        },
    )
}

#[allow(clippy::too_many_arguments)]
pub(crate) fn plan_round(
    start: &State,
    ctx: &Ctx,
    policy: &RlPolicy,
    ranker: Ranker,
    rng: &mut Rng,
    beam_width: usize,
    horizon: usize,
    expand: usize,
    guard: bool,
) -> (State, usize, usize) {
    let pair_mode = ctx.pair_pool > 0;
    let candidate_limit = if pair_mode { ctx.pair_pool } else { expand };
    let mut frontier = vec![start.clone()];
    let mut best = start.clone();
    let mut oracle_evals = 0usize;
    let mut guard_rejects = 0usize;
    let mut depth = 0usize;
    while depth < horizon && best.selection_cost > 1e-12 {
        let mut heap: BinaryHeap<WorstChild> = BinaryHeap::with_capacity(beam_width + 1);
        let mut seen = false;
        for (parent_index, state) in frontier.iter().enumerate() {
            let candidates = top_candidates(state, ctx, policy, ranker, rng, candidate_limit);
            if pair_mode {
                for i in 0..candidates.len() {
                    for j in (i + 1)..candidates.len() {
                        let first_cand = candidates[i];
                        let second_cand = candidates[j];
                        if first_cand.row == second_cand.row && first_cand.col == second_cand.col {
                            continue;
                        }
                        let (first, second) = pair_action(state, ctx, first_cand, second_cand);
                        if guard && !pair_guard_allows(state, ctx, first, second) {
                            guard_rejects += 1;
                            continue;
                        }
                        let cutoff = cutoff_of(&heap, beam_width);
                        let fit_cost = eval_pair_cost(state, ctx, first, second, cutoff);
                        oracle_evals += 1;
                        if fit_cost > cutoff {
                            continue;
                        }
                        let cost = ctx.selection_cost(fit_cost, 0, state.guard_risk);
                        if cost > cutoff {
                            continue;
                        }
                        let score = first_cand.score + second_cand.score;
                        let child = Child {
                            parent: parent_index,
                            action: Action {
                                first,
                                second: Some(second),
                            },
                            score,
                            policy_sum: state.policy_sum + score,
                            cost,
                            steps: state.steps.len() + 1,
                        };
                        seen = true;
                        push_child(&mut heap, beam_width, child);
                    }
                }
                continue;
            }
            for cand in candidates {
                let score = cand.score;
                let action = single_action(state, ctx, cand);
                let change = action.first;
                let mut guard_regressions = 0usize;
                let mut guard_risk = state.guard_risk;
                if guard {
                    let delta = i32::from(change.to - change.from);
                    if ctx.soft_guard() {
                        (guard_regressions, guard_risk) = guard_soft::soft_terms_after(
                            &state.guard,
                            state.guard_risk,
                            &state.pre,
                            &ctx.xi,
                            ctx.width,
                            change.row,
                            change.col,
                            delta,
                        );
                    } else if !state.guard.allows(
                        &state.pre, &ctx.xi, ctx.width, change.row, change.col, delta,
                    ) {
                        guard_rejects += 1;
                        continue;
                    }
                }
                let cutoff = cutoff_of(&heap, beam_width);
                let fit_cost =
                    eval_candidate(state, ctx, change.row, change.col, change.to, cutoff);
                oracle_evals += 1;
                if fit_cost > cutoff {
                    continue;
                }
                let cost = ctx.selection_cost(fit_cost, guard_regressions, guard_risk);
                if cost > cutoff {
                    continue;
                }
                let child = Child {
                    parent: parent_index,
                    action,
                    score,
                    policy_sum: state.policy_sum + score,
                    cost,
                    steps: state.steps.len() + 1,
                };
                seen = true;
                push_child(&mut heap, beam_width, child);
            }
        }
        if !seen || heap.is_empty() {
            break;
        }
        let mut children: Vec<Child> = heap.into_iter().map(|item| item.0).collect();
        children.sort_by(child_cmp);
        let mut next = Vec::with_capacity(children.len());
        for child in &children {
            let state = apply_action(&frontier[child.parent], child.action, child.score, ctx);
            if ctx.leaf_allowed(&state) && child_better_state(&state, &best) {
                best = state.clone();
            }
            next.push(state);
        }
        frontier = next;
        depth += 1;
    }
    (best, oracle_evals, guard_rejects)
}

fn child_better_state(a: &State, b: &State) -> bool {
    match a.selection_cost.total_cmp(&b.selection_cost) {
        Ordering::Less => return true,
        Ordering::Greater => return false,
        Ordering::Equal => {}
    }
    match b.policy_sum.total_cmp(&a.policy_sum) {
        Ordering::Less => return true,
        Ordering::Greater => return false,
        Ordering::Equal => {}
    }
    a.steps.len() < b.steps.len()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::search::initial_state;
    use trit_wspace::Net;

    fn change(state: &State, ctx: &Ctx, row: usize, col: usize, to: i8) -> Change {
        let from = ctx.old_value(&state.net, row, col);
        Change {
            row,
            col,
            from,
            to: if to == from { -from } else { to },
            bias: false,
        }
    }

    #[test]
    fn pair_cost_matches_applied_state_for_same_and_distinct_rows() {
        let net = Net::random(&[4, 4], 7).expect("net");
        let xi = vec![
            vec![1, 0, -1, 0],
            vec![0, 1, 0, -1],
            vec![1, -1, 1, 0],
            vec![-1, 0, 0, 1],
        ];
        let pairs = vec![(0, 1, true), (1, 2, false), (2, 3, true), (0, 3, false)];
        let want: Vec<bool> = pairs.iter().map(|pair| pair.2).collect();
        let ctx = Ctx::new(
            xi,
            pairs,
            want,
            &[0, 1, 2, 3],
            4,
            4,
            0.5,
            "margin",
            0.05,
            &net,
            Vec::new(),
            0.0,
            0.0,
            false,
            "weights",
            0,
        );
        let state = initial_state(net, &ctx);
        let c1 = change(&state, &ctx, 0, 1, 1);
        let c2 = change(&state, &ctx, 2, 3, -1);
        let c3 = change(&state, &ctx, 0, 2, -1);
        for (first, second) in [(c1, c2), (c1, c3)] {
            let expected = eval_pair_cost(&state, &ctx, first, second, f64::INFINITY);
            let out = apply_action(
                &state,
                Action {
                    first,
                    second: Some(second),
                },
                0.0,
                &ctx,
            );
            assert!((expected - out.cost).abs() < 1e-9);
            assert_eq!(out.steps.last().expect("step").changes.len(), 2);
        }
    }
}
