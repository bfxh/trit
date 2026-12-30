//! trit-learn JSON 容器嵌套深度上限（#789）。

use trit_learn::json::Json;

fn nested(depth: usize) -> String {
    format!("{}{}", "[".repeat(depth), "]".repeat(depth))
}

#[test]
fn deep_array_is_rejected_without_abort() {
    let err = Json::parse(&nested(100_000)).unwrap_err();
    assert!(err.contains("嵌套"), "{err}");
}

#[test]
fn limit_is_inclusive() {
    assert!(Json::parse(&nested(256)).is_ok());
    assert!(Json::parse(&nested(257)).is_err());
}

#[test]
fn strings_escape_and_unescape() {
    let s = "a\"b\\c\nd\t\u{1}中文";
    let encoded = Json::Str(s.to_string()).dump();
    let back = Json::parse(&encoded).unwrap();
    assert_eq!(back.as_str(), Some(s));
}

#[test]
fn bad_json_is_rejected() {
    assert!(Json::parse("{\"a\": }").is_err());
    assert!(Json::parse("{\"a\": 1} trailing").is_err());
    assert!(Json::parse("[1, 2").is_err());
    assert!(Json::parse("{\"a\": 1, \"a\": 2}").is_ok());
}

#[test]
fn numbers_keep_their_literal() {
    let json = Json::parse("{\"big\": 18446744073709551615, \"exp\": 1e-5}").unwrap();
    assert_eq!(
        json.dump(),
        "{\"big\": 18446744073709551615, \"exp\": 1e-5}"
    );
}
