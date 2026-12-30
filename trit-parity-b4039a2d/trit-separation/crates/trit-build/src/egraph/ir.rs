//! e-graph 规则 IR：算子、e-node 与匹配模式。

use trit_core::value::Ternary;

use super::ClassId;

#[derive(Clone, Copy, PartialEq, Eq, Hash, Debug)]
pub(super) enum Op {
    And,
    Or,
    Xor,
    Implies,
    Equiv,
}

#[derive(Clone, PartialEq, Eq, Hash)]
pub(super) enum Kind {
    Var(usize),
    Const(Ternary),
    Not(ClassId),
    Bin(Op, ClassId, ClassId),
}

/// 规则模式（只有我们自己的规则用它，变量名是 `&'static str`）。
pub(super) enum Pat {
    Var(&'static str),
    Const(Ternary),
    Not(Box<Pat>),
    Bin(Op, Box<Pat>, Box<Pat>),
}

pub(super) struct Rule {
    pub(super) name: &'static str,
    pub(super) lhs: Pat,
    pub(super) rhs: Pat,
}

pub(super) fn v(name: &'static str) -> Pat {
    Pat::Var(name)
}

pub(super) fn k(value: Ternary) -> Pat {
    Pat::Const(value)
}

pub(super) fn not(inner: Pat) -> Pat {
    Pat::Not(Box::new(inner))
}

pub(super) fn bin(op: Op, left: Pat, right: Pat) -> Pat {
    Pat::Bin(op, Box::new(left), Box::new(right))
}

pub(super) fn rule(name: &'static str, lhs: Pat, rhs: Pat) -> Rule {
    Rule { name, lhs, rhs }
}
