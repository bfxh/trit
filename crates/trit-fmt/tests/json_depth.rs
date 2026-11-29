//! JSON 容器嵌套深度上限（#760）。

use trit_fmt::{FormatError, format_json};

fn nested(depth: usize) -> String {
    format!("{}{}", "[".repeat(depth), "]".repeat(depth))
}

#[test]
fn rejects_deep_nesting_without_abort() {
    let err = format_json(&nested(100_000)).unwrap_err();
    assert!(matches!(err, FormatError::Syntax { ref message, .. } if message.contains("nesting")));
}

#[test]
fn accepts_depth_limit_and_rejects_one_more() {
    assert!(format_json(&nested(256)).is_ok());
    assert!(format_json(&nested(257)).is_err());
}

#[test]
fn mixed_objects_and_arrays_share_the_budget() {
    let deep = format!("{}{}", "{\"a\":".repeat(200), "1");
    let deep = format!("{}{}", deep, "}".repeat(200));
    assert!(format_json(&deep).is_ok());
    let deeper = format!("{}{}{}", "{\"a\":[".repeat(200), "1", "]}".repeat(200));
    assert!(format_json(&deeper).is_err());
}
