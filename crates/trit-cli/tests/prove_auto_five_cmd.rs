//! 五模的两端：补到第五个模数，以及第五个也不够时如实退回。

#[path = "support/bin.rs"]
mod bin;

#[test]
fn auto_escalates_to_five_moduli() {
    // `(3*x)^154` 的系数和约 5.9e73：四模乘积 2.8e73 不够，五模 6.5e91 够。
    let (stdout, stderr, code) = bin::run(&["prove", "(3*x)^154", "3^154*x^154"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("5 个模数"), "{stdout}");
    assert!(stdout.contains("整数恒等"), "{stdout}");
}

#[test]
fn five_moduli_are_the_ceiling() {
    // `(3*x)^192` 的系数和约 8.1e91：五模乘积 6.5e91 仍然不够，第六个会溢出 `Wide`。
    let (stdout, stderr, code) = bin::run(&["prove", "(3*x)^192", "3^192*x^192"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("5 个模数"), "{stdout}");
    assert!(stdout.contains("不是整数恒等"), "{stdout}");
}
