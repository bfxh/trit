//! 输出层精确求解与隐藏层候选回推。

use crate::error::{Error, Result};
use crate::net::{Layer, Net};
use crate::oracle::Oracle;

use super::candidates::{Activations, collect_activations, hidden_candidates};
use super::row::{
    RowCheck, RowConstraint, RowSolveOptions, RowSolveOutcome, row_preactivation, solve_row,
    verify_row_checks,
};
use super::types::{EditPlan, PlanFailure, PlanFailureReason, PlanOptions, PlanOutcome, PlanStep};
use super::{compile_patch, guard, verify_plan};

enum OutputSolve {
    Solved(Vec<PlanStep>),
    Failed(PlanFailureReason),
}

enum SearchOutcome {
    Solved(Vec<PlanStep>),
    Failed(PlanFailureReason),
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
) -> Result<OutputSolve> {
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
            return Ok(OutputSolve::Failed(PlanFailureReason::TotalBudgetExhausted));
        }
        let row_options = RowSolveOptions {
            max_changes: options.max_row_changes,
            max_nodes: options.max_row_nodes.min(remaining),
        };
        let outcome = solve_row(layer, row, &constraints, &row_options)?;
        *nodes = nodes.saturating_add(outcome.nodes());
        match outcome {
            RowSolveOutcome::Solved(solution) => {
                if solution.changed > 0 {
                    steps.push(make_step(layer_index, layer, row, &solution, &constraints)?);
                }
            }
            RowSolveOutcome::Infeasible { .. } => {
                return Ok(OutputSolve::Failed(PlanFailureReason::RowInfeasible {
                    layer: layer_index,
                    row,
                    max_changes: options.max_row_changes,
                }));
            }
            RowSolveOutcome::BudgetExhausted { .. } => {
                return Ok(OutputSolve::Failed(PlanFailureReason::RowBudgetExhausted {
                    layer: layer_index,
                    row,
                }));
            }
        }
    }
    Ok(OutputSolve::Solved(steps))
}

fn search_plan(
    net: &Net,
    oracle: &Oracle,
    options: &PlanOptions,
    hidden_left: usize,
    used_rows: &mut Vec<(usize, usize)>,
    nodes: &mut u64,
) -> Result<SearchOutcome> {
    if *nodes >= options.max_total_nodes {
        return Ok(SearchOutcome::Failed(
            PlanFailureReason::TotalBudgetExhausted,
        ));
    }
    oracle.check_arch(net)?;
    if net.depth() == 0 {
        return Ok(if oracle.exact(net)? {
            SearchOutcome::Solved(Vec::new())
        } else {
            SearchOutcome::Failed(PlanFailureReason::EmptyNetwork)
        });
    }
    let acts = collect_activations(net, oracle.inputs())?;
    let output_failure = match solve_output_layer(net, &acts, oracle, options, nodes)? {
        OutputSolve::Solved(steps) => return Ok(SearchOutcome::Solved(steps)),
        OutputSolve::Failed(reason) => reason,
    };
    if hidden_left == 0 || net.depth() < 2 {
        return Ok(SearchOutcome::Failed(output_failure));
    }
    let mismatches = oracle.mismatches(net)?;
    let candidates = hidden_candidates(net, oracle, &acts, &mismatches, options, used_rows)?;
    if candidates.is_empty() {
        return Ok(SearchOutcome::Failed(PlanFailureReason::NoHiddenCandidates));
    }
    let mut tried = 0usize;
    let mut budget_hits = 0usize;
    for candidate in candidates {
        if *nodes >= options.max_total_nodes {
            return Ok(SearchOutcome::Failed(
                PlanFailureReason::TotalBudgetExhausted,
            ));
        }
        tried += 1;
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
        let solution = match outcome {
            RowSolveOutcome::Solved(solution) => solution,
            RowSolveOutcome::Infeasible { .. } => continue,
            RowSolveOutcome::BudgetExhausted { .. } => {
                budget_hits += 1;
                continue;
            }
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
        match rest? {
            SearchOutcome::Solved(mut steps) => {
                steps.insert(0, step);
                return Ok(SearchOutcome::Solved(steps));
            }
            SearchOutcome::Failed(PlanFailureReason::TotalBudgetExhausted) => {
                return Ok(SearchOutcome::Failed(
                    PlanFailureReason::TotalBudgetExhausted,
                ));
            }
            SearchOutcome::Failed(PlanFailureReason::RowBudgetExhausted { .. }) => {
                budget_hits += 1;
            }
            SearchOutcome::Failed(_) => {}
        }
    }
    Ok(SearchOutcome::Failed(
        PlanFailureReason::HiddenCandidatesExhausted { tried, budget_hits },
    ))
}

/// 生成满足 oracle 的编辑计划：先解输出层；不可行时按候选逐层回推隐藏层。
///
/// 隐藏层回推是预算受限的启发式：只在失配样本上尝试翻转候选隐藏行的输出，
/// 能修好时把该隐藏行编辑放到计划前面，再递归重解上层。`verify_plan` 会独立
/// 复核最终计划，因此找不到时不返回不完整的计划。
pub fn plan_edits(net: &Net, oracle: &Oracle, options: &PlanOptions) -> Result<Option<EditPlan>> {
    Ok(match plan_edits_detailed(net, oracle, options)? {
        PlanOutcome::Solved(plan) => Some(plan),
        PlanOutcome::Failed(_) => None,
    })
}

/// 生成满足 oracle 的编辑计划，并在失败时返回分类诊断。
pub fn plan_edits_detailed(
    net: &Net,
    oracle: &Oracle,
    options: &PlanOptions,
) -> Result<PlanOutcome> {
    guard::check_sampling(net, oracle)?;
    let mut nodes = 0u64;
    let mut used_rows = Vec::new();
    let outcome = search_plan(
        net,
        oracle,
        options,
        options.max_hidden_edits,
        &mut used_rows,
        &mut nodes,
    )?;
    match outcome {
        SearchOutcome::Solved(steps) => {
            let patch = compile_patch(&steps);
            let plan = EditPlan {
                steps,
                patch,
                nodes,
            };
            if !verify_plan(net, oracle, &plan)? {
                return Ok(PlanOutcome::Failed(PlanFailure {
                    reason: PlanFailureReason::VerificationFailed,
                    nodes,
                    mismatches: oracle.loss(net)?,
                }));
            }
            Ok(PlanOutcome::Solved(plan))
        }
        SearchOutcome::Failed(reason) => Ok(PlanOutcome::Failed(PlanFailure {
            reason,
            nodes,
            mismatches: oracle.loss(net)?,
        })),
    }
}
