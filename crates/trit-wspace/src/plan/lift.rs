//! 输出层精确求解与隐藏层候选回推。

use std::collections::HashSet;

use crate::error::{Error, Result};
use crate::net::{Layer, Net};
use crate::oracle::Oracle;
use crate::trit::Trit;

use super::row::{
    RowCheck, RowConstraint, RowSolveOptions, RowSolveOutcome, row_output, row_preactivation,
    solve_row, verify_row_checks,
};
use super::{EditPlan, PlanOptions, PlanStep, compile_patch, verify_plan};

struct Activations {
    /// `[layer][sample]`：进入该层的激活向量。
    inputs: Vec<Vec<Vec<Trit>>>,
    /// `[layer][sample]`：该层输出激活向量。
    outputs: Vec<Vec<Vec<Trit>>>,
}

fn layer_outputs(layer: &Layer, input: &[Trit]) -> Result<Vec<Trit>> {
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

fn collect_activations(net: &Net, inputs: &[Vec<Trit>]) -> Result<Activations> {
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

fn make_step(
    layer_index: usize,
    layer: &Layer,
    row: usize,
    solution: &super::row::RowSolution,
    constraints: &[RowConstraint],
) -> Result<PlanStep> {
    let before_weights = layer
        .row(row)
        .ok_or(Error::OutOfBounds {
            layer: layer_index,
            row,
            col: 0,
        })?
        .to_vec();
    let before_bias = layer.bias_trit(row).ok_or(Error::OutOfBounds {
        layer: layer_index,
        row,
        col: 0,
    })?;
    let mut checks = Vec::with_capacity(constraints.len());
    for constraint in constraints {
        let pre = row_preactivation(
            layer,
            row,
            &solution.new_weights,
            solution.new_bias,
            &constraint.input,
        )?;
        checks.push(RowCheck {
            input: constraint.input.clone(),
            target: constraint.target,
            preactivation: pre,
        });
    }
    if !verify_row_checks(
        layer,
        row,
        &solution.new_weights,
        solution.new_bias,
        &checks,
    )? {
        return Err(Error::Wire(
            "row solution failed its own witness".to_owned(),
        ));
    }
    Ok(PlanStep {
        layer: layer_index,
        row,
        before_weights,
        before_bias,
        after_weights: solution.new_weights.clone(),
        after_bias: solution.new_bias,
        changed: solution.changed,
        checks,
    })
}

fn solve_output_layer(
    net: &Net,
    acts: &Activations,
    oracle: &Oracle,
    options: &PlanOptions,
    nodes: &mut u64,
) -> Result<Option<Vec<PlanStep>>> {
    let layer_index = net.depth() - 1;
    let layer = net.layer(layer_index).ok_or(Error::OutOfBounds {
        layer: layer_index,
        row: 0,
        col: 0,
    })?;
    let inputs = &acts.inputs[layer_index];
    let mut steps = Vec::new();
    for row in 0..layer.rows() {
        let mut constraints = Vec::with_capacity(inputs.len());
        for (sample, input) in inputs.iter().enumerate() {
            let output = oracle.outputs().get(sample).ok_or(Error::Shape {
                what: "oracle outputs",
                expected: oracle.len(),
                got: sample,
            })?;
            let target = output.get(row).copied().ok_or(Error::Shape {
                what: "oracle output row",
                expected: layer.rows(),
                got: row,
            })?;
            constraints.push(RowConstraint {
                input: input.clone(),
                target,
            });
        }
        let remaining = options.max_total_nodes.saturating_sub(*nodes);
        if remaining == 0 {
            return Ok(None);
        }
        let row_options = RowSolveOptions {
            max_changes: options.max_row_changes,
            max_nodes: options.max_row_nodes.min(remaining),
        };
        let outcome = solve_row(layer, row, &constraints, &row_options)?;
        *nodes = nodes.saturating_add(outcome.nodes());
        let RowSolveOutcome::Solved(solution) = outcome else {
            return Ok(None);
        };
        if solution.changed > 0 {
            steps.push(make_step(layer_index, layer, row, &solution, &constraints)?);
        }
    }
    Ok(Some(steps))
}

struct HiddenCandidate {
    layer: usize,
    row: usize,
    targets: Vec<Trit>,
    score: usize,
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

fn hidden_candidates(
    net: &Net,
    oracle: &Oracle,
    acts: &Activations,
    mismatches: &[usize],
    options: &PlanOptions,
    used_rows: &[(usize, usize)],
) -> Result<Vec<HiddenCandidate>> {
    let samples = oracle.len();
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

fn search_plan(
    net: &Net,
    oracle: &Oracle,
    options: &PlanOptions,
    hidden_left: usize,
    used_rows: &mut Vec<(usize, usize)>,
    nodes: &mut u64,
) -> Result<Option<Vec<PlanStep>>> {
    if *nodes >= options.max_total_nodes {
        return Ok(None);
    }
    oracle.check_arch(net)?;
    if net.depth() == 0 {
        return Ok(if oracle.exact(net)? {
            Some(Vec::new())
        } else {
            None
        });
    }
    let acts = collect_activations(net, oracle.inputs())?;
    if let Some(steps) = solve_output_layer(net, &acts, oracle, options, nodes)? {
        return Ok(Some(steps));
    }
    if hidden_left == 0 || net.depth() < 2 {
        return Ok(None);
    }
    let mismatches = oracle.mismatches(net)?;
    let candidates = hidden_candidates(net, oracle, &acts, &mismatches, options, used_rows)?;
    for candidate in candidates {
        if *nodes >= options.max_total_nodes {
            return Ok(None);
        }
        let layer = net.layer(candidate.layer).ok_or(Error::OutOfBounds {
            layer: candidate.layer,
            row: candidate.row,
            col: 0,
        })?;
        let mut constraints = Vec::with_capacity(oracle.len());
        for sample in 0..oracle.len() {
            let input = acts.inputs[candidate.layer]
                .get(sample)
                .ok_or(Error::OutOfBounds {
                    layer: candidate.layer,
                    row: candidate.row,
                    col: 0,
                })?
                .clone();
            constraints.push(RowConstraint {
                input,
                target: candidate.targets[sample],
            });
        }
        let remaining = options.max_total_nodes.saturating_sub(*nodes);
        let row_options = RowSolveOptions {
            max_changes: options.max_row_changes,
            max_nodes: options.max_row_nodes.min(remaining),
        };
        let outcome = solve_row(layer, candidate.row, &constraints, &row_options)?;
        *nodes = nodes.saturating_add(outcome.nodes());
        let RowSolveOutcome::Solved(solution) = outcome else {
            continue;
        };
        if solution.changed == 0 {
            continue;
        }
        let step = make_step(
            candidate.layer,
            layer,
            candidate.row,
            &solution,
            &constraints,
        )?;
        let patch = compile_patch(std::slice::from_ref(&step));
        let mut modified = net.clone();
        if patch.apply(&mut modified).is_err() {
            continue;
        }
        used_rows.push((candidate.layer, candidate.row));
        let rest = search_plan(
            &modified,
            oracle,
            options,
            hidden_left - 1,
            used_rows,
            nodes,
        );
        used_rows.pop();
        let rest = rest?;
        if let Some(mut steps) = rest {
            steps.insert(0, step);
            return Ok(Some(steps));
        }
    }
    Ok(None)
}

/// 生成满足 oracle 的编辑计划：先解输出层；不可行时按候选逐层回推隐藏层。
///
/// 隐藏层回推是预算受限的启发式：只在失配样本上尝试翻转候选隐藏行的输出，
/// 能修好时把该隐藏行编辑放到计划前面，再递归重解上层。`verify_plan` 会独立
/// 复核最终计划，因此找不到时不返回不完整的计划。
pub fn plan_edits(net: &Net, oracle: &Oracle, options: &PlanOptions) -> Result<Option<EditPlan>> {
    oracle.check_arch(net)?;
    let mut nodes = 0u64;
    let mut used_rows = Vec::new();
    let Some(steps) = search_plan(
        net,
        oracle,
        options,
        options.max_hidden_edits,
        &mut used_rows,
        &mut nodes,
    )?
    else {
        return Ok(None);
    };
    let patch = compile_patch(&steps);
    let plan = EditPlan {
        steps,
        patch,
        nodes,
    };
    if !verify_plan(net, oracle, &plan)? {
        return Ok(None);
    }
    Ok(Some(plan))
}
