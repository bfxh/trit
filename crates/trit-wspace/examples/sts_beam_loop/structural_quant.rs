//! 结构编辑的三值量化写回，以及残差层的硬改动预算（按量化幅度取 top-k）。

use trit_wspace::{Edit, Net, Patch, Trit};

struct Candidate {
    row: usize,
    col: usize,
    to: Trit,
    magnitude: f32,
    block: usize,
}

fn cap_candidates(
    mut candidates: Vec<Candidate>,
    budget: Option<usize>,
) -> (Vec<Candidate>, usize) {
    let Some(limit) = budget else {
        return (candidates, 0);
    };
    let dropped = candidates.len().saturating_sub(limit);
    if dropped > 0 {
        candidates.sort_by(|a, b| {
            b.magnitude
                .total_cmp(&a.magnitude)
                .then(a.row.cmp(&b.row))
                .then(a.col.cmp(&b.col))
        });
        candidates.truncate(limit);
    }
    (candidates, dropped)
}

/// 残差层的改动预算：`fraction=0` 关闭；否则按 `d*d` 的比例向下取整。
pub(crate) fn residual_budget(fraction: f64, residual: bool, d: usize) -> Option<usize> {
    (residual && fraction > 0.0).then(|| ((d * d) as f64 * fraction).floor() as usize)
}

#[allow(clippy::too_many_arguments)]
pub(crate) fn quantize_block(
    base_net: &Net,
    layer_idx: usize,
    u: &[f32],
    v: &[f32],
    d: usize,
    blocks: usize,
    r: usize,
    budget: Option<usize>,
) -> (Net, usize, Vec<usize>, usize, usize) {
    let b = d / blocks;
    let layer = &base_net.layers()[layer_idx];
    let mut candidates = Vec::new();
    let mut eff = vec![0f32; d];
    for row in 0..d {
        let g = row / b;
        for (col, slot) in eff.iter_mut().enumerate() {
            *slot = f32::from(layer.trit(row, col).expect("trit").to_i8());
        }
        let ur = &u[row * r..(row + 1) * r];
        for col in (g * b)..(g * b + b) {
            let vr = &v[col * r..(col + 1) * r];
            for k in 0..r {
                eff[col] += ur[k] * vr[k];
            }
        }
        let absmean = (eff.iter().map(|x| x.abs()).sum::<f32>() / d as f32).max(f32::MIN_POSITIVE);
        for (col, &value) in eff.iter().enumerate() {
            let raw = value / absmean + if value >= 0.0 { 0.5 } else { -0.5 };
            let new = raw.clamp(-1.0, 1.0) as i8;
            let old = layer.trit(row, col).expect("trit").to_i8();
            if new != old {
                candidates.push(Candidate {
                    row,
                    col,
                    to: Trit::from_i8(new).expect("trit"),
                    magnitude: (value / absmean - f32::from(old)).abs(),
                    block: g,
                });
            }
        }
    }
    let before = candidates.len();
    let (selected, dropped) = cap_candidates(candidates, budget);
    let mut per_block = vec![0usize; blocks];
    let edits: Vec<Edit> = selected
        .into_iter()
        .map(|candidate| {
            per_block[candidate.block] += 1;
            Edit::SetTrit {
                layer: layer_idx,
                row: candidate.row,
                col: candidate.col,
                to: candidate.to,
            }
        })
        .collect();
    let changed = edits.len();
    let mut net = base_net.clone();
    Patch::new(edits).apply(&mut net).expect("block apply");
    (net, changed, per_block, before, dropped)
}

#[allow(clippy::too_many_arguments)]
pub(crate) fn quantize_lowrank(
    base_net: &Net,
    layer_idx: usize,
    u: &[f32],
    v: &[f32],
    d: usize,
    r: usize,
    budget: Option<usize>,
) -> (Net, usize, usize, usize) {
    let layer = &base_net.layers()[layer_idx];
    let mut candidates = Vec::new();
    let mut eff_row = vec![0f32; d];
    for row in 0..d {
        let ur = &u[row * r..(row + 1) * r];
        for (col, slot) in eff_row.iter_mut().enumerate() {
            let mut delta = 0f32;
            let vr = &v[col * r..(col + 1) * r];
            for k in 0..r {
                delta += ur[k] * vr[k];
            }
            *slot = f32::from(layer.trit(row, col).expect("trit").to_i8()) + delta;
        }
        let absmean =
            (eff_row.iter().map(|x| x.abs()).sum::<f32>() / d as f32).max(f32::MIN_POSITIVE);
        for (col, &value) in eff_row.iter().enumerate() {
            let raw = value / absmean + if value >= 0.0 { 0.5 } else { -0.5 };
            let new = raw.clamp(-1.0, 1.0) as i8;
            let old = layer.trit(row, col).expect("trit").to_i8();
            if new != old {
                candidates.push(Candidate {
                    row,
                    col,
                    to: Trit::from_i8(new).expect("trit"),
                    magnitude: (value / absmean - f32::from(old)).abs(),
                    block: 0,
                });
            }
        }
    }
    let before = candidates.len();
    let (selected, dropped) = cap_candidates(candidates, budget);
    let edits: Vec<Edit> = selected
        .into_iter()
        .map(|candidate| Edit::SetTrit {
            layer: layer_idx,
            row: candidate.row,
            col: candidate.col,
            to: candidate.to,
        })
        .collect();
    let changed = edits.len();
    let mut net = base_net.clone();
    Patch::new(edits).apply(&mut net).expect("lowrank apply");
    (net, changed, before, dropped)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn budget_keeps_largest_magnitude_and_is_deterministic() {
        let candidate = |row, col, magnitude| Candidate {
            row,
            col,
            to: Trit::Pos,
            magnitude,
            block: 0,
        };
        let items = vec![
            candidate(0, 0, 0.1),
            candidate(0, 1, 0.9),
            candidate(1, 0, 0.5),
            candidate(1, 1, 0.9),
        ];
        let (picked, dropped) = cap_candidates(items, Some(2));
        assert_eq!(dropped, 2);
        let coords: Vec<_> = picked.iter().map(|c| (c.row, c.col)).collect();
        assert_eq!(coords, vec![(0, 1), (1, 1)]);
    }

    #[test]
    fn no_budget_keeps_all_candidates() {
        let items = vec![Candidate {
            row: 0,
            col: 0,
            to: Trit::Neg,
            magnitude: 0.2,
            block: 0,
        }];
        let (picked, dropped) = cap_candidates(items, None);
        assert_eq!((picked.len(), dropped), (1, 0));
    }

    #[test]
    fn residual_budget_only_applies_to_residual_layer() {
        assert_eq!(residual_budget(0.1, false, 384), None);
        assert_eq!(residual_budget(0.0, true, 384), None);
        assert_eq!(residual_budget(0.1, true, 384), Some(14745));
    }
}
