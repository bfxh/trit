//! 自动流水线在 `--int` 溢出之后的第二档：三个互素模数把界撑到约 1.2e55。

#[path = "support/bin.rs"]
mod bin;

const THREE: &str = "3 个模数";

#[test]
fn auto_promotes_expansion_overflow_to_integer_identity() {
    // 85 次：i128 装不下（约 1.1e41），三模乘积 1.2e55 装得下。
    let (stdout, stderr, code) = bin::run(&["prove", "(x+y+z)^85", "(z+y+x)^85"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains(THREE), "{stdout}");
    assert!(stdout.contains("所以这就是整数恒等"), "{stdout}");
    assert!(!stdout.contains("不是整数恒等"), "{stdout}");
    assert!(stdout.contains("整数展开溢出"), "{stdout}");
}

#[test]
fn auto_falls_back_when_three_moduli_are_still_too_small() {
    // 115 次：2·3^115 约 1.5e55 已经越过 1.2e55，只能报模下相等。
    let (stdout, stderr, code) = bin::run(&["prove", "(x+y+z)^115", "(z+y+x)^115"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains(THREE), "{stdout}");
    assert!(stdout.contains("不是整数恒等"), "{stdout}");
    assert!(stdout.contains("kind=modn-multi"), "{stdout}");
}

#[test]
fn auto_keeps_the_integer_route_when_it_fits() {
    // 50 次的系数没越过 i128，不该绕去模数。
    let (stdout, stderr, code) = bin::run(&["prove", "(x+y+z)^50", "(z+y+x)^50"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("Z[x,y,z] 整数展开"), "{stdout}");
    assert!(!stdout.contains(THREE), "{stdout}");
}
