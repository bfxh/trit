//! 第五十六轮红队 R227–R231：补丁先校验后克隆、MCP 补丁去克隆、移植行数前置上限、分类上限前移与只读 MCP oracle 前置。
use super::redteam_round53::measure;
use serde_json::{Value, json};
use trit_wspace::mcp::Mcp;
use trit_wspace::{Edit, Layer, Net, Oracle, Patch, Trit, to_wsp, wire};

fn dispatch(name: &str, arguments: Value) -> Value {
    json!({
        "jsonrpc": "2.0", "id": 56, "method": "tools/call",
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

fn big_artifact() -> String {
    let net = Net::zeros(&[512, 512]).expect("large net");
    let text = to_wsp(&net);
    assert!(text.len() > 128 * 1024, "验证工件应足够大");
    text
}

#[test]
fn r227_apply_patch_validates_before_cloning_net() {
    let net = Net::new(vec![Layer::zeros(2000, 2000).expect("large layer")]).expect("net");
    let patch = Patch::new(vec![Edit::SetTrit {
        layer: 99,
        row: 0,
        col: 0,
        to: Trit::Pos,
    }]);
    let (result, bytes) = measure(|| trit_wspace::ops::apply_patch(&net, patch, None, false, false));
    let error = result.expect_err("越界补丁应在克隆网络前拒绝");
    assert!(error.to_string().contains("编辑目标越界"), "{error}");
    assert!(
        bytes < 64 * 1024,
        "补丁校验失败前不应克隆整网，实际分配 {bytes} 字节"
    );
}

#[test]
fn r228_mcp_apply_candidate_does_not_clone_patch_before_validation() {
    let server = Mcp::new();
    let _warm = call(&server, "wsp_stats", json!({}));
    let edit = json!({"op": "set_trit", "layer": 0, "row": 0, "col": 0, "to": "0"});
    let edits_count = 100_000;
    let candidate = json!({"edits": vec![edit; edits_count]});
    let request = dispatch(
        "wsp_apply_candidate",
        json!({"candidate": candidate, "require_after": true}),
    );
    let (result, bytes) = measure(|| server.dispatch(&request));
    let response = result.expect("response");
    let payload = text(&response["result"]);
    assert!(payload.contains("require_after 需要 oracle"), "{payload}");
    let parsed_bytes = edits_count * std::mem::size_of::<Edit>();
    assert!(
        bytes < parsed_bytes + parsed_bytes / 2,
        "候选补丁在 require_after 检查失败前不应再克隆一份，实际分配 {bytes} 字节（解析约 {parsed_bytes} 字节）"
    );
}

#[test]
fn r229_mcp_transplant_caps_rows_before_materializing() {
    let server = Mcp::new();
    let _warm = call(&server, "wsp_stats", json!({}));
    let rows = Value::Array(vec![json!(0); 1_700_000]);
    let request = dispatch(
        "wsp_transplant",
        json!({"source": "w:missing", "layer": 0, "rows": rows}),
    );
    let (result, bytes) = measure(|| server.dispatch(&request));
    let response = result.expect("response");
    let payload = text(&response["result"]);
    assert!(payload.contains("rows 数量 1700000 超过上限"), "{payload}");
    assert!(
        bytes < 64 * 1024,
        "超限 rows 不应先物化 usize 数组，实际分配 {bytes} 字节"
    );
}

#[test]
fn r230_classification_cap_precedes_full_evaluation() {
    let net = Net::new(vec![Layer::zeros(1025, 1).expect("readout")]).expect("net");
    let oracle = Oracle::new(
        vec![vec![Trit::Zero]; 1000],
        vec![vec![Trit::Zero; 1025]; 1000],
    )
    .expect("oracle");
    let (result, bytes) = measure(|| trit_wspace::eval::evaluate(&net, &oracle));
    let error = result.expect_err("类别数超限应拒绝");
    assert!(error.to_string().contains("分类类别数 1025 超过上限 1024"), "{error}");
    assert!(bytes < 64 * 1024, "类别数超限不应先跑完整评估，实际分配 {bytes} 字节");

    let (result, bytes) = measure(|| wire::classification_value(&net, &oracle));
    let error = result.expect_err("类别数超限应拒绝");
    assert!(error.to_string().contains("分类类别数 1025 超过上限 1024"), "{error}");
    assert!(bytes < 64 * 1024, "分类值入口不应先跑完整评估，实际分配 {bytes} 字节");
}

#[test]
fn r231_read_tools_parse_oracle_before_loading_artifact() {
    let server = Mcp::new();
    let _warm = call(&server, "wsp_stats", json!({}));
    let artifact = big_artifact();
    let bad_oracle = json!({"inputs": ["x"], "outputs": ["+"]});
    for (name, args) in [
        (
            "wsp_verify",
            json!({"artifact": artifact.clone(), "oracle": bad_oracle.clone()}),
        ),
        (
            "wsp_propose",
            json!({"artifact": artifact.clone(), "oracle": bad_oracle.clone()}),
        ),
    ] {
        let request = dispatch(name, args);
        let (result, bytes) = measure(|| server.dispatch(&request));
        let response = result.expect("response");
        let payload = text(&response["result"]);
        assert!(
            payload.contains("验证集") || payload.contains("三值"),
            "{name}: {payload}"
        );
        assert!(
            bytes < 64 * 1024,
            "{name} 在解析 oracle 失败前不应装载大工件，实际分配 {bytes} 字节"
        );
    }
}