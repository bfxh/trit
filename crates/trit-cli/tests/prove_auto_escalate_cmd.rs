//! 模数个数的下限：三模够用时不再往上加。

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
