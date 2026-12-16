//! YARA 条件递归回归：超深 not / 括号必须变为 Unsupported，而不是栈溢出。

use trit_re::yaraparse::{RuleOutcome, parse_rules};

fn outcome(cond: &str) -> RuleOutcome {
    let src = format!("rule d {{ condition: {cond} }}");
    let out = parse_rules(&src).expect("规则结构应可词法解析");
    out.rules.into_iter().next().expect("一条规则")
}

#[test]
fn deep_not_is_unsupported() {
    let cond = format!("{}true", "not ".repeat(20_000));
    assert!(matches!(outcome(&cond), RuleOutcome::Unsupported { .. }));
}

#[test]
fn deep_parentheses_are_unsupported() {
    let cond = format!("{}true{}", "(".repeat(10_000), ")".repeat(10_000));
    assert!(matches!(outcome(&cond), RuleOutcome::Unsupported { .. }));
}

#[test]
fn moderate_parentheses_still_parse() {
    let cond = format!("{}true{}", "(".repeat(200), ")".repeat(200));
    assert!(matches!(outcome(&cond), RuleOutcome::Parsed(_)));
}
