//! `use` 花括号解析的畸形输入回归：倒置/缺失括号只能跳过，不能 panic。

use super::imports_rust::parse_line;

#[test]
fn reversed_braces_are_skipped_not_panicking() {
    for line in ["use }::{", "use }{", "pub use }::{;"] {
        assert!(parse_line(line).is_empty(), "{line}");
    }
}

#[test]
fn unmatched_braces_do_not_panic() {
    for line in ["use {", "use }", "use {}::", "pub use {;"] {
        let _ = parse_line(line);
    }
}
