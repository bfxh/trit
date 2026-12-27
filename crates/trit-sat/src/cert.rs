//! 可独立复算的 UNSAT 证明证书。
//!
//! `equivalent_symbolic_certified` 先让 SAT 求解器输出 DRAT 证明，再把
//! “CNF + DRAT 证明”交给本模块的检查器逐步复算；检查器不调用 SAT 求解器，
//! 只做 RUP/RAT 与单位传播。只有证书复算通过，才返回“两边等价”。

use std::collections::HashSet;

use varisat::{ExtendFormula, ProofFormat, Solver, Var};

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::limits::{Limits, check_expr};
use trit_eval::{Assignment, EquivalenceResult, assignment_index};

use crate::encoder::build;
use crate::symbolic::{SymbolicError, model_values};

/// 证书解析与检查的限制。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct CertLimits {
    /// 最多接受的证明步骤数。
    pub max_steps: usize,
    /// 单条证明子句最多字面量数。
    pub max_clause_len: usize,
    /// 全部证明子句的字面量总数上限。
    pub max_total_lits: usize,
}

impl Default for CertLimits {
    fn default() -> Self {
        Self {
            max_steps: 2_000_000,
            max_clause_len: 1_000_000,
            max_total_lits: 20_000_000,
        }
    }
}

/// 证书格式或复算错误。
#[derive(Debug, Clone, PartialEq, Eq, thiserror::Error)]
pub enum CertError {
    /// 字面量使用了超出 `num_vars` 的变量。
    #[error("证书使用了越界变量 {var}（声明 {num_vars} 个变量）")]
    VarOutOfRange {
        /// 实际出现的变量号（从 1 开始）。
        var: usize,
        /// 公式声明的变量总数。
        num_vars: usize,
    },
    /// 某一步既不是 RUP，也不满足该步主元的 RAT 条件。
    #[error("证明第 {step} 步既不是 RUP 也不满足 RAT")]
    InvalidProofStep {
        /// 从 0 开始的步骤编号。
        step: usize,
    },
    /// 证明步骤数超过预算。
    #[error("证明步骤数 {steps} 超过上限 {limit}")]
    TooManySteps {
        /// 实际步骤数。
        steps: usize,
        /// 上限。
        limit: usize,
    },
    /// 单条子句过长。
    #[error("证明子句长度 {len} 超过上限 {limit}")]
    ClauseTooLong {
        /// 实际长度。
        len: usize,
        /// 上限。
        limit: usize,
    },
    /// 证明字面量总数超过预算。
    #[error("证明字面量总数 {total} 超过上限 {limit}")]
    TooManyLiterals {
        /// 实际总数。
        total: usize,
        /// 上限。
        limit: usize,
    },
    /// DRAT 文本无法解析。
    #[error("DRAT 证明格式错误：{0}")]
    BadFormat(String),
    /// 所有步骤都合法，但既没有空子句，也没有根层单位传播冲突。
    #[error("证明没有推出空子句，且根层单位传播没有冲突")]
    MissingEmptyClause,
    /// SAT 求解器或证明输出失败。
    #[error("SAT 求解器失败：{0}")]
    Solver(String),
}

/// DIMACS 整数 CNF 公式。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Cnf {
    num_vars: usize,
    clauses: Vec<Vec<i32>>,
}

impl Cnf {
    /// 构造 CNF，并检查每个字面量都为非零且变量号在 `1..=num_vars` 内。
    pub fn new(num_vars: usize, clauses: Vec<Vec<i32>>) -> Result<Self, CertError> {
        for clause in &clauses {
            for &lit in clause {
                checked_var(lit, num_vars)?;
            }
        }
        Ok(Self { num_vars, clauses })
    }

    /// 变量总数。
    pub fn num_vars(&self) -> usize {
        self.num_vars
    }

    /// 原始子句表。
    pub fn clauses(&self) -> &[Vec<i32>] {
        &self.clauses
    }

