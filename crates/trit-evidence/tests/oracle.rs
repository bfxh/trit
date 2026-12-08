//! 独立 oracle：Belnap 双轨穷举 + PIC 手算表 + 组去重/单源负例。

use trit_belnap::B4;
use trit_evidence::{
    Assertion, ClaimId, Consensus, ConsensusConfig, GroupId, Provenance, SourceId, Tier, aggregate,
};

const ALL: [B4; 4] = [B4::N, B4::F, B4::T, B4::B];

fn p(id: u32, group: u32, tier: Tier, reliability: u16) -> Provenance {
    Provenance::new(SourceId::new(id), GroupId::new(group), tier).with_reliability(reliability)
}

fn a(claim: u64, source: u32, stance: B4) -> Assertion {
    Assertion::new(ClaimId::new(claim), SourceId::new(source), stance)
}

fn default_consensus(claim: u64, assertions: &[Assertion], sources: &[Provenance]) -> Consensus {
    aggregate(
        ClaimId::new(claim),
        assertions,
        sources,
        ConsensusConfig::default(),
    )
}

#[test]
fn belnap_merge_matches_exhaustive_rails_oracle() {
    for left in ALL {
        for right in ALL {
            let (t1, f1) = left.to_rails();
            let (t2, f2) = right.to_rails();
            assert_eq!(
                left.consensus(right),
                B4::from_rails(t1 && t2, f1 && f2),
                "共识 oracle 不一致：{left:?} ⊗ {right:?}"
            );
            assert_eq!(
                left.gullibility(right),
                B4::from_rails(t1 || t2, f1 || f2),
                "轻信 oracle 不一致：{left:?} ⊕ {right:?}"
            );
        }
    }
}

#[test]
fn group_merge_is_order_independent() {
    let permutations = [
        [0usize, 1, 2],
        [0, 2, 1],
        [1, 0, 2],
        [1, 2, 0],
        [2, 0, 1],
        [2, 1, 0],
    ];
    for s0 in ALL {
        for s1 in ALL {
            for s2 in ALL {
                let expected = s0.gullibility(s1).gullibility(s2);
                for order in permutations {
                    let stances = [s0, s1, s2];
                    let assertions: Vec<_> = order
                        .iter()
                        .map(|&index| a(7, index as u32 + 1, stances[index]))
                        .collect();
                    let sources = [
                        p(1, 42, Tier::Primary, 1_000),
                        p(2, 42, Tier::Primary, 1_000),
                        p(3, 42, Tier::Primary, 1_000),
                    ];
                    let consensus = default_consensus(7, &assertions, &sources);
                    let (t, f) = expected.to_rails();
                    assert_eq!(consensus.support, if t { 1_000 } else { 0 });
                    assert_eq!(consensus.refute, if f { 1_000 } else { 0 });
                    assert_eq!(consensus.groups_total, 1);
                    // 单组满权重 1000 低于默认 θ=1500：只有 B 能在单组内成立。
                    assert_eq!(
                        consensus.verdict,
                        if t && f { B4::B } else { B4::N },
                        "合并顺序改变了裁决：{s0:?}/{s1:?}/{s2:?} order={order:?}"
                    );
                }
            }
        }
    }
}

#[test]
fn two_independent_groups_are_needed_for_default_true() {
    let sources = [p(1, 1, Tier::Primary, 1_000), p(2, 2, Tier::Primary, 1_000)];
    let assertions = [a(7, 1, B4::T), a(7, 2, B4::T)];
    let consensus = default_consensus(7, &assertions, &sources);
    assert_eq!(consensus.verdict, B4::T);
    assert_eq!(consensus.support, 2_000);
    assert_eq!(consensus.groups_for, 2);

    let one = default_consensus(7, &[a(7, 1, B4::T)], &sources[..1]);
    assert_eq!(one.verdict, B4::N, "单源不能单独定真");
    assert_eq!(one.support, 1_000);
    assert_eq!(one.groups_for, 1);
}

