//! 垃圾源评分卡：六种画像 + 硬否决 + 边界。

use trit_evidence::{JunkSignal, JunkVerdict, QualityCard, Tier};

#[test]
fn normal_peer_reviewed_and_preprint_are_kept() {
    assert_eq!(
        QualityCard::new(Tier::PeerReviewed).verdict(),
        JunkVerdict::Keep
    );
    assert_eq!(
        QualityCard::new(Tier::Preprint).verdict(),
        JunkVerdict::Keep
    );
    assert_eq!(
        QualityCard::new(Tier::Preprint)
            .with_signals(&[JunkSignal::NoMethod, JunkSignal::NoData])
            .verdict(),
        JunkVerdict::Downrank
    );
}

#[test]
fn low_tier_sources_are_downranked_or_dropped() {
    assert_eq!(
        QualityCard::new(Tier::Blog).verdict(),
        JunkVerdict::Downrank
    );
    assert_eq!(
        QualityCard::new(Tier::ContentFarm).verdict(),
        JunkVerdict::Drop
    );
    assert_eq!(
        QualityCard::new(Tier::Anonymous).verdict(),
        JunkVerdict::Drop
    );
    assert_eq!(
        QualityCard::new(Tier::Blog)
            .with_signal(JunkSignal::AiSlop)
            .verdict(),
        JunkVerdict::Drop
    );
}

#[test]
fn hard_vetoes_ignore_the_numeric_score() {
    for signal in [
        JunkSignal::Retracted,
        JunkSignal::PaperMill,
        JunkSignal::PredatoryVenue,
    ] {
        assert_eq!(
            QualityCard::new(Tier::PeerReviewed)
                .with_signal(signal)
                .verdict(),
            JunkVerdict::Drop,
            "硬否决失效：{signal:?}"
        );
    }
}

#[test]
fn score_is_clamped_to_the_weight_scale() {
    let retracted = QualityCard::new(Tier::PeerReviewed).with_signal(JunkSignal::Retracted);
    assert_eq!(retracted.score(), 0);
    assert_eq!(
        QualityCard::new(Tier::Primary).score(),
        1_000,
        "满权重不得溢出"
    );
}

#[test]
fn weight_multiplier_matches_verdict() {
    assert_eq!(JunkVerdict::Keep.weight_permille(), 1_000);
    assert_eq!(JunkVerdict::Downrank.weight_permille(), 500);
    assert_eq!(JunkVerdict::Drop.weight_permille(), 0);
    assert_eq!(
        QualityCard::new(Tier::Blog).weight_permille(),
        500,
        "博客降权到一半"
    );
    assert_eq!(
        QualityCard::new(Tier::ContentFarm).weight_permille(),
        0,
        "内容农场直接丢弃"
    );
}

#[test]
fn signal_bits_are_distinct_and_cover_all_nine() {
    let mut bits = 0u16;
    for signal in JunkSignal::ALL {
        assert_eq!(bits & signal.bit(), 0, "位重复：{signal:?}");
        bits |= signal.bit();
    }
    assert_eq!(bits, 0x01ff);
}
