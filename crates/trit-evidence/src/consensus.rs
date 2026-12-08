//! 四值证据聚合（PIC：Positive / Independent / Critical）。
//!
//! 规则只有三条硬门槛：
//! 1. **Positive**：支持质量 `S` 达到 `θ`；
//! 2. **Independent**：支持侧至少 `k` 个独立组；
//! 3. **Critical**：支持质量至少是反对质量的 `λ` 倍。
//!
//! 反对侧对称。两侧都过 `θ/2` 且互不压倒时判 `B`；其余判 `N`。
//! 这道规则故意不允许「一条权威来源直接定真」：`k ≥ 2` 是 M0 的默认，
//! 单源只能贡献质量，不能单独跨过独立组门槛。

use std::collections::BTreeMap;

use trit_belnap::B4;

use crate::WEIGHT_SCALE;
use crate::claim::{Assertion, ClaimId};
use crate::provenance::{GroupId, Provenance, SourceId};

/// 缺省正/反质量门槛：`1.5` 条满权重来源。
pub const DEFAULT_THETA: u32 = 1_500;
/// 缺省独立组门槛：至少 2 个独立组。
pub const DEFAULT_MIN_GROUPS: usize = 2;
/// 缺省压倒倍数：`3.0`。
pub const DEFAULT_DOMINANCE: u32 = 3_000;

/// PIC 配置。所有质量都是千分位，`1000` = 一条满权重来源。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct ConsensusConfig {
    /// 正/反质量门槛。
    pub theta: u32,
    /// 独立组门槛。
    pub min_groups: usize,
    /// 压倒倍数（千分位）：`3000` = 3 倍。
    pub dominance: u32,
}

impl ConsensusConfig {
    /// 构造配置；零值会被抬到 1，避免「零门槛」把任何单源都判成真。
    pub const fn new(theta: u32, min_groups: usize, dominance: u32) -> Self {
        Self {
            theta: if theta == 0 { 1 } else { theta },
            min_groups: if min_groups == 0 { 1 } else { min_groups },
            dominance: if dominance == 0 { 1 } else { dominance },
        }
    }

    fn cleaned(self) -> Self {
        Self::new(self.theta, self.min_groups, self.dominance)
    }
}

impl Default for ConsensusConfig {
    fn default() -> Self {
        Self::new(DEFAULT_THETA, DEFAULT_MIN_GROUPS, DEFAULT_DOMINANCE)
    }
}

/// 聚合读数：裁决 + 质量 + 独立组计数，便于账本落盘与对拍。
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Consensus {
    /// 四值裁决。
    pub verdict: B4,
    /// 支持质量（千分位，按独立组计）。
    pub support: u64,
    /// 反对质量（千分位，按独立组计）。
    pub refute: u64,
    /// 支持侧独立组数。
    pub groups_for: usize,
    /// 反对侧独立组数。
    pub groups_against: usize,
    /// 参与表决的独立组总数（含弃权组）。
    pub groups_total: usize,
}

impl Consensus {
    /// 是否弃权（`N`）。
    pub const fn abstained(self) -> bool {
        matches!(self.verdict, B4::N)
    }

    /// 是否给出确定裁决（`T` 或 `F`）。
    pub const fn conclusive(self) -> bool {
        matches!(self.verdict, B4::T | B4::F)
    }

    /// 是否冲突（`B`）。
    pub const fn contested(self) -> bool {
        matches!(self.verdict, B4::B)
    }
}

#[derive(Debug, Clone, Copy)]
struct GroupTally {
    stance: B4,
    weight: u16,
}

impl GroupTally {
    fn merge(&mut self, stance: B4, weight: u16) {
        self.stance = self.stance.gullibility(stance);
        if weight > self.weight {
            self.weight = weight;
        }
    }
}

/// 聚合一条断言的证据。
///
/// - 只统计 `claim` 相同的断言；其他断言直接跳过。
/// - 同一 `source` 的重复表态不会重复计权：组内先做轻信合并。
/// - 同一独立组的多个来源只贡献一个组权重，取组内最大值。
/// - 来源未登记时按匿名来源处理，单独成组，权重 `50`。
/// - 同一 `source` 在 `sources` 里出现多次时，后一条覆盖前一条（按切片顺序）。
pub fn aggregate(
    claim: ClaimId,
    assertions: &[Assertion],
    sources: &[Provenance],
    config: ConsensusConfig,
) -> Consensus {
    let config = config.cleaned();
    let mut by_source: BTreeMap<SourceId, Provenance> = BTreeMap::new();
    for source in sources {
        by_source.insert(source.source, *source);
    }

    let mut groups: BTreeMap<GroupId, GroupTally> = BTreeMap::new();
    for assertion in assertions {
        if assertion.claim != claim {
            continue;
        }
        let provenance = by_source
            .get(&assertion.source)
            .copied()
            .unwrap_or_else(|| Provenance::anonymous(assertion.source));
        let tally = groups.entry(provenance.group).or_insert(GroupTally {
            stance: B4::N,
            weight: 0,
        });
        tally.merge(assertion.stance, provenance.weight());
    }

    let mut support = 0u64;
    let mut refute = 0u64;
    let mut groups_for = 0usize;
    let mut groups_against = 0usize;
    for tally in groups.values() {
        let (t, f) = tally.stance.to_rails();
        let weight = u64::from(tally.weight);
        if t {
            support += weight;
            groups_for += 1;
        }
        if f {
            refute += weight;
            groups_against += 1;
        }
    }

    Consensus {
        verdict: decide(support, refute, groups_for, groups_against, config),
        support,
        refute,
        groups_for,
        groups_against,
        groups_total: groups.len(),
    }
}

fn decide(
    support: u64,
    refute: u64,
    groups_for: usize,
    groups_against: usize,
    config: ConsensusConfig,
) -> B4 {
    let theta = u64::from(config.theta);
    let half = theta / 2;
    let support_dominates = dominates(support, refute, config.dominance);
    let refute_dominates = dominates(refute, support, config.dominance);

    if support >= theta && groups_for >= config.min_groups && support_dominates {
        B4::T
    } else if refute >= theta && groups_against >= config.min_groups && refute_dominates {
        B4::F
    } else if support >= half && refute >= half && !support_dominates && !refute_dominates {
        B4::B
    } else {
        B4::N
    }
}

/// `a` 是否至少是 `b` 的 `lambda` 倍；用交叉相乘避免除法误差。
fn dominates(a: u64, b: u64, lambda: u32) -> bool {
    u128::from(a) * u128::from(WEIGHT_SCALE) >= u128::from(lambda) * u128::from(b)
}
