//! `trit-ops::interval` 的代码级锚点：把 `Interval::new` 的 Empty 化、
//! 四则/sqrt 的 Empty 吸收与拒绝、点包含/子集、以及 `widen_down`/`widen_up`
//! 的位模式加宽同 `IntervalSpec` / `IntervalRefines` 模型对拍。

use trit_ops::Interval;

#[test]
fn interval_construction_and_ops_refine_model() {
    assert!(Interval::new(f64::NAN, 1.0).is_empty());
    assert!(Interval::new(1.0, f64::INFINITY).is_empty());
    assert!(Interval::new(5.0, 1.0).is_empty());
    assert!(Interval::point(f64::NAN).is_empty());
    let exact = Interval::new(1.0, 2.0);
    assert!(!exact.is_empty());
    assert_eq!(exact.lo(), 1.0);
    assert_eq!(exact.hi(), 2.0);

    let p = Interval::point(1.0);
    assert!(Interval::EMPTY.add(p).is_empty());
    assert!(p.add(Interval::EMPTY).is_empty());
    assert!(Interval::EMPTY.sub(p).is_empty());
    assert!(Interval::EMPTY.mul(p).is_empty());
    assert!(Interval::EMPTY.div(p).is_empty());
    assert!(Interval::EMPTY.sqrt().is_empty());

    let zero_den = Interval::new(-1.0, 1.0);
    assert!(p.div(zero_den).is_empty());
    assert!(p.div(Interval::point(0.0)).is_empty());
    assert!(!p.div(Interval::new(1.0, 2.0)).is_empty());
    assert!(Interval::new(-3.0, 4.0).sqrt().is_empty());
    let root = Interval::new(0.0, 4.0).sqrt();
    assert!(!root.is_empty());
    assert!(root.contains(0.0) && root.contains(2.0));

    let sum = Interval::new(0.0, 10.0).add(Interval::new(2.0, 3.0));
    assert!(sum.lo() < 2.0 && sum.hi() > 13.0);
    assert!(sum.contains(2.0) && sum.contains(13.0));
    assert!(sum.width() > 11.0);

    let diff = Interval::new(10.0, 20.0).sub(Interval::new(3.0, 5.0));
    assert!(diff.lo() < 5.0 && diff.hi() > 17.0);
    assert!(diff.contains(5.0) && diff.contains(17.0));

    let prod = Interval::new(1.0, 2.0).mul(Interval::new(3.0, 4.0));
    assert!(prod.lo() < 3.0 && prod.hi() > 8.0);
    assert!(prod.contains(3.0) && prod.contains(8.0));

    assert!(Interval::PI.contains(std::f64::consts::PI));
    assert!(Interval::E.contains(std::f64::consts::E));
    assert!(!Interval::EMPTY.contains(1.0));

    let one = Interval::point(1.0);
    let wide = Interval::new(0.0, 3.0);
    assert!(Interval::EMPTY.is_subset(one));
    assert!(!one.is_subset(Interval::new(2.0, 3.0)));
    assert!(Interval::new(1.0, 2.0).is_subset(wide));
    assert!(Interval::EMPTY == Interval::EMPTY);
    assert!(Interval::EMPTY.width().is_nan());
    assert_eq!(Interval::new(1.0, 3.0).width(), 2.0);

    let max = Interval::point(f64::MAX);
    assert!(
        max.add(Interval::point(0.0)).is_empty(),
        "加宽溢出必须 fail-closed"
    );
    assert!(
        Interval::point(f64::MIN)
            .add(Interval::point(0.0))
            .is_empty()
    );
}

#[test]
fn interval_widening_bits_match_model() {
    let z = Interval::point(0.0).add(Interval::point(0.0));
    assert_eq!(z.lo().to_bits(), 0x8000_0000_0000_0001);
    assert_eq!(z.hi().to_bits(), 0x0000_0000_0000_0001);

    let one = Interval::point(1.0).add(Interval::point(0.0));
    assert_eq!(one.lo().to_bits(), 0x3FEF_FFFF_FFFF_FFFF);
    assert_eq!(one.hi().to_bits(), 0x3FF0_0000_0000_0001);

    let neg_one = Interval::point(-1.0).add(Interval::point(0.0));
    assert_eq!(neg_one.lo().to_bits(), 0xBFF0_0000_0000_0001);
    assert_eq!(neg_one.hi().to_bits(), 0xBFEF_FFFF_FFFF_FFFF);
}
