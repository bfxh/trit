//! 性能预算：10k 条断言 × 20 轮聚合必须远低于 2s（debug 构建）。
//!
//! 这不是基准排名，只是 S 级门槛的「不得把既有吞吐拖垮」下限。读数随机器变化，
//! 任务包要求在派发机同机复测并记录。

use std::time::{Duration, Instant};

use trit_belnap::B4;
use trit_evidence::{
    Assertion, ClaimId, ConsensusConfig, GroupId, Provenance, SourceId, Tier, aggregate,
};

#[test]
fn aggregate_10k_assertions_stays_within_budget() {
    let groups = 2_000u32;
    let per_group = 5u32;
    let sources: Vec<_> = (0..groups * per_group)
        .map(|index| {
            Provenance::new(
                SourceId::new(index),
                GroupId::new(index / per_group),
                Tier::Primary,
            )
            .with_reliability(1_000)
        })
        .collect();
    let assertions: Vec<_> = (0..groups * per_group)
        .map(|index| Assertion::new(ClaimId::new(7), SourceId::new(index), B4::T))
        .collect();

    let rounds: u32 = 20;
    let start = Instant::now();
    let mut support = 0u64;
    for _ in 0..rounds {
        let consensus = aggregate(
            ClaimId::new(7),
            &assertions,
            &sources,
            ConsensusConfig::default(),
        );
        support += consensus.support;
    }
    let elapsed = start.elapsed();

    assert_eq!(support, u64::from(rounds) * u64::from(groups) * 1_000);
    assert!(
        elapsed < Duration::from_secs(2),
        "10k 断言 × {rounds} 轮耗时 {elapsed:?}，超过 2s 预算"
    );
}
