//! 权重程序协议：`WeightProgram`、`ProgramStep`、`Certificate`、`AcceptancePolicy`
//! 与事务式执行入口 [`apply_program`]。
//!
//! 程序步骤与证书级别一一对应：
//!
//! - [`ProgramStep::Gauge`]：精确 gauge 规则，最高 `Exact`；
//! - [`ProgramStep::ReadoutEdit`]：输出层单个 readout 权重编辑，最高 `Local`；
//! - [`ProgramStep::LowRankGate`]：隐藏层秩 1 外积门控（行集合 × 列集合），最高
//!   `Empirical`，必须有探针上的严格改善证据。
//!
//! 整段程序取最弱步骤的级别作为证书级别。证书绑定程序摘要、执行前后权重校验和、
//! 证书封签与可选探针前后行为/失配数；[`Certificate::verify`] 在校验和过期、字段
//! 被改动或级别与程序不符时拒绝。

mod digest;
mod guard;
mod policy;
mod semantic;

use crate::codec::checksum;
use crate::error::Result;
use crate::gauge::{Canonicalization, GaugeRule};
use crate::net::Net;
use crate::oracle::Behavior;
use digest::{fnv_update, hash_rule, hash_trit, hash_usize};

pub use policy::{AcceptancePolicy, Certificate, CertificateLevel, ProbeRule};
pub use semantic::{LowRankGate, ReadoutEdit};

/// 权重程序的一条指令。
#[derive(Clone, Debug, PartialEq)]
pub enum ProgramStep {
    /// 精确 gauge 规则（结构等价编辑）。
    Gauge(GaugeRule),
    /// 输出层 readout 单权重语义编辑（最高 `Local`）。
    ReadoutEdit(ReadoutEdit),
    /// 隐藏层秩 1 外积门控语义编辑（最高 `Empirical`）。
    LowRankGate(LowRankGate),
}

impl ProgramStep {
    /// 该步骤能提供的最高证书级别。
    #[must_use]
    pub fn level(&self) -> CertificateLevel {
        match self {
            Self::Gauge(_) => CertificateLevel::Exact,
            Self::ReadoutEdit(_) => CertificateLevel::Local,
            Self::LowRankGate(_) => CertificateLevel::Empirical,
        }
    }
}

/// 一串按顺序执行的权重程序；程序本身不持有权重，只描述如何改当前网络。
#[derive(Clone, Debug, PartialEq)]
pub struct WeightProgram {
    name: String,
    steps: Vec<ProgramStep>,
}

impl WeightProgram {
    /// 从名字与指令列表构造。
    #[must_use]
    pub fn new(name: impl Into<String>, steps: Vec<ProgramStep>) -> Self {
        Self {
            name: name.into(),
            steps,
        }
    }

    /// 把单条 gauge 规则包装成程序。
    #[must_use]
    pub fn gauge(rule: GaugeRule) -> Self {
        Self::new("gauge", vec![ProgramStep::Gauge(rule)])
    }

    /// 把 [`canonicalize_with_rules`](crate::gauge::canonicalize_with_rules)
    /// 的结果包装成程序。
    #[must_use]
    pub fn from_canonicalization(canonical: &Canonicalization) -> Self {
        Self::new(
            "canonicalize",
            vec![ProgramStep::Gauge(canonical.rule.clone())],
        )
    }

    /// 程序可以申请的最高证书级别：取各步骤中最弱者；空程序视为 `Exact`。
    #[must_use]
    pub fn level(&self) -> CertificateLevel {
        self.steps
            .iter()
            .map(ProgramStep::level)
            .min_by_key(|level| level.rank())
            .unwrap_or(CertificateLevel::Exact)
    }

    /// 程序名。
    #[must_use]
    pub fn name(&self) -> &str {
        &self.name
    }

    /// 指令列表。
    #[must_use]
    pub fn steps(&self) -> &[ProgramStep] {
        &self.steps
    }

    /// 程序内容摘要（FNV-1a；绑定证书用，不参与语义）。
    #[must_use]
    pub fn digest(&self) -> u64 {
        let mut hash = 0xcbf2_9ce4_8422_2325_u64;
        hash = fnv_update(hash, self.name.as_bytes());
        hash_usize(&mut hash, self.name.len());
        hash_usize(&mut hash, self.steps.len());
        for step in &self.steps {
            match step {
                ProgramStep::Gauge(rule) => {
                    hash = fnv_update(hash, &[0]);
                    hash_rule(&mut hash, rule);
                }
                ProgramStep::ReadoutEdit(edit) => {
                    hash = fnv_update(hash, &[1]);
                    hash_usize(&mut hash, edit.class);
                    hash_usize(&mut hash, edit.feature);
                    hash_trit(&mut hash, edit.to);
                }
                ProgramStep::LowRankGate(gate) => {
                    hash = fnv_update(hash, &[2]);
                    hash_usize(&mut hash, gate.layer);
                    hash_usize(&mut hash, gate.rows.len());
                    for &row in &gate.rows {
                        hash_usize(&mut hash, row);
                    }
                    hash_usize(&mut hash, gate.cols.len());
                    for &col in &gate.cols {
                        hash_usize(&mut hash, col);
                    }
                    hash_trit(&mut hash, gate.to);
                }
            }
        }
        hash
    }

