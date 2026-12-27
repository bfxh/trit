//! 第十四轮红队回归 R55–R58：WSPM 条目表下界、safetensors 重名覆盖、
//! 日志/分片验证集解析上限与重复引用共享存储。

use std::sync::Arc;

use serde_json::{Value, json};
use trit_wspace::safetensors::{TensorOut, write_tensors};
use trit_wspace::{AuditLog, Layer, Net, Oracle, Patch, ShardedLog, to_wsp2, wspm};

fn fnv(bytes: &[u8]) -> u64 {
    let mut hash = 0xcbf2_9ce4_8422_2325_u64;
    for &byte in bytes {
        hash ^= u64::from(byte);
        hash = hash.wrapping_mul(0x0000_0100_0000_01b3);
    }
    hash
}

fn ascii_wsp2() -> Vec<u8> {
    for n in 0u32..100_000 {
        let bits = 0x3f00_0000
            | (n & 0x7f)
            | (((n >> 7) & 0x7f) << 8)
            | (((n >> 14) & 0x7f) << 16);
        let scale = f32::from_bits(bits);
        let layer = Layer::with_scales(1, 1, &[0], &[0], vec![scale]).expect("单层");
        let net = Net::new(vec![layer]).expect("单层网");
        let blob = to_wsp2(&net).expect("WSP2");
        if blob.iter().all(|byte| *byte < 0x80) {
            return blob;
        }
    }
    panic!("未找到纯 ASCII 的 WSP2 blob");
}

fn wspm_blob_in_name(blob: &[u8]) -> Vec<u8> {
    let name = std::str::from_utf8(blob).expect("ASCII blob");
    let mut out = Vec::new();
    out.extend_from_slice(b"WSPM");
    out.push(1);
    out.push(0);
    out.extend_from_slice(&1u32.to_le_bytes());
    out.extend_from_slice(&(name.len() as u16).to_le_bytes());
    out.extend_from_slice(name.as_bytes());
    out.extend_from_slice(&[0, 0]);
    out.extend_from_slice(&u32::MAX.to_le_bytes());
    out.extend_from_slice(&1u64.to_le_bytes());
    out.extend_from_slice(&1u64.to_le_bytes());
    out.extend_from_slice(&12u64.to_le_bytes());
    out.extend_from_slice(&(blob.len() as u64).to_le_bytes());
    let checksum = fnv(&out);
    out.extend_from_slice(&checksum.to_le_bytes());
    out
}

#[test]
fn r55_wspm_rejects_blob_offset_inside_entry_table() {
    let blob = ascii_wsp2();
    let bytes = wspm_blob_in_name(&blob);
    let error = match wspm::unpack(&bytes) {
        Ok(_) => panic!("条目表内的 blob 应被拒绝"),
        Err(error) => error,
    };
    assert!(error.to_string().contains("条目表内"), "{error}");
}

#[test]
fn r56_safetensors_write_tensors_rejects_duplicate_names() {
    let path = std::env::temp_dir().join(format!("trit-r56-{}.safetensors", std::process::id()));
    let _ = std::fs::remove_file(&path);
    let values = [1.0f32];
    let tensors = [
        TensorOut { name: "dup", rows: 1, cols: 1, vector: false, values: &values },
        TensorOut { name: "dup", rows: 1, cols: 1, vector: false, values: &values },
    ];
    let error = write_tensors(&path.to_string_lossy(), &tensors).expect_err("重名应被拒绝");
    assert!(error.to_string().contains("重复"), "{error}");
    assert!(!path.exists(), "拒绝时不应写出文件");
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
fn r57_log_and_shard_parse_enforce_oracle_size_limit() {
    let (_net, _patch, _oracle, log) = small_log();
    let big = json!({"domain": "boolean", "vars": 13, "table": "0".repeat(8192)});
    let mut line: Value = serde_json::from_str(log.to_jsonl().lines().next().expect("一行"))
        .expect("日志 JSON");
    line["oracle"] = big.clone();
    let error = AuditLog::from_jsonl(&line.to_string()).expect_err("超限验证集应被拒绝");
    assert!(error.to_string().contains("日志上限"), "{error}");

    let texts = log.into_shards(1).expect("分片").to_texts();
    let mut lines = texts[0].lines();
    let mut header: Value = serde_json::from_str(lines.next().expect("header")).expect("header");
    header["oracles"] = json!([big]);
    let mut bytes = Vec::new();
    for oracle in header["oracles"].as_array().expect("oracles") {
        bytes.extend_from_slice(oracle.to_string().as_bytes());
        bytes.push(b'\n');
    }
    header["oracles_digest"] = json!(format!("{:016x}", fnv(&bytes)));
    let rest: Vec<&str> = lines.collect();
    let forged = format!("{header}\n{}\n", rest.join("\n"));
    let error = ShardedLog::from_texts(&[forged]).expect_err("分片超限验证集应被拒绝");
    assert!(error.to_string().contains("日志上限"), "{error}");
}

#[test]
fn r58_repeated_oracle_refs_share_storage() {
    let (net, patch, oracle, mut log) = small_log();
    log.record_with_oracle("b", &net, &net, patch.clone(), true, false, Some(&oracle))
        .expect("第二条");
    let parsed = AuditLog::from_jsonl(&log.to_jsonl()).expect("解析日志");
    let first = parsed.entries()[0].oracle.as_ref().expect("第一条验证集");
    let second = parsed.entries()[1].oracle.as_ref().expect("第二条验证集");
    assert!(Arc::ptr_eq(first, second), "oracle_ref 应共享同一份 Arc");

    let texts = log.into_shards(10).expect("单分片").to_texts();
    let sharded = ShardedLog::from_texts(&texts).expect("解析分片");
    let entries = sharded.shards()[0].entries();
    let first = entries[0].oracle.as_ref().expect("分片第一条验证集");
    let second = entries[1].oracle.as_ref().expect("分片第二条验证集");
    assert!(Arc::ptr_eq(first, second), "oracle_index 应共享同一份 Arc");
}