#[test]
fn same_group_duplicates_do_not_vote_twice() {
    let sources = [
        p(1, 9, Tier::Primary, 1_000),
        p(2, 9, Tier::Primary, 1_000),
        p(3, 9, Tier::Primary, 1_000),
    ];
    let assertions = [a(7, 1, B4::T), a(7, 2, B4::T), a(7, 3, B4::T)];
    let consensus = default_consensus(7, &assertions, &sources);
    assert_eq!(consensus.groups_total, 1);
    assert_eq!(consensus.groups_for, 1);
    assert_eq!(consensus.support, 1_000);
    assert_eq!(consensus.verdict, B4::N, "同组三连发不能凑成两个独立组");
}

#[test]
fn conflict_is_both_then_balanced() {
    let sources = [p(1, 1, Tier::Primary, 1_000), p(2, 2, Tier::Primary, 1_000)];
    let assertions = [a(7, 1, B4::T), a(7, 2, B4::F)];
    let consensus = default_consensus(7, &assertions, &sources);
    assert_eq!(consensus.verdict, B4::B);
    assert_eq!(consensus.support, 1_000);
    assert_eq!(consensus.refute, 1_000);
    assert_eq!(consensus.groups_for, 1);
    assert_eq!(consensus.groups_against, 1);
}

#[test]
fn support_dominance_decides() {
    let sources = [
        p(1, 1, Tier::Primary, 1_000),
        p(2, 2, Tier::Primary, 1_000),
        p(3, 3, Tier::Primary, 1_000),
        p(4, 4, Tier::Primary, 1_000),
    ];
    let support_three = [
        a(7, 1, B4::T),
        a(7, 2, B4::T),
        a(7, 3, B4::T),
        a(7, 4, B4::F),
    ];
    let consensus = default_consensus(7, &support_three, &sources);
    assert_eq!(consensus.verdict, B4::T, "3:1 应判 T");
    assert_eq!(consensus.support, 3_000);
    assert_eq!(consensus.refute, 1_000);

    let support_two = [
        a(7, 1, B4::T),
        a(7, 2, B4::T),
        a(7, 3, B4::F),
        a(7, 3, B4::F),
    ];
    let consensus = default_consensus(7, &support_two, &sources);
    assert_eq!(consensus.verdict, B4::B, "2:1 不足以压倒，应判 B");

    let refute_three = [
        a(7, 1, B4::T),
        a(7, 2, B4::F),
        a(7, 3, B4::F),
        a(7, 4, B4::F),
    ];
    let consensus = default_consensus(7, &refute_three, &sources);
    assert_eq!(consensus.verdict, B4::F, "1:3 应判 F");
    assert_eq!(consensus.support, 1_000);
    assert_eq!(consensus.refute, 3_000);
}

#[test]
fn threshold_boundaries_are_inclusive() {
    let sources = [p(1, 1, Tier::Primary, 750), p(2, 2, Tier::Primary, 750)];
    let consensus = default_consensus(7, &[a(7, 1, B4::T), a(7, 2, B4::T)], &sources);
    assert_eq!(consensus.support, 1_500);
    assert_eq!(consensus.verdict, B4::T);

    let sources = [p(1, 1, Tier::Primary, 750), p(2, 2, Tier::Primary, 749)];
    let consensus = default_consensus(7, &[a(7, 1, B4::T), a(7, 2, B4::T)], &sources);
    assert_eq!(consensus.support, 1_499);
    assert_eq!(consensus.verdict, B4::N);
}

#[test]
fn min_groups_is_enforced_for_custom_threshold() {
    let sources = [p(1, 1, Tier::Primary, 1_000), p(2, 1, Tier::Primary, 1_000)];
    let assertions = [a(7, 1, B4::T), a(7, 2, B4::T)];
    let config = ConsensusConfig::new(1_000, 2, 3_000);
    let consensus = aggregate(ClaimId::new(7), &assertions, &sources, config);
    assert_eq!(consensus.support, 1_000);
    assert_eq!(consensus.groups_for, 1);
    assert_eq!(consensus.verdict, B4::N, "θ=1.0 时仍要求两个独立组");

    let sources = [p(1, 1, Tier::Primary, 1_000), p(2, 2, Tier::Primary, 1_000)];
    let consensus = aggregate(ClaimId::new(7), &assertions, &sources, config);
    assert_eq!(consensus.verdict, B4::T);
}

