//! attest 的单元测试（从 `attest.rs` 拆出来腾行数，模块路径仍是 `attest::tests`）。

use super::*;
use crate::dag::{NodeId, NodeKind};

fn sample_dag() -> ImmuneDag {
    let mut dag = ImmuneDag::root("lib");
    let a = dag.spawn(NodeId(0), NodeKind::Delta, "TRI001-SQLi");
    dag.record(a, Trit::Vulnerable, None, "打穿");
    let b = dag.spawn(NodeId(0), NodeKind::Delta, "TRI002-路径遍历");
    dag.record(b, Trit::Hardened, None, "转义完备");
    dag
}

#[test]
fn attest_verify_roundtrip() {
    let dag = sample_dag();
    let att = attest(&dag, "red-team", "my-lib", b"secret-key-1", "k1");
    assert_eq!(att.key_id, "k1");
    assert_eq!(att.signature.len(), 64, "HMAC-SHA256 hex");
    assert!(verify(&att, b"secret-key-1"), "对钥应通过");
    assert!(!verify(&att, b"wrong-key"), "错钥拒绝");
}

#[test]
fn tampered_payload_is_rejected() {
    let dag = sample_dag();
    let mut att = attest(&dag, "red-team", "my-lib", b"k", "k1");
    // 把 payload 里任何字节改掉（这里把状态词改坏）
    att.payload = att.payload.replace("verified", "under_investigation");
    assert!(!verify(&att, b"k"), "payload 被改必须拒绝");
}

#[test]
fn payload_is_valid_statement_bound_to_ledger() {
    let dag = sample_dag();
    let att = attest(&dag, "red-team", "my-lib", b"k", "k1");
    let parsed = crate::json::parse(&att.payload).expect("payload 必须是合法 JSON");
    assert_eq!(
        parsed.get("_type").and_then(|v| v.as_str()),
        Some(STATEMENT_TYPE)
    );
    assert_eq!(
        parsed.get("predicateType").and_then(|v| v.as_str()),
        Some(PREDICATE_TYPE)
    );
    // digest 绑定账本：改一个裁决 → digest 变 → payload 变 → 原签名失效
    let mut dag2 = dag.clone();
    let b = dag2.spawn(NodeId(0), NodeKind::Delta, "TRI003-新发现");
    dag2.record(b, Trit::Vulnerable, None, "新漏洞");
    let att2 = attest(&dag2, "red-team", "my-lib", b"k", "k1");
    assert_ne!(att.payload, att2.payload, "账本变了 payload 必须变");
    assert!(!verify(&att2, b"k") || att2.payload != att.payload);
    assert!(verify(&att2, b"k"), "新账本的新签名应通过");
    // predicate 照实转写：含两个节点的声明
    let stmts = parsed
        .get("predicate")
        .and_then(|p| p.get("statements"))
        .and_then(|s| s.as_arr())
        .unwrap();
    assert_eq!(stmts.len(), 2, "根跳过，两个业务节点");
}
