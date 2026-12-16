//! 策略定义链深度回归：无环长链必须返回 TooDeep，而不是栈溢出。

use trit_count::policy::{Policy, PolicyError};

fn chain(n: usize) -> String {
    let mut defs = String::new();
    for i in 0..n {
        if i > 0 {
            defs.push(',');
        }
        let body = if i + 1 == n {
            "X".to_string()
        } else {
            format!("d{}", i + 1)
        };
        defs.push_str(&format!("\"d{i}\":\"{body}\""));
    }
    format!(
        "{{\"algebra\":\"kleene\",\"definitions\":{{{defs}}},\
         \"assertions\":[{{\"name\":\"a\",\"expr\":\"d0\"}}]}}"
    )
}

#[test]
fn long_definition_chain_is_too_deep() {
    let err = Policy::from_json(&chain(300)).expect_err("300 层链必须被拒");
    assert_eq!(err, PolicyError::TooDeep);
}

#[test]
fn moderate_definition_chain_still_loads() {
    let policy = Policy::from_json(&chain(200)).expect("200 层链应可加载");
    assert_eq!(policy.assertions.len(), 1);
}