#[test]
fn zero_config_is_sanitized_and_cannot_promote_zero_evidence() {
    let config = ConsensusConfig::new(0, 0, 0);
    assert_eq!(config.theta, 1);
    assert_eq!(config.min_groups, 1);
    assert_eq!(config.dominance, 1);

    let empty = aggregate(ClaimId::new(7), &[], &[], config);
    assert_eq!(empty.verdict, B4::N);
    assert_eq!(empty.groups_total, 0);

    let sources = [p(1, 1, Tier::Primary, 1_000)];
    let one = aggregate(ClaimId::new(7), &[a(7, 1, B4::T)], &sources, config);
    assert_eq!(one.verdict, B4::T);
}

#[test]
fn missing_source_is_anonymous_and_alone() {
    let truth = [a(7, 99, B4::T), a(7, 100, B4::T)];
    let consensus = default_consensus(7, &truth, &[]);
    assert_eq!(consensus.support, 100);
    assert_eq!(consensus.groups_for, 2);
    assert_eq!(consensus.groups_total, 2);
    assert_eq!(consensus.verdict, B4::N);
}

#[test]
fn a_both_source_contributes_to_both_rails() {
    let sources = [p(1, 1, Tier::PeerReviewed, 900)];
    let consensus = default_consensus(7, &[a(7, 1, B4::B)], &sources);
    assert_eq!(consensus.support, 900);
    assert_eq!(consensus.refute, 900);
    assert_eq!(consensus.groups_for, 1);
    assert_eq!(consensus.groups_against, 1);
    assert_eq!(consensus.verdict, B4::B);
}

#[test]
fn group_weight_is_max_not_sum() {
    let sources = [p(1, 5, Tier::PeerReviewed, 900), p(2, 5, Tier::Blog, 100)];
    let consensus = default_consensus(7, &[a(7, 1, B4::T), a(7, 2, B4::T)], &sources);
    assert_eq!(consensus.groups_total, 1);
    assert_eq!(consensus.support, 900);
}

#[test]
fn conflicting_stances_inside_one_source_merge_to_both() {
    let sources = [p(1, 1, Tier::Primary, 1_000)];
    let consensus = default_consensus(7, &[a(7, 1, B4::T), a(7, 1, B4::F)], &sources);
    assert_eq!(consensus.verdict, B4::B);
    assert_eq!(consensus.support, 1_000);
    assert_eq!(consensus.refute, 1_000);
}

#[test]
fn other_claims_are_ignored() {
    let sources = [p(1, 1, Tier::Primary, 1_000), p(2, 2, Tier::Primary, 1_000)];
    let assertions = [a(7, 1, B4::T), a(8, 2, B4::T)];
    let consensus = default_consensus(7, &assertions, &sources);
    assert_eq!(consensus.groups_total, 1);
    assert_eq!(consensus.support, 1_000);
    assert_eq!(consensus.verdict, B4::N);
}

#[test]
fn duplicate_assertion_is_idempotent() {
    let sources = [p(1, 1, Tier::Primary, 1_000), p(2, 2, Tier::Primary, 1_000)];
    let base = [a(7, 1, B4::T), a(7, 2, B4::F)];
    let with_duplicate = [a(7, 1, B4::T), a(7, 2, B4::F), a(7, 1, B4::T)];
    let once = default_consensus(7, &base, &sources);
    let twice = default_consensus(7, &with_duplicate, &sources);
    assert_eq!(once, twice);
}

#[test]
fn assertion_order_does_not_change_the_reading() {
    let sources = [
        p(1, 1, Tier::Primary, 1_000),
        p(2, 1, Tier::Preprint, 600),
        p(3, 2, Tier::Primary, 1_000),
        p(4, 3, Tier::Blog, 300),
    ];
    let assertions = [
        a(7, 1, B4::T),
        a(7, 2, B4::T),
        a(7, 3, B4::F),
        a(7, 4, B4::B),
    ];
    let forward = default_consensus(7, &assertions, &sources);
    let reverse: Vec<_> = assertions.iter().rev().copied().collect();
    let backward = default_consensus(7, &reverse, &sources);
    assert_eq!(forward, backward);
}
