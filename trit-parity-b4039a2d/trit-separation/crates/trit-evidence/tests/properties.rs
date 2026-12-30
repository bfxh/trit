//! Belnap 定律与聚合结构不变量：不是自我一致性，而是逐条穷举断言。

use trit_belnap::B4;
use trit_evidence::{
    Assertion, ClaimId, ConsensusConfig, GroupId, Provenance, SourceId, Tier, aggregate,
};

const ALL: [B4; 4] = [B4::N, B4::F, B4::T, B4::B];

#[test]
fn consensus_and_gullibility_obey_lattice_laws() {
    for a in ALL {
        for b in ALL {
            assert_eq!(a.consensus(b), b.consensus(a), "交换律");
            assert_eq!(a.gullibility(b), b.gullibility(a), "交换律");
            assert_eq!(a.consensus(a), a, "幂等");
            assert_eq!(a.gullibility(a), a, "幂等");
            assert_eq!(a.consensus(B4::B), a, "B 是共识单位元");
            assert_eq!(a.gullibility(B4::N), a, "N 是轻信单位元");
            assert_eq!(a.and(b).not(), a.not().or(b.not()), "真序 De Morgan");
            assert_eq!(
                a.consensus(b).conflation(),
                a.conflation().gullibility(b.conflation()),
                "知识序 De Morgan（conflation 对偶）"
            );
            assert_eq!(
                a.gullibility(b).conflation(),
                a.conflation().consensus(b.conflation()),
                "知识序对偶"
            );
            assert!(a.consensus(b).leq_knowledge(a), "共识是知识序下界");
            assert!(a.consensus(b).leq_knowledge(b), "共识是知识序下界");
            assert!(a.leq_knowledge(a.gullibility(b)), "轻信是知识序上界");
        }
    }
    for a in ALL {
        for b in ALL {
            for c in ALL {
                assert_eq!(
                    a.consensus(b).consensus(c),
                    a.consensus(b.consensus(c)),
                    "结合律"
                );
                assert_eq!(
                    a.gullibility(b).gullibility(c),
                    a.gullibility(b.gullibility(c)),
                    "结合律"
                );
            }
        }
    }
}

fn p(id: u32, group: u32, reliability: u16) -> Provenance {
    Provenance::new(SourceId::new(id), GroupId::new(group), Tier::Primary)
        .with_reliability(reliability)
}

fn a(claim: u64, source: u32, stance: B4) -> Assertion {
    Assertion::new(ClaimId::new(claim), SourceId::new(source), stance)
}

#[test]
fn verdict_cannot_exceed_its_evidence() {
    let sources = [
        p(1, 1, 1_000),
        p(2, 2, 1_000),
        p(3, 3, 1_000),
        p(4, 4, 1_000),
    ];
    for s0 in ALL {
        for s1 in ALL {
            for s2 in ALL {
                for s3 in ALL {
                    let assertions = [a(7, 1, s0), a(7, 2, s1), a(7, 3, s2), a(7, 4, s3)];
                    let consensus = aggregate(
                        ClaimId::new(7),
                        &assertions,
                        &sources,
                        ConsensusConfig::default(),
                    );
                    assert!(consensus.groups_total <= 4);
                    assert!(consensus.groups_for <= consensus.groups_total);
                    assert!(consensus.groups_against <= consensus.groups_total);
                    assert!(consensus.support <= consensus.groups_for as u64 * 1_000);
                    assert!(consensus.refute <= consensus.groups_against as u64 * 1_000);
                    match consensus.verdict {
                        B4::T => {
                            assert!(consensus.support >= 1_500);
                            assert!(consensus.groups_for >= 2);
                            assert!(
                                consensus.refute < 1_500
                                    || consensus.support * 1_000 >= 3_000 * consensus.refute
                            );
                        }
                        B4::F => {
                            assert!(consensus.refute >= 1_500);
                            assert!(consensus.groups_against >= 2);
                            assert!(
                                consensus.support < 1_500
                                    || consensus.refute * 1_000 >= 3_000 * consensus.support
                            );
                        }
                        B4::B => {
                            assert!(consensus.support >= 750);
                            assert!(consensus.refute >= 750);
                        }
                        B4::N => {
                            assert!(
                                consensus.support < 1_500
                                    || consensus.groups_for < 2
                                    || consensus.support * 1_000 < 3_000 * consensus.refute
                            );
                        }
                    }
                }
            }
        }
    }
}

#[test]
fn groups_total_counts_unique_groups_not_assertions() {
    let sources = [p(1, 1, 1_000), p(2, 1, 600), p(3, 2, 900)];
    let assertions = [
        a(7, 1, B4::T),
        a(7, 2, B4::T),
        a(7, 3, B4::F),
        a(7, 1, B4::T),
    ];
    let consensus = aggregate(
        ClaimId::new(7),
        &assertions,
        &sources,
        ConsensusConfig::default(),
    );
    assert_eq!(consensus.groups_total, 2);
}

#[test]
fn adding_an_unknown_source_never_fabricates_a_second_group() {
    let sources = [p(1, 1, 1_000)];
    let assertions = [a(7, 1, B4::T), a(7, 99, B4::T)];
    let consensus = aggregate(
        ClaimId::new(7),
        &assertions,
        &sources,
        ConsensusConfig::default(),
    );
    assert_eq!(consensus.groups_total, 2);
    assert_eq!(consensus.support, 1_050);
    assert_eq!(consensus.verdict, B4::N);
}
