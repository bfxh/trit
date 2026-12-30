//! 八模：`^269` 的界约 4.4e128 越过七模 3.5e128，补到第八个模数。

#[path = "support/bin.rs"]
mod bin;

#[test]
fn auto_escalates_to_eight_moduli() {
    // `(3*x)^269` 的界约 4.4e128：七模乘积 3.5e128 不够，八模 8.0e146 够。
    let (stdout, stderr, code) = bin::run(&["prove", "(3*x)^269", "3^269*x^269"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("8 个模数"), "{stdout}");
    assert!(stdout.contains("整数恒等"), "{stdout}");
}
