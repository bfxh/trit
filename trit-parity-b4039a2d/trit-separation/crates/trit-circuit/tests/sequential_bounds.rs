//! 时序 AIGER 头部计数预算回归：小文件声明超大 L/O/A 时必须返回 Err。

use trit_circuit::sequential::parse_sequential;

const HUGE: &str = "18446744073709551615";

#[test]
fn huge_header_counts_are_rejected() {
    for header in [
        format!("aag 0 0 {HUGE} 0 0\n"),
        format!("aag {HUGE} 0 1 0 0\n0\n0\n"),
        format!("aag 1 0 1 0 {HUGE}\n0\n0\n"),
    ] {
        assert!(
            parse_sequential(&header).is_err(),
            "超大头部计数必须被拒：{header:?}"
        );
    }
}

#[test]
fn header_budget_respects_line_count() {
    assert!(parse_sequential("aag 3 0 1 0 0\n0\n").is_err());
}

#[test]
fn minimal_sequential_still_parses() {
    let ok = parse_sequential("aag 1 0 1 0 0\n0\n0\n").expect("合法最小时序网表");
    assert_eq!(ok.latches.len(), 1);
}
