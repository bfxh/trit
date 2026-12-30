//! 搜索证据聚合底座（M0）。
//!
//! 本 crate 只回答两类问题，不碰网络、不碰存储、不碰查询规划：
//! 1. 一条断言在多来源、多独立组、不同来路的证据下，应判 `T/F/B/N` 中的哪一个；
//! 2. 一次检索的覆盖账本是否足以支撑「没搜到 = 不存在」的结论。
//!
//! 边界与验收见 `docs/specs/SEARCH-EVIDENCE-TASK.md`。产品接入（查询规划、
//! 联邦检索、抓取、答案装配、评测集）在 `bfxh/trit-search`，不进入主库。
//!
//! 所有重量都是整数千分位：`1000` = 一条满权重来源。聚合只用加、乘、比较，
//! 没有浮点，因此同一输入在任何机器上逐位一致。

#![forbid(unsafe_code)]

pub mod claim;
pub mod consensus;
pub mod coverage;
pub mod junk;
pub mod provenance;

pub use claim::{Assertion, ClaimId};
pub use consensus::{
    Consensus, ConsensusConfig, DEFAULT_DOMINANCE, DEFAULT_MIN_GROUPS, DEFAULT_THETA, aggregate,
};
pub use coverage::{AdapterReport, Coverage, judge_coverage};
pub use junk::{JunkSignal, JunkVerdict, QualityCard};
pub use provenance::{GroupId, Provenance, SourceId, Tier};

/// 权重刻度：`1000` 表示一条满权重来源。
pub const WEIGHT_SCALE: u32 = 1_000;
