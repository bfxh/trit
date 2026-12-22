//! 第五十一轮红队 R203–R205：模式范围段排序护栏与解析总数上限、align 预检次序。

use serde_json::{Map, Value, json};
use trit_wspace::mcp::Mcp;
use trit_wspace::{
    Net, TaskVector, UnitPart, UnitPattern, scale_task_rows_patterns, to_wsp,
};

fn call(server: &Mcp, name: &str, args: Value) -> Value {
    let request = json!({
        "jsonrpc": "2.0", "id": 51, "method": "tools/call",
        "params": {"name": name, "arguments": args},
    });
    let response = server.dispatch(&request).expect("response");
    response["result"].clone()
}

fn text(result: &Value) -> String {
    result["content"][0]["text"]
        .as_str()
        .expect("text content")
        .to_string()
}

#[test]
fn r203_pattern_setup_guard_counts_ranges() {
    let base = Net::zeros(&[1, 1]).expect("base");
    let vector = TaskVector::between(&base, &base).expect("empty vector");
    let ranges = (0..100_000).map(|value| value..=value).collect::<Vec<_>>();
    let patterns = (0..10)
        .map(|_| UnitPattern {
            parts: vec![UnitPart::Any, UnitPart::Ranges(ranges.clone())],
            lambda: 1.0,
        })
        .collect::<Vec<_>>();
    let error = scale_task_rows_patterns(&vector, &patterns)
        .expect_err("空任务向量也不能绕过范围段排序预处理护栏");
    assert!(error.to_string().contains("模式集合排序估计工作量"), "{error}");
    assert!(error.to_string().contains("超过上限"), "{error}");
}

#[test]
fn r204_pattern_parser_caps_total_ranges() {
    let base = Net::zeros(&[1, 2]).expect("base");
    let artifact = to_wsp(&base);
    let server = Mcp::new();
    let mut patterns = Map::new();
    let key = format!("0:{}", vec!["0"; 65_536].join("|"));
    patterns.insert(key, json!(1.0));
    let result = call(
        &server,
        "wsp_task_scale",
        json!({
            "base": artifact.clone(),
            "tuned": artifact,
            "row_lambdas_patterns": patterns,
        }),
    );
    assert_eq!(result["isError"], json!(true), "{}", text(&result));
    let message = text(&result);
    assert!(
        message.contains("模式范围段总数超过上限 65536"),
        "{message}"
    );
}
