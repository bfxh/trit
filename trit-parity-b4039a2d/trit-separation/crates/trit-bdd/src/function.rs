//! 完整三值函数的口径与真值表构造。
//!
//! 现有 `quantify_bdd*` 读的是「表达式 = True」的合法域 BDD（含合法域守卫），
//! 不含 `Unknown` 那一半。这里的 [`function_bdd_nodes`] 给出表达式的**两半**
//! 节点数（`t` 半 + `x` 半，不含守卫）；[`function_bdd_nodes_from_table`]
//! 与 [`boolean_bdd_nodes_from_table`] 从真值表直接构造规范 OBDD 并数节点，
//! 用于指数墙对照。

use std::collections::{HashMap, HashSet};

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::limits::{Limits, check_expr};
use trit_core::value::Ternary;

use crate::encode::Encoder;
use crate::order::merge_order;
use crate::{BddError, BddRequest};

/// 完整三值函数的双导轨 BDD 节点数（两半分开计，不含合法域守卫）。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct FunctionNodes {
    /// 「= True」半图（`t` 导轨）的节点数。
    pub true_nodes: usize,
    /// 「= Unknown」半图（`x` 导轨）的节点数。
    pub unknown_nodes: usize,
    /// 两半之和。
    pub total_nodes: usize,
}

/// 真值表构造错误。
#[derive(Debug, Clone, PartialEq, Eq, thiserror::Error)]
pub enum TableError {
    /// 变量数太大，真值表长度或 BDD 变量编号溢出。
    #[error("变量数 {0} 太大（真值表长度或 BDD 变量编号溢出）")]
    TooLarge(usize),
    /// 真值表长度与变量数不匹配。
    #[error("真值表长度 {actual} 与变量数 {vars} 的期望长度 {expected} 不一致")]
    Length {
        /// 变量数。
        vars: usize,
        /// 期望长度。
        expected: usize,
        /// 实际长度。
        actual: usize,
    },
}

/// 编码表达式，返回完整三值函数两半 BDD 的节点数。
///
/// 节点数取 `Bdd::size()`（biodivine 口径，含终端指针），不含 `¬(t ∧ x)`
/// 合法域守卫；二值变量的 `x` 半恒为 `false`，计 0。
pub fn function_bdd_nodes(
    expr: &Expr,
    alg: Algebra,
    binary_vars: &HashSet<String>,
    request: &BddRequest<'_>,
) -> Result<FunctionNodes, BddError> {
    check_expr(expr, Limits::default())?;
    let all = expr.variables();
    let vars = match request.order {
        Some(order) => merge_order(&all, order),
        None => all,
    };
    let mut enc = Encoder::new(alg, &vars, binary_vars, request.limits)?;
    let node = enc.encode(expr)?;
    let unknown_nodes = if node.binary { 0 } else { node.x.size() };
    Ok(FunctionNodes {
        true_nodes: node.t.size(),
        unknown_nodes,
        total_nodes: node.t.size() + unknown_nodes,
    })
}

/// 由完整三值真值表直接构造规范双导轨 OBDD（导轨序 `t0,x0,t1,x1,…`）并数节点。
///
/// `values` 按 `trit_eval::assignment_index` 编号（`False = 0`、`True = 1`、
/// `Unknown = 2`，`vars[0]` 是最低位），长度必须为 `3^n`。节点数与
/// [`function_bdd_nodes`] 同口径（`Bdd::size`：内部节点 + 终端指针，常假记 1）；
/// 非法导轨码 `(t,x) = (1,1)` 在两半里都取 `False`。
pub fn function_bdd_nodes_from_table(
    vars: &[String],
    values: &[Ternary],
) -> Result<FunctionNodes, TableError> {
    let n = vars.len();
    if n.saturating_mul(2) > u16::MAX as usize {
        return Err(TableError::TooLarge(n));
    }
    let expected = 3usize
        .checked_pow(u32::try_from(n).map_err(|_| TableError::TooLarge(n))?)
        .ok_or(TableError::TooLarge(n))?;
    if values.len() != expected {
        return Err(TableError::Length {
            vars: n,
            expected,
            actual: values.len(),
        });
    }
    let true_nodes = bdd_size(ternary_half_nodes(values, Ternary::True));
    let unknown_nodes = bdd_size(ternary_half_nodes(values, Ternary::Unknown));
    Ok(FunctionNodes {
        true_nodes,
        unknown_nodes,
        total_nodes: true_nodes + unknown_nodes,
    })
}

