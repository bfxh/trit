//! 完备网格的钉子：边长、次数、溢出账，各自少算一点就要变红。

use crate::prove::source::parse_source;
use crate::prove::witness::{Outcome, decide};

fn parse(src: &str) -> crate::prove::PExpr {
    parse_source(src).expect("测试式子应当解析得出来")
}

fn decide_pair(left: &str, right: &str) -> Outcome {
    decide(&parse(left), &parse(right), false, None)
}

/// `(x+1)^2` 的次数是 2，三个点定住一个 2 次单变量：网格跑完就是证成，不该说判不了。
#[test]
fn a_small_identity_is_decided_not_sampled() {
    match decide_pair("(x+1)^2", "x^2+2*x+1") {
        Outcome::Proved { points, .. } => assert_eq!(points, 3),
        other => panic!("三个点的网格应当判完，实际 {}", describe(&other)),
    }
}

/// `x^2 - x` 在 `{0, 1}` 上都是 0；边长取成次数（而不是次数加一）就会把它误判成恒等。
#[test]
fn the_edge_is_degree_plus_one_not_the_degree() {
    match decide_pair("x^2-x", "0") {
        Outcome::Refuted(found) => assert_eq!(found.point[0], -1),
        other => panic!("第三个点就能分开，实际 {}", describe(&other)),
    }
}

/// `x*x` 在 `x` 上的次数是 `1+1`；按 `max` 算只剩 1，网格缩到 `{0, 1}` 就误判成恒等。
#[test]
fn a_product_adds_degrees_instead_of_taking_the_max() {
    match decide_pair("x*x", "x") {
        Outcome::Refuted(found) => assert_eq!(found.point[0], -1),
        other => panic!("两次式在 -1 上分开，实际 {}", describe(&other)),
    }
}

/// 网格撑得起不等于算得出来：`10^12` 的系数八次方会把 `i128` 顶爆，那些点必须记账。
#[test]
fn overflowed_points_are_counted_not_swallowed() {
    match decide_pair("(1000000000000*x*y*z)^8", "0") {
        Outcome::Incomplete { failed, .. } => assert!(failed > 0, "溢出点没记进账"),
        other => panic!("这里应当算不完，实际 {}", describe(&other)),
    }
}

/// 第五个变量 `u` 的次数是 3、其余七个是 2：`3^7 * 4 = 8748` 点，默认预算就够。
/// 旧实现只给 `u` 三个点，`u^3 - u` 在那三点上恒为 0，于是漏掉 `u = 2`。
#[test]
fn the_fifth_variable_is_no_longer_a_blind_spot() {
    let sum = "(x+y+z+w+u+v+p+q)^2";
    match decide_pair(sum, "(x+y+z+w+u+v+p+q)^2+(u^3-u)") {
        Outcome::Refuted(found) => assert_eq!(found.point[4], 2, "反例应落在 u = 2"),
        other => panic!("u = 2 处左 4 右 10，实际 {}", describe(&other)),
    }
}

fn describe(outcome: &Outcome) -> String {
    match outcome {
        Outcome::Refuted(found) => format!("证伪在 {:?}", found.point),
        Outcome::Proved { points, .. } => format!("证成，{points} 点"),
        Outcome::Incomplete { points, failed } => format!("判不完，{points} 点里 {failed} 点溢出"),
        Outcome::Sampled => "只跑了抽样".to_string(),
    }
}
