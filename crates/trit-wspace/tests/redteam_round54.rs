//! 第五十四轮红队 R217–R221：任务参数校验前置、缩放 λ 数组早拒、MCP 参数零拷贝与 CLI 选项前置。
use std::process::Command;
use serde_json::{Value, json};
use trit_wspace::mcp::Mcp;
use trit_wspace::{Layer, Net, TaskVector, combine_tasks, to_wsp};
use super::redteam_round53::measure;
fn call(server: &Mcp, name: &str, args: Value) -> Value {
    let request = json!({
        "jsonrpc": "2.0", "id": 54, "method": "tools/call",
        "params": {"name": name, "arguments": args},
    });
    server.dispatch(&request).expect("response")["result"].clone()
}
fn text(result: &Value) -> String {
    result["content"][0]["text"]
        .as_str()
        .expect("text content")
        .to_string()
}
fn run_cli(args: &[&str]) -> std::process::Output {
    Command::new(env!("CARGO_BIN_EXE_trit-wspace"))
        .args(args)
        .output()
        .expect("run cli")
}
#[test]
fn r217_combine_validates_lambdas_before_loading_or_scaling() {
    let server = Mcp::new();
    let nonfinite = call(
        &server,
        "wsp_task_combine",
        json!({"base": "w:missing", "tasks": ["w:missing"], "lambdas": [1e39_f64]}),
    );
    assert_eq!(nonfinite["isError"], json!(true));
    let message = text(&nonfinite);
    assert!(
        message.contains("任务向量缩放系数 inf 必须是有限数"),
        "{message}"
    );
    let mismatch = call(
        &server,
        "wsp_task_combine",
        json!({
            "base": "w:missing",
            "tasks": ["w:missing", "w:missing"],
            "lambdas": [1.0],
        }),
    );
    assert_eq!(mismatch["isError"], json!(true));
    let message = text(&mismatch);
    assert!(
        message.contains("lambdas 数量 1 与 tasks 数量 2 不一致"),
        "{message}"
    );
    let base = Net::new(vec![Layer::zeros(64, 64).expect("base layer")]).expect("base net");
    let tuned =
        Net::new(vec![Layer::new(64, 64, &[1; 64 * 64], &[0; 64]).expect("tuned layer")])
            .expect("tuned net");
    let tasks = [
        TaskVector::between(&base, &tuned).expect("task"),
        TaskVector::between(&base, &base).expect("empty task"),
    ];
    let (result, bytes) = measure(|| combine_tasks(&base, &tasks, &[1.0, f32::INFINITY]));
    assert!(result.is_err(), "inf λ 应拒绝");
    assert!(
        bytes < 64 * 1024,
        "非有限 λ 校验前不应克隆任何任务向量，实际分配 {bytes} 字节"
    );
    let output = run_cli(&[
        "task-combine",
        "/nonexistent-base.wsp",
        "--tasks",
        "/nonexistent-a.wsp,/nonexistent-b.wsp",
        "--lambdas",
        "1",
    ]);
    assert!(!output.status.success());
    let stderr = String::from_utf8_lossy(&output.stderr);
    assert!(stderr.contains("lambdas 数量 1 与 tasks 数量 2 不一致"), "{stderr}");
    let output = run_cli(&[
        "task-combine",
        "/nonexistent-base.wsp",
        "--tasks",
        "/nonexistent-a.wsp",
        "--lambdas",
        "NaN",
    ]);
    assert!(!output.status.success());
    let stderr = String::from_utf8_lossy(&output.stderr);
    assert!(stderr.contains("任务向量缩放系数 NaN 必须是有限数"), "{stderr}");
}
#[test]
fn r218_scale_rejects_large_or_wrong_length_lambda_arrays_early() {
    let server = Mcp::new();
    let count = call(
        &server,
        "wsp_task_scale",
        json!({"base": "w:missing", "tuned": "w:missing", "lambdas": vec![1.0; 257]}),
    );
    assert_eq!(count["isError"], json!(true));
    let message = text(&count);
    assert!(
        message.contains("任务缩放 λ 扫描数量 257 超过上限 256"),
        "{message}"
    );
    let scalar = call(
        &server,
        "wsp_task_scale",
        json!({"base": "w:missing", "tuned": "w:missing", "lambda": 1e39_f64}),
    );
    assert_eq!(scalar["isError"], json!(true));
    let message = text(&scalar);
    assert!(message.contains("必须是有限数"), "{message}");
    let small = to_wsp(&Net::zeros(&[2, 2]).expect("small"));
    let large_lambdas = json!({
        "base": small,
        "tuned": small,
        "lambdas": vec![1.0; 100_000],
    });
    let request = json!({
        "jsonrpc": "2.0", "id": 218, "method": "tools/call",
        "params": {"name": "wsp_task_scale", "arguments": large_lambdas},
    });
    let (response, bytes) = measure(|| server.dispatch(&request).expect("response"));
    let result = response["result"].clone();
    assert_eq!(result["isError"], json!(true));
    let message = text(&result);
    assert!(message.contains("λ 扫描数量 100000 超过上限 256"), "{message}");
    assert!(
        bytes < 64 * 1024,
        "超限 lambdas 不应物化 Vec<f32>，实际分配 {bytes} 字节"
    );
    let large_row = json!({
        "base": small,
        "tuned": small,
        "row_lambdas": vec![1.0; 200_000],
    });
    let request = json!({
        "jsonrpc": "2.0", "id": 218, "method": "tools/call",
        "params": {"name": "wsp_task_scale", "arguments": large_row},
    });
    let (response, bytes) = measure(|| server.dispatch(&request).expect("response"));
    let result = response["result"].clone();
    assert_eq!(result["isError"], json!(true));
    let message = text(&result);
    assert!(
        message.contains("row_lambdas 需要 2 个（每行一个），得到 200000"),
        "{message}"
    );
    assert!(
        bytes < 64 * 1024,
        "长度不符的 row_lambdas 不应物化 Vec<f32>，实际分配 {bytes} 字节"
    );
}
#[test]
fn r219_dispatch_does_not_deep_clone_huge_params_before_validation() {
    let server = Mcp::new();
    let _warm = server.dispatch(&json!({
        "jsonrpc": "2.0", "id": 0, "method": "tools/call",
        "params": {"name": "warmup", "arguments": {}},
    }));
    let request = json!({
        "jsonrpc": "2.0", "id": 219, "method": "tools/call",
        "params": {
            "name": "no_such_tool",
            "arguments": {"blob": "x".repeat(1024 * 1024)},
        },
    });
    let (response, bytes) = measure(|| server.dispatch(&request).expect("response"));
    assert_eq!(response["result"]["isError"], json!(true));
    assert!(
        bytes < 64 * 1024,
        "未知工具不应在拒绝前深拷贝整份 arguments，实际分配 {bytes} 字节"
    );
    let request = json!({
        "jsonrpc": "2.0", "id": 220, "method": "no_such_method",
        "params": {"blob": "y".repeat(1024 * 1024)},
    });
    let (_, bytes) = measure(|| server.dispatch(&request).expect("response"));
    assert!(bytes < 64 * 1024, "未知方法不应深拷贝 params：{bytes}");
    let request = json!({
        "jsonrpc": "2.0", "id": 221, "method": "tools/call",
        "params": {
            "name": "wsp_task_scale",
            "arguments": {
                "base": "w:missing", "tuned": "x",
                "row_lambdas_map": {"k": "z".repeat(1024 * 1024)},
            },
        },
    });
    let (response, bytes) = measure(|| server.dispatch(&request).expect("response"));
    assert_eq!(response["result"]["isError"], json!(true));
    assert!(
        bytes < 64 * 1024,
        "合法工具在参数校验拒绝前不应深拷贝 arguments，实际分配 {bytes} 字节"
    );
}
#[test]
fn r220_validator_keeps_exact_paths_without_per_item_path_formats() {
    let server = Mcp::new();
    let invalid = call(
        &server,
        "wsp_task_combine",
        json!({"base": "w:missing", "tasks": ["x"], "lambdas": [1.0, "bad"]}),
    );
    assert_eq!(invalid["isError"], json!(true));
    let message = text(&invalid);
    assert!(message.contains("lambdas[1]"), "{message}");
    let large = json!({
        "base": "w:missing",
        "tuned": "w:missing",
        "row_lambdas": vec![1.0; 200_000],
    });
    let request = json!({
        "jsonrpc": "2.0", "id": 220, "method": "tools/call",
        "params": {"name": "wsp_task_scale", "arguments": large},
    });
    let (response, bytes) = measure(|| server.dispatch(&request).expect("response"));
    assert_eq!(response["result"]["isError"], json!(true));
    assert!(
        bytes < 64 * 1024,
        "合法大数组校验不应逐项格式化路径，实际分配 {bytes} 字节"
    );
}
#[test]
fn r221_cli_task_scale_validates_options_before_loading_files() {
    let output = run_cli(&[
        "task-scale",
        "/nonexistent-base.wsp",
        "/nonexistent-tuned.wsp",
        "--lambda",
        "1",
        "--row-lambdas",
        "1",
    ]);
    assert!(!output.status.success());
    let stderr = String::from_utf8_lossy(&output.stderr);
    assert!(stderr.contains("只能给一个"), "{stderr}");
    assert!(stderr.contains("--lambda/--lambdas"), "{stderr}");
    let output = run_cli(&[
        "task-scale",
        "/nonexistent-base.wsp",
        "/nonexistent-tuned.wsp",
        "--block-lambdas",
        "1",
        "--block-size",
        "0",
    ]);
    assert!(!output.status.success());
    let stderr = String::from_utf8_lossy(&output.stderr);
    assert!(stderr.contains("--block-size 需要正整数"), "{stderr}");
    assert!(!stderr.contains("panicked"), "{stderr}");
    let output = run_cli(&[
        "task-scale",
        "/nonexistent-base.wsp",
        "/nonexistent-tuned.wsp",
        "--lambda",
        "not-a-number",
    ]);
    assert!(!output.status.success());
    let stderr = String::from_utf8_lossy(&output.stderr);
    assert!(stderr.contains("--lambda 需要数字"), "{stderr}");
}
