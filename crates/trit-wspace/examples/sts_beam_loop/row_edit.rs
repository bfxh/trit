//! 结构化行级编辑：整行清零或整行取反（一次改动整行 384 个权重）。

use crate::guard_soft;
use crate::math::{predicted_positive, sign};
use crate::search::{Change, Ctx, State, Step};
use trit_wspace::{Edit, Patch, Trit};

#[derive(Clone, Copy, PartialEq, Eq)]
enum RowOp {
    Clear,
    Negate,
}

fn target(old: i8, op: RowOp) -> i8 {
    match op {
        RowOp::Clear => 0,
        RowOp::Negate => -old,
    }
}

fn new_pre(state: &State, ctx: &Ctx, row: usize, op: RowOp, sentence: usize) -> i32 {
    let bias = i32::from(ctx.bias[row]);
    match op {
        RowOp::Clear => bias,
        RowOp::Negate => 2 * bias - state.pre[sentence * ctx.width + row],
    }
}

fn has_change(state: &State, ctx: &Ctx, row: usize, op: RowOp) -> bool {
    let layer = &state.net.layers()[0];
    (0..ctx.cols).any(|col| {
        let old = layer.trit(row, col).expect("trit").to_i8();
        target(old, op) != old
    })
}

/// 返回 (fit cost, guard 回归数)。`guard` 为 false 时跳过 guard 统计。
fn eval_row(state: &State, ctx: &Ctx, row: usize, op: RowOp, guard: bool) -> (f64, usize) {
    let width = ctx.width;
    let mut fit = 0.0f64;
    for (k, &(a, b, _)) in ctx.tr_pairs.iter().enumerate() {
        let oa = sign(state.pre[a * width + row]);
        let ob = sign(state.pre[b * width + row]);
        let na = sign(new_pre(state, ctx, row, op, a));
        let nb = sign(new_pre(state, ctx, row, op, b));
        let ndot = state.dots[k] - i64::from(oa * ob) + i64::from(na * nb);
        let nna = state.na2[k] - i64::from(oa * oa) + i64::from(na * na);
        let nnb = state.nb2[k] - i64::from(ob * ob) + i64::from(nb * nb);
        fit += ctx.pair_cost(k, ndot, nna, nnb);
    }
    let mut regressed = 0usize;
    if guard {
        for (k, &(a, b, want)) in state.guard.pairs.iter().enumerate() {
            let oa = sign(state.pre[a * width + row]);
            let ob = sign(state.pre[b * width + row]);
            let na = sign(new_pre(state, ctx, row, op, a));
            let nb = sign(new_pre(state, ctx, row, op, b));
            let ndot = state.guard.dots[k] - i64::from(oa * ob) + i64::from(na * nb);
            let nna = state.guard.na2[k] - i64::from(oa * oa) + i64::from(na * na);
            let nnb = state.guard.nb2[k] - i64::from(ob * ob) + i64::from(nb * nb);
            if predicted_positive(ndot, nna, nnb, ctx.threshold_sq) != want {
                regressed += 1;
            }
        }
    }
    (fit, regressed)
}

fn apply_row(parent: &State, ctx: &Ctx, row: usize, op: RowOp) -> State {
    let layer = &parent.net.layers()[0];
    let mut changes = Vec::new();
    for col in 0..ctx.cols {
        let from = layer.trit(row, col).expect("trit").to_i8();
        let to = target(from, op);
        if to != from {
            changes.push(Change {
                row,
                col,
                from,
                to,
                bias: false,
            });
        }
    }
    let mut out = parent.clone();
    let edits: Vec<Edit> = changes
        .iter()
        .map(|change| Edit::SetTrit {
            layer: 0,
            row: change.row,
            col: change.col,
            to: Trit::from_i8(change.to).expect("to"),
        })
        .collect();
    Patch::new(edits).apply(&mut out.net).expect("apply");
    let width = ctx.width;
    for sentence in 0..ctx.nsent {
        let index = sentence * width + row;
        out.pre[index] = new_pre(parent, ctx, row, op, sentence);
    }
    for (k, &(a, b, _)) in ctx.tr_pairs.iter().enumerate() {
        let oa = sign(parent.pre[a * width + row]);
        let ob = sign(parent.pre[b * width + row]);
        let na = sign(out.pre[a * width + row]);
        let nb = sign(out.pre[b * width + row]);
        out.dots[k] = parent.dots[k] - i64::from(oa * ob) + i64::from(na * nb);
        out.na2[k] = parent.na2[k] - i64::from(oa * oa) + i64::from(na * na);
        out.nb2[k] = parent.nb2[k] - i64::from(ob * ob) + i64::from(nb * nb);
    }
    out.wrong = ctx.count_wrong(&out.dots, &out.na2, &out.nb2);
    out.cost = ctx.total_cost(&out.dots, &out.na2, &out.nb2);
    out.guard = parent.guard.after_edit(&parent.pre, &out.pre, width, row);
    out.guard_regressions = out.guard.regressions();
    out.guard_risk = guard_soft::risk_sum(&out.guard);
    out.selection_cost = ctx.selection_cost(out.cost, out.guard_regressions, out.guard_risk);
    out.steps.push(Step {
        changes,
        score: 0.0,
    });
    out
}

pub(crate) fn plan_round(start: &State, ctx: &Ctx, guard: bool) -> (State, usize, usize) {
    let mut best: Option<(usize, RowOp, f64)> = None;
    let mut evals = 0usize;
    let mut rejects = 0usize;
    for row in 0..ctx.rows {
        for op in [RowOp::Clear, RowOp::Negate] {
            if !has_change(start, ctx, row, op) {
                continue;
            }
            evals += 1;
            let (fit, regressed) = eval_row(start, ctx, row, op, guard);
            if guard && regressed > 0 {
                rejects += 1;
                continue;
            }
            let cost = ctx.selection_cost(fit, regressed, 0.0);
            if best.is_none_or(|(_, _, current)| cost < current - 1e-12) {
                best = Some((row, op, cost));
            }
        }
    }
    let Some((row, op, cost)) = best else {
        return (start.clone(), evals, rejects);
    };
    if cost >= start.selection_cost - 1e-12 {
        return (start.clone(), evals, rejects);
    }
    (apply_row(start, ctx, row, op), evals, rejects)
}

#[cfg(test)]
mod tests {
    use super::{RowOp, apply_row, plan_round};
    use crate::search::{Ctx, initial_state};
    use trit_wspace::Net;

    #[test]
    fn row_apply_matches_full_recompute() {
        let net = Net::random(&[4, 4], 11).expect("net");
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
            "misclass",
            0.05,
            &net,
            Vec::new(),
            0.0,
            0.0,
            false,
            "row",
            32,
        );
        let state = initial_state(net, &ctx);
        for op in [RowOp::Clear, RowOp::Negate] {
            let out = apply_row(&state, &ctx, 1, op);
            let expected = initial_state(out.net.clone(), &ctx);
            assert_eq!(out.pre, expected.pre);
            assert_eq!(out.dots, expected.dots);
            assert_eq!(out.cost, expected.cost);
        }
        let (next, _, _) = plan_round(&state, &ctx, false);
        assert!(next.steps.len() <= 1);
    }
}
