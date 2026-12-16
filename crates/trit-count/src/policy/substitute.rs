//! 策略定义展开：带深度预算的递归替换。

use std::collections::{BTreeMap, HashSet};

use super::{Expr, PolicyError};

/// 定义引用链的递归上限，超过即返回 `Err`，不让小文件打穿线程栈。
const MAX_DEFINITION_DEPTH: usize = 256;

pub(super) fn substitute(
    expr: &Expr,
    definitions: &BTreeMap<String, Expr>,
    expanded: &mut BTreeMap<String, Expr>,
    visiting: &mut HashSet<String>,
    depth: usize,
) -> Result<Expr, PolicyError> {
    if depth > MAX_DEFINITION_DEPTH {
        return Err(PolicyError::TooDeep);
    }
    match expr {
        Expr::Const(value) => Ok(Expr::Const(*value)),
        Expr::Var(name) => {
            if !definitions.contains_key(name) {
                return Ok(Expr::Var(name.clone()));
            }
            if !visiting.insert(name.clone()) {
                return Err(PolicyError::RecursiveDefinition(name.clone()));
            }
            let body = definitions.get(name).expect("definition present").clone();
            let substituted = substitute(&body, definitions, expanded, visiting, depth + 1)?;
            visiting.remove(name);
            expanded.insert(name.clone(), substituted.clone());
            Ok(substituted)
        }
        Expr::Not(a) => Ok(Expr::Not(Box::new(substitute(
            a,
            definitions,
            expanded,
            visiting,
            depth + 1,
        )?))),
        Expr::And(a, b)
        | Expr::Or(a, b)
        | Expr::Xor(a, b)
        | Expr::Implies(a, b)
        | Expr::Equiv(a, b) => {
            let left = substitute(a, definitions, expanded, visiting, depth + 1)?;
            let right = substitute(b, definitions, expanded, visiting, depth + 1)?;
            Ok(match expr {
                Expr::And(..) => Expr::and(left, right),
                Expr::Or(..) => Expr::or(left, right),
                Expr::Xor(..) => Expr::xor(left, right),
                Expr::Implies(..) => Expr::implies(left, right),
                _ => Expr::equiv(left, right),
            })
        }
    }
}
