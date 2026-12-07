//! 取值列按次数现铺，20 次不再是天花板；同式缩成 1 点，异式照铺整张网格。

#[path = "support/bin.rs"]
mod bin;

/// 12 次在取值列里：13 个点，默认预算就够，不该再说「判不了」。
#[test]
fn a_twelfth_degree_identity_is_proven_by_the_default_grid() {
    let rhs = "x^12+12*x^11+66*x^10+220*x^9+495*x^8+792*x^7+924*x^6+792*x^5+495*x^4+220*x^3+66*x^2+12*x+1";
    let (stdout, stderr, code) = bin::run(&["prove", "--witness", "(x+1)^12", rhs]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("13 点"), "{stdout}");
    assert!(stdout.contains("完备网格"), "{stdout}");
}

/// 21 次的同式直接判成：差是零多项式，网格缩成 1 个点，不必卡在「取值列到头」。
#[test]
fn the_same_twenty_first_degree_expression_is_its_own_witness() {
    let (stdout, stderr, code) = bin::run(&["prove", "--witness", "(x+1)^21", "(x+1)^21"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("完备网格"), "{stdout}");
}

/// 不同写法的 21 次要真铺 22 个点：取值列按次数现铺，不能靠「同式」蒙过去。
#[test]
fn a_reordered_twenty_first_degree_expression_still_gets_a_real_grid() {
    let (stdout, stderr, code) = bin::run(&["prove", "--witness", "(1+x)^21", "(x+1)^21"]);
    assert_eq!(code, 0, "stdout={stdout} stderr={stderr}");
    assert!(stdout.contains("22 点"), "{stdout}");
}
