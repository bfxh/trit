//! 模数个数的两端：三模够时不往上加，四模是天花板（第五个会把乘积推出 `Wide`）。

#[path = "support/bin.rs"]
mod bin;

#[test]
fn three_moduli_stay_three_when_they_suffice() {
    // 114 次：界 4.9e54 < 三模乘积 1.2e55，没必要多开一个线程。
    let (stdout, stderr, code) = bin::run(&["prove", "(x+y+z)^114", "(z+y+x)^114"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("3 个模数"), "{stdout}");
    assert!(!stdout.contains("4 个模数"), "{stdout}");
}

#[test]
fn four_moduli_are_the_ceiling() {
    // `(3*x)^160` 的系数和约 4e76：四模乘积 2.8e73 仍然不够，第五个会溢出 `Wide`。
    // 单项式，展开极快；要的是它如实退回弱结论，而不是硬加第「半个」模数。
    let (stdout, stderr, code) = bin::run(&["prove", "(3*x)^160", "3^160*x^160"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("4 个模数"), "{stdout}");
    assert!(stdout.contains("不是整数恒等"), "{stdout}");
}
