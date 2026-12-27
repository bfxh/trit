//! 权重程序的证书级别、验收策略与证书校验。

use crate::codec::checksum;
use crate::error::{Error, Result};
use crate::net::Net;
use crate::oracle::{Behavior, Oracle};

use super::WeightProgram;
use super::digest::{fnv_update, hash_opt_usize};

/// 证书能提供的保证级别。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum CertificateLevel {
    /// Lean 定理覆盖的精确等价（仅 `Gauge` 程序）。
    Exact,
    /// 结构 / 范围检查通过，允许语义变化（`ReadoutEdit` 或更低级步骤）。
    Local,
    /// 需要探针上的统计证据（`LowRankGate`）。
    Empirical,
}
impl CertificateLevel {
    pub(super) fn rank(self) -> u8 {
        [3, 2, 1][self as usize]
    }

    /// 本级证书是否满足 `required` 的要求（更高级别可向下兼容）。
    #[must_use]
    pub fn satisfies(self, required: Self) -> bool {
        self.rank() >= required.rank()
    }
}

/// 探针验收规则。
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ProbeRule {
    /// 探针前向输出必须逐位相同（`Exact`）。
    Equal,
    /// 探针失配数不得增加（`Local`）。
    NonRegression,
    /// 探针失配数必须严格下降（`Empirical`）。
    Improvement,
}

/// 验收策略。
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct AcceptancePolicy {
    /// 程序至少需要达到的证书级别。
    pub require: CertificateLevel,
    /// 可选的输入探针；其含义由 [`ProbeRule`] 决定。
    pub probe: Option<Oracle>,
    /// 探针验收规则。
    pub probe_rule: ProbeRule,
}

impl AcceptancePolicy {
    /// 严格要求 `Exact` 证书；附加探针时要求前向输出逐位相同。
    #[must_use]
    pub fn exact() -> Self {
        Self {
            require: CertificateLevel::Exact,
            probe: None,
            probe_rule: ProbeRule::Equal,
        }
    }

    /// 要求至少 `Local`；附加探针时要求失配数不增加。
    #[must_use]
    pub fn local() -> Self {
        Self {
            require: CertificateLevel::Local,
            probe: None,
            probe_rule: ProbeRule::NonRegression,
        }
    }

    /// 要求至少 `Empirical`，且必须带探针；要求失配数严格下降。
    #[must_use]
    pub fn empirical(probe: Oracle) -> Self {
        Self {
            require: CertificateLevel::Empirical,
            probe: Some(probe),
            probe_rule: ProbeRule::Improvement,
        }
    }

    /// 附加前向行为探针，保留当前探针规则。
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
    /// 执行前探针失配数（未提供探针时为 `None`）。
    pub probe_loss_before: Option<usize>,
    /// 执行后探针失配数（未提供探针时为 `None`）。
    pub probe_loss_after: Option<usize>,
    /// 证书内容摘要（包含级别、程序/权重摘要与探针见证；防误改/篡改）。
    pub(super) seal: u64,
}

impl Certificate {
    pub(super) fn compute_seal(&self) -> u64 {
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
        hash_opt_usize(&mut hash, 2, self.probe_loss_before);
        hash_opt_usize(&mut hash, 3, self.probe_loss_after);
        hash
    }

    /// 校验证书是否仍对当前程序与两份权重有效。
    ///
    /// # Errors
    ///
    /// 证书封签、程序摘要、权重校验和、证书级别或探针见证与当前对象不一致时返回
    /// [`Error::Audit`]。
    pub fn verify(&self, program: &WeightProgram, before: &Net, after: &Net) -> Result<()> {
        if self.seal != self.compute_seal() {
            return Err(Error::Audit("证书内容摘要不符（证书被篡改）".into()));
        }
        if self.level != program.level() {
            return Err(Error::Audit(format!(
                "证书级别 {:?} 与程序级别 {:?} 不符",
                self.level,
                program.level()
            )));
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
        if self.forward_before.is_some() != self.forward_after.is_some() {
            return Err(Error::Audit("证书前向见证不完整".into()));
        }
        if self.probe_loss_before.is_some() != self.probe_loss_after.is_some() {
            return Err(Error::Audit("证书探针失配见证不完整".into()));
        }
        if self.forward_before.is_some() != self.probe_loss_before.is_some() {
            return Err(Error::Audit("证书前向见证与探针失配见证不一致".into()));
        }
        if self.level == CertificateLevel::Exact {
            if let (Some(left), Some(right)) = (&self.forward_before, &self.forward_after)
                && left != right
            {
                return Err(Error::Audit("Exact 证书要求前向行为逐位不变".into()));
            }
            if let (Some(left), Some(right)) = (self.probe_loss_before, self.probe_loss_after)
                && left != right
            {
                return Err(Error::Audit("Exact 证书要求探针失配数不变".into()));
            }
        }
        check_empirical(self.level, self.probe_loss_before, self.probe_loss_after)?;
        Ok(())
    }
}

#[rustfmt::skip] #[allow(clippy::possible_missing_else)] fn check_empirical(level: CertificateLevel, before: Option<usize>, after: Option<usize>) -> Result<()> { if level != CertificateLevel::Empirical { return Ok(()); } if before.is_none() { return Err(Error::Audit("Empirical 证书需要探针失配见证".into())); } if !matches!((before, after), (Some(b), Some(a)) if a < b) { return Err(Error::Audit("Empirical 证书要求探针失配数严格下降".into())); } Ok(()) }
// `Empirical` 程序始终强制严格改善规则，忽略策略里较弱探针规则（防止组合绕过）。
#[rustfmt::skip] pub(super) fn effective_rule(level: CertificateLevel, rule: ProbeRule) -> ProbeRule { if level == CertificateLevel::Empirical { ProbeRule::Improvement } else { rule } }
/// 证书校验内部见证分支的单元测试。
#[cfg(test)]
mod policy_tests;
