//! `sts_beam_loop` 的束搜索实现（特征映射/候选预筛在 `features.rs`）。

use std::cmp::Ordering;
use std::collections::BinaryHeap;

use crate::features::top_candidates;
use crate::guard::GuardSet;
use crate::guard_soft;
use crate::math::{predicted_positive, sign};
use crate::policy::{Ranker, Rng};
use trit_wspace::learned::rl::RlPolicy;
use trit_wspace::{Edit, Net, Patch, Trit};
fn apply_weights(net: &mut Net, edit: Edit) {
    Patch::new(vec![edit]).apply(net).expect("apply");
}
pub(crate) struct Ctx {
    pub(crate) xi: Vec<Vec<i8>>,
    pub(crate) tr_pairs: Vec<(usize, usize, bool)>,
    pub(crate) train_want: Vec<bool>,
    pub(crate) nsent: usize,
    pub(crate) rows: usize,
    pub(crate) cols: usize,
    pub(crate) width: usize,
    pub(crate) threshold_sq: f64,
    pub(crate) margin_target: f64,
    pub(crate) misclass: bool,
    pub(crate) feat_sents: Vec<usize>,
    pub(crate) col_mean: Vec<f32>,
    pub(crate) col_nonzero: Vec<f32>,
    pub(crate) bias: Vec<i8>,
    pub(crate) row_scale: Vec<f32>,
    guard_pairs: Vec<(usize, usize, bool)>,
    guard_penalty: f64,
    guard_margin_penalty: f64,
    guard_terminal_zero: bool,
}
impl Ctx {
    #[allow(clippy::too_many_arguments)]
    pub(crate) fn new(
        xi: Vec<Vec<i8>>,
        pairs: Vec<(usize, usize, bool)>,
        want: Vec<bool>,
        train: &[usize],
        rows: usize,
        cols: usize,
        threshold: f32,
        objective: &str,
        base_net: &Net,
        guard_pairs: Vec<(usize, usize, bool)>,
        guard_penalty: f64,
        guard_margin_penalty: f64,
        guard_terminal_zero: bool,
    ) -> Self {
        let tr_pairs: Vec<_> = train.iter().map(|&index| pairs[index]).collect();
        let train_want: Vec<_> = train.iter().map(|&index| want[index]).collect();
        let mut feat_sents: Vec<usize> = tr_pairs.iter().flat_map(|&(a, b, _)| [a, b]).collect();
        feat_sents.sort_unstable();
        feat_sents.dedup();
        let nsent = xi.len();
        let layer = &base_net.layers()[0];
        let bias: Vec<i8> = (0..rows)
            .map(|row| layer.bias_trit(row).expect("bias").to_i8())
            .collect();
        let scales: Vec<f32> = (0..rows)
            .map(|row| layer.scale(row).expect("scale"))
            .collect();
        let mean = scales.iter().sum::<f32>() / scales.len().max(1) as f32;
        let global = if mean.is_finite() && mean > 0.0 {
            mean
        } else {
            1.0
        };
        let row_scale: Vec<f32> = scales.iter().map(|scale| scale / global).collect();
        let mut sum = vec![0i64; cols];
        let mut nonzero = vec![0usize; cols];
        for &s in &feat_sents {
            for (col, value) in xi[s].iter().enumerate() {
                sum[col] += i64::from(*value);
                nonzero[col] += usize::from(*value != 0);
            }
        }
        let n = feat_sents.len().max(1) as f64;
        let col_mean: Vec<f32> = sum.iter().map(|raw| (*raw as f64 / n) as f32).collect();
        let col_nonzero: Vec<f32> = nonzero
            .iter()
            .map(|count| *count as f32 / n as f32)
            .collect();
        let t2 = f64::from(threshold) * f64::from(threshold);
        Self {
            xi,
            tr_pairs,
            train_want,
            nsent,
            rows,
            cols,
            width: rows,
            threshold_sq: t2,
            margin_target: f64::from(threshold) + 0.05,
            misclass: objective == "misclass",
            feat_sents,
            col_mean,
            col_nonzero,
            bias,
            row_scale,
            guard_pairs,
            guard_penalty,
            guard_margin_penalty,
            guard_terminal_zero,
        }
    }
    fn soft_guard(&self) -> bool {
        guard_soft::soft_enabled(self.guard_penalty, self.guard_margin_penalty)
    }
    fn leaf_allowed(&self, state: &State) -> bool {
        !self.guard_terminal_zero || state.guard_regressions == 0
    }
    fn selection_cost(&self, fit_cost: f64, guard_regressions: usize, guard_risk: f64) -> f64 {
        guard_soft::selection_cost(
            fit_cost,
            guard_regressions,
            guard_risk,
            self.guard_penalty,
            self.guard_margin_penalty,
        )
    }

