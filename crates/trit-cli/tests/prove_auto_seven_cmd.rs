//! 七模的升档：界越过六模乘积时补到第七个模数。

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
