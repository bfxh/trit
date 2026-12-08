//! 六模的两端：补到第六个模数，以及第六个也不够时如实退回。

#[path = "support/bin.rs"]
mod bin;

#[test]
fn auto_escalates_to_six_moduli() {
    // `(3*x)^193` 的界约 1.9e92：五模乘积 6.5e91 不够，六模 1.5e110 够。
    let (stdout, stderr, code) = bin::run(&["prove", "(3*x)^193", "3^193*x^193"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("6 个模数"), "{stdout}");
    assert!(stdout.contains("整数恒等"), "{stdout}");
}

#[test]
fn six_moduli_are_the_ceiling() {
    // `(3*x)^231` 的界约 3.3e110：六模乘积 1.5e110 仍然不够，第七个会溢出 `Wide`。
    let (stdout, stderr, code) = bin::run(&["prove", "(3*x)^231", "3^231*x^231"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("6 个模数"), "{stdout}");
    assert!(stdout.contains("不是整数恒等"), "{stdout}");
}