    fn pair_cost(&self, k: usize, ndot: i64, nna: i64, nnb: i64) -> f64 {
        let denom = ((nna as f64) * (nnb as f64)).sqrt();
        let signed = if self.train_want[k] {
            ndot as f64
        } else {
            -(ndot as f64)
        };
        (self.margin_target - signed / denom).max(0.0)
    }

    fn count_wrong(&self, dots: &[i64], na2: &[i64], nb2: &[i64]) -> usize {
        let mut wrong = 0usize;
        for k in 0..dots.len() {
            if predicted_positive(dots[k], na2[k], nb2[k], self.threshold_sq) != self.train_want[k]
            {
                wrong += 1;
            }
        }
        wrong
    }

    fn total_cost(&self, dots: &[i64], na2: &[i64], nb2: &[i64]) -> f64 {
        if self.misclass {
            self.count_wrong(dots, na2, nb2) as f64
        } else {
            (0..dots.len())
                .map(|k| self.pair_cost(k, dots[k], na2[k], nb2[k]))
                .sum()
        }
    }
}

#[derive(Clone)]
pub(crate) struct Step {
    pub(crate) row: usize,
    pub(crate) col: usize,
    pub(crate) from: i8,
    pub(crate) to: i8,
    pub(crate) score: f32,
}

#[derive(Clone)]
pub(crate) struct State {
    pub(crate) net: Net,
    pub(crate) pre: Vec<i32>,
    pub(crate) dots: Vec<i64>,
    pub(crate) na2: Vec<i64>,
    pub(crate) nb2: Vec<i64>,
    pub(crate) cost: f64,
    pub(crate) selection_cost: f64,
    pub(crate) wrong: usize,
    pub(crate) steps: Vec<Step>,
    pub(crate) policy_sum: f32,
    pub(crate) guard: GuardSet,
    pub(crate) guard_regressions: usize,
    pub(crate) guard_risk: f64,
}

pub(crate) fn initial_state(net: Net, ctx: &Ctx) -> State {
    let width = ctx.width;
    let layer = &net.layers()[0];
    let mut pre = vec![0i32; ctx.nsent * width];
    for (s, input) in ctx.xi.iter().enumerate() {
        for row in 0..ctx.rows {
            let mut sum = i32::from(ctx.bias[row]);
            for (col, value) in input.iter().enumerate().take(ctx.cols) {
                sum += i32::from(*value) * i32::from(layer.trit(row, col).expect("trit").to_i8());
            }
            pre[s * width + row] = sum;
        }
    }
    let mut dots = vec![0i64; ctx.tr_pairs.len()];
    let mut na2 = vec![0i64; ctx.tr_pairs.len()];
    let mut nb2 = vec![0i64; ctx.tr_pairs.len()];
    for (k, &(a, b, _)) in ctx.tr_pairs.iter().enumerate() {
        let (mut d, mut na, mut nb) = (0i64, 0i64, 0i64);
        for row in 0..width {
            let x = i64::from(sign(pre[a * width + row]));
            let y = i64::from(sign(pre[b * width + row]));
            d += x * y;
            na += x * x;
            nb += y * y;
        }
        dots[k] = d;
        na2[k] = na;
        nb2[k] = nb;
    }
    let wrong = ctx.count_wrong(&dots, &na2, &nb2);
    let cost = ctx.total_cost(&dots, &na2, &nb2);
    let guard = GuardSet::new(ctx.guard_pairs.clone(), &pre, width, ctx.threshold_sq);
    let guard_regressions = guard.regressions();
    let guard_risk = guard_soft::risk_sum(&guard);
    let selection_cost = ctx.selection_cost(cost, guard_regressions, guard_risk);
    State {
        net,
        pre,
        dots,
        na2,
        nb2,
        cost,
        selection_cost,
        wrong,
        steps: Vec::new(),
        policy_sum: 0.0,
        guard,
        guard_regressions,
        guard_risk,
    }
}

