//! 垃圾源评分卡：把「撤稿 / 论文工厂 / 掠夺性期刊 / 无方法 / 无数据 / 引用环」
//! 变成可复算的整数分数与三档处置。
//!
//! 这里只做**来源级**处置，不做正文真值判断。产品层拿到 `Drop` 直接不进入证据池，
//! `Downrank` 按 `weight_permille()` 乘到来路权重，`Keep` 原样计权。

use crate::provenance::Tier;

/// 垃圾信号。每一位对应一个可复核的来源特征。
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum JunkSignal {
    /// 已撤稿。
    Retracted,
    /// 掠夺性期刊 / 付费即发。
    PredatoryVenue,
    /// 论文工厂特征（模板化、买卖作者位、批量产出）。
    PaperMill,
    /// 没有方法或方法不可复算。
    NoMethod,
    /// 没有数据、代码或可核验材料。
    NoData,
    /// 引用环 / 互引小圈子。
    CitationRing,
    /// AI 批量生成的低质内容。
    AiSlop,
    /// 营销稿、软文、产品吹嘘。
    Marketing,
    /// 匿名且无法追溯来路。
    Anonymous,
}

impl JunkSignal {
    /// 全部信号，按位从低到高。
    pub const ALL: [Self; 9] = [
        Self::Retracted,
        Self::PredatoryVenue,
        Self::PaperMill,
        Self::NoMethod,
        Self::NoData,
        Self::CitationRing,
        Self::AiSlop,
        Self::Marketing,
        Self::Anonymous,
    ];

    /// 位掩码。
    pub const fn bit(self) -> u16 {
        1 << self as u16
    }

    /// 扣分（千分位）。
    pub const fn penalty(self) -> i32 {
        match self {
            Self::Retracted => 2_000,
            Self::PredatoryVenue => 700,
            Self::PaperMill => 800,
            Self::NoMethod => 200,
            Self::NoData => 100,
            Self::CitationRing => 250,
            Self::AiSlop => 300,
            Self::Marketing => 200,
            Self::Anonymous => 400,
        }
    }
}

/// 三档处置。
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub enum JunkVerdict {
    /// 正常计权。
    Keep,
    /// 降权但保留（仍可能提供线索，不能当独立证据）。
    Downrank,
    /// 丢弃，不进入证据池。
    Drop,
}

impl JunkVerdict {
    /// 处置对应的权重乘数（千分位）。
    pub const fn weight_permille(self) -> u16 {
        match self {
            Self::Keep => 1_000,
            Self::Downrank => 500,
            Self::Drop => 0,
        }
    }
}

/// 来源评分卡。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct QualityCard {
    /// 来源层级（先验）。
    pub tier: Tier,
    /// 信号位掩码。
    pub signals: u16,
}

impl QualityCard {
    /// 空评分卡：只带层级先验。
    pub const fn new(tier: Tier) -> Self {
        Self { tier, signals: 0 }
    }

    /// 追加一个信号。
    pub const fn with_signal(mut self, signal: JunkSignal) -> Self {
        self.signals |= signal.bit();
        self
    }

    /// 批量追加信号。
    pub fn with_signals(mut self, signals: &[JunkSignal]) -> Self {
        for signal in signals {
            self.signals |= signal.bit();
        }
        self
    }

    /// 0..=1000 的整数分；先验分减去所有命中信号的扣分，再截断。
    pub fn score(self) -> i32 {
        let mut score = i32::from(self.tier.prior());
        for signal in JunkSignal::ALL {
            if self.signals & signal.bit() != 0 {
                score -= signal.penalty();
            }
        }
        score.clamp(0, 1_000)
    }

    /// 三档处置。
    ///
    /// 撤稿 / 论文工厂 / 掠夺性期刊是硬否决，不看分数；其余按分数分档：
    /// `< 200` 丢弃，`< 450` 降权，其余保留。
    pub fn verdict(self) -> JunkVerdict {
        let hard_drop = JunkSignal::Retracted.bit()
            | JunkSignal::PaperMill.bit()
            | JunkSignal::PredatoryVenue.bit();
        if self.signals & hard_drop != 0 {
            return JunkVerdict::Drop;
        }
        let score = self.score();
        if score < 200 {
            JunkVerdict::Drop
        } else if score < 450 {
            JunkVerdict::Downrank
        } else {
            JunkVerdict::Keep
        }
    }

    /// 处置对应的权重乘数（千分位）。
    pub fn weight_permille(self) -> u16 {
        self.verdict().weight_permille()
    }
}
