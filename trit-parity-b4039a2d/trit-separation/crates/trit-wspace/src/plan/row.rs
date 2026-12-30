//! 单行三值权重的 margin 约束求解。
//!
//! 固定一层的输入后，一行权重 `(w, b)` 对每个样本的输出只取决于线性阈值
//! `sign(w·x + b)`（残差层再与跳连输入逐位相加后取符号）。改变一行
//! `δ = w' - w` 后 pre-activation 的改变量是 `δ·x + δb`，所以“让目标样本
//! 输出正确、让其余样本保持”是一组线性整数不等式。
//!
//! 求解器按改变的三值位置数做迭代加深，用冲突约束驱动分支，并用每条不等式
//! 在剩余改动预算下还能获得的最大增益剪枝；返回最小改动数（预算内精确）。

use std::collections::HashSet;
use std::hash::{Hash, Hasher};

use crate::error::{Error, Result};
use crate::net::Layer;
use crate::trit::Trit;

const D_NEG: [i8; 3] = [0, 1, 2];
const D_ZERO: [i8; 3] = [-1, 0, 1];
const D_POS: [i8; 3] = [-2, -1, 0];

/// 一个样本对某一行的期望输出。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct RowConstraint {
    /// 输入到该层的三值激活向量。
    pub input: Vec<Trit>,
    /// 这一行在该样本上的期望最终输出（残差层是加过跳连之后的输出）。
    pub target: Trit,
}

/// 行求解的预算。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct RowSolveOptions {
    /// 允许改动的三值位置数上限（权重与偏置一起计数）。
    pub max_changes: usize,
    /// 搜索节点上限；不同迭代深度共享这个预算。
    pub max_nodes: u64,
}

impl Default for RowSolveOptions {
    fn default() -> Self {
        Self {
            max_changes: 6,
            max_nodes: 200_000,
        }
    }
}

/// 一行求解的结果。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct RowSolution {
    /// 编辑后的整行三值权重。
    pub new_weights: Vec<Trit>,
    /// 编辑后的三值偏置。
    pub new_bias: Trit,
    /// 改动的三值位置数（权重与偏置一起计数）。
    pub changed: usize,
    /// 搜索过的节点数（所有迭代深度合计）。
    pub nodes: u64,
}

/// 求解结束状态：精确解、在 `max_changes` 上限内无解、或预算耗尽。
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum RowSolveOutcome {
    /// 找到最小改动解。
    Solved(RowSolution),
    /// 在 `max_changes` 上限内穷尽搜索，没有满足全部约束的解。
    Infeasible {
        /// 搜索过的节点数。
        nodes: u64,
    },
    /// 搜索节点预算耗尽，不声称无解。
    BudgetExhausted {
        /// 搜索过的节点数。
        nodes: u64,
    },
}

impl RowSolveOutcome {
    /// 搜索过的节点数。
    #[must_use]
    pub const fn nodes(&self) -> u64 {
        match self {
            Self::Solved(solution) => solution.nodes,
            Self::Infeasible { nodes } | Self::BudgetExhausted { nodes } => *nodes,
        }
    }

    /// 取出解（无解或预算耗尽时为 `None`）。
    #[must_use]
    pub fn solution(&self) -> Option<&RowSolution> {
        match self {
            Self::Solved(solution) => Some(solution),
            Self::Infeasible { .. } | Self::BudgetExhausted { .. } => None,
        }
    }
}

/// 一行在单个样本上的可复核记录：输入、期望输出与实际 pre-activation。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct RowCheck {
    /// 该层输入。
    pub input: Vec<Trit>,
    /// 期望最终输出。
    pub target: Trit,
    /// 编辑后该行的整数 pre-activation（未取符号，未加跳连）。
    pub preactivation: i32,
}

