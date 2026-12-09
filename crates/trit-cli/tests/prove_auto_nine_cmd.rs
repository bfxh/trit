//! 九模的两端：补到第九个模数，以及第九个也不够时如实退回。

#[path = "support/bin.rs"]
mod bin;

#[test]
fn auto_escalates_to_nine_moduli() {
    // `(3*x)^308` 的界约 1.8e147：八模乘积 8.0e146 不够，九模 1.8e165 够。
    let (stdout, stderr, code) = bin::run(&["prove", "(3*x)^308", "3^308*x^308"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("9 个模数"), "{stdout}");
    assert!(stdout.contains("整数恒等"), "{stdout}");
}

#[test]
fn nine_moduli_are_the_ceiling() {
    // `(3*x)^346` 的界约 2.4e165：九模乘积 1.8e165 仍然不够，第十个会溢出 `Wide`。
    let (stdout, stderr, code) = bin::run(&["prove", "(3*x)^346", "3^346*x^346"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("9 个模数"), "{stdout}");
    assert!(stdout.contains("不是整数恒等"), "{stdout}");
}
