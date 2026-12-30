//! `trit prove --mod-n a,b,c` 的集成测试：多个互素模数加起来能证到什么。
//!
//! 单个 `u64` 模数的界到 37 次就停；多模靠乘积把界撑到 128 位以外，所以这里既测
//! 「够得着就升级」，也测「够不着就老实退回」。

#[path = "support/bin.rs"]
#[allow(dead_code)]
mod bin;

use bin::run;

/// 三个 `2^61` 附近的素数，乘积约 1.2e55。
const THREE: &str = "2305843009213693951,2305843009213693953,2305843009213693955";

fn prove_many(moduli: &str, left: &str, right: &str) -> (String, String, i32) {
    run(&["prove", "--mod-n", moduli, left, right])
}

#[test]
fn three_moduli_promote_a_degree_thirty_pair() {
    // 2·3^30 远小于三模乘积：每个模数下都相等，就只能是整数恒等。
    let (stdout, stderr, code) = prove_many(THREE, "(x+y+z)^30", "(z+y+x)^30");
    assert_eq!(code, 0, "stderr={stderr}");
    assert!(stdout.contains("3 个模数"), "{stdout}");
    assert!(stdout.contains("这就是整数恒等"), "{stdout}");
}

#[test]
fn a_product_below_the_bound_keeps_the_weak_verdict() {
    // 5×7×11 = 385，(x+y+z)^7 的界 4374 越过去，只能退回「模下相等」。
    let (stdout, stderr, code) = prove_many("5,7,11", "(x+y+z)^7", "(z+y+x)^7");
    assert_eq!(code, 0, "stderr={stderr}");
    assert!(stdout.contains("3 个模数"), "{stdout}");
    assert!(stdout.contains("不是整数恒等"), "{stdout}");
}

#[test]
fn non_coprime_moduli_are_rejected() {
    // 4 和 6 不互素：乘积 24 大于最小公倍数 12，界会虚高，所以不许这么用。
    let (stdout, stderr, code) = prove_many("4,6", "(x+1)^2", "x^2+2*x+1");
    assert_eq!(code, 1, "stdout={stdout}");
    assert!(stderr.contains("两两互素"), "{stderr}");
}

#[test]
fn one_bad_modulus_falls_back_to_a_single_one() {
    // 式子模 2 成立、模 3 不成立：多模不能挑好听的报，要退回坏的那个单模结论。
    let (stdout, stderr, code) = prove_many("2,3", "(x+1)^2", "x^2+1");
    assert_eq!(code, 2, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("证伪"), "{stdout}");
    assert!(stdout.contains("整数上一定不等"), "{stdout}");
}

#[test]
fn repeated_flags_also_build_the_list() {
    let (stdout, stderr, code) = run(&[
        "prove",
        "--mod-n",
        "5",
        "--mod-n",
        "7",
        "(x+y+z)^2",
        "(z+y+x)^2",
    ]);
    assert_eq!(code, 0, "stderr={stderr}");
    assert!(stdout.contains("2 个模数"), "{stdout}");
}
