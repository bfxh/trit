//! 两堵墙的钉子：取值列按次数现铺，同式不必铺网格。

use crate::prove::source::parse_source;
use crate::prove::witness::{Outcome, decide};
use trit_mdd::VAR_COUNT;

use super::column;
use super::plan;

fn degs(values: &[(usize, u32)]) -> [u32; VAR_COUNT] {
    let mut out = [0u32; VAR_COUNT];
    for &(axis, degree) in values {
        out[axis] = degree;
    }
    out
}

fn decide_pair(left: &str, right: &str) -> Outcome {
    let parse = |src| parse_source(src).expect("测试式子应当解析得出来");
    decide(&parse(left), &parse(right), false, None)
}

/// 取值列从 0 起正负交替，幅值单调：`0, 1, -1, 2, -2`。
#[test]
fn the_column_alternates_around_zero() {
    assert_eq!(column(5), vec![0, 1, -1, 2, -2]);
}

/// 22 个值互不相同、幅值正好到 `⌈21/2⌉`——这是 21 次单变量需要的边长。
#[test]
fn a_column_long_enough_for_twenty_one_degrees_stays_distinct() {
    let values = column(22);
    let mut sorted = values.clone();
    sorted.sort_unstable();
    sorted.dedup();
    assert_eq!(sorted.len(), 22, "取值列里有重复点");
    assert_eq!(values.iter().map(|v| v.abs()).max(), Some(11));
}

/// 21 次过去要 22 个点、被老取值列挡在门外；现在按次数现铺，预算内就该给点数。
#[test]
fn a_twenty_first_degree_axis_no_longer_hits_a_wall() {
    assert_eq!(plan(&degs(&[(0, 21)]), 65536), Some(22));
}

/// 79 次单变量要 80 个点：取值列不再拦，但预算这道闸还得在。
#[test]
fn the_budget_is_still_the_gate_on_a_long_axis() {
    assert_eq!(plan(&degs(&[(0, 79)]), 64), None);
    assert_eq!(plan(&degs(&[(0, 79)]), 80), Some(80));
}

/// 三个 40 次的轴要 `41^3 = 68921` 点，超过默认预算 65536：这道闸不能松。
#[test]
fn the_product_of_edges_is_checked_against_the_budget() {
    assert_eq!(plan(&degs(&[(0, 40), (1, 40), (2, 40)]), 65536), None);
}

/// 两侧是同一个式子时差为零多项式：0 次、1 个点，30 次也照判。
#[test]
fn the_same_expression_collapses_to_a_single_point() {
    let expr = "(x+y+z)^30";
    match decide_pair(expr, expr) {
        Outcome::Proved { points, degs } => {
            assert_eq!(points, 1, "同式应当缩成一个点");
            assert!(degs.iter().all(|&degree| degree == 0), "{degs:?}");
        }
        other => panic!("同式应当直接判成，实际 {}", describe(&other)),
    }
}

/// 同一式子换个变量顺序就不是同一棵树：21 次要老老实实铺 `22^3 = 10648` 个点。
#[test]
fn a_reordered_expression_still_pays_for_the_grid() {
    match decide_pair("(x+y+z)^21", "(z+y+x)^21") {
        Outcome::Proved { points, .. } => assert_eq!(points, 10648),
        other => panic!("重排要真铺网格，实际 {}", describe(&other)),
    }
}

/// 30 次的网格铺得开（`31^3 = 29791` 点），但 `45^30` 顶爆 `i128`——这是溢出墙，不是次数墙。
#[test]
fn thirty_degrees_now_hit_the_overflow_wall_instead() {
    match decide_pair("(x+y+z)^30", "(z+y+x)^30") {
        Outcome::Incomplete { points, failed } => {
            assert_eq!(points, 29791);
            assert!(failed > 0, "溢出点没记账");
        }
        other => panic!("这里该撞溢出墙，实际 {}", describe(&other)),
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
