//! 符号化等价判定：dual-rail 编码 + SAT。
//!
//! 每个三值量用两个布尔变量表示：`t`（取真）与 `x`（取未知），
//! 并加约束 `¬(t ∧ x)`；`(0,0)=False`、`(1,0)=True`、`(0,1)=Unknown`。
//!
//! 默认每个运算符按所选代数的真值表逐行加子句，K3/Ł3/B3 共用一套编码。
//! 若某些变量被声明为**已知二值**，它们及其所在的纯二值子图改走经典 CNF
//! （AND 3 条、OR 3 条、NOT 2 条、XOR 4 条），不再付 18 条三值子句的代价；
//! 在 0/1 上三套代数一致，因此快速路径与代数无关。
//!
//! 等价判定 = 断言两个根节点“不相等”，UNSAT 即等价；SAT 时从模型里取反例。

use std::collections::HashSet;

use varisat::{Lit, Var};

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::limits::{Limits, check_expr};
use trit_core::value::Ternary;
use trit_eval::{Assignment, EquivalenceResult, assignment_index};

use crate::encoder::{Encoder, build};

/// 符号化判定错误。
#[derive(Debug, thiserror::Error)]
pub enum SymbolicError {
    /// SAT 求解器报错。
    #[error("SAT 求解失败: {0}")]
    Solver(String),
    /// 表达式超出资源预算。
    #[error("表达式超出预算: {0}")]
    Limit(#[from] trit_core::limits::LimitError),
}

/// 编码规模（变量数 / 子句数），用于验证二值快速路径的收益。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct EncodingSize {
    /// SAT 变量数（含共享的 false 常量）。
    pub variables: usize,
    /// 子句数（含常量、门与等价断言）。
    pub clauses: usize,
}

pub fn equivalent_symbolic_with(
    a: &Expr,
    b: &Expr,
    alg: Algebra,
    binary_vars: &HashSet<String>,
) -> Result<EquivalenceResult, SymbolicError> {
    for expr in [a, b] {
        check_expr(expr, Limits::default())?;
    }
    let (mut enc, vars) = build(a, b, alg, binary_vars);
    let sat = enc
        .solver
        .solve()
        .map_err(|e| SymbolicError::Solver(e.to_string()))?;
    if !sat {
        return Ok(EquivalenceResult {
            equivalent: true,
            counterexample: None,
            counterexample_assignment: None,
            variable_count: vars.len(),
        });
    }
    let model = enc
        .solver
        .model()
        .ok_or_else(|| SymbolicError::Solver("SAT 但没有模型".to_string()))?;
    let trues: HashSet<Var> = model
        .iter()
        .filter(|lit| lit.is_positive())
        .map(|lit| lit.var())
        .collect();
    let mut assignment = Assignment::new();
    for name in &vars {
        let node = enc.vars[name];
        let value = if trues.contains(&node.t) {
            Ternary::True
        } else if trues.contains(&node.x) {
            Ternary::Unknown
        } else {
            Ternary::False
        };
        assignment.set(name.clone(), value);
    }
    let index = assignment_index(&assignment, &vars);
    Ok(EquivalenceResult {
        equivalent: false,
        counterexample: index,
        counterexample_assignment: Some(assignment),
        variable_count: vars.len(),
    })
}

/// 用 SAT 判定等价（所有变量都按三值处理）。
pub fn equivalent_symbolic(
    a: &Expr,
    b: &Expr,
    alg: Algebra,
) -> Result<EquivalenceResult, SymbolicError> {
    equivalent_symbolic_with(a, b, alg, &HashSet::new())
}

/// 最小反例：只保留区分两边所必需的变量。
///
/// 返回 `None` 表示等价。返回的是**充分的**部分赋值：未出现的变量在各自域内
/// 任取，两边仍然不相等。最小化用对偶检查——删掉变量后若“两边相等”不可满足，
/// 才允许删除，因此不会得到“只保证存在某个补全”的空反例。
pub fn minimal_counterexample(
    a: &Expr,
    b: &Expr,
    alg: Algebra,
    binary_vars: &HashSet<String>,
) -> Result<Option<Assignment>, SymbolicError> {
    for expr in [a, b] {
        check_expr(expr, Limits::default())?;
    }
    let (mut enc, vars) = build(a, b, alg, binary_vars);
    let sat = enc
        .solver
        .solve()
        .map_err(|e| SymbolicError::Solver(e.to_string()))?;
    if !sat {
        return Ok(None);
    }
    let model = enc
        .solver
        .model()
        .ok_or_else(|| SymbolicError::Solver("SAT 但没有模型".to_string()))?;
    let trues: HashSet<Var> = model
        .iter()
        .filter(|lit| lit.is_positive())
        .map(|lit| lit.var())
        .collect();
    let values = model_values(&enc, &vars, &trues);

    // 对偶编码：断言 a == b。固定保留变量后若仍可相等，说明该变量必须保留。
    let mut eq = Encoder::new(alg, binary_vars);
    let ea = eq.encode(a);
    let eb = eq.encode(b);
    eq.assert_equal(ea, eb);

    let mut keep = vec![true; vars.len()];
    for i in 0..vars.len() {
        keep[i] = false;
        let lits = assumptions(&eq, &vars, &values, &keep);
        eq.solver.assume(&lits);
        let sat = eq
            .solver
            .solve()
            .map_err(|e| SymbolicError::Solver(e.to_string()))?;
        if sat {
            keep[i] = true;
        }
    }

    let mut assignment = Assignment::new();
    for (i, name) in vars.iter().enumerate() {
        if keep[i] {
            assignment.set(name.clone(), values[i]);
        }
    }
    Ok(Some(assignment))
}