    /// 以事务方式执行程序：全部步骤成功、验收通过才提交，否则原网不变。
    pub fn apply(&self, net: &mut Net, policy: &AcceptancePolicy) -> Result<ProgramReport> {
        apply_program(net, self, policy)
    }
}

/// [`apply_program`] 的执行结果。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ProgramReport {
    /// 是否通过验收并提交。
    pub accepted: bool,
    /// 是否已把结果写回原网络。
    pub committed: bool,
    /// 是否因验收失败保持原网络不变。
    pub rolled_back: bool,
    /// 验收通过或仅因策略拒绝时生成的证书；探针/前向检查失败时为 `None`。
    pub certificate: Option<Certificate>,
    /// 验收失败原因。
    pub failure: Option<String>,
}

/// 事务式执行权重程序：在工作副本上顺序应用全部步骤，计算并验证证书，
/// 验收通过才提交回 `net`；任一步失败或验收拒绝，`net` 保持原样。
///
/// 探针规则由 [`AcceptancePolicy::probe_rule`] 决定：`Equal` 要求前向行为逐位
/// 相同，`NonRegression` 要求失配数不增加，`Improvement` 要求失配数严格下降。
/// `LowRankGate` 程序（`Empirical` 级）必须提供探针，且无论 `probe_rule` 如何都要求失配数严格下降。
///
/// # Errors
///
/// 某一步结构校验/应用失败时返回对应 [`crate::Error`]，且不修改 `net`；探针与实际权重
/// 维度不符时也返回 [`crate::Error`]。
pub fn apply_program(
    net: &mut Net,
    program: &WeightProgram,
    policy: &AcceptancePolicy,
) -> Result<ProgramReport> {
    guard::check(net, program, policy)?;
    let before = net.clone();
    let before_digest = checksum(&before);
    let forward_before = match &policy.probe {
        Some(probe) => Some(Behavior::of(&before, probe)?),
        None => None,
    };
    let mut candidate = before.clone();
    for step in program.steps() {
        match step {
            ProgramStep::Gauge(rule) => rule.apply(&mut candidate)?,
            ProgramStep::ReadoutEdit(edit) => edit.apply(&mut candidate)?,
            ProgramStep::LowRankGate(gate) => gate.apply(&mut candidate)?,
        }
    }

    let after_digest = checksum(&candidate);
    let forward_after = match &policy.probe {
        Some(probe) => Some(Behavior::of(&candidate, probe)?),
        None => None,
    };
    let (probe_loss_before, probe_loss_after) = match &policy.probe {
        Some(probe) => (Some(probe.loss(&before)?), Some(probe.loss(&candidate)?)),
        None => (None, None),
    };
    let level = program.level();
    let rule = policy::effective_rule(level, policy.probe_rule);
    if level == CertificateLevel::Empirical && policy.probe.is_none() {
        return Ok(rejected(None, "Empirical 程序需要探针证据"));
    }
    let probe_ok = match (&policy.probe, rule) {
        (None, ProbeRule::Improvement) => false,
        (None, _) => true,
        (Some(_), ProbeRule::Equal) => forward_before == forward_after,
        (Some(_), ProbeRule::NonRegression) => {
            matches!((probe_loss_before, probe_loss_after), (Some(b), Some(a)) if a <= b)
        }
        (Some(_), ProbeRule::Improvement) => {
            matches!((probe_loss_before, probe_loss_after), (Some(b), Some(a)) if a < b)
        }
    };
    if !probe_ok {
        let reason = match rule {
            ProbeRule::Equal => "前向行为发生变化，Exact 验收拒绝".to_string(),
            ProbeRule::NonRegression => format!(
                "探针失配增加：{:?} → {:?}，Local 验收拒绝",
                probe_loss_before, probe_loss_after
            ),
            ProbeRule::Improvement => format!(
                "探针失配未严格下降：{:?} → {:?}，Empirical 验收拒绝",
                probe_loss_before, probe_loss_after
            ),
        };
        return Ok(rejected(None, reason));
    }
    let mut certificate = Certificate {
        level,
        program_digest: program.digest(),
        before_digest,
        after_digest,
        forward_before,
        forward_after,
        probe_loss_before,
        probe_loss_after,
        seal: 0,
    };
    certificate.seal = certificate.compute_seal();
    if let Err(error) = certificate.verify(program, &before, &candidate) {
        return Ok(rejected(Some(certificate), error.to_string()));
    }
    if !level.satisfies(policy.require) {
        return Ok(rejected(
            Some(certificate),
            format!("证书级别 {level:?} 不满足要求 {:?}", policy.require),
        ));
    }

    *net = candidate;
    Ok(ProgramReport {
        accepted: true,
        committed: true,
        rolled_back: false,
        certificate: Some(certificate),
        failure: None,
    })
}
fn rejected(certificate: Option<Certificate>, failure: impl Into<String>) -> ProgramReport {
    ProgramReport {
        accepted: false,
        committed: false,
        rolled_back: true,
        certificate,
        failure: Some(failure.into()),
    }
}
