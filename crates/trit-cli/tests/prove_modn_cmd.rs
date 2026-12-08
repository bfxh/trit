//! `trit prove --mod-n` 的集成测试：`Z/nZ[x,y,z]` 后端。
//!
//! 这一份的重点是「定位」：默认比 `--int` 弱（模 n 相等不等于整数恒等），但每步取模
//! 不溢出；系数界小到小于模数时，模结论会升成整数恒等。

#[path = "support/bin.rs"]
#[allow(dead_code)]
mod bin;

use bin::run;

fn prove_pair(modulus: &str, left: &str, right: &str) -> (String, String, i32) {
    run(&["prove", "--mod-n", modulus, left, right])
}

#[test]
fn binomial_expansion_is_proven_mod_5() {
    let (stdout, stderr, code) = run(&["prove", "--mod-n", "5", "(x+1)^2", "x^2+2*x+1"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("Z/5Z[x]"), "{stdout}");
    assert!(stdout.contains("不是整数恒等"), "{stdout}");
}

#[test]
fn frobenius_holds_mod_2() {
    // 同一个式子在 Z/2Z 上成立、在 Z/3Z 上不成立：这是「模数决定结论」的最小对照。
    let (stdout, stderr, code) = run(&["prove", "--mod-n", "2", "(x+1)^2", "x^2+1"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("Z/2Z[x]"), "{stdout}");
}

#[test]
fn frobenius_fails_mod_3() {
    let (stdout, stderr, code) = run(&["prove", "--mod-n", "3", "(x+1)^2", "x^2+1"]);
    assert_eq!(code, 2, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("证伪"), "{stdout}");
    assert!(stdout.contains("整数上一定不等"), "{stdout}");
}

#[test]
fn large_exponent_does_not_overflow() {
    // (x+1)^1000 在 --int 上必然溢出；模 65537 每步取模，展开 1001 项。
    let (stdout, stderr, code) = run(&["prove", "--mod-n", "65537", "(x+1)^1000", "(x+1)^1000"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("1001 项"), "{stdout}");
}

#[test]
fn bad_modulus_is_rejected() {
    let (stdout, stderr, code) = run(&["prove", "--mod-n", "1", "x", "x"]);
    assert_eq!(code, 1, "stdout={stdout} stderr={stderr}");
    assert!(stderr.contains("模数必须 ≥ 2"), "{stderr}");
}

#[test]
fn a_bound_below_the_modulus_promotes_to_an_identity() {
    // 2*3^30 < 2^61-1：界比模数小，模下相等只能是整数恒等。
    let (stdout, stderr, code) = prove_pair("2305843009213693951", "(x+y+z)^30", "(z+y+x)^30");
    assert_eq!(code, 0, "stderr={stderr}");
    assert!(stdout.contains("这就是整数恒等"), "{stdout}");
    assert!(!stdout.contains("不是整数恒等"), "{stdout}");
}

#[test]
fn a_bound_past_the_modulus_keeps_the_weak_verdict() {
    // 2*3^38 越过 2^61-1：界证不了，只能退回「模下相等」。
    let (stdout, stderr, code) = prove_pair("2305843009213693951", "(x+y+z)^38", "(z+y+x)^38");
    assert_eq!(code, 0, "stderr={stderr}");
    assert!(stdout.contains("不是整数恒等"), "{stdout}");
}