/// 单半（取 `pick`）的规范双导轨节点数：`values[0]` 是 `vars[0]` 的最低位。
fn ternary_half_nodes(values: &[Ternary], pick: Ternary) -> usize {
    let mut ids: Vec<u32> = values.iter().map(|v| u32::from(*v == pick)).collect();
    let mut nodes = 0usize;
    while ids.len() > 1 {
        let stride = ids.len() / 3;
        let mut map_x: HashMap<(u32, u32), u32> = HashMap::new();
        let mut map_t: HashMap<(u32, u32), u32> = HashMap::new();
        let mut next = Vec::with_capacity(stride);
        for p in 0..stride {
            // 三元数字序：0 = False、1 = True、2 = Unknown。
            let f = ids[p];
            let t = ids[p + stride];
            let u = ids[p + 2 * stride];
            let node_x = mk(&mut map_x, f, u, &mut nodes);
            let node_t = mk(&mut map_x, t, 0, &mut nodes);
            next.push(mk(&mut map_t, node_x, node_t, &mut nodes));
        }
        ids = next;
    }
    nodes
}

/// 任意布尔真值表的规范 OBDD 节点数（`Bdd::size` 口径），`bits` 以 `vars[0]` 为最低位。
///
/// 这是「2n 根导轨当独立布尔变量」的二进制最坏情形基线，与三值函数的合法域无关。
pub fn boolean_bdd_nodes_from_table(vars: &[String], bits: &[bool]) -> Result<usize, TableError> {
    let m = vars.len();
    if m > u16::MAX as usize {
        return Err(TableError::TooLarge(m));
    }
    let expected = 1usize
        .checked_shl(u32::try_from(m).map_err(|_| TableError::TooLarge(m))?)
        .ok_or(TableError::TooLarge(m))?;
    if bits.len() != expected {
        return Err(TableError::Length {
            vars: m,
            expected,
            actual: bits.len(),
        });
    }
    let mut ids: Vec<u32> = bits.iter().map(|b| u32::from(*b)).collect();
    let mut nodes = 0usize;
    while ids.len() > 1 {
        let stride = ids.len() / 2;
        let mut map: HashMap<(u32, u32), u32> = HashMap::new();
        let mut next = Vec::with_capacity(stride);
        for p in 0..stride {
            // 低半（该位 0）在前，高半（该位 1）在后。
            next.push(mk(&mut map, ids[p], ids[p + stride], &mut nodes));
        }
        ids = next;
    }
    Ok(bdd_size(nodes))
}

/// `Bdd::size` 口径：有内部节点时 = 内部节点 + 2（两根终端），常假 = 1。
fn bdd_size(internal: usize) -> usize {
    if internal == 0 { 1 } else { internal + 2 }
}

/// 唯一表 + 约简（小孩同号则抹掉该层）；`lo == hi` 时直接返回小孩。
fn mk(map: &mut HashMap<(u32, u32), u32>, lo: u32, hi: u32, nodes: &mut usize) -> u32 {
    if lo == hi {
        return lo;
    }
    if let Some(&id) = map.get(&(lo, hi)) {
        return id;
    }
    *nodes += 1;
    let id = u32::try_from(*nodes + 1).unwrap_or(u32::MAX);
    map.insert((lo, hi), id);
    id
}