fn eval_candidate(state: &State, ctx: &Ctx, row: usize, col: usize, new: i8, cutoff: f64) -> f64 {
    let old = state.net.layers()[0].trit(row, col).expect("trit").to_i8();
    let delta = i32::from(new - old);
    let mut cost = 0.0f64;
    for (k, &(a, b, _)) in ctx.tr_pairs.iter().enumerate() {
        let xa = i32::from(ctx.xi[a][col]);
        let xb = i32::from(ctx.xi[b][col]);
        let pa = state.pre[a * ctx.width + row];
        let pb = state.pre[b * ctx.width + row];
        let oa = sign(pa);
        let ob = sign(pb);
        let na = sign(pa + delta * xa);
        let nb = sign(pb + delta * xb);
        let ndot = state.dots[k] - i64::from(oa * ob) + i64::from(na * nb);
        let nna = state.na2[k] - i64::from(oa * oa) + i64::from(na * na);
        let nnb = state.nb2[k] - i64::from(ob * ob) + i64::from(nb * nb);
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

#[derive(Clone)]
struct Child {
    parent: usize,
    row: usize,
    col: usize,
    new: i8,
    score: f32,
    pub(crate) policy_sum: f32,
    pub(crate) cost: f64,
    steps: usize,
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
    (a.parent, a.row, a.col, a.new) < (b.parent, b.row, b.col, b.new)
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

fn apply_child(parent: &State, child: &Child, ctx: &Ctx) -> State {
    let mut out = parent.clone();
    let old = out.net.layers()[0]
        .trit(child.row, child.col)
        .expect("trit")
        .to_i8();
    let delta = i32::from(child.new - old);
    apply_weights(
        &mut out.net,
        Edit::SetTrit {
            layer: 0,
            row: child.row,
            col: child.col,
            to: Trit::from_i8(child.new).expect("new trit"),
        },
    );
    let width = ctx.width;
    for s in 0..ctx.nsent {
        out.pre[s * width + child.row] += delta * i32::from(ctx.xi[s][child.col]);
    }
    for (k, &(a, b, _)) in ctx.tr_pairs.iter().enumerate() {
        let oa = sign(parent.pre[a * width + child.row]);
        let ob = sign(parent.pre[b * width + child.row]);
        let na = sign(out.pre[a * width + child.row]);
        let nb = sign(out.pre[b * width + child.row]);
        out.dots[k] = parent.dots[k] - i64::from(oa * ob) + i64::from(na * nb);
        out.na2[k] = parent.na2[k] - i64::from(oa * oa) + i64::from(na * na);
        out.nb2[k] = parent.nb2[k] - i64::from(ob * ob) + i64::from(nb * nb);
    }
    out.wrong = ctx.count_wrong(&out.dots, &out.na2, &out.nb2);
    out.cost = ctx.total_cost(&out.dots, &out.na2, &out.nb2);
    out.guard = parent
        .guard
        .after_edit(&parent.pre, &out.pre, width, child.row);
    out.guard_regressions = out.guard.regressions();
    out.guard_risk = guard_soft::risk_sum(&out.guard);
    out.selection_cost = ctx.selection_cost(out.cost, out.guard_regressions, out.guard_risk);
    out.steps.push(Step {
        row: child.row,
        col: child.col,
        from: old,
        to: child.new,
        score: child.score,
    });
    out.policy_sum = parent.policy_sum + child.score;
    out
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
    let mut frontier = vec![start.clone()];
    let mut best = start.clone();
    let mut oracle_evals = 0usize;
    let mut guard_rejects = 0usize;
    let mut depth = 0usize;
    while depth < horizon && best.selection_cost > 1e-12 {
        let mut heap: BinaryHeap<WorstChild> = BinaryHeap::with_capacity(beam_width + 1);
        let mut seen = false;
        for (parent_index, state) in frontier.iter().enumerate() {
            let candidates = top_candidates(state, ctx, policy, ranker, rng, expand);
            for cand in candidates {
                let score = cand.score;
                let mut guard_regressions = 0usize;
                let mut guard_risk = state.guard_risk;
                if guard {
                    let old = state.net.layers()[0]
                        .trit(cand.row, cand.col)
                        .expect("trit")
                        .to_i8();
                    let delta = i32::from(cand.new - old);
                    if ctx.soft_guard() {
                        (guard_regressions, guard_risk) = guard_soft::soft_terms_after(
                            &state.guard,
                            state.guard_risk,
                            &state.pre,
                            &ctx.xi,
                            ctx.width,
                            cand.row,
                            cand.col,
                            delta,
                        );
                    } else if !state
                        .guard
                        .allows(&state.pre, &ctx.xi, ctx.width, cand.row, cand.col, delta)
                    {
                        guard_rejects += 1;
                        continue;
                    }
                }
                let cutoff = if heap.len() < beam_width {
                    f64::INFINITY
                } else {
                    heap.peek().map_or(f64::INFINITY, |worst| worst.0.cost)
                };
                let fit_cost = eval_candidate(state, ctx, cand.row, cand.col, cand.new, cutoff);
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
                    row: cand.row,
                    col: cand.col,
                    new: cand.new,
                    score,
                    policy_sum: state.policy_sum + score,
                    cost,
                    steps: state.steps.len() + 1,
                };
                seen = true;
                if heap.len() < beam_width {
                    heap.push(WorstChild(child));
                } else if let Some(worst) = heap.peek()
                    && child_better(&child, &worst.0)
                {
                    heap.pop();
                    heap.push(WorstChild(child));
                }
            }
        }
        if !seen || heap.is_empty() {
            break;
        }
        let mut children: Vec<Child> = heap.into_iter().map(|item| item.0).collect();
        children.sort_by(child_cmp);
        let mut next = Vec::with_capacity(children.len());
        for child in &children {
            let state = apply_child(&frontier[child.parent], child, ctx);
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
