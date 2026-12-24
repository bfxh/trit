//! 台账读取：扁平 `{ "<相对路径>::type|impl::<名字>": 计数 }`，值必须是数字。
//!
//! 这条约束不是洁癖：`caps` 里曾被嵌进一个 `"caps": {…}`，2893 条登记整块被 serde 当成
//! 一个键，`as_u64()` 失败后被静默取 0 —— 门禁照绿，台账其实已经烂了。

use std::collections::BTreeMap;
use std::path::Path;

use serde_json::Value;

use super::SURFACE_MANIFEST;

pub(super) fn read_manifest(root: &Path) -> (usize, BTreeMap<String, usize>) {
    let path = root.join(SURFACE_MANIFEST);
    let text = std::fs::read_to_string(&path)
        .unwrap_or_else(|error| panic!("读不到 {}: {error}", path.display()));
    parse(&text, SURFACE_MANIFEST)
}

fn parse(text: &str, label: &str) -> (usize, BTreeMap<String, usize>) {
    let value: Value =
        serde_json::from_str(text).unwrap_or_else(|error| panic!("{label} 不是合法 JSON: {error}"));
    let object = value["caps"].as_object().expect("caps 对象");
    let mut caps = BTreeMap::new();
    for (key, count) in object {
        let Some(count) = count.as_u64() else {
            panic!("{label}：{key} 的值不是数字，台账只许扁平的计数");
        };
        caps.insert(key.clone(), count as usize);
    }
    (value["limit"].as_u64().unwrap_or(16) as usize, caps)
}

#[test]
fn nested_object_is_rejected() {
    // 反证：嵌套块必须在读台账那一步就判红，不能被当成 0 悄悄占掉一个键。
    let bad = r#"{"limit": 8, "caps": {"a.rs::type::A": 0, "caps": {"b.rs::type::B": 3}}}"#;
    let caught = std::panic::catch_unwind(|| parse(bad, "假台账"));
    assert!(caught.is_err(), "嵌套块必须判红，不能被当成 0");
}
