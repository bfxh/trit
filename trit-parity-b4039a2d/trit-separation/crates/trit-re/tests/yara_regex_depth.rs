//! 正则量词链回归：35k 个 `{1}` 必须返回 Unscannable，而不是栈溢出 abort。

use trit_re::sigscan::Pattern;

#[test]
fn repeat_one_chain_is_rejected_without_stack_overflow() {
    let body = format!("a{}", "{1}".repeat(35_000));
    let pat = Pattern::regex(&body, false, false, false, false);
    assert!(matches!(pat, Pattern::Unscannable(_)));
}

#[test]
fn repeat_zero_chain_is_rejected_without_stack_overflow() {
    let body = format!("a{}", "{0}".repeat(100_000));
    let pat = Pattern::regex(&body, false, false, false, false);
    assert!(matches!(pat, Pattern::Unscannable(_)));
}
