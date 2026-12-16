//! Markdown 引用/列表容器嵌套深度上限（#767 / #770）。

use trit_fmt::{FormatError, format_path};

fn quotes(depth: usize) -> String {
    format!("{} x", ">".repeat(depth))
}

#[test]
fn rejects_deep_quote_without_abort() {
    let err = format_path("note.md", &quotes(20_000)).unwrap_err();
    assert!(matches!(err, FormatError::Unsupported(msg) if msg.contains("nesting too deep")));
}

#[test]
fn accepts_limit_and_rejects_one_more() {
    assert!(format_path("note.md", &quotes(256)).is_ok());
    assert!(format_path("note.md", &quotes(257)).is_err());
}
