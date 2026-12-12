//! 系数不止 ±1 时，C 侧系数必须真的参与合成。
//!
//! 两个 1×1 项：`1·1·2 + (−1)·1·1 = 1`。验证器若漏乘 `w` 的系数，
//! 会算成 `1 + (−1) = 0` 而误判不成立——这条测试专门盯这个洞。

use trit_tensor::{Scheme, certify};

const TWO_TERMS: &str = r#"{"m":1,"n":1,"k":1,"terms":[
    {"u":[1],"v":[1],"w":[2]},
    {"u":[-1],"v":[1],"w":[1]}
]}"#;

#[test]
fn coefficients_beyond_unit_are_respected() {
    let cert = certify(&Scheme::from_json(TWO_TERMS).expect("样例合法")).expect("不溢出");
    assert!(cert.ok, "系数 2 必须参与合成：{:?}", cert.first_bad);
    assert_eq!(cert.max_coeff_bits, 2);
    assert_eq!(cert.rank, 2);
    assert_eq!(cert.additions, 1);
}

#[test]
fn coefficient_typo_is_caught() {
    let tampered = TWO_TERMS.replace("\"w\":[2]", "\"w\":[1]");
    let cert = certify(&Scheme::from_json(&tampered).expect("样例合法")).expect("不溢出");
    assert!(!cert.ok);
    let bad = cert.first_bad.expect("应当有坏点");
    assert_eq!((bad.i, bad.j, bad.l), (0, 0, 0));
}
