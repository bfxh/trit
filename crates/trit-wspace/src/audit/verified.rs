//! `AuditLog` 的已验证类型状态视图：验链一次，多轮重放复用。
use crate::error::Result;
use crate::net::Net;

use super::{AuditLog, LogEntry, ReplayReport, replay_entries};

impl AuditLog {
    /// 类型状态迁移：验链一次，得到可重复重放而不再逐次验链的 [`VerifiedAuditLog`]。
    /// 该视图只持不可变借用，日志在视图存活期间无法被修改。
    pub fn verify(&self) -> Result<VerifiedAuditLog<'_>> {
        self.verify_chain()?;
        Ok(VerifiedAuditLog { log: self })
    }
}

/// 类型状态：已通过链完整性校验的审计日志视图（多轮重放只支付一次验链成本）。
#[derive(Clone, Copy, Debug)]
pub struct VerifiedAuditLog<'a> {
    log: &'a AuditLog,
}

impl<'a> VerifiedAuditLog<'a> {
    /// 已验链的记录切片。
    #[must_use]
    pub fn entries(&self) -> &[LogEntry] {
        self.log.entries()
    }

    /// 重放并返回报告（不再验链）。
    pub fn replay(&self, initial: &Net) -> Result<ReplayReport> {
        self.replay_net(initial).map(|(report, _)| report)
    }

    /// 重放并返回最终工件（不再验链）。
    pub fn replay_net(&self, initial: &Net) -> Result<(ReplayReport, Net)> {
        replay_entries(self.log.entries(), initial)
    }
}
