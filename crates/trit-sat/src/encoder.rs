//! dual-rail + SAT 编码器：三值门真值表、二值快速路径与可回收 CNF 子句。

use std::collections::{HashMap, HashSet};

use varisat::{ExtendFormula, Lit, Solver, Var};

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::value::Ternary;

pub(crate) type Rails = (Var, Var);

#[derive(Clone, Copy)]
pub(crate) struct Node {
    pub(crate) t: Var,
    pub(crate) x: Var,
    pub(crate) binary: bool,
}

pub(crate) struct Encoder {
    pub(crate) solver: Solver<'static>,
    next: usize,
    clauses: Vec<Vec<Lit>>,
    clause_count: usize,
    alg: Algebra,
    false_var: Var,
    pub(crate) vars: HashMap<String, Node>,
    binary_vars: HashSet<String>,
}

impl Encoder {
    pub(crate) fn new(alg: Algebra, binary_vars: &HashSet<String>) -> Self {
        let mut solver = Solver::new();
        let false_var = Var::from_index(0);
        solver.add_clause(&[Self::lit(false_var, false)]);
        Self {
            solver,
            next: 1,
            clauses: vec![vec![Self::lit(false_var, false)]],
            clause_count: 1,
            alg,
            false_var,
            vars: HashMap::new(),
            binary_vars: binary_vars.clone(),
        }
    }

    fn lit(var: Var, positive: bool) -> Lit {
        Lit::from_var(var, positive)
    }

    pub(crate) fn clause(&mut self, lits: &[Lit]) {
        self.solver.add_clause(lits);
        self.clauses.push(lits.to_vec());
        self.clause_count += 1;
    }

    pub(crate) fn clauses(&self) -> &[Vec<Lit>] {
        &self.clauses
    }

    pub(crate) fn next_var_count(&self) -> usize {
        self.next
    }

    pub(crate) fn clause_count(&self) -> usize {
        self.clause_count
    }

    fn fresh_var(&mut self) -> Var {
        let var = Var::from_index(self.next);
        self.next += 1;
        var
    }

    /// 一对三值导轨，带 `¬(t ∧ x)`。
    fn ternary_pair(&mut self) -> Rails {
        let t = self.fresh_var();
        let x = self.fresh_var();
        self.clause(&[Self::lit(t, false), Self::lit(x, false)]);
        (t, x)
    }

