//! 权重程序协议骨架：`WeightProgram`、`ProgramStep`、`Certificate`、`AcceptancePolicy`
//! 与事务式执行入口 [`apply_program`]。
//!
//! 第一版只接 `ProgramStep::Gauge`：把现有 [`canonicalize_with_rules`] 产出的
//! `GaugeRule` 包装成程序，执行后生成 `Exact` 证书。证书绑定程序摘要、执行前后
//! 的权重校验和与前向行为见证；任一摘要过期或证书被改动，[`Certificate::verify`]
//! 都会拒绝。后续语义原语（`ReadoutEdit` / `LowRankGate`）沿用同一协议，但走
//! `Local` / `Empirical` 验收级，不冒充 `Exact`。
//!
//! [`canonicalize_with_rules`]: crate::gauge::canonicalize_with_rules

use crate::codec::checksum;
use crate::error::{Error, Result};
use crate::gauge::{Canonicalization, GaugeRule};
use crate::net::Net;
use crate::oracle::{Behavior, Oracle};

/// 证书能提供的保证级别。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum CertificateLevel {
    /// Lean 定理覆盖的精确等价（当前仅 `Gauge` 程序）。
    Exact,
    /// 位模式 / 范围 / 局部前向检查（后续语义编辑使用）。
    Local,
    /// 成对探针或闭环 rollout 的统计验收（后续语义编辑使用）。
    Empirical,
}

impl CertificateLevel {
    fn rank(self) -> u8 {
        match self {
            Self::Exact => 3,
            Self::Local => 2,
            Self::Empirical => 1,
        }
    }

    /// 本级证书是否满足 `required` 的要求（更高级别可向下兼容）。
    #[must_use]
    pub fn satisfies(self, required: Self) -> bool {
        self.rank() >= required.rank()
    }
}

/// 权重程序的一条指令。
#[derive(Clone, Debug, PartialEq)]
pub enum ProgramStep {
    /// 精确 gauge 规则（结构等价编辑）。
    Gauge(GaugeRule),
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
            }
        }
        hash
    }

    /// 以事务方式执行程序：全部步骤成功、验收通过才提交，否则原网不变。
    pub fn apply(&self, net: &mut Net, policy: &AcceptancePolicy) -> Result<ProgramReport> {
        apply_program(net, self, policy)
    }
}

/// 验收策略。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct AcceptancePolicy {
    /// 程序至少需要达到的证书级别。
    pub require: CertificateLevel,
    /// 可选的输入探针；提供时执行前后都跑一遍，要求输出逐位相同。
    pub probe: Option<Oracle>,
}

impl AcceptancePolicy {
    /// 严格要求 `Exact` 证书（不要求额外探针）。
    #[must_use]
    pub fn exact() -> Self {
        Self {
            require: CertificateLevel::Exact,
            probe: None,
        }
    }

    /// 附加前向行为探针；程序接受时要求探针输出逐位不变。
    #[must_use]
    pub fn with_probe(mut self, probe: Oracle) -> Self {
        self.probe = Some(probe);
        self
    }
}

/// 程序执行后生成的证书。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Certificate {
    /// 证书级别。
    pub level: CertificateLevel,
    /// 绑定的程序摘要。
    pub program_digest: u64,
    /// 绑定的执行前权重校验和。
    pub before_digest: u64,
    /// 绑定的执行后权重校验和。
    pub after_digest: u64,
    /// 执行前探针行为（未提供探针时为 `None`）。
    pub forward_before: Option<Behavior>,
    /// 执行后探针行为（未提供探针时为 `None`）。
    pub forward_after: Option<Behavior>,
    /// 证书内容摘要（包含级别、程序/权重摘要与前向见证；防误改/篡改）。
    seal: u64,
}

impl Certificate {
    fn compute_seal(&self) -> u64 {
        let mut hash = 0xcbf2_9ce4_8422_2325_u64;
        hash = fnv_update(hash, &[self.level.rank()]);
        hash = fnv_update(hash, &self.program_digest.to_le_bytes());
        hash = fnv_update(hash, &self.before_digest.to_le_bytes());
        hash = fnv_update(hash, &self.after_digest.to_le_bytes());
        for (tag, behavior) in [
            (0u8, self.forward_before.as_ref()),
            (1u8, self.forward_after.as_ref()),
        ] {
            match behavior {
                Some(value) => {
                    hash = fnv_update(hash, &[tag, 1]);
                    hash = fnv_update(hash, &value.signature().to_le_bytes());
                }
                None => hash = fnv_update(hash, &[tag, 0]),
            }
        }
        hash
    }

