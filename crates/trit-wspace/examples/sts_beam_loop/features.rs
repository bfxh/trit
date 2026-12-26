//! `sts_beam_loop` 的 16 维策略特征映射与候选预筛。

use std::cmp::Ordering;
use std::collections::BinaryHeap;

use trit_wspace::learned::rl::RlPolicy;

use crate::feature_parts::{candidate_score, feature_parts};
use crate::policy::{Ranker, Rng};
use crate::search::{Ctx, State};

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
    let mut score_of = |row: usize, col: usize, old: i8, new: i8| -> f32 {
        if ranker == Ranker::Random {
            (rng.next() >> 11) as f32 / ((1u64 << 53) as f32)
        } else {
            candidate_score(&parts, ctx, row, col, old, new)
        }
    };
    if expand == 0 {
        let mut out = Vec::with_capacity(ctx.rows * ctx.action_cols * 5 / 2);
        for row in 0..ctx.rows {
            for col in 0..ctx.action_cols {
                if ctx.bias_only && col != ctx.cols {
                    continue;
                }
                let old = ctx.old_value(&state.net, row, col);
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
        for col in 0..ctx.action_cols {
            if ctx.bias_only && col != ctx.cols {
                continue;
            }
            let old = ctx.old_value(&state.net, row, col);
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