/// 计算一行在 `input` 上的整数 pre-activation（不含残差跳连）。
pub fn row_preactivation(
    layer: &Layer,
    row: usize,
    weights: &[Trit],
    bias: Trit,
    input: &[Trit],
) -> Result<i32> {
    let cols = layer.cols();
    if row >= layer.rows() {
        return Err(Error::OutOfBounds {
            layer: 0,
            row,
            col: 0,
        });
    }
    if weights.len() != cols || input.len() != cols {
        return Err(Error::Shape {
            what: "row weights",
            expected: cols,
            got: weights.len().min(input.len()),
        });
    }
    let mut acc = i32::from(bias.to_i8());
    for (&weight, &value) in weights.iter().zip(input) {
        acc += i32::from(weight.to_i8()) * i32::from(value.to_i8());
    }
    Ok(acc)
}

/// 一行的实际最终输出：普通层取符号，残差层再与跳连输入逐位相加后取符号。
pub fn row_output(
    layer: &Layer,
    row: usize,
    weights: &[Trit],
    bias: Trit,
    input: &[Trit],
) -> Result<Trit> {
    let pre = row_preactivation(layer, row, weights, bias, input)?;
    let act = Trit::sign_of(pre);
    if layer.is_residual() {
        if layer.rows() != layer.cols() {
            return Err(Error::Shape {
                what: "residual",
                expected: layer.rows(),
                got: layer.cols(),
            });
        }
        let skip = input[row];
        Ok(Trit::sign_of(
            i32::from(act.to_i8()) + i32::from(skip.to_i8()),
        ))
    } else {
        Ok(act)
    }
}

/// 校验一组行记录是否与给定行权重 / 偏置一致且逐样本命中目标。
pub fn verify_row_checks(
    layer: &Layer,
    row: usize,
    weights: &[Trit],
    bias: Trit,
    checks: &[RowCheck],
) -> Result<bool> {
    for check in checks {
        let pre = row_preactivation(layer, row, weights, bias, &check.input)?;
        if pre != check.preactivation {
            return Ok(false);
        }
        let output = row_output(layer, row, weights, bias, &check.input)?;
        if output != check.target {
            return Ok(false);
        }
    }
    Ok(true)
}

