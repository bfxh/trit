//! 第十五轮红队回归 R59–R63：WSPM 载荷覆盖、权重分片清单形状、
//! 分片 oracle 表共享/去重与审计日志重复验证集缓存。

use std::sync::Arc;

use serde_json::{Value, json};
use trit_wspace::artifact_shard::{WeightManifest, join, split};
use trit_wspace::{AuditLog, Net, Oracle, Patch, ShardedLog, wspm};

fn fnv(bytes: &[u8]) -> u64 {
    let mut hash = 0xcbf2_9ce4_8422_2325_u64;
    for &byte in bytes {
        hash ^= u64::from(byte);
        hash = hash.wrapping_mul(0x0000_0100_0000_01b3);
    }
    hash
}

fn small_log() -> (Net, Patch, Oracle, AuditLog) {
    let net = Net::zeros(&[1, 1]).expect("单层网");
    let patch = Patch::diff(&net, &net).expect("空补丁");
    let oracle = Oracle::boolean(1, |_| false).expect("验证集");
    let mut log = AuditLog::new();
    log.record_with_oracle("a", &net, &net, patch.clone(), true, false, Some(&oracle))
        .expect("记录");
    (net, patch, oracle, log)
}

#[test]
fn r59_wspm_rejects_uncovered_payload_gap() {
    let net = Net::zeros(&[1, 1]).expect("网");
    let item = wspm::ModelItem { name: "w", vector: false, bias: None, net: &net };
    let packed = wspm::pack(&[item], "wsp2").expect("打包");
    assert!(wspm::unpack(&packed.bytes).is_ok(), "合法 WSPM 应可解包");
    let checksum_pos = packed.bytes.len() - 8;
    let mut forged = packed.bytes.clone();
    forged.insert(checksum_pos, 0xAA);
    let sum = fnv(&forged[..checksum_pos + 1]);
    forged[checksum_pos + 1..].copy_from_slice(&sum.to_le_bytes());
    let error = match wspm::unpack(&forged) {
        Ok(_) => panic!("载荷尾部未覆盖字节应被拒绝"),
        Err(error) => error,
    };
    assert!(error.to_string().contains("未覆盖"), "{error}");
}

#[test]
fn r60_weight_manifest_enforces_shard_rows_and_join_limits() {
    let net = Net::zeros(&[2, 1]).expect("两层行网");
    let (manifest, texts) = split(&net, 1).expect("分片");
    assert!(WeightManifest::from_json(&manifest.to_json()).is_ok());
    assert!(join(&manifest, &texts).is_ok());

    let mut value = manifest.to_json();
    value["shard_rows"] = json!(0);
    let error = WeightManifest::from_json(&value).expect_err("shard_rows=0 应被拒绝");
    assert!(error.to_string().contains("shard_rows"), "{error}");
    value["shard_rows"] = json!(1);
    value["shards"][0]["rows"] = json!(2);
    let error = WeightManifest::from_json(&value).expect_err("单片行数超限应被拒绝");
    assert!(error.to_string().contains("rows"), "{error}");

    let mut bad = manifest.clone();
    bad.shard_rows = 0;
    let error = join(&bad, &texts).expect_err("join 应拒绝 shard_rows=0");
    assert!(error.to_string().contains("shard_rows"), "{error}");
    let mut bad = manifest;
    bad.shards[0].rows = 2;
    let error = join(&bad, &texts).expect_err("join 应拒绝超限分片");
    assert!(error.to_string().contains("行数"), "{error}");
}

#[test]
fn r61_shard_oracle_table_shares_arc_and_canonical_duplicates() {
    let (net, patch, oracle, mut log) = small_log();
    log.record_with_oracle("b", &net, &net, patch.clone(), true, false, Some(&oracle))
        .expect("第二条");
    let sharded = log.clone().into_shards(1).expect("按条分片");
    let first = &sharded.shards()[0];
    let second = &sharded.shards()[1];
    let first_entry = first.entries()[0].oracle.as_ref().expect("首条验证集");
    assert!(Arc::ptr_eq(first_entry, &first.header().oracles[0]));
    assert!(Arc::ptr_eq(first_entry, &second.header().oracles[0]));
    let second_entry = second.entries()[0].oracle.as_ref().expect("次条验证集");
    assert!(Arc::ptr_eq(second_entry, &second.header().oracles[0]));

    let texts = sharded.to_texts();
    let parsed = ShardedLog::from_texts(&texts).expect("解析分片");
    assert_eq!(parsed, sharded);
    let parsed_first = parsed.shards()[0].entries()[0]
        .oracle
        .as_ref()
        .expect("解析首条");
    let parsed_second = parsed.shards()[1].entries()[0]
        .oracle
        .as_ref()
        .expect("解析次条");
    assert!(Arc::ptr_eq(parsed_first, &parsed.shards()[1].header().oracles[0]));
    assert!(Arc::ptr_eq(parsed_first, parsed_second));

    let base = log.entries()[0].oracle.as_ref().expect("验证集").as_ref().clone();
    let mut parent_lines = texts[1].lines();
    let mut parent_header: Value =
        serde_json::from_str(parent_lines.next().expect("header")).expect("JSON");
    parent_header["oracles"] = json!([base.clone()]);
    let forged_parent = format!(
        "{parent_header}\n{}\n",
        parent_lines.collect::<Vec<_>>().join("\n")
    );
    let error = ShardedLog::from_texts(&[texts[0].clone(), forged_parent])
        .expect_err("增量表重复父表应被拒绝");
    assert!(error.to_string().contains("父表"), "{error}");

    let mut lines = texts[0].lines();
    let mut header: Value = serde_json::from_str(lines.next().expect("header")).expect("JSON");
    let mut neg_zero = base.clone();
    neg_zero["tag"] = json!(-0.0);
    let mut pos_zero = base;
    pos_zero["tag"] = json!(0.0);
    header["oracles"] = json!([neg_zero, pos_zero]);
    let forged = format!("{header}\n{}\n", lines.collect::<Vec<_>>().join("\n"));
    let error = ShardedLog::from_texts(&[forged]).expect_err("±0 视为同一验证集");
    assert!(error.to_string().contains("重复"), "{error}");
}

#[test]
fn r62_audit_record_with_oracle_shares_storage_and_roundtrips() {
    let (net, patch, oracle, mut log) = small_log();
    log.record_with_oracle("b", &net, &net, patch.clone(), true, false, Some(&oracle))
        .expect("第二条");
    let entries = log.entries();
    let first = entries[0].oracle.as_ref().expect("首条验证集");
    let second = entries[1].oracle.as_ref().expect("次条验证集");
    assert_eq!(entries[1].oracle_ref, Some(0));
    assert!(Arc::ptr_eq(first, second), "重复验证集应共享同一份 Arc");
    let parsed = AuditLog::from_jsonl(&log.to_jsonl()).expect("往返解析");
    assert_eq!(parsed, log);
    let parsed_entries = parsed.entries();
    assert!(Arc::ptr_eq(
        parsed_entries[0].oracle.as_ref().expect("解析首条"),
        parsed_entries[1].oracle.as_ref().expect("解析次条")
    ));
}