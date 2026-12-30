//! 来路与权重刻度的对拍（从 src 里的单元测试搬出，别让正文件越过台账上限）。

use trit_evidence::{Tier, WEIGHT_SCALE};

#[test]
fn weight_scale_is_one_thousand() {
    assert_eq!(WEIGHT_SCALE, 1_000);
}

#[test]
fn tier_priors_are_ordered_and_anchored() {
    assert_eq!(Tier::Primary.prior(), 1_000);
    assert_eq!(Tier::Anonymous.prior(), 50);
    assert!(Tier::PeerReviewed.prior() < Tier::Primary.prior());
    assert!(Tier::Preprint.prior() > Tier::Media.prior());
}
