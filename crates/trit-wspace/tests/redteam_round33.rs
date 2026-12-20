//! 第三十三轮红队回归 R139–R142：失配限流语义、保留张量名、delta trim 校验与任务缩放选择器互斥。

use std::fs;

use serde_json::{Value, json};
use trit_wspace::mcp::Mcp;
use trit_wspace::safetensors::{TensorOut, Weights, list, read_tensor, write_tensors};
use trit_wspace::{Error, Net, Oracle, delta, eval, to_wsp, wire};

fn call(server: &Mcp, name: &str, args: Value) -> Value {
    let request = json!({
        "jsonrpc": "2.0", "id": 11, "method": "tools/call",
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
fn r139_mismatches_limit_zero_returns_all_items() {
    let net = Net::zeros(&[2, 1]).expect("zero net");
    let oracle = Oracle::boolean(2, |_| false).expect("oracle");
    assert_eq!(oracle.len(), 4);

    let evaluation = eval::evaluate(&net, &oracle).expect("evaluate");
    assert_eq!(evaluation.loss, 4);
    let all = evaluation.mismatches_value(&oracle, 0);
    assert_eq!(all["count"], json!(4));
    assert_eq!(all["items"].as_array().expect("items").len(), 4);
    assert_eq!(all["truncated"], json!(false));

    let capped = wire::mismatches_value(&net, &oracle, 0).expect("wire mismatches");
    assert_eq!(capped["count"], json!(4));
    assert_eq!(capped["items"].as_array().expect("items").len(), 4);
    assert_eq!(capped["truncated"], json!(false));

    let server = Mcp::new();
    let result = call(
        &server,
        "wsp_verify",
        json!({
            "artifact": to_wsp(&net),
            "oracle": {"domain": "boolean", "vars": 2, "table": "0000"},
            "limit": 0,
        }),
    );
    assert_eq!(result["isError"], json!(false), "{result}");
    let payload: Value = serde_json::from_str(&text(&result)).expect("payload");
    assert_eq!(payload["mismatches"]["count"], json!(4));
    assert_eq!(payload["mismatches"]["items"].as_array().expect("items").len(), 4);
    assert_eq!(payload["mismatches"]["truncated"], json!(false));
}

#[test]
fn r140_safetensors_write_rejects_reserved_metadata_name() {
    let dir = std::env::temp_dir().join(format!("trit-r140-{}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).expect("temp dir");
    let reserved = dir.join("reserved.safetensors");
    let values = [1.0f32];
    let tensors = [TensorOut {
        name: "__metadata__",
        rows: 1,
        cols: 1,
        vector: false,
        values: &values,
    }];
    let error = write_tensors(reserved.to_str().expect("path"), &tensors)
        .expect_err("保留张量名必须被拒绝");
    assert!(
        matches!(error, Error::External(ref message) if message.contains("__metadata__")),
        "{error}"
    );
    assert!(!reserved.exists(), "拒绝时不应写出文件");

    let good = dir.join("good.safetensors");
    let tensors = [TensorOut {
        name: "w",
        rows: 1,
        cols: 1,
        vector: false,
        values: &values,
    }];
    write_tensors(good.to_str().expect("path"), &tensors).expect("normal write");
    let read = read_tensor(good.to_str().expect("path"), "w").expect("read");
    assert_eq!(read.values, values);
    assert_eq!(list(good.to_str().expect("path")).expect("list").len(), 1);
    let _ = fs::remove_dir_all(&dir);
}

#[test]
fn r141_delta_diff_weights_rejects_invalid_trim() {
    let base = Weights {
        rows: 1,
        cols: 2,
        values: vec![1.0, 1.0],
    };
    let tuned = Weights {
        rows: 1,
        cols: 2,
        values: vec![-1.0, 1.0],
    };
    for bad in [f32::NAN, f32::INFINITY, f32::NEG_INFINITY, -0.1, 1.1] {
        let error = delta::diff_weights(&base, &tuned, None, None, bad)
            .expect_err("非法 trim 必须报错");
        assert!(
            matches!(error, Error::Wire(ref message) if message.contains("trim")),
            "{bad}: {error}"
        );
    }
    for good in [0.0f32, 0.5, 1.0] {
        let (_, _, stats) =
            delta::diff_weights(&base, &tuned, None, None, good).expect("合法 trim");
        assert_eq!(stats.trim, good);
    }
}

#[test]
fn r142_mcp_task_scale_rejects_conflicting_map_or_pattern_selectors() {
    let base = Net::zeros(&[1, 2]).expect("base");
    let tuned = Net::zeros(&[1, 2]).expect("tuned");
    let server = Mcp::new();
    let artifact = to_wsp(&base);
    let cases = [
        json!({"base": artifact.clone(), "tuned": to_wsp(&tuned), "lambda": 1.0, "row_lambdas_map": {"0:0": 0.0}}),
        json!({"base": artifact.clone(), "tuned": to_wsp(&tuned), "row_lambdas_map": {"0:0": 0.0}, "block_lambdas_map": {"0:0:0": 0.0}, "block_size": 1}),
        json!({"base": artifact.clone(), "tuned": to_wsp(&tuned), "lambdas": [1.0], "row_lambdas_patterns": {"0:*": 0.0}}),
        json!({"base": artifact.clone(), "tuned": to_wsp(&tuned), "row_lambdas_patterns": {"0:*": 0.0}, "block_lambdas_patterns": {"0:*:*": 0.0}, "block_size": 1}),
    ];
    for args in cases {
        let result = call(&server, "wsp_task_scale", args.clone());
        assert_eq!(result["isError"], json!(true), "{args} -> {result}");
        assert!(text(&result).contains("只能给一个"), "{result}");
    }

    let ok = call(
        &server,
        "wsp_task_scale",
        json!({
            "base": artifact,
            "tuned": to_wsp(&tuned),
            "row_lambdas_map": {"0:0": 0.0},
        }),
    );
    assert_eq!(ok["isError"], json!(false), "{ok}");
}