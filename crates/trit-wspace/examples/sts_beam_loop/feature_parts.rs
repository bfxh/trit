//! `sts_beam_loop` 的 16 维策略特征计算。

use trit_wspace::Trit;
use trit_wspace::learned::rl::RlPolicy;

use crate::search::{Ctx, State};

#[derive(Clone)]
pub(crate) struct Parts {
    row_part: Vec<f32>,
    col_part: Vec<f32>,
    base: f32,
    w3: f32,
    w4: f32,
    w14: f32,
}

pub(crate) fn feature_parts(state: &State, ctx: &Ctx, policy: &RlPolicy) -> Parts {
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
    let col_part: Vec<f32> = (0..ctx.action_cols)
        .map(|col| {
            if col == ctx.cols {
                0.0
            } else {
                w[2] * (col as f32 / cols_f)
                    + w[12] * ctx.col_mean[col]
                    + w[13] * ctx.col_nonzero[col]
            }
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

pub(crate) fn candidate_score(
    parts: &Parts,
    ctx: &Ctx,
    row: usize,
    col: usize,
    old: i8,
    new: i8,
) -> f32 {
    parts.base
        + parts.row_part[row]
        + parts.col_part[col]
        + parts.w3 * f32::from(new)
        + parts.w4 * f32::from(old)
        + if new == ctx.bias[row] { parts.w14 } else { 0.0 }
}
