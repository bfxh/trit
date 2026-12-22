//! 审计日志逐条重放状态机（从 `audit.rs` 拆出，保留类型状态文档与单文件预算）。
use crate::codec::checksum;
use crate::error::{Error, Result};
use crate::net::Net;
use crate::oracle::Behavior;
use crate::wire;

use super::fields::hex_opt;
use super::{LogEntry, ReplayReport};

#[derive(Clone)]
pub(crate) struct ReplayState {
    current: Net,
    entries: usize,
    applied: usize,
    rolled_back: usize,
    skipped: usize,
    behavior_checked: usize,
}
impl ReplayState {
    pub(crate) fn new(initial: &Net) -> Self {
        Self::resume(initial, 0, 0, 0, 0, 0)
    }

    pub(crate) fn resume(
        initial: &Net,
        entries: usize,
        applied: usize,
        rolled_back: usize,
        skipped: usize,
        behavior_checked: usize,
    ) -> Self {
        Self {
            current: initial.clone(),
            entries,
            applied,
            rolled_back,
            skipped,
            behavior_checked,
        }
    }

    pub(crate) fn counters(&self) -> (usize, usize, usize, usize) {
        (
            self.applied,
            self.rolled_back,
            self.skipped,
            self.behavior_checked,
        )
    }

    #[rustfmt::skip]    pub(crate) fn apply_entry(&mut self, entry: &LogEntry) -> Result<()> {
        let oracle = match &entry.oracle {
            Some(value) => Some(wire::oracle_from_value(value)?),
            None => None,
        };
        if oracle.is_none() && (entry.behavior_before.is_some() || entry.behavior_after.is_some()) {
            return Err(Error::Audit(format!(
                "第 {} 条有行为指纹但没有验证集",
                entry.seq
            )));
        }
        if let Some(oracle) = &oracle {
            let sig = Behavior::of(&self.current, oracle)?.signature();
            if Some(sig) != entry.behavior_before {
                return Err(Error::Audit(format!(
                    "第 {} 条 behavior_before 不符（记录 {}，重算 {:016x}）",
                    entry.seq,
                    hex_opt(entry.behavior_before),
                    sig
                )));
            }
        }
        let now = checksum(&self.current);
        if now != entry.before {
            return Err(Error::Audit(format!(
                "第 {} 条 before={:016x}，当前工件 {:016x}",
                entry.seq, entry.before, now
            )));
        }
        if !entry.applied {
            self.skipped = self.skipped.checked_add(1).ok_or_else(|| Error::Audit("重放计数溢出".into()))?;
        } else {
            let journal = entry.patch.apply(&mut self.current)?;
            if entry.rolled_back {
                journal.undo(&mut self.current);
                self.rolled_back = self.rolled_back.checked_add(1).ok_or_else(|| Error::Audit("重放计数溢出".into()))?;
            } else {
                self.applied = self.applied.checked_add(1).ok_or_else(|| Error::Audit("重放计数溢出".into()))?;
            }
        }
        let after = checksum(&self.current);
        if after != entry.after {
            return Err(Error::Audit(format!(
                "第 {} 条 after={:016x}，重放得到 {:016x}",
                entry.seq, entry.after, after
            )));
        }
        if let Some(oracle) = &oracle {
            let sig = Behavior::of(&self.current, oracle)?.signature();
            if Some(sig) != entry.behavior_after {
                return Err(Error::Audit(format!(
                    "第 {} 条 behavior_after 不符（记录 {}，重算 {:016x}）",
                    entry.seq,
                    hex_opt(entry.behavior_after),
                    sig
                )));
            }
            self.behavior_checked = self.behavior_checked.checked_add(1).ok_or_else(|| Error::Audit("重放计数溢出".into()))?;
        }
        self.entries = self.entries.checked_add(1).ok_or_else(|| Error::Audit("重放计数溢出".into()))?;
        Ok(())
    }

    pub(crate) fn net(&self) -> &Net {
        &self.current
    }

    pub(crate) fn finish(self) -> (ReplayReport, Net) {
        let report = ReplayReport {
            entries: self.entries,
            applied: self.applied,
            rolled_back: self.rolled_back,
            skipped: self.skipped,
            behavior_checked: self.behavior_checked,
            final_checksum: checksum(&self.current),
        };
        (report, self.current)
    }
}