/// `node ≠ value` 的两个字面量（析取）。
pub(crate) fn model_values(enc: &Encoder, vars: &[String], trues: &HashSet<Var>) -> Vec<Ternary> {
    vars.iter()
        .map(|name| {
            let node = enc.vars[name];
            if trues.contains(&node.t) {
                Ternary::True
            } else if trues.contains(&node.x) {
                Ternary::Unknown
            } else {
                Ternary::False
            }
        })
        .collect()
}

fn assumptions(enc: &Encoder, vars: &[String], values: &[Ternary], keep: &[bool]) -> Vec<Lit> {
    let mut lits = Vec::new();
    for (i, name) in vars.iter().enumerate() {
        if !keep[i] {
            continue;
        }
        let node = enc.vars[name];
        match values[i] {
            Ternary::True => lits.push(Lit::from_var(node.t, true)),
            Ternary::Unknown => {
                lits.push(Lit::from_var(node.t, false));
                lits.push(Lit::from_var(node.x, true));
            }
            Ternary::False => {
                lits.push(Lit::from_var(node.t, false));
                lits.push(Lit::from_var(node.x, false));
            }
        }
    }
    lits
}

/// 是否存在合法赋值使表达式为 `True`；返回一个见证。
pub fn satisfiable(
    expr: &Expr,
    alg: Algebra,
    binary_vars: &HashSet<String>,
) -> Result<Option<Assignment>, SymbolicError> {
    check_expr(expr, Limits::default())?;
    let vars = expr.variables();
    let mut enc = Encoder::new(alg, binary_vars);
    let node = enc.encode(expr);
    enc.clause(&[Lit::from_var(node.t, true)]);
    enc.clause(&[Lit::from_var(node.x, false)]);
    let sat = enc
        .solver
        .solve()
        .map_err(|e| SymbolicError::Solver(e.to_string()))?;
    if !sat {
        return Ok(None);
    }
    let model = enc
        .solver
        .model()
        .ok_or_else(|| SymbolicError::Solver("SAT 但没有模型".to_string()))?;
    let trues: HashSet<Var> = model
        .iter()
        .filter(|lit| lit.is_positive())
        .map(|lit| lit.var())
        .collect();
    let mut assignment = Assignment::new();
    for name in &vars {
        let node = enc.vars[name];
        let value = if trues.contains(&node.t) {
            Ternary::True
        } else if trues.contains(&node.x) {
            Ternary::Unknown
        } else {
            Ternary::False
        };
        assignment.set(name.clone(), value);
    }
    Ok(Some(assignment))
}

/// 策略验证的元逻辑查询：前提**确定为 True**、断言**不为 True** 的合法赋值。
///
/// 三值的 `premise ⇒ assertion` 恒真并不等价于“只在前提为 True 的赋值上检查断言”：
/// 后者需要在导轨层直接约束 `premise = (t=1, x=0)` 与 `assertion.t = 0`。
pub fn premise_counterexample(
    premise: &Expr,
    assertion: &Expr,
    alg: Algebra,
    binary_vars: &HashSet<String>,
) -> Result<Option<Assignment>, SymbolicError> {
    for expr in [premise, assertion] {
        check_expr(expr, Limits::default())?;
    }
    let mut vars = premise.variables();
    for v in assertion.variables() {
        if !vars.contains(&v) {
            vars.push(v);
        }
    }
    let mut enc = Encoder::new(alg, binary_vars);
    let p = enc.encode(premise);
    let a = enc.encode(assertion);
    enc.clause(&[Lit::from_var(p.t, true)]);
    enc.clause(&[Lit::from_var(p.x, false)]);
    enc.clause(&[Lit::from_var(a.t, false)]);
    let sat = enc
        .solver
        .solve()
        .map_err(|e| SymbolicError::Solver(e.to_string()))?;
    if !sat {
        return Ok(None);
    }
    let model = enc
        .solver
        .model()
        .ok_or_else(|| SymbolicError::Solver("SAT 但没有模型".to_string()))?;
    let trues: HashSet<Var> = model
        .iter()
        .filter(|lit| lit.is_positive())
        .map(|lit| lit.var())
        .collect();
    let mut assignment = Assignment::new();
    for name in &vars {
        let node = enc.vars[name];
        let value = if trues.contains(&node.t) {
            Ternary::True
        } else if trues.contains(&node.x) {
            Ternary::Unknown
        } else {
            Ternary::False
        };
        assignment.set(name.clone(), value);
    }
    Ok(Some(assignment))
}

/// 只构建编码并返回规模，不求解；用于验证二值快速路径的收益。
pub fn encoding_size(
    a: &Expr,
    b: &Expr,
    alg: Algebra,
    binary_vars: &HashSet<String>,
) -> Result<EncodingSize, SymbolicError> {
    for expr in [a, b] {
        check_expr(expr, Limits::default())?;
    }
    let (enc, _vars) = build(a, b, alg, binary_vars);
    Ok(EncodingSize {
        variables: enc.next_var_count(),
        clauses: enc.clause_count(),
    })
}
