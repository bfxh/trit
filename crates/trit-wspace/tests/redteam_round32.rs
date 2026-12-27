//! 第三十二轮红队回归 R135–R138：学习提议工作量护栏、MCP 引用校验安全、审计标志矛盾与打分器元数据校验。

use serde_json::{Value, json};
use trit_wspace::learned::{self, FEATURE_NAMES, Scorer};
use trit_wspace::mcp::Mcp;
use trit_wspace::{AuditLog, Error, Net, Oracle, Patch, Trit, checksum};

fn empty_scorer() -> Scorer {
    Scorer {
        weights: vec![0.0; FEATURE_NAMES.len()],
        bias: 0.0,
        samples: 0,
        epochs: 0,
        lr: 0.0,
    }
}

#[test]
fn r135_learned_propose_rejects_row_scan_work_amplification() {
    let scorer = empty_scorer();
    let large = Net::zeros(&[1, 3000, 1]).expect("large net");
    let oracle = Oracle::new(vec![vec![Trit::Pos]], vec![vec![Trit::Zero]]).expect("oracle");
    let error = learned::propose(&large, &oracle, &scorer, 1)
        .expect_err("row scan amplification must be rejected");
    assert!(
        matches!(
            error,
            Error::Wire(ref message)
                if message.contains("学习式提议") && message.contains("超过上限")
        ),
        "{error}"
    );

    let small = Net::zeros(&[1, 4, 2]).expect("small net");
    let small_oracle =
        Oracle::new(vec![vec![Trit::Pos]], vec![vec![Trit::Zero; 2]]).expect("small oracle");
    let scored = learned::propose(&small, &small_oracle, &scorer, 1).expect("small proposal");
    assert_eq!(scored.len(), 1);
}

#[test]
fn r136_mcp_artifact_ref_validation_handles_non_ascii_without_panic() {
    let server = Mcp::new();
    let mut raw = String::from("wé");
    raw.push_str(&"a".repeat(18));
    raw.push('\n');
    assert_eq!(raw.len(), 22);
    let request = json!({
        "jsonrpc": "2.0", "id": 7, "method": "tools/call",
        "params": {"name": "wsp_read", "arguments": {"artifact": raw}},
    });
    let response: Value = server.dispatch(&request).expect("response");
    let result = &response["result"];
    assert_eq!(result["isError"], json!(true), "{result}");
}

#[test]
fn r137_audit_rejects_contradictory_applied_false_rolled_back_true() {
    let net = Net::zeros(&[2, 2]).expect("net");
    let patch = Patch::new(vec![]);
    let mut log = AuditLog::new();
    let error = log
        .record_with_oracle("bad", &net, &net, patch, false, true, None)
        .expect_err("contradictory flags must be rejected");
    assert!(
        matches!(error, Error::Audit(ref message) if message.contains("applied")),
        "{error}"
    );
    assert!(log.is_empty());

    let sum = format!("{:016x}", checksum(&net));
    let text = format!(
        r#"{{"v":1,"seq":0,"name":"bad","before":"{sum}","after":"{sum}","applied":false,"rolled_back":true,"cost":{{}},"patch":{{"version":1,"edits":[]}},"prev":"0000000000000000","chain":"0000000000000000"}}"#
    );
    let error =
        AuditLog::from_jsonl(&text).expect_err("crafted contradictory JSONL must be rejected");
    assert!(
        matches!(error, Error::Audit(ref message) if message.contains("applied")),
        "{error}"
    );
}

#[test]
fn r138_scorer_from_json_validates_metadata_fields() {
    let scorer = empty_scorer();
    let good = scorer.to_json();
    assert_eq!(Scorer::from_json(&good).expect("good model"), scorer);

    let mut bad_names = good.clone();
    let mut reversed = FEATURE_NAMES.to_vec();
    reversed.reverse();
    bad_names["feature_names"] = json!(reversed);
    assert!(Scorer::from_json(&bad_names).is_err());

    let mut bad_lr = good.clone();
    bad_lr["lr"] = json!("0.05");
    assert!(Scorer::from_json(&bad_lr).is_err());

    let mut huge_lr = good.clone();
    huge_lr["lr"] = json!(1e300);
    assert!(Scorer::from_json(&huge_lr).is_err());

    let mut bad_samples = good;
    bad_samples["samples"] = json!(-1);
    assert!(Scorer::from_json(&bad_samples).is_err());
}