/// 解一行的最小改动三值编辑。
pub fn solve_row(
    layer: &Layer,
    row: usize,
    constraints: &[RowConstraint],
    options: &RowSolveOptions,
) -> Result<RowSolveOutcome> {
    let cols = layer.cols();
    if row >= layer.rows() {
        return Err(Error::OutOfBounds {
            layer: 0,
            row,
            col: 0,
        });
    }
    if layer.is_residual() && layer.rows() != layer.cols() {
        return Err(Error::Shape {
            what: "residual",
            expected: layer.rows(),
            got: layer.cols(),
        });
    }
    let old_weights = layer
        .row(row)
        .ok_or(Error::OutOfBounds {
            layer: 0,
            row,
            col: 0,
        })?
        .to_vec();
    let old_bias = layer.bias_trit(row).ok_or(Error::OutOfBounds {
        layer: 0,
        row,
        col: 0,
    })?;
    if constraints.iter().any(|c| c.input.len() != cols) {
        let got = constraints
            .iter()
            .find(|c| c.input.len() != cols)
            .map_or(0, |c| c.input.len());
        return Err(Error::Shape {
            what: "row constraint input",
            expected: cols,
            got,
        });
    }
    let n_vars = cols + 1;
    let mut old = Vec::with_capacity(n_vars);
    old.extend(old_weights.iter().map(|t| t.to_i8()));
    old.push(old_bias.to_i8());

    let mut coeffs: Vec<Vec<i8>> = Vec::new();
    let mut needs: Vec<i32> = Vec::new();
    for constraint in constraints {
        let pre = i32::from(old_bias.to_i8())
            + old_weights
                .iter()
                .zip(&constraint.input)
                .map(|(&w, &x)| i32::from(w.to_i8()) * i32::from(x.to_i8()))
                .sum::<i32>();
        let is_residual = layer.is_residual();
        let skip = if is_residual {
            Some(constraint.input[row])
        } else {
            None
        };
        let clauses = target_clauses(constraint.target, skip);
        for (sign, threshold) in clauses {
            let mut row_coeff = Vec::with_capacity(n_vars);
            row_coeff.extend(constraint.input.iter().map(|&x| sign * x.to_i8()));
            row_coeff.push(sign);
            coeffs.push(row_coeff);
            needs.push(threshold - i32::from(sign) * pre);
        }
    }

    if coeffs.is_empty() {
        return Ok(RowSolveOutcome::Solved(RowSolution {
            new_weights: old_weights,
            new_bias: old_bias,
            changed: 0,
            nodes: 0,
        }));
    }

    let mut rem_counts = vec![[0usize; 3]; coeffs.len()];
    for (q, coeff) in coeffs.iter().enumerate() {
        for (j, &c) in coeff.iter().enumerate() {
            let gain = max_gain(c, old[j]);
            rem_counts[q][usize::from(gain)] += 1;
        }
    }

    let max_k = options.max_changes.min(n_vars);
    let mut nodes = 0u64;
    for limit in 0..=max_k {
        let mut assigned = vec![None; n_vars];
        let mut cur = vec![0i32; coeffs.len()];
        let mut chosen: Vec<(usize, i8)> = Vec::new();
        let mut seen: HashSet<u64> = HashSet::new();
        let mut exhausted = false;
        let found = search(
            &coeffs,
            &needs,
            &old,
            &mut assigned,
            &mut cur,
            &mut rem_counts,
            &mut chosen,
            limit,
            options.max_nodes,
            &mut nodes,
            &mut seen,
            &mut exhausted,
        );
        if let Some(deltas) = found {
            let mut changed = 0usize;
            let mut new_weights = Vec::with_capacity(cols);
            for (j, &delta) in deltas.iter().take(cols).enumerate() {
                if delta != 0 {
                    changed += 1;
                }
                let value = old[j] + delta;
                new_weights.push(Trit::from_i8(value).ok_or(Error::InvalidTrit(value))?);
            }
            if deltas[cols] != 0 {
                changed += 1;
            }
            let new_bias_value = old[cols] + deltas[cols];
            let new_bias =
                Trit::from_i8(new_bias_value).ok_or(Error::InvalidTrit(new_bias_value))?;
            return Ok(RowSolveOutcome::Solved(RowSolution {
                new_weights,
                new_bias,
                changed,
                nodes,
            }));
        }
        if exhausted {
            return Ok(RowSolveOutcome::BudgetExhausted { nodes });
        }
    }
    Ok(RowSolveOutcome::Infeasible { nodes })
}

/// 把一个目标输出化成对 pre-activation 的线性约束 `(sign, threshold)`：
/// `sign * pre >= threshold`。残差层按跳连值消去 `act = sign(pre)`。
fn target_clauses(target: Trit, skip: Option<Trit>) -> Vec<(i8, i32)> {
    match skip {
        None => match target {
            Trit::Pos => vec![(1, 1)],
            Trit::Neg => vec![(-1, 1)],
            Trit::Zero => vec![(1, 0), (-1, 0)],
        },
        Some(Trit::Neg) => match target {
            Trit::Pos => vec![(1, 1), (-1, 1)],
            Trit::Neg => vec![(-1, 0)],
            Trit::Zero => vec![(1, 1)],
        },
        Some(Trit::Zero) => match target {
            Trit::Pos => vec![(1, 1)],
            Trit::Neg => vec![(-1, 1)],
            Trit::Zero => vec![(1, 0), (-1, 0)],
        },
        Some(Trit::Pos) => match target {
            Trit::Pos => vec![(1, 0)],
            Trit::Neg => vec![(1, 1), (-1, 1)],
            Trit::Zero => vec![(-1, 1)],
        },
    }
}

fn deltas_for(old: i8) -> &'static [i8; 3] {
    match old {
        -1 => &D_NEG,
        0 => &D_ZERO,
        _ => &D_POS,
    }
}

