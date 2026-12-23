//! 第六十轮红队 R253–R255：选择器键解析/回显、wire edits 预分配上限、align 克隆计数。

use serde_json::{Map, Value, json};
use trit_wspace::mcp::Mcp;
use trit_wspace::{Layer, Net, align, to_wsp, wire};

fn dispatch(name: &str, arguments: Value) -> Value {
    json!({
        "jsonrpc": "2.0", "id": 60, "method": "tools/call",
        "params": {"name": name, "arguments": arguments},
    })
}

fn call(server: &Mcp, name: &str, args: Value) -> Value {
    server.dispatch(&dispatch(name, args)).expect("response")["result"].clone()
}

fn text(result: &Value) -> String {
    result["content"][0]["text"]
        .as_str()
        .expect("text content")
        .to_string()
}

#[test]
fn r253_scale_selectors_reject_huge_keys_without_full_echo_or_segment_collect() {
    let server = Mcp::new();
    let artifact = to_wsp(&Net::zeros(&[2, 2]).expect("net"));
    let huge_row = format!("0:{}", "x".repeat(120_000));
    let cases = [
        (
            json!({"base": artifact, "tuned": artifact, "row_lambdas_map": {huge_row.clone(): 1.0}}),
            "row 非法",
        ),
        (
            json!({"base": artifact, "tuned": artifact, "row_lambdas_map": {":".repeat(100_000): 1.0}}),
            "需要 layer:row",
        ),
        (
            json!({"base": artifact, "tuned": artifact, "block_lambdas_map": {":".repeat(100_000): 1.0}, "block_size": 1}),
            "需要 layer:row:block",
        ),
        (
            json!({"base": artifact, "tuned": artifact, "row_lambdas_patterns": {format!("{}:0", "x".repeat(120_000)): 1.0}}),
            "非法",
        ),
        (
            json!({"base": artifact, "tuned": artifact, "row_lambdas_patterns": {"0:".repeat(50_000): 1.0}}),
            "需要 2 段",
        ),
    ];
    for (args, needle) in cases {
        let payload = text(&call(&server, "wsp_task_scale", args));
        assert!(payload.contains(needle), "{needle}: {payload}");
        assert!(payload.len() < 1024, "{needle}: 错误回显过长 {}", payload.len());
    }
}

#[test]
fn r254_wire_patch_edit_cap_precedes_preallocation() {
    let mut object = Map::new();
    object.insert("edits".to_string(), Value::Array(vec![Value::Null; 1_000_001]));
    let value = Value::Object(object);
    let error = wire::patch_from_value(&value).expect_err("补丁 edits 超上限应拒绝");
    assert!(error.to_string().contains("补丁 edits 数量 1000001 超过上限 1000000"), "{error}");
    let error = wire::patch_from_candidate(&value).expect_err("候选 edits 超上限应拒绝");
    assert!(error.to_string().contains("补丁 edits 数量 1000001 超过上限 1000000"), "{error}");
}

#[test]
fn r255_align_cumulative_work_counts_initial_clone() {
    let layers: Vec<Layer> = (0..90)
        .map(|index| {
            let (rows, cols) = if index % 2 == 0 { (1010, 1) } else { (1, 1010) };
            Layer::zeros(rows, cols).expect("layer")
        })
        .collect();
    let net = Net::new(layers).expect("net");
    let error = align(&net, &net).expect_err("含初始克隆的累计工作量应超过上限");
    assert!(error.to_string().contains("累计工作量"), "{error}");
    assert!(error.to_string().contains("超过上限"), "{error}");
}