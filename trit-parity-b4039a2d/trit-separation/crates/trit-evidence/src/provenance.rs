//! 来路：来源 id、独立组、来源层级与权重。
//!
//! 「独立组」是防转载灌票的关键：同一篇通稿被 20 家媒体转载，只能算一个组。
//! 组内用 Belnap 轻信合并（两轨 OR）保留冲突，组间才计票；组权重取组内最大，
//! 不让同一集团的多个站点把权重叠上去。

use crate::WEIGHT_SCALE;

/// 来源标识。
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct SourceId(u32);

impl SourceId {
    /// 构造来源 id。
    pub const fn new(raw: u32) -> Self {
        Self(raw)
    }

    /// 取回原始 id。
    pub const fn get(self) -> u32 {
        self.0
    }
}

/// 独立组标识。同一通讯社、同一实验室、同一转载链应归入同一组。
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct GroupId(u32);

impl GroupId {
    /// 构造组 id。
    pub const fn new(raw: u32) -> Self {
        Self(raw)
    }

    /// 取回原始 id。
    pub const fn get(self) -> u32 {
        self.0
    }
}

/// 来源层级。先验权重只作为缺省值；有实测可靠度时以实测为准。
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum Tier {
    /// 一手数据 / 原始代码 / 当事方公告。
    Primary,
    /// 正规同行评议。
    PeerReviewed,
    /// 高质量预印本（有方法、有数据、可复算）。
    Preprint,
    /// 有编辑责任的正规媒体。
    Media,
    /// 个人博客 / 自媒体。
    Blog,
    /// 内容农场 / 纯聚合站。
    ContentFarm,
    /// 匿名、无法追溯来路。
    Anonymous,
}

impl Tier {
    /// 缺省权重（千分位）。
    pub const fn prior(self) -> u16 {
        match self {
            Self::Primary => 1_000,
            Self::PeerReviewed => 900,
            Self::Preprint => 600,
            Self::Media => 400,
            Self::Blog => 300,
            Self::ContentFarm => 100,
            Self::Anonymous => 50,
        }
    }

    /// 稳定短名，便于账本落盘与对拍。
    pub const fn label(self) -> &'static str {
        match self {
            Self::Primary => "primary",
            Self::PeerReviewed => "peer",
            Self::Preprint => "preprint",
            Self::Media => "media",
            Self::Blog => "blog",
            Self::ContentFarm => "farm",
            Self::Anonymous => "anon",
        }
    }
}

/// 一条来源的来路信息。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Provenance {
    /// 来源 id。
    pub source: SourceId,
    /// 独立组 id。
    pub group: GroupId,
    /// 来源层级。
    pub tier: Tier,
    /// 实测可靠度（千分位）；构造时缺省取 `tier.prior()`。
    pub reliability: u16,
}

impl Provenance {
    /// 按层级先验构造。
    pub const fn new(source: SourceId, group: GroupId, tier: Tier) -> Self {
        Self {
            source,
            group,
            tier,
            reliability: tier.prior(),
        }
    }

    /// 无来路来源：单独成组，按匿名先验计权。
    ///
    /// 组 id 取 `u32::MAX - source`，避免与显式组混票；这是保守处理，
    /// 不是「匿名来源可以互相当背书」。
    pub const fn anonymous(source: SourceId) -> Self {
        Self {
            source,
            group: GroupId(u32::MAX - source.get()),
            tier: Tier::Anonymous,
            reliability: Tier::Anonymous.prior(),
        }
    }

    /// 覆盖实测可靠度；超过刻度按满权重截断。
    pub const fn with_reliability(mut self, reliability: u16) -> Self {
        self.reliability = if reliability > WEIGHT_SCALE as u16 {
            WEIGHT_SCALE as u16
        } else {
            reliability
        };
        self
    }

    /// 实际计票权重（千分位）。公开字段被外部改大时也会截断。
    pub const fn weight(self) -> u16 {
        if self.reliability > WEIGHT_SCALE as u16 {
            WEIGHT_SCALE as u16
        } else {
            self.reliability
        }
    }
}
