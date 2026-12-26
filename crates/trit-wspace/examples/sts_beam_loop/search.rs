//! `sts_beam_loop` 的搜索状态、代价与编辑应用（束搜索在 `beam.rs`）。

use crate::guard::GuardSet;
use crate::guard_soft;
use crate::math::{predicted_positive, sign};
use trit_wspace::{Edit, Net, Patch, Trit};

fn apply_weights(net: &mut Net, edits: Vec<Edit>) {
    Patch::new(edits).apply(net).expect("apply");
}

pub(crate) struct Ctx {
    pub(crate) xi: Vec<Vec<i8>>,
    pub(crate) tr_pairs: Vec<(usize, usize, bool)>,
    pub(crate) train_want: Vec<bool>,
    pub(crate) nsent: usize,
    pub(crate) rows: usize,
    pub(crate) cols: usize,
    pub(crate) action_cols: usize,
    pub(crate) bias_only: bool,
    pub(crate) pair_pool: usize,
    pub(crate) width: usize,
    pub(crate) threshold_sq: f64,
    pub(crate) margin_target: f64,
    pub(crate) misclass: bool,
    pub(crate) feat_sents: Vec<usize>,
    pub(crate) col_mean: Vec<f32>,
    pub(crate) col_nonzero: Vec<f32>,
    pub(crate) bias: Vec<i8>,
    pub(crate) row_scale: Vec<f32>,
    pub(crate) guard_pairs: Vec<(usize, usize, bool)>,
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
        edit_space: &str,
        pair_pool: usize,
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
        let edit_bias = edit_space == "bias";
        let action_cols = cols + usize::from(edit_bias);
        let mut xi = xi;
        if edit_bias {
            for row in &mut xi {
                row.push(1);
            }
        }
        let mut sum = vec![0i64; cols];
        let mut nonzero = vec![0usize; cols];
        for &s in &feat_sents {
            for (col, value) in xi[s].iter().enumerate().take(cols) {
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
            action_cols,
            bias_only: edit_bias,
            pair_pool: if edit_space == "pair" { pair_pool } else { 0 },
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

    pub(crate) fn old_value(&self, net: &Net, row: usize, col: usize) -> i8 {
        let layer = &net.layers()[0];
        if col == self.cols {
            layer.bias_trit(row).expect("bias").to_i8()
        } else {
            layer.trit(row, col).expect("trit").to_i8()
        }
    }

    pub(crate) fn soft_guard(&self) -> bool {
        guard_soft::soft_enabled(self.guard_penalty, self.guard_margin_penalty)
    }

    pub(crate) fn leaf_allowed(&self, state: &State) -> bool {
        !self.guard_terminal_zero || state.guard_regressions == 0
    }

    pub(crate) fn selection_cost(
        &self,
        fit_cost: f64,
        guard_regressions: usize,
        guard_risk: f64,
    ) -> f64 {
        guard_soft::selection_cost(
            fit_cost,
            guard_regressions,
            guard_risk,
            self.guard_penalty,
            self.guard_margin_penalty,
        )
    }

    pub(crate) fn pair_cost(&self, k: usize, ndot: i64, nna: i64, nnb: i64) -> f64 {
        let denom = ((nna as f64) * (nnb as f64)).sqrt();
        let signed = if self.train_want[k] {
            ndot as f64
        } else {
            -(ndot as f64)
        };
        (self.margin_target - signed / denom).max(0.0)
    }

    pub(crate) fn count_wrong(&self, dots: &[i64], na2: &[i64], nb2: &[i64]) -> usize {
        let mut wrong = 0usize;
        for k in 0..dots.len() {
            if predicted_positive(dots[k], na2[k], nb2[k], self.threshold_sq) != self.train_want[k]
            {
                wrong += 1;
            }
        }
        wrong
    }

    pub(crate) fn total_cost(&self, dots: &[i64], na2: &[i64], nb2: &[i64]) -> f64 {
        if self.misclass {
            self.count_wrong(dots, na2, nb2) as f64
        } else {
            (0..dots.len())
                .map(|k| self.pair_cost(k, dots[k], na2[k], nb2[k]))
                .sum()
        }
    }
}

#[derive(Clone, Copy)]
pub(crate) struct Change {
    pub(crate) row: usize,
    pub(crate) col: usize,
    pub(crate) from: i8,
    pub(crate) to: i8,
    pub(crate) bias: bool,
}

#[derive(Clone, Copy)]
pub(crate) struct Action {
    pub(crate) first: Change,
    pub(crate) second: Option<Change>,
}

impl Action {
    pub(crate) fn changes(self) -> impl Iterator<Item = Change> {
        std::iter::once(self.first).chain(self.second)
    }
}

#[derive(Clone)]
pub(crate) struct Step {
    pub(crate) changes: Vec<Change>,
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

pub(crate) fn eval_candidate(
    state: &State,
    ctx: &Ctx,
    row: usize,
    col: usize,
    new: i8,
    cutoff: f64,
) -> f64 {
    let old = ctx.old_value(&state.net, row, col);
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

pub(crate) fn apply_action(parent: &State, action: Action, score: f32, ctx: &Ctx) -> State {
    let mut out = parent.clone();
    let edits: Vec<Edit> = action
        .changes()
        .map(|change| {
            let to = Trit::from_i8(change.to).expect("new trit");
            if change.bias {
                Edit::SetBias {
                    layer: 0,
                    row: change.row,
                    to,
                }
            } else {
                Edit::SetTrit {
                    layer: 0,
                    row: change.row,
                    col: change.col,
                    to,
                }
            }
        })
        .collect();
    apply_weights(&mut out.net, edits);
    let width = ctx.width;
    for change in action.changes() {
        let delta = i32::from(change.to - change.from);
        for s in 0..ctx.nsent {
            out.pre[s * width + change.row] += delta * i32::from(ctx.xi[s][change.col]);
        }
    }
    for (k, &(a, b, _)) in ctx.tr_pairs.iter().enumerate() {
        let (mut d, mut na, mut nb) = (0i64, 0i64, 0i64);
        for row in 0..width {
            let x = i64::from(sign(out.pre[a * width + row]));
            let y = i64::from(sign(out.pre[b * width + row]));
            d += x * y;
            na += x * x;
            nb += y * y;
        }
        out.dots[k] = d;
        out.na2[k] = na;
        out.nb2[k] = nb;
    }
    out.wrong = ctx.count_wrong(&out.dots, &out.na2, &out.nb2);
    out.cost = ctx.total_cost(&out.dots, &out.na2, &out.nb2);
    out.guard = match action.second {
        None => parent
            .guard
            .after_edit(&parent.pre, &out.pre, width, action.first.row),
        Some(_) => GuardSet::new(ctx.guard_pairs.clone(), &out.pre, width, ctx.threshold_sq),
    };
    out.guard_regressions = out.guard.regressions();
    out.guard_risk = guard_soft::risk_sum(&out.guard);
    out.selection_cost = ctx.selection_cost(out.cost, out.guard_regressions, out.guard_risk);
    out.steps.push(Step {
        changes: action.changes().collect(),
        score,
    });
    out.policy_sum = parent.policy_sum + score;
    out
}