    pub(crate) fn encode(&mut self, expr: &Expr) -> Node {
        let alg = self.alg;
        match expr {
            Expr::Const(value) => {
                let t = self.fresh_var();
                match value {
                    Ternary::False => {
                        self.clause(&[Self::lit(t, false)]);
                        Node {
                            t,
                            x: self.false_var,
                            binary: true,
                        }
                    }
                    Ternary::True => {
                        self.clause(&[Self::lit(t, true)]);
                        Node {
                            t,
                            x: self.false_var,
                            binary: true,
                        }
                    }
                    Ternary::Unknown => {
                        let x = self.fresh_var();
                        self.clause(&[Self::lit(t, false)]);
                        self.clause(&[Self::lit(x, true)]);
                        Node {
                            t,
                            x,
                            binary: false,
                        }
                    }
                }
            }
            Expr::Var(name) => {
                if let Some(node) = self.vars.get(name) {
                    return *node;
                }
                let node = if self.binary_vars.contains(name) {
                    Node {
                        t: self.fresh_var(),
                        x: self.false_var,
                        binary: true,
                    }
                } else {
                    let (t, x) = self.ternary_pair();
                    Node {
                        t,
                        x,
                        binary: false,
                    }
                };
                self.vars.insert(name.clone(), node);
                node
            }
            Expr::Not(a) => {
                let a = self.encode(a);
                if a.binary {
                    let y = self.fresh_var();
                    self.clause(&[Self::lit(a.t, true), Self::lit(y, true)]);
                    self.clause(&[Self::lit(a.t, false), Self::lit(y, false)]);
                    Node {
                        t: y,
                        x: self.false_var,
                        binary: true,
                    }
                } else {
                    let out = self.ternary_pair();
                    self.table(&[a], out, |v| alg.not(v[0]));
                    Node {
                        t: out.0,
                        x: out.1,
                        binary: false,
                    }
                }
            }
            Expr::And(a, b) => {
                let a = self.encode(a);
                let b = self.encode(b);
                if a.binary && b.binary {
                    let y = self.binary_and(a.t, b.t);
                    Node {
                        t: y,
                        x: self.false_var,
                        binary: true,
                    }
                } else {
                    let out = self.ternary_pair();
                    self.table(&[a, b], out, |v| alg.and(v[0], v[1]));
                    Node {
                        t: out.0,
                        x: out.1,
                        binary: false,
                    }
                }
            }
            Expr::Or(a, b) => {
                let a = self.encode(a);
                let b = self.encode(b);
                if a.binary && b.binary {
                    let y = self.binary_or(a.t, b.t);
                    Node {
                        t: y,
                        x: self.false_var,
                        binary: true,
                    }
                } else {
                    let out = self.ternary_pair();
                    self.table(&[a, b], out, |v| alg.or(v[0], v[1]));
                    Node {
                        t: out.0,
                        x: out.1,
                        binary: false,
                    }
                }
            }
            Expr::Xor(a, b) => {
                let a = self.encode(a);
                let b = self.encode(b);
                if a.binary && b.binary {
                    let y = self.binary_strong_add(a.t, b.t);
                    Node {
                        t: y,
                        x: self.false_var,
                        binary: true,
                    }
                } else {
                    let out = self.ternary_pair();
                    self.table(&[a, b], out, |v| alg.strong_add(v[0], v[1]));
                    Node {
                        t: out.0,
                        x: out.1,
                        binary: false,
                    }
                }
            }
            Expr::Implies(a, b) => {
                let a = self.encode(a);
                let b = self.encode(b);
                if a.binary && b.binary {
                    let y = self.binary_implies(a.t, b.t);
                    Node {
                        t: y,
                        x: self.false_var,
                        binary: true,
                    }
                } else {
                    let out = self.ternary_pair();
                    self.table(&[a, b], out, |v| alg.implies(v[0], v[1]));
                    Node {
                        t: out.0,
                        x: out.1,
                        binary: false,
                    }
                }
            }
            Expr::Equiv(a, b) => {
                let a = self.encode(a);
                let b = self.encode(b);
                if a.binary && b.binary {
                    let y = self.binary_equiv(a.t, b.t);
                    Node {
                        t: y,
                        x: self.false_var,
                        binary: true,
                    }
                } else {
                    let out = self.ternary_pair();
                    self.table(&[a, b], out, |v| alg.equiv(v[0], v[1]));
                    Node {
                        t: out.0,
                        x: out.1,
                        binary: false,
                    }
                }
            }
        }
    }

    /// 经典 CNF：`y = a ∧ b`。
    fn binary_and(&mut self, a: Var, b: Var) -> Var {
        let y = self.fresh_var();
        self.clause(&[Self::lit(a, false), Self::lit(b, false), Self::lit(y, true)]);
        self.clause(&[Self::lit(a, true), Self::lit(y, false)]);
        self.clause(&[Self::lit(b, true), Self::lit(y, false)]);
        y
    }

    /// 经典 CNF：`y = a ∨ b`。
    fn binary_or(&mut self, a: Var, b: Var) -> Var {
        let y = self.fresh_var();
        self.clause(&[Self::lit(a, true), Self::lit(b, true), Self::lit(y, false)]);
        self.clause(&[Self::lit(a, false), Self::lit(y, true)]);
        self.clause(&[Self::lit(b, false), Self::lit(y, true)]);
        y
    }

    /// 二值操作数上的 `⊕`（强加法）：K3/B3 是 `∧`，Ł3 是 `∨`——不是经典异或。
    fn binary_strong_add(&mut self, a: Var, b: Var) -> Var {
        match self.alg {
            Algebra::Lukasiewicz => self.binary_or(a, b),
            Algebra::Kleene | Algebra::Bochvar => self.binary_and(a, b),
        }
    }

    /// 经典 CNF：`y = a ⇒ b`。
    fn binary_implies(&mut self, a: Var, b: Var) -> Var {
        let y = self.fresh_var();
        self.clause(&[Self::lit(a, true), Self::lit(y, true)]);
        self.clause(&[Self::lit(b, false), Self::lit(y, true)]);
        self.clause(&[Self::lit(a, false), Self::lit(b, true), Self::lit(y, false)]);
        y
    }

    /// 经典 CNF：`y = (a ≡ b)`。
    fn binary_equiv(&mut self, a: Var, b: Var) -> Var {
        let y = self.fresh_var();
        self.clause(&[Self::lit(a, false), Self::lit(b, false), Self::lit(y, true)]);
        self.clause(&[Self::lit(a, true), Self::lit(b, true), Self::lit(y, true)]);
        self.clause(&[Self::lit(a, true), Self::lit(b, false), Self::lit(y, false)]);
        self.clause(&[Self::lit(a, false), Self::lit(b, true), Self::lit(y, false)]);
        y
    }

