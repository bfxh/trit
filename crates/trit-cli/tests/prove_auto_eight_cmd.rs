//! 八模的两端：补到第八个模数，以及第八个也不够时如实退回。

#[path = "support/bin.rs"]
mod bin;

#[test]
fn auto_escalates_to_eight_moduli() {
    // `(3*x)^269` 的界约 4.5e128：七模乘积 3.5e128 不够，八模 8.0e146 够。
    let (stdout, stderr, code) = bin::run(&["prove", "(3*x)^269", "3^269*x^269"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("8 个模数"), "{stdout}");
    assert!(stdout.contains("整数恒等"), "{stdout}");
}

#[test]
fn eight_moduli_are_the_ceiling() {
    // `(3*x)^308` 的界约 1.7e147：八模乘积 8.0e146 仍然不够，第九个会溢出 `Wide`。
    let (stdout, stderr, code) = bin::run(&["prove", "(3*x)^308", "3^308*x^308"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("8 个模数"), "{stdout}");
    assert!(stdout.contains("不是整数恒等"), "{stdout}");
}
