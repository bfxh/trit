//! 断言与立场：一条「某来源对某断言表态」的最小记录。

use trit_belnap::B4;

use crate::provenance::SourceId;

/// 断言标识。
///
/// 只存不透明 id：正文、查询、抓取内容都不进本 crate，避免把产品数据模型
/// 带进底座。调用方负责把同一事实归并到同一 id。
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct ClaimId(u64);

impl ClaimId {
    /// 构造一个断言 id。
    pub const fn new(raw: u64) -> Self {
        Self(raw)
    }

    /// 取回原始 id。
    pub const fn get(self) -> u64 {
        self.0
    }
}

/// 一条来源表态。
///
/// `stance` 直接用 Belnap 四值：
/// - `T`：该来源支持断言；
/// - `F`：该来源反对断言；
/// - `B`：该来源同时给出支持与反对证据（例如同一来源内部冲突）；
/// - `N`：该来源没有可用表态（弃权）。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Assertion {
    /// 断言 id。
    pub claim: ClaimId,
    /// 表态来源。
    pub source: SourceId,
    /// 四值立场。
    pub stance: B4,
}

impl Assertion {
    /// 构造一条断言。
    pub const fn new(claim: ClaimId, source: SourceId, stance: B4) -> Self {
        Self {
            claim,
            source,
            stance,
        }
    }
}
