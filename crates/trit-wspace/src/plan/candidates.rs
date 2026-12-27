//! 前向激活收集与隐藏行候选生成。

use std::collections::HashSet;

use crate::error::{Error, Result};
use crate::net::{Layer, Net};
use crate::oracle::Oracle;
use crate::trit::Trit;

use super::{guard, row::row_output, types::PlanOptions};

pub(super) struct Activations {
    /// `[layer][sample]`：进入该层的激活向量。
    pub(super) inputs: Vec<Vec<Vec<Trit>>>,
    /// `[layer][sample]`：该层输出激活向量。
    pub(super) outputs: Vec<Vec<Vec<Trit>>>,
}

pub(super) struct HiddenCandidate {
    pub(super) layer: usize,
    pub(super) row: usize,
    pub(super) targets: Vec<Trit>,
    pub(super) score: usize,
}

pub(super) fn layer_outputs(layer: &Layer, input: &[Trit]) -> Result<Vec<Trit>> {
    if input.len() != layer.cols() {
        return Err(Error::Shape {
            what: "layer input",
            expected: layer.cols(),
            got: input.len(),
        });
    }
    let mut out = Vec::with_capacity(layer.rows());
    for row in 0..layer.rows() {
        let weights = layer.row(row).ok_or(Error::OutOfBounds {
            layer: 0,
            row,
            col: 0,
        })?;
        let bias = layer.bias_trit(row).ok_or(Error::OutOfBounds {
            layer: 0,
            row,
            col: 0,
        })?;
        out.push(row_output(layer, row, weights, bias, input)?);
    }
    Ok(out)
}

pub(super) fn collect_activations(net: &Net, inputs: &[Vec<Trit>]) -> Result<Activations> {
    let depth = net.depth();
    let mut layer_inputs = Vec::with_capacity(depth);
    let mut layer_outputs_all = Vec::with_capacity(depth);
    let mut prev = inputs.to_vec();
    for index in 0..depth {
        let layer = net.layer(index).ok_or(Error::OutOfBounds {
            layer: index,
            row: 0,
            col: 0,
        })?;
        let mut outs = Vec::with_capacity(prev.len());
        for sample in &prev {
            outs.push(layer_outputs(layer, sample)?);
        }
        layer_inputs.push(prev);
        layer_outputs_all.push(outs.clone());
        prev = outs;
    }
    Ok(Activations {
        inputs: layer_inputs,
        outputs: layer_outputs_all,
    })
}

fn flip_options(value: Trit) -> Vec<Trit> {
    match value {
        Trit::Pos => vec![Trit::Neg],
        Trit::Neg => vec![Trit::Pos],
        Trit::Zero => vec![Trit::Pos, Trit::Neg],
    }
}

fn forward_with_hidden_patch(
    net: &Net,
    acts: &Activations,
    layer_index: usize,
    row: usize,
    targets: &[Trit],
    sample: usize,
) -> Result<Vec<Trit>> {
    let mut current = acts.outputs[layer_index][sample].clone();
    current[row] = targets[sample];
    for upper in layer_index + 1..net.depth() {
        let layer = net.layer(upper).ok_or(Error::OutOfBounds {
            layer: upper,
            row: 0,
            col: 0,
        })?;
        current = layer_outputs(layer, &current)?;
    }
    Ok(current)
}

fn score_candidate(
    net: &Net,
    oracle: &Oracle,
    acts: &Activations,
    layer_index: usize,
    row: usize,
    targets: &[Trit],
) -> Result<usize> {
    let mut score = 0usize;
    for sample in 0..targets.len() {
        let output = forward_with_hidden_patch(net, acts, layer_index, row, targets, sample)?;
        let wanted = oracle.outputs().get(sample).ok_or(Error::Shape {
            what: "oracle outputs",
            expected: oracle.len(),
            got: sample,
        })?;
        score += output.iter().zip(wanted).filter(|(a, b)| a == b).count();
    }
    Ok(score)
}

pub(super) fn hidden_candidates(
    net: &Net,
    oracle: &Oracle,
    acts: &Activations,
    mismatches: &[usize],
    options: &PlanOptions,
    used_rows: &[(usize, usize)],
) -> Result<Vec<HiddenCandidate>> {
    let samples = oracle.len();
    guard::check_candidates(net, samples, mismatches.len())?;
    let mut seen = HashSet::new();
    let mut candidates = Vec::new();
    for layer_index in (0..net.depth() - 1).rev() {
        let layer = net.layer(layer_index).ok_or(Error::OutOfBounds {
            layer: layer_index,
            row: 0,
            col: 0,
        })?;
        for row in 0..layer.rows() {
            if used_rows.contains(&(layer_index, row)) {
                continue;
            }
            let current: Vec<Trit> = (0..samples)
                .map(|sample| acts.outputs[layer_index][sample][row])
                .collect();
            let mut patterns: Vec<Vec<Trit>> = Vec::new();
            for &sample in mismatches {
                for option in flip_options(current[sample]) {
                    let mut targets = current.clone();
                    targets[sample] = option;
                    patterns.push(targets);
                }
            }
            // 两个“把所有失配样本一起翻”的变体：零激活统一取正或统一取负。
            for zero_choice in [Trit::Pos, Trit::Neg] {
                let mut targets = current.clone();
                for &sample in mismatches {
                    targets[sample] = match current[sample] {
                        Trit::Pos => Trit::Neg,
                        Trit::Neg => Trit::Pos,
                        Trit::Zero => zero_choice,
                    };
                }
                patterns.push(targets);
            }
            for targets in patterns {
                if targets == current {
                    continue;
                }
                if !seen.insert((layer_index, row, targets.clone())) {
                    continue;
                }
                let score = score_candidate(net, oracle, acts, layer_index, row, &targets)?;
                candidates.push(HiddenCandidate {
                    layer: layer_index,
                    row,
                    targets,
                    score,
                });
            }
        }
    }
    candidates.sort_by(|a, b| {
        b.score
            .cmp(&a.score)
            .then(b.layer.cmp(&a.layer))
            .then(a.row.cmp(&b.row))
    });
    candidates.truncate(options.max_branch);
    Ok(candidates)
}