    /// 输出 DIMACS CNF 文本。
    pub fn to_dimacs(&self) -> String {
        let mut out = format!("p cnf {} {}\n", self.num_vars, self.clauses.len());
        for clause in &self.clauses {
            for &lit in clause {
                out.push_str(&lit.to_string());
                out.push(' ');
            }
            out.push_str("0\n");
        }
        out
    }
}

/// DRAT 证明步骤：添加或删除一条子句。
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum ProofStep {
    /// 添加一条子句；第一个字面量是 RAT 检查的主元。
    Add(Vec<i32>),
    /// 删除一条子句；删不存在的子句按无操作处理。
    Delete(Vec<i32>),
}

/// 解析后的 DRAT 证明。
#[derive(Debug, Clone, PartialEq, Eq, Default)]
pub struct DratProof {
    steps: Vec<ProofStep>,
}

impl DratProof {
    /// 从 DRAT 文本解析证明；`d` 开头的一行是删除步骤，其余是添加步骤。
    pub fn parse(text: &str, limits: CertLimits) -> Result<Self, CertError> {
        let mut steps = Vec::new();
        let mut total_lits = 0usize;
        for (line_idx, raw) in text.lines().enumerate() {
            let line = raw.trim();
            if line.is_empty() || line.starts_with('c') {
                continue;
            }
            let mut tokens = line.split_whitespace();
            let first = tokens.next().unwrap_or_default();
            let (delete, first_lit) = if first == "d" {
                (true, None)
            } else {
                (false, Some(first))
            };
            let mut lits = Vec::new();
            let mut terminated = false;
            let iter = first_lit.into_iter().chain(tokens);
            for tok in iter {
                if tok == "0" {
                    terminated = true;
                    break;
                }
                let value: i64 = tok.parse().map_err(|_| {
                    CertError::BadFormat(format!("第 {} 行出现非整数字面量 {tok}", line_idx + 1))
                })?;
                if value == 0 {
                    terminated = true;
                    break;
                }
                if value < i64::from(i32::MIN) || value > i64::from(i32::MAX) {
                    return Err(CertError::BadFormat(format!(
                        "第 {} 行字面量 {tok} 超出 i32 范围",
                        line_idx + 1
                    )));
                }
                lits.push(value as i32);
                if lits.len() > limits.max_clause_len {
                    return Err(CertError::ClauseTooLong {
                        len: lits.len(),
                        limit: limits.max_clause_len,
                    });
                }
            }
            if !terminated {
                return Err(CertError::BadFormat(format!(
                    "第 {} 行没有以 0 结尾",
                    line_idx + 1
                )));
            }
            if steps.len() >= limits.max_steps {
                return Err(CertError::TooManySteps {
                    steps: steps.len() + 1,
                    limit: limits.max_steps,
                });
            }
            total_lits = total_lits.saturating_add(lits.len());
            if total_lits > limits.max_total_lits {
                return Err(CertError::TooManyLiterals {
                    total: total_lits,
                    limit: limits.max_total_lits,
                });
            }
            steps.push(if delete {
                ProofStep::Delete(lits)
            } else {
                ProofStep::Add(lits)
            });
        }
        Ok(Self { steps })
    }

    /// 步骤切片。
    pub fn steps(&self) -> &[ProofStep] {
        &self.steps
    }

    /// 输出标准 DRAT 文本。
    pub fn to_text(&self) -> String {
        let mut out = String::new();
        for step in &self.steps {
            let (prefix, lits) = match step {
                ProofStep::Add(lits) => ("", lits),
                ProofStep::Delete(lits) => ("d ", lits),
            };
            out.push_str(prefix);
            for &lit in lits {
                out.push_str(&lit.to_string());
                out.push(' ');
            }
            out.push_str("0\n");
        }
        out
    }
}

