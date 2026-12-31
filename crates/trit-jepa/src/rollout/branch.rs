//! rollout 候选路径评分与潜空间辅助函数。

use super::*;

pub(super) fn to_f32(row: &[f64]) -> Vec<f32> {
    row.iter().map(|&v| v as f32).collect()
}

pub(super) fn groups_of(samples: &[Sample]) -> Vec<Vec<&Sample>> {
    let mut map: BTreeMap<usize, Vec<&Sample>> = BTreeMap::new();
    for sample in samples {
        map.entry(sample.group).or_default().push(sample);
    }
    map.into_values().collect()
}

pub(crate) fn predicted_latents(model: &mut Jepa, samples: &[Sample]) -> Vec<Vec<f32>> {
    samples
        .iter()
        .map(|s| {
            let z = model.encode(&to_f32(&s.x_norm));
            model.predict(&z)
        })
        .collect()
}

/// 在给定样本上计算某条候选路径（kind: 0=主 predictor，1=jump16，2=jump32）
/// 的 h 步 R²，用于 validation 选分支。
pub(super) fn branch_candidate_score(
    model: &mut Jepa,
    samples: &[Sample],
    h: usize,
    kind: u8,
    readout: &Ridge,
    jump16: &mut Option<Mlp>,
    jump32: &mut Option<Mlp>,
) -> f64 {
    let groups = groups_of(samples);
    let mut truth = Vec::new();
    let mut pred = Vec::new();
    for group in &groups {
        if group.len() < h {
            continue;
        }
        for i in 0..=(group.len() - h) {
            let start = group[i];
            truth.push(group[i + h - 1].y_norm.clone());
            let z0 = model.encode(&to_f32(&start.x_norm));
            let z = match kind {
                1 => {
                    if let Some(j) = jump16.as_mut() {
                        j.forward(&z0)
                    } else {
                        let mut z = z0;
                        for _ in 0..h {
                            z = model.predict(&z);
                        }
                        z
                    }
                }
                2 => {
                    if let Some(j) = jump32.as_mut() {
                        j.forward(&z0)
                    } else {
                        let mut z = z0;
                        for _ in 0..h {
                            z = model.predict(&z);
                        }
                        z
                    }
                }
                _ => {
                    let mut z = z0;
                    for _ in 0..h {
                        z = model.predict(&z);
                    }
                    z
                }
            };
            pred.push(readout.predict(&z.iter().map(|&v| f64::from(v)).collect::<Vec<_>>()));
        }
    }
    r2_multi(&truth, &pred)
}
