//! 正则分组嵌套回归：2 万层 `(` 必须返回 Unscannable，而不是栈溢出 abort。

use trit_re::sigscan::Pattern;

#[test]
fn deep_grouping_is_unscannable() {
    let body = format!("{}a{}", "(".repeat(20_000), ")".repeat(20_000));
    let pat = Pattern::regex(&body, false, false, false, false);
    assert!(matches!(pat, Pattern::Unscannable(_)));
}

#[test]
fn moderate_grouping_still_compiles() {
    let body = format!("{}a{}", "(".repeat(200), ")".repeat(200));
    let pat = Pattern::regex(&body, false, false, false, false);
    assert!(!matches!(pat, Pattern::Unscannable(_)));
}