    /// 三值门：按真值表逐行加子句。
    ///
    /// 输出“恰好等于某值”是两根导轨的合取，必须拆成两条子句；
    /// 单条子句会放行其他取值。
    fn table(&mut self, ins: &[Node], out: Rails, f: impl Fn(&[Ternary]) -> Ternary) {
        let combos = 3usize.pow(ins.len() as u32);
        for idx in 0..combos {
            let mut rest = idx;
            let mut values = Vec::with_capacity(ins.len());
            let mut base = Vec::with_capacity(ins.len() * 2);
            for node in ins {
                let value = match rest % 3 {
                    0 => Ternary::False,
                    1 => Ternary::True,
                    _ => Ternary::Unknown,
                };
                rest /= 3;
                values.push(value);
                match value {
                    Ternary::False => {
                        base.push(Self::lit(node.t, true));
                        base.push(Self::lit(node.x, true));
                    }
                    Ternary::True => {
                        base.push(Self::lit(node.t, false));
                        base.push(Self::lit(node.x, true));
                    }
                    Ternary::Unknown => {
                        base.push(Self::lit(node.t, true));
                        base.push(Self::lit(node.x, false));
                    }
                }
            }
            let (t_pos, x_pos) = match f(&values) {
                Ternary::False => (false, false),
                Ternary::True => (true, false),
                Ternary::Unknown => (false, true),
            };
            let mut t_clause = base.clone();
            t_clause.push(Self::lit(out.0, t_pos));
            self.clause(&t_clause);
            let mut x_clause = base;
            x_clause.push(Self::lit(out.1, x_pos));
            self.clause(&x_clause);
        }
    }

    /// 断言 a 与 b 相等（用于最小反例的对偶检查）。
    pub(crate) fn assert_equal(&mut self, a: Node, b: Node) {
        let pairs = [
            (Ternary::False, Ternary::True),
            (Ternary::False, Ternary::Unknown),
            (Ternary::True, Ternary::False),
            (Ternary::True, Ternary::Unknown),
            (Ternary::Unknown, Ternary::False),
            (Ternary::Unknown, Ternary::True),
        ];
        for (va, vb) in pairs {
            let mut lits = neq_lits(a, va);
            lits.extend(neq_lits(b, vb));
            self.clause(&lits);
        }
    }

    pub(crate) fn assert_unequal(&mut self, a: Node, b: Node) {
        // 不相等 ⇔ 不能同时 False、不能同时 True、不能同时 Unknown。
        self.clause(&[
            Self::lit(a.t, true),
            Self::lit(a.x, true),
            Self::lit(b.t, true),
            Self::lit(b.x, true),
        ]);
        self.clause(&[
            Self::lit(a.t, false),
            Self::lit(a.x, true),
            Self::lit(b.t, false),
            Self::lit(b.x, true),
        ]);
        self.clause(&[
            Self::lit(a.t, true),
            Self::lit(a.x, false),
            Self::lit(b.t, true),
            Self::lit(b.x, false),
        ]);
    }
}

pub(crate) fn union_vars(a: &Expr, b: &Expr) -> Vec<String> {
    let mut vars = a.variables();
    for v in b.variables() {
        if !vars.contains(&v) {
            vars.push(v);
        }
    }
    vars
}

pub(crate) fn build(
    a: &Expr,
    b: &Expr,
    alg: Algebra,
    binary_vars: &HashSet<String>,
) -> (Encoder, Vec<String>) {
    let vars = union_vars(a, b);
    let mut enc = Encoder::new(alg, binary_vars);
    let ra = enc.encode(a);
    let rb = enc.encode(b);
    enc.assert_unequal(ra, rb);
    (enc, vars)
}

/// 用 SAT 判定等价；`binary_vars` 里的变量被固定为已知二值，其子图走经典 CNF。
fn neq_lits(node: Node, value: Ternary) -> Vec<Lit> {
    match value {
        Ternary::False => vec![Lit::from_var(node.t, true), Lit::from_var(node.x, true)],
        Ternary::True => vec![Lit::from_var(node.t, false), Lit::from_var(node.x, true)],
        Ternary::Unknown => vec![Lit::from_var(node.t, true), Lit::from_var(node.x, false)],
    }
}