    /// 校验证书是否仍对当前程序与两份权重有效。
    ///
    /// # Errors
    ///
    /// 证书封签、程序摘要、权重校验和或前向见证与当前对象不一致时返回
    /// [`Error::Audit`]。
    pub fn verify(&self, program: &WeightProgram, before: &Net, after: &Net) -> Result<()> {
        if self.seal != self.compute_seal() {
            return Err(Error::Audit("证书内容摘要不符（证书被篡改）".into()));
        }
        let program_now = program.digest();
        if self.program_digest != program_now {
            return Err(Error::Audit(format!(
                "证书程序摘要不符：证书 {:016x}，重算 {:016x}",
                self.program_digest, program_now
            )));
        }
        let before_now = checksum(before);
        if self.before_digest != before_now {
            return Err(Error::Audit(format!(
                "证书执行前权重摘要过期：证书 {:016x}，当前 {:016x}",
                self.before_digest, before_now
            )));
        }
        let after_now = checksum(after);
        if self.after_digest != after_now {
            return Err(Error::Audit(format!(
                "证书执行后权重摘要过期：证书 {:016x}，当前 {:016x}",
                self.after_digest, after_now
            )));
        }
        match (&self.forward_before, &self.forward_after) {
            (Some(left), Some(right)) if self.level == CertificateLevel::Exact && left != right => {
                Err(Error::Audit("Exact 证书要求前向行为逐位不变".into()))
            }
            (Some(_), None) | (None, Some(_)) => Err(Error::Audit("证书前向见证不完整".into())),
            _ => Ok(()),
        }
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
    /// 验收通过时生成的证书；前向检查失败时为 `None`。
    pub certificate: Option<Certificate>,
    /// 验收失败原因。
    pub failure: Option<String>,
}

/// 事务式执行权重程序：在工作副本上顺序应用全部步骤，计算并验证证书，
/// 验收通过才提交回 `net`；任一步失败或验收拒绝，`net` 保持原样。
///
/// # Errors
///
/// 某一步结构校验/应用失败时返回对应 [`Error`]，且不修改 `net`；探针与实际权重
/// 维度不符时也返回 [`Error`]。
pub fn apply_program(
    net: &mut Net,
    program: &WeightProgram,
    policy: &AcceptancePolicy,
) -> Result<ProgramReport> {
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
        }
    }

    let after_digest = checksum(&candidate);
    let forward_after = match &policy.probe {
        Some(probe) => Some(Behavior::of(&candidate, probe)?),
        None => None,
    };
    if forward_before != forward_after {
        return Ok(ProgramReport {
            accepted: false,
            committed: false,
            rolled_back: true,
            certificate: None,
            failure: Some("前向行为发生变化，Exact 验收拒绝".into()),
        });
    }

    let mut certificate = Certificate {
        level: CertificateLevel::Exact,
        program_digest: program.digest(),
        before_digest,
        after_digest,
        forward_before,
        forward_after,
        seal: 0,
    };
    certificate.seal = certificate.compute_seal();
    if let Err(error) = certificate.verify(program, &before, &candidate) {
        return Ok(ProgramReport {
            accepted: false,
            committed: false,
            rolled_back: true,
            certificate: Some(certificate),
            failure: Some(error.to_string()),
        });
    }
    let level = certificate.level;
    if !level.satisfies(policy.require) {
        return Ok(ProgramReport {
            accepted: false,
            committed: false,
            rolled_back: true,
            certificate: Some(certificate),
            failure: Some(format!(
                "证书级别 {level:?} 不满足要求 {:?}",
                policy.require
            )),
        });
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

fn fnv_update(mut hash: u64, bytes: &[u8]) -> u64 {
    for &byte in bytes {
        hash ^= u64::from(byte);
        hash = hash.wrapping_mul(0x100_0000_01b3);
    }
    hash
}

fn hash_usize(hash: &mut u64, value: usize) {
    *hash = fnv_update(*hash, &(value as u64).to_le_bytes());
}

fn hash_rule(hash: &mut u64, rule: &GaugeRule) {
    match rule {
        GaugeRule::Nop => *hash = fnv_update(*hash, &[0]),
        GaugeRule::SwapAdjacent { layer } => {
            *hash = fnv_update(*hash, &[1]);
            hash_usize(hash, *layer);
        }
        GaugeRule::SwapAdjacentRow { layer, row } => {
            *hash = fnv_update(*hash, &[2]);
            hash_usize(hash, *layer);
            hash_usize(hash, *row);
        }
        GaugeRule::NegateRow { layer, row } => {
            *hash = fnv_update(*hash, &[3]);
            hash_usize(hash, *layer);
            hash_usize(hash, *row);
        }
        GaugeRule::SetScale { layer, row, value } => {
            *hash = fnv_update(*hash, &[4]);
            hash_usize(hash, *layer);
            hash_usize(hash, *row);
            *hash = fnv_update(*hash, &value.to_bits().to_le_bytes());
        }
        GaugeRule::Seq { first, second } => {
            *hash = fnv_update(*hash, &[5]);
            hash_rule(hash, first);
            hash_rule(hash, second);
        }
    }
}
