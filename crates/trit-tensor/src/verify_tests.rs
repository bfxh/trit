use super::*;
use crate::scheme::Scheme;

const STRASSEN: &str = include_str!("../schemes/strassen_2x2x2.json");
const NAIVE: &str = include_str!("../schemes/naive_2x2x2.json");

fn strassen() -> Scheme {
    Scheme::from_json(STRASSEN).expect("样例合法")
}

#[test]
fn strassen_passes_with_literature_counts() {
    let cert = certify(&strassen()).expect("不溢出");
    assert!(cert.ok);
    assert_eq!(cert.rank, 7);
    assert_eq!(cert.total, 64);
    assert_eq!(cert.checked, 64);
    assert_eq!(cert.additions, 18);
    assert_eq!(cert.max_coeff_bits, 1);
    assert!((cert.ratio - 0.875).abs() < 1e-12);
    let exponent = cert.exponent.expect("n > 1");
    assert!((exponent - 2.807_354_922).abs() < 1e-9, "{exponent}");
}

#[test]
fn naive_passes_with_one_add_per_output() {
    let cert = certify(&Scheme::from_json(NAIVE).expect("样例合法")).expect("不溢出");
    assert!(cert.ok);
    assert_eq!(cert.rank, 8);
    assert_eq!(cert.total, 64);
    assert_eq!(cert.checked, 64);
    assert_eq!(cert.additions, 4);
    assert_eq!(cert.output_adds, 4);
}

#[test]
fn tampering_is_caught_at_the_first_triple() {
    let mut scheme = strassen();
    scheme.terms[0].w[0] = Rat::new(2, 1).expect("合法");
    let cert = certify(&scheme).expect("不溢出");
    assert!(!cert.ok);
    let bad = cert.first_bad.expect("应当有坏点");
    assert_eq!((bad.i, bad.j, bad.l), (0, 0, 0));
    assert_eq!(bad.expected, Rat::ONE);
    assert_eq!(cert.checked, 1);
}

#[test]
fn a_dropped_term_breaks_the_identity() {
    let mut scheme = Scheme::from_json(NAIVE).expect("样例合法");
    scheme.terms.pop();
    let cert = certify(&scheme).expect("不溢出");
    assert!(!cert.ok);
    let bad = cert.first_bad.expect("应当有坏点");
    assert_eq!((bad.i, bad.j, bad.l), (1, 1, 1));
    assert_eq!(bad.expected, Rat::ONE);
    assert_eq!(cert.checked, 8);
}

#[test]
fn rank_one_all_ones_fails_off_diagonal_brent_equations() {
    let fake = r#"{"m":2,"n":2,"k":2,"terms":[{"u":[1,1,1,1],"v":[1,1,1,1],"w":[1,1,1,1]}]}"#;
    let scheme = Scheme::from_json(fake).expect("形状合法");
    let cert = certify(&scheme).expect("不溢出");
    assert!(!cert.ok, "全 1 秩 1 假方案绝不能通过验证");
    let bad = cert.first_bad.expect("应当定位到非对角坏点");
    assert_eq!(bad.expected, Rat::ZERO);
    assert_eq!(bad.got, Rat::ONE);
    assert!(cert.checked > 8);
}

#[test]
fn kron_levels_keep_the_exponent() {
    let base = strassen();
    let square = base.kron(&base).expect("复合合法");
    let cert = certify(&square).expect("不溢出");
    assert!(cert.ok);
    assert_eq!(cert.rank, 49);
    assert_eq!(cert.total, 4_096);
    assert!((cert.exponent.expect("n > 1") - 2.807_354_922).abs() < 1e-9);
    let cube = square.kron(&base).expect("复合合法");
    let cert = certify(&cube).expect("不溢出");
    assert!(cert.ok);
    assert_eq!(cert.rank, 343);
    assert_eq!(cert.total, 262_144);
    assert_eq!((cert.m, cert.n, cert.k), (8, 8, 8));
}
