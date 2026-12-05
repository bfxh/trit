//! 多进制验证引擎：MDD 判定 + 多模数残数 + 可复核证书。
//!
//! # 为什么是「多进制」
//!
//! 双导轨 BDD 把每个三值变量摊成两根布尔导轨，判定等价时要额外维护
//! `¬(t ∧ x)`。这里的核**直接在 r 值域上**做决策图：一层不装一个变量，装一组
//! 变量，层基数 = 组内各变量基数之积（3 / 6 / 9 / 12 …）。好处有三条：
//!
//! 1. **canonical 是语义级的**：三元函数的 MDD 唯一，跟编码无关，等价退化成
//!    节点编号相等，不再需要全局一致性约束；
//! 2. **深度可调**：分支宽度换深度，`radix 9` 打两个 trit 一层，结构化电路的
//!    路径长度直接减半；
//! 3. **反例免费**：差集图取一条路径就是反例，逐层展开回全局赋值。
//!
//! 算术恒等式走另一条路（[`residue`]）：`GF(3)[x]` 上若干两两互素的模多项式，
//! 投影后逐模比较，总次数超过次数上界即恒等——CRT 唯一性给的是**确定性**论证。
//!
//! # 证书
//!
//! [`prove_equiv`] 只在能交出可复核证书时才说 `Proven`（小变量域走逐点穷举表）；
//! 覆盖不到就报 `Unknown`，不猜。要「先拿到判定、不管能不能复核」，用
//! [`decide_equiv`]。
//!
//! # 边界
//!
//! MDD 不解决指数爆炸，只是把爆炸点从编码层挪到函数结构层：高维随机函数上它
//! 可能比双导轨 BDD 更差，必须按函数族选择。残数法只对多项式/算术目标有效。
//! 范围锁死在「无量词、多值组合等价 + 算术恒等式」，不做通用 SMT。

#![forbid(unsafe_code)]

pub mod cert;
pub mod domain;
pub mod expr;
pub mod mdd;
pub mod residue;

pub use cert::{
    AssignmentWitness, CertError, Certificate, IdenticalCert, Refutation, ResidueCert,
    ResidueMismatch, TableCert, UnknownReason, Verdict, degree_bound, verify_equiv,
    verify_identity,
};
pub use domain::{DomainError, Level, Packing, SlotRadix};
pub use expr::PolyExpr;
pub use mdd::{BinOp, Mdd, MddError, NodeId};
pub use residue::{ModulusPlan, Poly, ResidueError};

use trit_core::algebra::Algebra;
use trit_core::ast::Expr;
use trit_core::value::Ternary;
use trit_eval::{Assignment, eval};

/// 判定预算。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Config {
    /// 变量数上限。
    pub max_vars: usize,
    /// MDD 节点数上限。
    pub max_nodes: usize,
    /// 每层打包的变量数（1 = 一层一个 trit，2 = radix 9）。
    pub group: usize,
    /// 证书复核点数上限；`3^n` 超过它就只能报 `Unknown`。
    pub max_verify_points: u64,
}

impl Default for Config {
    fn default() -> Self {
        Self {
            max_vars: 12,
            max_nodes: 500_000,
            group: 1,
            max_verify_points: 200_000,
        }
    }
}

/// 不带证书的判定结果（用来观察 MDD 本身的判定力）。
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Decision {
    /// 逐点相同。
    Equivalent {
        /// 差集图节点数。
        nodes: usize,
    },
    /// 存在不同点，附带一个赋值。
    Differ {
        /// 变量顺序（与 `values` 一一对应）。
        vars: Vec<String>,
        /// 各变量取值。
        values: Vec<Ternary>,
        /// 差集图节点数。
        nodes: usize,
    },
}

/// 带证书的等价判定。
///
/// 变量取两侧表达式变量表的并集（首次出现顺序），按 [`Config::group`] 打包成层。
pub fn prove_equiv(lhs: &Expr, rhs: &Expr, alg: Algebra, cfg: &Config) -> Verdict {
    let mut vars = lhs.variables();
    for name in rhs.variables() {
        if !vars.contains(&name) {
            vars.push(name);
        }
    }
    if vars.len() > cfg.max_vars {
        return Verdict::Unknown(UnknownReason::TooManyVariables {
            vars: vars.len(),
            limit: cfg.max_vars,
        });
    }
    let packing = match Packing::packed(vars.clone(), cfg.group) {
        Ok(packing) => packing,
        Err(error) => return Verdict::Unknown(UnknownReason::Backend(error.to_string())),
    };
    let points = packing.assignment_count();
    let mut mdd = Mdd::new(packing, cfg.max_nodes);
    let left = match mdd.build_expr(lhs, alg) {
        Ok(id) => id,
        Err(error) => return Verdict::Unknown(backend_reason(&error)),
    };
    let right = match mdd.build_expr(rhs, alg) {
        Ok(id) => id,
        Err(error) => return Verdict::Unknown(backend_reason(&error)),
    };
    let diff = match mdd.apply(BinOp::Diff, alg, left, right) {
        Ok(id) => id,
        Err(error) => return Verdict::Unknown(backend_reason(&error)),
    };
    if diff == crate::mdd::TERM_FALSE {
        return match points {
            Some(points) if points <= cfg.max_verify_points => {
                Verdict::Proven(Certificate::Table(TableCert {
                    vars,
                    alg,
                    lhs: lhs.clone(),
                    rhs: rhs.clone(),
                    points,
                }))
            }
            Some(points) => Verdict::Unknown(UnknownReason::CertificateBudget {
                points,
                limit: cfg.max_verify_points,
            }),
            None => Verdict::Unknown(UnknownReason::CertificateBudget {
                points: u64::MAX,
                limit: cfg.max_verify_points,
            }),
        };
    }
    match refute_witness(&mdd, diff, lhs, rhs, alg) {
        Ok(witness) => Verdict::Refuted(Refutation::Assignment(witness)),
        Err(reason) => Verdict::Unknown(reason),
    }
}

