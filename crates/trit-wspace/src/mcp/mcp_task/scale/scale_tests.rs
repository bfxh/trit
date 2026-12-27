//! `wsp_task_scale` 映射 / 模式选择器非对象字段的防御性校验。

use serde_json::json;

#[test]
fn maps_reject_non_object_selector_values() {
    for (key, args) in [
        ("row_lambdas_map", json!({"row_lambdas_map": []})),
        ("block_lambdas_map", json!({"block_lambdas_map": "x"})),
        ("row_lambdas_patterns", json!({"row_lambdas_patterns": 1})),
        (
            "block_lambdas_patterns",
            json!({"block_lambdas_patterns": true}),
        ),
    ] {
        let Err(error) = super::parse(&args) else {
            panic!("{key} 应拒绝非对象值");
        };
        assert!(error.contains(key), "{error}");
        assert!(error.contains("JSON 对象"), "{error}");
    }
}
