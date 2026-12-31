//! `trit-ops::trit` 的代码级锚点：把平衡三值标量的构造、代数运算、
//! 符号分类与 `Ternary` 互转，同 `TritSpec` / `TritRefines` 的真值表对拍。

use trit_core::value::Ternary;
use trit_ops::trit::Trit;

fn clamp3(value: i8) -> i8 {
    value.clamp(-1, 1)
}

#[test]
fn trit_algebra_truth_tables_refine_model() {
    let all = [Trit::NEG, Trit::ZERO, Trit::POS];
    for &a in &all {
        assert_eq!(Trit::new(a.get()), Some(a));
        assert_eq!(a.neg().neg(), a);
        assert_eq!(a.neg().get(), -a.get());
        assert_eq!(a.mul(Trit::POS), a);

        for &b in &all {
            assert_eq!(a.mul(b).get(), a.get() * b.get());
            assert_eq!(a.mul(b), b.mul(a));
            assert_eq!(a.add_sat(b).get(), clamp3(a.get() + b.get()));
            assert_eq!(a.add_sat(b), b.add_sat(a));
            assert_eq!(a.and(b).get(), a.get().min(b.get()));
            assert_eq!(a.or(b).get(), a.get().max(b.get()));
            assert_eq!(
                a.luk_and(b).get(),
                clamp3(a.get() + b.get() - 1),
                "luk_and({a:?}, {b:?})"
            );
            assert_eq!(
                a.luk_or(b).get(),
                clamp3(a.get() + b.get() + 1),
                "luk_or({a:?}, {b:?})"
            );
        }
    }
    assert_eq!(Trit::POS.add_sat(Trit::POS), Trit::POS);
    assert_eq!(Trit::NEG.add_sat(Trit::NEG), Trit::NEG);
    assert_eq!(Trit::ZERO.and(Trit::POS), Trit::ZERO);
    assert_eq!(Trit::POS.luk_and(Trit::NEG), Trit::NEG);
}

#[test]
fn trit_construct_sign_and_ternary_refine_model() {
    assert_eq!(Trit::new(-2), None);
    assert_eq!(Trit::new(2), None);
    assert_eq!(Trit::new(-1), Some(Trit::NEG));
    assert_eq!(Trit::new(0), Some(Trit::ZERO));
    assert_eq!(Trit::new(1), Some(Trit::POS));
    assert_eq!(i8::from(Trit::POS), 1);

    assert_eq!(Trit::sign_of(7.0), Trit::POS);
    assert_eq!(Trit::sign_of(-7.0), Trit::NEG);
    assert_eq!(Trit::sign_of(0.0), Trit::ZERO);
    assert_eq!(Trit::sign_of(-0.0), Trit::ZERO);
    assert_eq!(Trit::sign_of(f32::NAN), Trit::ZERO);

    for value in [Ternary::False, Ternary::Unknown, Ternary::True] {
        assert_eq!(Trit::from_ternary(value).to_ternary(), value);
    }
    for trit in [Trit::NEG, Trit::ZERO, Trit::POS] {
        assert_eq!(Trit::from_ternary(trit.to_ternary()), trit);
    }
}

#[test]
fn trit_boundaries_and_non_identities_match_model() {
    assert_ne!(Trit::POS.add_sat(Trit::POS), Trit::NEG);
    assert_ne!(Trit::NEG.mul(Trit::POS), Trit::POS);
    assert_ne!(Trit::ZERO.and(Trit::POS), Trit::POS);
    assert_eq!(Trit::new(i8::MIN), None);
    assert_eq!(Trit::new(i8::MAX), None);
}
