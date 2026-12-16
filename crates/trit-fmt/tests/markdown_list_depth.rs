//! Markdown 列表嵌套深度上限（#770）。

use trit_fmt::{FormatError, format_path};

#[test]
fn rejects_deep_list_without_abort() {
    let source = format!("{}x\n", "- ".repeat(20_000));
    let err = format_path("note.md", &source).unwrap_err();
    assert!(matches!(err, FormatError::Unsupported(msg) if msg.contains("nesting too deep")));
}