/// 不带证书的等价判定；节点预算超限时返回错误。
pub fn decide_equiv(
    lhs: &Expr,
    rhs: &Expr,
    alg: Algebra,
    cfg: &Config,
) -> Result<Decision, MddError> {
    let mut vars = lhs.variables();
    for name in rhs.variables() {
        if !vars.contains(&name) {
            vars.push(name);
        }
    }
    if vars.len() > cfg.max_vars {
        return Err(MddError::TooManyVariables {
            vars: vars.len(),
            limit: cfg.max_vars,
        });
    }
    let packing = Packing::packed(vars, cfg.group)?;
    let mut mdd = Mdd::new(packing, cfg.max_nodes);
    let left = mdd.build_expr(lhs, alg)?;
    let right = mdd.build_expr(rhs, alg)?;
    let diff = mdd.apply(BinOp::Diff, alg, left, right)?;
    let nodes = mdd.size();
    if diff == crate::mdd::TERM_FALSE {
        return Ok(Decision::Equivalent { nodes });
    }
    let digits = mdd
        .witness_to(diff, Ternary::True)
        .ok_or(MddError::Malformed("差集取不到 True 路径"))?;
    let values = mdd.packing().flatten(&digits)?;
    Ok(Decision::Differ {
        vars: mdd.packing().vars().to_vec(),
        values,
        nodes,
    })
}

/// 多项式恒等判定：多模数残数 + 次数上界。
///
/// 两侧都是**未展开**的表达式；展开后的多项式比系数即可，不需要这套机制。
pub fn prove_poly_identity(lhs: &PolyExpr, rhs: &PolyExpr, plan: &ModulusPlan) -> Verdict {
    if lhs == rhs {
        return Verdict::Proven(Certificate::Identical(IdenticalCert {
            lhs: lhs.clone(),
            rhs: rhs.clone(),
        }));
    }
    let need = degree_bound(lhs, rhs);
    let have = plan.total_degree();
    let lhs_res = match plan.eval_residues(lhs) {
        Ok(residues) => residues,
        Err(error) => return Verdict::Unknown(UnknownReason::Backend(error.to_string())),
    };
    let rhs_res = match plan.eval_residues(rhs) {
        Ok(residues) => residues,
        Err(error) => return Verdict::Unknown(UnknownReason::Backend(error.to_string())),
    };
    if let Some(index) = (0..lhs_res.len()).find(|&i| lhs_res[i] != rhs_res[i]) {
        return Verdict::Refuted(Refutation::ResidueMismatch(ResidueMismatch {
            modulus: plan.moduli()[index].clone(),
            lhs: lhs_res[index].clone(),
            rhs: rhs_res[index].clone(),
        }));
    }
    if have < need {
        return Verdict::Unknown(UnknownReason::DegreeBound { need, have });
    }
    Verdict::Proven(Certificate::Residue(ResidueCert {
        lhs: lhs.clone(),
        rhs: rhs.clone(),
        moduli: plan.moduli().to_vec(),
        lhs_res,
        rhs_res,
    }))
}

fn backend_reason(error: &MddError) -> UnknownReason {
    match error {
        MddError::Budget { limit } => UnknownReason::NodeBudget { limit: *limit },
        other => UnknownReason::Backend(other.to_string()),
    }
}

fn refute_witness(
    mdd: &Mdd,
    diff: NodeId,
    lhs: &Expr,
    rhs: &Expr,
    alg: Algebra,
) -> Result<AssignmentWitness, UnknownReason> {
    let digits = mdd
        .witness_to(diff, Ternary::True)
        .ok_or_else(|| UnknownReason::Backend("差集取不到 True 路径".to_string()))?;
    let values = mdd
        .packing()
        .flatten(&digits)
        .map_err(|error| UnknownReason::Backend(error.to_string()))?;
    let vars = mdd.packing().vars().to_vec();
    let mut assignment = Assignment::new();
    for (name, value) in vars.iter().zip(&values) {
        assignment.set(name.clone(), *value);
    }
    let left = eval(lhs, &assignment, alg);
    let right = eval(rhs, &assignment, alg);
    if left == right {
        // MDD 说不同、原表达式说相同：宁可报 Unknown，也不发假反例。
        return Err(UnknownReason::Backend("反例复核不一致".to_string()));
    }
    Ok(AssignmentWitness {
        vars,
        values,
        lhs: left,
        rhs: right,
    })
}
