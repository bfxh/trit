//! 有理式的钉子：交叉相乘能不能判完、退化分母拦不拦得住、分数反例给不给得出。

use crate::prove::source::parse_source;
use crate::prove::witness::{Outcome, decide};

fn parse(src: &str) -> crate::prove::PExpr {
    parse_source(src).expect("测试式子应当解析得出来")
}

fn decide_pair(left: &str, right: &str) -> Outcome {
    decide(&parse(left), &parse(right), false, None)
}

/// `(x^2-1)/(x-1)` 在 `x = 1` 上是 `0/0`，但交叉相乘在那里仍成立：三个点跑完就是证成。
#[test]
fn a_rational_identity_with_a_hole_is_still_proved() {
    match decide_pair("(x^2-1)/(x-1)", "x+1") {
        Outcome::Proved { points, .. } => assert_eq!(points, 3),
        other => panic!("去掉洞之后是恒等，实际 {}", describe(&other)),
    }
}

/// `x/x` 与 `1` 只在 `x = 0` 上有洞；交叉相乘 `x*1 == 1*x` 覆盖它，所以是证成。
#[test]
fn a_cancelled_factor_leaves_no_doubt() {
    match decide_pair("x/x", "1") {
        Outcome::Proved { .. } => {}
        other => panic!("x/x 作为有理函数恒等于 1，实际 {}", describe(&other)),
    }
}

/// 两边分母都是零多项式时，交叉相乘一律得 0；这不是证据，必须拒绝而不是证成。
#[test]
fn a_vanishing_denominator_is_refused() {
    match decide_pair("1/(x-x)", "5/(x-x)") {
        Outcome::Incomplete { .. } => {}
        other => panic!("分母恒为零，不能判成恒等，实际 {}", describe(&other)),
    }
}

/// `1/x` 与 `1/(x+1)` 在 `x = 1` 上是 `1` 与 `1/2`：反例要给出分数，且两侧都得有定义。
#[test]
fn a_fractional_counterexample_is_reported() {
    match decide_pair("1/x", "1/(x+1)") {
        Outcome::Refuted(found) => {
            assert!(
                found.lhs.den != 0 && found.rhs.den != 0,
                "反例点两侧都得有定义"
            );
            assert_eq!(format!("{}", found.lhs), "1");
            assert_eq!(format!("{}", found.rhs), "1/2");
        }
        other => panic!("x = 1 处 1 与 1/2 不同，实际 {}", describe(&other)),
    }
}

/// 通分后的分子次数是真的加出来的：`1/x + 1/(x+1)` 的分子是 `2x+1`（一次），不是零次。
#[test]
fn summation_takes_the_denominators_along() {
    match decide_pair("1/x+1/(x+1)", "(2*x+1)/(x^2+x)") {
        Outcome::Proved { points, .. } => assert_eq!(points, 4, "交叉界是三次，要四个点"),
        other => panic!("通分后两边同一个式子，实际 {}", describe(&other)),
    }
}

fn describe(outcome: &Outcome) -> String {
    match outcome {
        Outcome::Refuted(found) => format!("证伪在 {:?}", found.point),
        Outcome::Proved { points, .. } => format!("证成，{points} 点"),
        Outcome::Incomplete { points, failed } => {
            format!("判不完，{points} 点里 {failed} 点不可信")
        }
        Outcome::Sampled => "只跑了抽样".to_string(),
    }
}
