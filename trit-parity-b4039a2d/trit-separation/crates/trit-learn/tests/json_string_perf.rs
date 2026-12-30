//! JSON 长字符串解析不得逐字符重扫剩余输入（#790）。

use std::time::{Duration, Instant};
use trit_learn::json::Json;

#[test]
fn one_megabyte_string_parses_quickly() {
    let input = format!("{{\"x\":\"{}\"}}", "a".repeat(1_000_000));
    let started = Instant::now();
    let json = Json::parse(&input).unwrap();
    assert_eq!(json.get_str("x").unwrap().len(), 1_000_000);
    assert!(
        started.elapsed() < Duration::from_secs(2),
        "1 MB 字符串不应逐字符重扫，耗时 {:?}",
        started.elapsed()
    );
}

#[test]
fn multibyte_string_still_parses() {
    let text = "中文🙂".repeat(10_000);
    let input = format!("{{\"x\":\"{text}\"}}");
    assert_eq!(
        Json::parse(&input).unwrap().get_str("x"),
        Some(text.as_str())
    );
}