/// 独立检查器返回的统计。
#[derive(Debug, Clone, Copy, PartialEq, Eq, Default)]
pub struct ProofStats {
    /// 已检查的添加步骤数。
    pub additions: usize,
    /// 已检查的删除步骤数。
    pub deletions: usize,
    /// 其中按 RUP 通过的步骤数。
    pub rup_steps: usize,
    /// 其中按 RAT 通过的步骤数。
    pub rat_steps: usize,
    /// 结束时活跃子句数。
    pub active_clauses: usize,
}

/// 一份已通过独立检查的 UNSAT 证书。
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct UnsatCertificate {
    cnf: Cnf,
    proof: DratProof,
}

impl UnsatCertificate {
    /// 构造证书并立即复算；复算不通过不返回证书。
    pub fn new(cnf: Cnf, proof: DratProof) -> Result<Self, CertError> {
        verify_drat(&cnf, &proof)?;
        Ok(Self { cnf, proof })
    }

    /// 被证明不可满足的 CNF。
    pub fn cnf(&self) -> &Cnf {
        &self.cnf
    }

    /// DRAT 证明步骤。
    pub fn proof(&self) -> &DratProof {
        &self.proof
    }

    /// 再次独立复算这份证书。
    pub fn verify(&self) -> Result<ProofStats, CertError> {
        verify_drat(&self.cnf, &self.proof)
    }

    /// 输出 DRAT 证明文本。
    pub fn to_drat_text(&self) -> String {
        self.proof.to_text()
    }
}

/// 带独立 UNSAT 证书的等价判定结果。
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum CertifiedEquivalence {
    /// 两边等价；附带已通过独立复算的 UNSAT 证书。
    Equivalent(UnsatCertificate),
    /// 两边不等价；附带反例。
    Different(EquivalenceResult),
}

impl CertifiedEquivalence {
    /// 是否判定为等价。
    pub fn is_equivalent(&self) -> bool {
        matches!(self, Self::Equivalent(_))
    }
}

