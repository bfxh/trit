//! 七模的两端：补到第七个模数，以及第七个也不够时如实退回。

#[path = "support/bin.rs"]
mod bin;

#[test]
fn auto_escalates_to_seven_moduli() {
    // `(3*x)^231` 的界约 3.3e110：六模乘积 1.5e110 不够，七模 3.5e128 够。
    let (stdout, stderr, code) = bin::run(&["prove", "(3*x)^231", "3^231*x^231"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("7 个模数"), "{stdout}");
    assert!(stdout.contains("整数恒等"), "{stdout}");
}

#[test]
fn seven_moduli_are_the_ceiling() {
    // `(3*x)^269` 的界约 4.5e128：七模乘积 3.5e128 仍然不够，第八个会溢出 `Wide`。
    let (stdout, stderr, code) = bin::run(&["prove", "(3*x)^269", "3^269*x^269"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("7 个模数"), "{stdout}");
    assert!(stdout.contains("不是整数恒等"), "{stdout}");
}
