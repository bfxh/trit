//! 第五十轮红队 R201–R202：缩放映射选择器键数上限、权重程序步骤与累计工作量护栏。
//! R200 的 HTTP 头级预检在 `cli/cli_mcp/http_round50_tests.rs` 内测。

use serde_json::{Map, Value, json};
use trit_wspace::gauge::GaugeRule;
use trit_wspace::mcp::Mcp;
use trit_wspace::{
    AcceptancePolicy, Error, Layer, LowRankGate, Net, ProgramStep, ReadoutEdit, Trit, WeightProgram,
    apply_program, to_wsp,
};

fn call(server: &Mcp, name: &str, args: Value) -> Value {
    let request = json!({
        "jsonrpc": "2.0", "id": 50, "method": "tools/call",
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

fn row_map(count: usize) -> Map<String, Value> {
    (0..count)
        .map(|row| (format!("0:{row}"), json!(1.0)))
        .collect()
}

fn block_map(count: usize) -> Map<String, Value> {
    (0..count)
        .map(|unit| (format!("0:0:{unit}"), json!(1.0)))
        .collect()
}

#[test]
fn r201_scale_map_selectors_cap_entry_count() {
    let artifact = to_wsp(&Net::zeros(&[1, 2]).expect("base net"));
    let server = Mcp::new();
    let at_cap = call(
        &server,
        "wsp_task_scale",
        json!({
            "base": artifact.clone(),
            "tuned": artifact.clone(),
            "row_lambdas_map": row_map(4096),
        }),
    );
    assert_eq!(at_cap["isError"], json!(false), "{}", text(&at_cap));

    let row_over = call(
        &server,
        "wsp_task_scale",
        json!({
            "base": artifact.clone(),
            "tuned": artifact.clone(),
            "row_lambdas_map": row_map(4097),
        }),
    );
    assert_eq!(row_over["isError"], json!(true), "{row_over}");
    let message = text(&row_over);
    assert!(
        message.contains("映射键数 4097 超过上限 4096"),
        "{message}"
    );

    let block_over = call(
        &server,
        "wsp_task_scale",
        json!({
            "base": artifact.clone(),
            "tuned": artifact,
            "block_lambdas_map": block_map(4097),
            "block_size": 2,
        }),
    );
    assert_eq!(block_over["isError"], json!(true), "{block_over}");
    let message = text(&block_over);
    assert!(
        message.contains("映射键数 4097 超过上限 4096"),
        "{message}"
    );
}

#[test]
fn r202_weight_program_caps_steps_and_cumulative_work() {
    let before = Net::zeros(&[1, 1]).expect("tiny net");
    let edit = ReadoutEdit {
        class: 0,
        feature: 0,
        to: Trit::Pos,
    };
    let mut net = before.clone();
    let too_many = WeightProgram::new(
        "too-many",
        vec![ProgramStep::ReadoutEdit(edit.clone()); 4097],
    );
    let error = apply_program(&mut net, &too_many, &AcceptancePolicy::exact())
        .expect_err("超步骤上限必须拒绝");
    assert!(matches!(error, Error::Wire(_)), "{error}");
    let message = error.to_string();
    assert!(message.contains("步骤数 4097"), "{message}");
    assert!(message.contains("超过上限 4096"), "{message}");
    assert_eq!(net, before, "拒绝后网络必须保持原样");

    let at_cap = WeightProgram::new(
        "at-cap",
        vec![ProgramStep::ReadoutEdit(edit); 4096],
    );
    let report = apply_program(&mut net, &at_cap, &AcceptancePolicy::exact())
        .expect("上限内步骤数应进入验收评估");
    assert!(!report.accepted && report.rolled_back);
    assert_eq!(net, before);

    let large = Net::new(vec![
        Layer::zeros(1000, 1000).expect("hidden"),
        Layer::zeros(1, 1000).expect("readout"),
    ])
    .expect("large net");
    let mut large_net = large.clone();
    let seq = ProgramStep::Gauge(GaugeRule::Seq {
        first: Box::new(GaugeRule::Nop),
        second: Box::new(GaugeRule::Nop),
    });
    let many_clones = WeightProgram::new("many-clones", vec![seq; 101]);
    let error = apply_program(&mut large_net, &many_clones, &AcceptancePolicy::exact())
        .expect_err("累计序列克隆工作量超限必须拒绝");
    assert!(matches!(error, Error::Wire(_)), "{error}");
    let message = error.to_string();
    assert!(message.contains("权重程序累计估算工作量"), "{message}");
    assert!(message.contains("超过上限 100000000"), "{message}");
    assert_eq!(large_net, large, "拒绝后网络必须保持原样");

    let small = Net::new(vec![
        Layer::zeros(100, 100).expect("hidden"),
        Layer::zeros(1, 100).expect("readout"),
    ])
    .expect("small net");
    let mut small_net = small.clone();
    let gate = LowRankGate {
        layer: 0,
        rows: (0..100).collect(),
        cols: (0..100).collect(),
        to: Trit::Pos,
    };
    let within = WeightProgram::new("within", vec![ProgramStep::LowRankGate(gate); 2]);
    let report = apply_program(&mut small_net, &within, &AcceptancePolicy::local())
        .expect("上限内累计工作量应进入验收评估");
    assert!(!report.accepted && report.rolled_back && report.certificate.is_none());
    assert_eq!(small_net, small);
}
