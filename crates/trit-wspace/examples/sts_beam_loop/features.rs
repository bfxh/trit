//! `sts_beam_loop` 的 16 维策略特征映射与候选预筛。

use std::cmp::Ordering;
use std::collections::BinaryHeap;

use trit_wspace::Trit;
use trit_wspace::learned::rl::RlPolicy;

use crate::policy::{Ranker, Rng};
use crate::search::{Ctx, State};

#[derive(Clone)]
struct Parts {
    row_part: Vec<f32>,
    col_part: Vec<f32>,
    base: f32,
    w3: f32,
    w4: f32,
    w14: f32,
}

fn feature_parts(state: &State, ctx: &Ctx, policy: &RlPolicy) -> Parts {
    let w = &policy.weights;
    let layer = &state.net.layers()[0];
    let rows_f = ctx.rows.saturating_sub(1).max(1) as f32;
    let cols_f = ctx.cols.saturating_sub(1).max(1) as f32;
    let cols_den = ctx.cols.max(1) as f32;
    let n = ctx.feat_sents.len().max(1) as f64;
    let mut row_part = vec![0.0f32; ctx.rows];
    for row in 0..ctx.rows {
        let trits = layer.row(row).expect("row");
        let nonzero = trits.iter().filter(|trit| **trit != Trit::Zero).count() as f32;
        let abs_sum = trits
            .iter()
            .map(|trit| f32::from(trit.to_i8().abs()))
            .sum::<f32>();
        let mut abs_pre = 0.0f64;
        let mut active = 0usize;
        for &s in &ctx.feat_sents {
            let value = state.pre[s * ctx.width + row];
            abs_pre += f64::from(value.abs()) / ctx.cols.max(1) as f64;
            active += usize::from(value != 0);
        }
        let act_mean = (abs_pre / n) as f32;
        let act_active = active as f32 / n as f32;
        row_part[row] = w[1] * (row as f32 / rows_f)
            + w[6] * (nonzero / cols_den)
            + w[7] * (abs_sum / cols_den)
            + w[8] * ctx.row_scale[row]
            + w[9] * f32::from(ctx.bias[row])
            + w[10] * act_mean
            + w[11] * act_active;
    }
    let col_part: Vec<f32> = (0..ctx.cols)
        .map(|col| {
            w[2] * (col as f32 / cols_f) + w[12] * ctx.col_mean[col] + w[13] * ctx.col_nonzero[col]
        })
        .collect();
    Parts {
        row_part,
        col_part,
        base: policy.bias + w[15],
        w3: w[3],
        w4: w[4],
        w14: w[14],
    }
}

fn candidate_score(parts: &Parts, ctx: &Ctx, row: usize, col: usize, old: i8, new: i8) -> f32 {
    parts.base
        + parts.row_part[row]
        + parts.col_part[col]
        + parts.w3 * f32::from(new)
        + parts.w4 * f32::from(old)
        + if new == ctx.bias[row] { parts.w14 } else { 0.0 }
}

#[derive(Clone, Copy)]
pub(crate) struct Scored {
    pub(crate) score: f32,
    pub(crate) row: usize,
    pub(crate) col: usize,
    pub(crate) new: i8,
}

fn scored_key_cmp(a: &Scored, b: &Scored) -> Ordering {
    a.score
        .total_cmp(&b.score)
        .then_with(|| a.row.cmp(&b.row))
        .then_with(|| a.col.cmp(&b.col))
        .then_with(|| a.new.cmp(&b.new))
}

#[derive(Clone, Copy)]
struct MinScored(Scored);

impl PartialEq for MinScored {
    fn eq(&self, other: &Self) -> bool {
        scored_key_cmp(&self.0, &other.0) == Ordering::Equal
    }
}
impl Eq for MinScored {}
impl Ord for MinScored {
    fn cmp(&self, other: &Self) -> Ordering {
        scored_key_cmp(&other.0, &self.0)
    }
}
impl PartialOrd for MinScored {
    fn partial_cmp(&self, other: &Self) -> Option<Ordering> {
        Some(self.cmp(other))
    }
}

pub(crate) fn top_candidates(
    state: &State,
    ctx: &Ctx,
    policy: &RlPolicy,
    ranker: Ranker,
    rng: &mut Rng,
    expand: usize,
) -> Vec<Scored> {
    let parts = feature_parts(state, ctx, policy);
    let layer = &state.net.layers()[0];
    let mut score_of = |row: usize, col: usize, old: i8, new: i8| -> f32 {
        if ranker == Ranker::Random {
            (rng.next() >> 11) as f32 / ((1u64 << 53) as f32)
        } else {
            candidate_score(&parts, ctx, row, col, old, new)
        }
    };
    if expand == 0 {
        let mut out = Vec::with_capacity(ctx.rows * ctx.cols * 2);
        for row in 0..ctx.rows {
            for col in 0..ctx.cols {
                let old = layer.trit(row, col).expect("trit").to_i8();
                for new in [-1i8, 0, 1] {
                    if new != old {
                        let score = score_of(row, col, old, new);
                        out.push(Scored {
                            score,
                            row,
                            col,
                            new,
                        });
                    }
                }
            }
        }
        return out;
    }
    let mut heap: BinaryHeap<MinScored> = BinaryHeap::with_capacity(expand + 1);
    for row in 0..ctx.rows {
        for col in 0..ctx.cols {
            let old = layer.trit(row, col).expect("trit").to_i8();
            for new in [-1i8, 0, 1] {
                if new == old {
                    continue;
                }
                let item = Scored {
                    score: score_of(row, col, old, new),
                    row,
                    col,
                    new,
                };
                if heap.len() < expand {
                    heap.push(MinScored(item));
                } else if let Some(worst) = heap.peek()
                    && scored_key_cmp(&item, &worst.0) == Ordering::Greater
                {
                    heap.pop();
                    heap.push(MinScored(item));
                }
            }
        }
    }
    let mut out: Vec<Scored> = heap.into_iter().map(|item| item.0).collect();
    out.sort_by(|a, b| scored_key_cmp(b, a));
    out
}
