//! 第五十二轮红队 R208–R211：DARE 差分候选护栏、MCP 任务批处理护栏与参数顺序、移植护栏前置。

use serde_json::{Value, json};
use trit_wspace::mcp::Mcp;
use trit_wspace::{
    Error, Layer, Net, dare_drop, dare_drop_layers, dare_drop_rows, to_wsp, transplant_units,
};

fn call(server: &Mcp, name: &str, args: Value) -> Value {
    let request = json!({
        "jsonrpc": "2.0", "id": 52, "method": "tools/call",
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
fn r208_dare_drop_rejects_large_diff_candidates_before_scan() {
    let base = Net::zeros(&[1000, 1001]).expect("large base");
    let tuned = Net::zeros(&[1000, 1001]).expect("large tuned");
    for error in [
        dare_drop(&base, &tuned, 0.5, 1).expect_err("large coord DARE"),
        dare_drop_rows(&base, &tuned, 0.5, 1).expect_err("large row DARE"),
        dare_drop_layers(&base, &tuned, 0.5, 1).expect_err("large layer DARE"),
        dare_drop(&base, &tuned, 0.0, 1).expect_err("large rate-zero DARE"),
    ] {
        let message = error.to_string();
        assert!(message.contains("DARE 差分候选编辑估算"), "{message}");
        assert!(message.contains("超过上限"), "{message}");
    }
}

#[test]
fn r209_mcp_task_batches_guard_before_parsing_refs() {
    let server = Mcp::new();
    let small = to_wsp(&Net::zeros(&[2, 2]).expect("small"));
    let tasks = Value::Array(vec![json!("w:missing"); 1025]);
    let result = call(
        &server,
        "wsp_task_merge",
        json!({"base": small, "tasks": tasks}),
    );
    assert_eq!(result["isError"], json!(true));
    let message = text(&result);
    assert!(message.contains("tasks 数量 1025 超过上限 1024"), "{message}");

    let wide = to_wsp(&Net::zeros(&[1000, 500]).expect("wide"));
    let tasks = Value::Array(vec![json!("w:missing"); 200]);
    let result = call(
        &server,
        "wsp_task_merge",
        json!({"base": wide, "tasks": tasks}),
    );
    assert_eq!(result["isError"], json!(true));
    let message = text(&result);
    assert!(message.contains("任务批量估计工作量"), "{message}");
    assert!(message.contains("超过上限"), "{message}");

    let aligned = to_wsp(&Net::zeros(&[64, 500, 64]).expect("aligned"));
    let tasks = Value::Array(vec![json!("w:missing"); 7]);
    let result = call(
        &server,
        "wsp_task_merge",
        json!({"base": aligned, "tasks": tasks, "aligned": true}),
    );
    assert_eq!(result["isError"], json!(true));
    let message = text(&result);
    assert!(message.contains("任务批量估计工作量"), "{message}");
    assert!(message.contains("超过上限"), "{message}");

    let tasks = Value::Array(vec![json!("w:missing"); 200]);
    let result = call(
        &server,
        "wsp_task_combine",
        json!({"base": wide, "tasks": tasks, "lambdas": vec![0.0; 200]}),
    );
    assert_eq!(result["isError"], json!(true));
    let message = text(&result);
    assert!(message.contains("任务批量估计工作量"), "{message}");

    let result = call(
        &server,
        "wsp_task_combine",
        json!({
            "base": to_wsp(&Net::zeros(&[2, 2]).expect("small base")),
            "tasks": ["w:missing"],
            "lambdas": [1.0, 2.0],
        }),
    );
    assert_eq!(result["isError"], json!(true));
    let message = text(&result);
    assert!(message.contains("lambdas 数量 2 与 tasks 数量 1 不一致"), "{message}");
}

#[test]
fn r210_mcp_task_merge_validates_options_before_tasks() {
    let server = Mcp::new();
    let base = to_wsp(&Net::zeros(&[2, 2]).expect("base"));

    let result = call(
        &server,
        "wsp_task_merge",
        json!({
            "base": base,
            "tasks": ["w:missing"],
            "dare_rate": 0.5,
            "dare_per_task": 0.5,
        }),
    );
    assert_eq!(result["isError"], json!(true));
    let message = text(&result);
    assert!(message.contains("dare_rate 与 dare_per_task 只能给一个"), "{message}");

    let result = call(
        &server,
        "wsp_task_merge",
        json!({"base": base, "tasks": ["w:missing"], "tune_weights": true}),
    );
    assert_eq!(result["isError"], json!(true));
    let message = text(&result);
    assert!(message.contains("tune_weights 需要 oracle"), "{message}");

    let result = call(
        &server,
        "wsp_task_merge",
        json!({"base": base, "tasks": ["w:missing"], "weights": [1.0, 2.0]}),
    );
    assert_eq!(result["isError"], json!(true));
    let message = text(&result);
    assert!(message.contains("weights 数量 2 与 tasks 数量 1 不一致"), "{message}");
}

#[test]
fn r211_transplant_guard_precedes_row_index_build() {
    let cols = 26_000;
    let source = Net::new(vec![Layer::new(2, cols, &vec![0; 2 * cols], &[0, 0]).expect("src")])
        .expect("src net");
    let dest = Net::new(vec![Layer::new(2, cols, &vec![0; 2 * cols], &[0, 0]).expect("dst")])
        .expect("dst net");
    let error = transplant_units(&source, &dest, 0, &vec![0; 300])
        .expect_err("oversized row list must hit guard before duplicate index build");
    let message = error.to_string();
    assert!(message.contains("单元移植输出估计计算量"), "{message}");
    assert!(message.contains("超过上限"), "{message}");

    let small_src = Net::new(vec![Layer::new(2, 2, &[0; 4], &[0, 0]).expect("small src")])
        .expect("small src net");
    let small_dst = Net::new(vec![Layer::new(2, 2, &[0; 4], &[0, 0]).expect("small dst")])
        .expect("small dst net");
    let error = transplant_units(&small_src, &small_dst, 0, &[0, 0])
        .expect_err("duplicate row must still fail");
    assert!(matches!(error, Error::DuplicateRow { layer: 0, row: 0 }), "{error}");
}