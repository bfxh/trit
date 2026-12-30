//! 清单校验器的反证用例。

use super::validate_manifest;

#[test]
fn validator_rejects_incomplete_manifest() {
    // 反证：门禁必须真的会红，否则它只是文档。
    let bad = serde_json::json!({
        "schema": 1,
        "tools": [{"name": "only-name"}]
    });
    let problems = validate_manifest(&bad);
    assert!(!problems.is_empty(), "缺字段的清单必须被拒");
    assert!(
        problems.iter().any(|problem| problem.contains("replaces")),
        "应点名缺失字段：{problems:?}"
    );

    let wrong_schema = serde_json::json!({"schema": 2, "tools": []});
    let problems = validate_manifest(&wrong_schema);
    assert!(
        problems.iter().any(|problem| problem.contains("schema")),
        "{problems:?}"
    );
}
