use super::options::parse;
use serde_json::json;

#[test]
fn rejects_rate_and_block_before_loading() {
    for (args, needle) in [
        (json!({"rate": 0.999999999}), "丢弃率 1"),
        (json!({"rate": 0.5, "block": 0}), "DARE 块大小 0"),
        (
            json!({"rate": 0.5, "by_row": true, "block": 1}),
            "只能给一个",
        ),
    ] {
        let error = parse(&args).err().expect("error");
        assert!(error.contains(needle), "{error}");
    }
    assert_eq!(
        parse(&json!({"rate": 0.5, "block": 4, "seed": 7}))
            .ok()
            .and_then(|o| o.block),
        Some(4)
    );
}