fn max_gain(coeff: i8, old: i8) -> u8 {
    if coeff > 0 {
        (1 - old) as u8
    } else if coeff < 0 {
        (1 + old) as u8
    } else {
        0
    }
}

fn state_key(chosen: &[(usize, i8)]) -> u64 {
    let mut pairs = chosen.to_vec();
    pairs.sort_unstable();
    let mut hasher = std::collections::hash_map::DefaultHasher::new();
    pairs.hash(&mut hasher);
    hasher.finish()
}

#[allow(clippy::too_many_arguments)]
fn search(
    coeffs: &[Vec<i8>],
    needs: &[i32],
    old: &[i8],
    assigned: &mut [Option<i8>],
    cur: &mut [i32],
    rem_counts: &mut [[usize; 3]],
    chosen: &mut Vec<(usize, i8)>,
    k_rem: usize,
    max_nodes: u64,
    nodes: &mut u64,
    seen: &mut HashSet<u64>,
    exhausted: &mut bool,
) -> Option<Vec<i8>> {
    if *nodes >= max_nodes {
        *exhausted = true;
        return None;
    }
    *nodes += 1;
    let key = state_key(chosen);
    if !seen.insert(key) {
        return None;
    }

    // 每条不等式在剩余改动预算下最多还能获得多少贡献（每变量最多 +2）。
    let mut violated = None;
    let mut worst_deficit = 0i32;
    for (q, need) in needs.iter().enumerate() {
        let deficit = *need - cur[q];
        if deficit <= 0 {
            continue;
        }
        let c1 = rem_counts[q][1];
        let c2 = rem_counts[q][2];
        let take2 = k_rem.min(c2);
        let take1 = (k_rem - take2).min(c1);
        let top = (2 * take2 + take1) as i32;
        if cur[q] + top < *need {
            return None;
        }
        if deficit > worst_deficit {
            worst_deficit = deficit;
            violated = Some(q);
        }
    }
    let Some(q) = violated else {
        let mut deltas = vec![0i8; old.len()];
        for &(var, delta) in chosen.iter() {
            deltas[var] = delta;
        }
        return Some(deltas);
    };
    if k_rem == 0 {
        return None;
    }

    // 收集对选中冲突约束有正贡献的 (变量, 增量) 分支。
    let mut branches: Vec<(i32, usize, i8)> = Vec::new();
    for (j, &coeff) in coeffs[q].iter().enumerate() {
        if coeff == 0 || assigned[j].is_some() {
            continue;
        }
        for &delta in deltas_for(old[j]) {
            if delta == 0 {
                continue;
            }
            let contrib = i32::from(coeff) * i32::from(delta);
            if contrib > 0 {
                branches.push((contrib, j, delta));
            }
        }
    }
    branches.sort_unstable_by(|a, b| b.0.cmp(&a.0).then(a.1.cmp(&b.1)).then(b.2.cmp(&a.2)));

    for (_, var, delta) in branches {
        if assigned[var].is_some() {
            continue;
        }
        assigned[var] = Some(delta);
        chosen.push((var, delta));
        for (q2, coeff) in coeffs.iter().enumerate() {
            let c = coeff[var];
            cur[q2] += i32::from(c) * i32::from(delta);
            let gain = max_gain(c, old[var]);
            rem_counts[q2][usize::from(gain)] -= 1;
        }
        let found = search(
            coeffs,
            needs,
            old,
            assigned,
            cur,
            rem_counts,
            chosen,
            k_rem - 1,
            max_nodes,
            nodes,
            seen,
            exhausted,
        );
        for (q2, coeff) in coeffs.iter().enumerate() {
            let c = coeff[var];
            cur[q2] -= i32::from(c) * i32::from(delta);
            let gain = max_gain(c, old[var]);
            rem_counts[q2][usize::from(gain)] += 1;
        }
        chosen.pop();
        assigned[var] = None;
        if found.is_some() {
            return found;
        }
        if *exhausted {
            return None;
        }
    }
    None
}