/// 带证书校验的等价判定错误。
#[derive(Debug, thiserror::Error)]
pub enum CertifiedError {
    /// 表达式校验或 SAT 求解错误。
    #[error(transparent)]
    Symbolic(#[from] SymbolicError),
    /// 证书解析或检查错误。
    #[error(transparent)]
    Cert(#[from] CertError),
}

/// 用 SAT 证明三值等价；UNSAT 结果必须附带通过独立 RUP/RAT 检查的证书。
pub fn equivalent_symbolic_certified(
    a: &Expr,
    b: &Expr,
    alg: Algebra,
    binary_vars: &HashSet<String>,
) -> Result<CertifiedEquivalence, CertifiedError> {
    for expr in [a, b] {
        check_expr(expr, Limits::default()).map_err(SymbolicError::from)?;
    }
    let (enc, vars) = build(a, b, alg, binary_vars);
    let raw_clauses: Vec<Vec<i32>> = enc
        .clauses()
        .iter()
        .map(|clause| clause.iter().map(|lit| lit.to_dimacs() as i32).collect())
        .collect();
    let cnf = Cnf::new(enc.next_var_count(), raw_clauses)?;

    let mut proof_buffer = Vec::new();
    let mut sat_assignment = None;
    let sat = {
        let mut solver = Solver::new();
        solver.write_proof(&mut proof_buffer, ProofFormat::Drat);
        for clause in enc.clauses() {
            solver.add_clause(clause);
        }
        let sat = solver
            .solve()
            .map_err(|e| CertError::Solver(e.to_string()))?;
        if sat {
            let raw_model = solver
                .model()
                .ok_or_else(|| CertError::Solver("SAT 但没有模型".to_string()))?;
            let trues: HashSet<Var> = raw_model
                .iter()
                .filter(|lit| lit.is_positive())
                .map(|lit| lit.var())
                .collect();
            let values = model_values(&enc, &vars, &trues);
            let mut assignment = Assignment::new();
            for (name, value) in vars.iter().zip(values) {
                assignment.set(name.clone(), value);
            }
            sat_assignment = Some(assignment);
        }
        solver
            .close_proof()
            .map_err(|e| CertError::Solver(e.to_string()))?;
        sat
    };

    if !sat {
        let proof_text = String::from_utf8(proof_buffer)
            .map_err(|e| CertError::BadFormat(format!("非 UTF-8 DRAT 输出：{e}")))?;
        let proof = DratProof::parse(&proof_text, CertLimits::default())?;
        let certificate = UnsatCertificate::new(cnf, proof)?;
        return Ok(CertifiedEquivalence::Equivalent(certificate));
    }
    let assignment =
        sat_assignment.ok_or_else(|| CertError::Solver("SAT 但没有模型".to_string()))?;
    let index = assignment_index(&assignment, &vars);
    Ok(CertifiedEquivalence::Different(EquivalenceResult {
        equivalent: false,
        counterexample: index,
        counterexample_assignment: Some(assignment),
        variable_count: vars.len(),
    }))
}

/// 用独立检查器复算 `cnf + proof`；不调用 SAT 求解器。
pub fn verify_drat(cnf: &Cnf, proof: &DratProof) -> Result<ProofStats, CertError> {
    let num_vars = cnf.num_vars();
    let mut active: Vec<Vec<i32>> = Vec::new();
    for raw in cnf.clauses() {
        match normalize_clause(raw, num_vars)? {
            Norm::Empty => {
                return Ok(ProofStats {
                    active_clauses: active.len(),
                    ..ProofStats::default()
                });
            }
            Norm::Tautology => {}
            Norm::Clause(clause) => active.push(clause),
        }
    }
    let mut stats = ProofStats {
        active_clauses: active.len(),
        ..ProofStats::default()
    };
    if rup_conflict(num_vars, &active, &[]) {
        return Ok(stats);
    }
    for (index, step) in proof.steps().iter().enumerate() {
        match step {
            ProofStep::Add(raw) => {
                let normalized = normalize_clause(raw, num_vars)?;
                match normalized {
                    Norm::Empty => {
                        if !rup_conflict(num_vars, &active, &[]) {
                            return Err(CertError::InvalidProofStep { step: index });
                        }
                        stats.additions += 1;
                        stats.rup_steps += 1;
                        stats.active_clauses = active.len();
                        return Ok(stats);
                    }
                    Norm::Tautology => {
                        stats.additions += 1;
                        stats.rup_steps += 1;
                    }
                    Norm::Clause(clause) => {
                        if rup_conflict(num_vars, &active, &clause) {
                            stats.rup_steps += 1;
                        } else if rat_ok(num_vars, &active, &clause) {
                            stats.rat_steps += 1;
                        } else {
                            return Err(CertError::InvalidProofStep { step: index });
                        }
                        stats.additions += 1;
                        active.push(clause);
                        stats.active_clauses = active.len();
                    }
                }
            }
            ProofStep::Delete(raw) => {
                let normalized = normalize_clause(raw, num_vars)?;
                if let Norm::Clause(clause) = normalized
                    && let Some(pos) = active.iter().position(|other| same_clause(other, &clause))
                {
                    active.remove(pos);
                }
                stats.deletions += 1;
                stats.active_clauses = active.len();
            }
        }
    }
    if rup_conflict(num_vars, &active, &[]) {
        return Ok(stats);
    }
    Err(CertError::MissingEmptyClause)
}

enum Norm {
    Empty,
    Tautology,
    Clause(Vec<i32>),
}

fn checked_var(lit: i32, num_vars: usize) -> Result<usize, CertError> {
    if lit == 0 {
        return Err(CertError::BadFormat("子句中出现 0 字面量".to_string()));
    }
    let var = lit.unsigned_abs() as usize;
    if var == 0 || var > num_vars {
        return Err(CertError::VarOutOfRange { var, num_vars });
    }
    Ok(var)
}

fn normalize_clause(raw: &[i32], num_vars: usize) -> Result<Norm, CertError> {
    let mut seen = HashSet::new();
    let mut out = Vec::with_capacity(raw.len());
    let mut tautology = false;
    for &lit in raw {
        checked_var(lit, num_vars)?;
        if !seen.insert(lit) {
            continue;
        }
        if seen.contains(&-lit) {
            tautology = true;
        }
        out.push(lit);
    }
    if tautology {
        return Ok(Norm::Tautology);
    }
    if out.is_empty() {
        return Ok(Norm::Empty);
    }
    Ok(Norm::Clause(out))
}

fn same_clause(a: &[i32], b: &[i32]) -> bool {
    a.len() == b.len() && a.iter().all(|lit| b.contains(lit))
}

fn lit_index(lit: i32) -> usize {
    let var = lit.unsigned_abs() as usize - 1;
    var * 2 + usize::from(lit < 0)
}

fn assign_lit(val: &mut [i8], queue: &mut Vec<i32>, lit: i32) -> bool {
    let var = lit.unsigned_abs() as usize;
    let wanted = if lit > 0 { 1 } else { -1 };
    if val[var] == -wanted {
        return false;
    }
    if val[var] == 0 {
        val[var] = wanted;
        queue.push(lit);
    }
    true
}

fn rup_conflict(num_vars: usize, active: &[Vec<i32>], negated_clause: &[i32]) -> bool {
    let mut occ: Vec<Vec<usize>> = vec![Vec::new(); num_vars * 2];
    for (ci, clause) in active.iter().enumerate() {
        for &lit in clause {
            occ[lit_index(lit)].push(ci);
        }
    }
    let mut val = vec![0i8; num_vars + 1];
    let mut queue = Vec::new();
    for &lit in negated_clause {
        if !assign_lit(&mut val, &mut queue, -lit) {
            return true;
        }
    }
    for clause in active {
        if clause.len() == 1 && !assign_lit(&mut val, &mut queue, clause[0]) {
            return true;
        }
    }
    let mut satisfied = vec![false; active.len()];
    let mut false_count = vec![0usize; active.len()];
    let mut head = 0;
    while head < queue.len() {
        let true_lit = queue[head];
        head += 1;
        let pos = lit_index(true_lit);
        let neg = lit_index(-true_lit);
        for &ci in &occ[pos] {
            satisfied[ci] = true;
        }
        for &ci in &occ[neg] {
            if satisfied[ci] {
                continue;
            }
            false_count[ci] += 1;
            let clause = &active[ci];
            if false_count[ci] == clause.len() {
                return true;
            }
            if false_count[ci] + 1 == clause.len() {
                let mut unit = 0i32;
                let mut has_true = false;
                for &lit in clause {
                    let value = val[lit.unsigned_abs() as usize];
                    if value == 0 {
                        unit = lit;
                    } else if (lit > 0 && value > 0) || (lit < 0 && value < 0) {
                        has_true = true;
                        break;
                    }
                }
                if has_true {
                    satisfied[ci] = true;
                    continue;
                }
                if unit == 0 {
                    return true;
                }
                if !assign_lit(&mut val, &mut queue, unit) {
                    return true;
                }
            }
        }
    }
    false
}

fn rat_ok(num_vars: usize, active: &[Vec<i32>], clause: &[i32]) -> bool {
    let Some((&pivot, rest)) = clause.split_first() else {
        return false;
    };
    let neg_pivot = -pivot;
    for other in active {
        if !other.contains(&neg_pivot) {
            continue;
        }
        let mut resolvent = Vec::with_capacity(rest.len() + other.len());
        resolvent.extend_from_slice(rest);
        for &lit in other {
            if lit != neg_pivot {
                resolvent.push(lit);
            }
        }
        if !rup_conflict(num_vars, active, &resolvent) {
            return false;
        }
    }
    true
}
