//! 覆盖账本判据：空结果、盲区、单源、双源与失败。

use trit_belnap::B4;
use trit_evidence::{AdapterReport, judge_coverage};

#[test]
fn no_adapters_is_unknown_not_false() {
    let coverage = judge_coverage(&[]);
    assert_eq!(coverage.verdict, B4::N);
    assert_eq!(coverage.adapters, 0);
    assert_eq!(coverage.total_hits, 0);
    assert!(!coverage.is_conclusive());
}

#[test]
fn all_reachable_and_empty_is_false() {
    let reports = [
        AdapterReport::new("arxiv", 0),
        AdapterReport::new("openalex", 0),
        AdapterReport::new("github", 0),
    ];
    let coverage = judge_coverage(&reports);
    assert_eq!(coverage.verdict, B4::F);
    assert_eq!(coverage.adapters, 3);
    assert_eq!(coverage.blind_adapters, 0);
    assert!(coverage.is_conclusive());
}

#[test]
fn empty_with_a_blind_adapter_is_unknown() {
    let reports = [
        AdapterReport::new("arxiv", 0),
        AdapterReport::new("github", 0).with_blind(true),
    ];
    let coverage = judge_coverage(&reports);
    assert_eq!(coverage.verdict, B4::N);
    assert_eq!(coverage.blind_adapters, 1);
}

#[test]
fn hits_with_a_blind_adapter_is_both() {
    let reports = [
        AdapterReport::new("arxiv", 5),
        AdapterReport::new("github", 0).with_blind(true),
    ];
    let coverage = judge_coverage(&reports);
    assert_eq!(coverage.verdict, B4::B);
    assert_eq!(coverage.total_hits, 5);
    assert_eq!(coverage.hit_adapters, 1);
}

#[test]
fn two_hit_adapters_without_blind_is_true() {
    let reports = [
        AdapterReport::new("arxiv", 5),
        AdapterReport::new("openalex", 9),
        AdapterReport::new("github", 0),
    ];
    let coverage = judge_coverage(&reports);
    assert_eq!(coverage.verdict, B4::T);
    assert_eq!(coverage.total_hits, 14);
    assert_eq!(coverage.hit_adapters, 2);
}

#[test]
fn one_hit_adapter_is_only_both() {
    let reports = [
        AdapterReport::new("arxiv", 5),
        AdapterReport::new("openalex", 0),
    ];
    let coverage = judge_coverage(&reports);
    assert_eq!(coverage.verdict, B4::B);
    assert_eq!(coverage.hit_adapters, 1);
}

#[test]
fn error_counts_as_blind() {
    let reports = [
        AdapterReport::new("arxiv", 5),
        AdapterReport::new("openalex", 3).with_error(true),
    ];
    let coverage = judge_coverage(&reports);
    assert_eq!(coverage.verdict, B4::B);
    assert_eq!(coverage.blind_adapters, 1);
    assert_eq!(coverage.error_adapters, 1);
}

#[test]
fn empty_error_is_unknown_not_false() {
    let reports = [AdapterReport::new("openalex", 0).with_error(true)];
    let coverage = judge_coverage(&reports);
    assert_eq!(coverage.verdict, B4::N);
}

#[test]
fn hit_totals_saturate_instead_of_wrapping() {
    let reports = [
        AdapterReport::new("a", u64::MAX),
        AdapterReport::new("b", 1),
    ];
    let coverage = judge_coverage(&reports);
    assert_eq!(coverage.total_hits, u64::MAX);
    assert_eq!(coverage.verdict, B4::T);
}
