//! 红队第二轮：解析器算术 / 分配守卫回归（R7–R12）。
//!
//! 与 `redteam.rs` 同一攻击模型：投递校验和合法或结构合法的恶意容器 / 索引 /
//! 分片 / JSON，要求在 debug 与 release 下都优雅报错，不 panic、不 OOM、不静默截断。

use std::fs;
use std::path::PathBuf;
use std::process::Command;

fn append_checksum(bytes: &mut Vec<u8>) {
    let mut hash = 0xcbf2_9ce4_8422_2325_u64;
    for &byte in bytes.iter() {
        hash ^= u64::from(byte);
        hash = hash.wrapping_mul(0x0000_0100_0000_01b3);
    }
    bytes.extend_from_slice(&hash.to_le_bytes());
}

fn temp_dir(tag: &str) -> PathBuf {
    let dir = std::env::temp_dir().join(format!("trit-redteam2-{tag}-{}", std::process::id()));
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).expect("temp dir");
    dir
}

fn run(args: &[&str]) -> std::process::Output {
    Command::new(env!("CARGO_BIN_EXE_trit-wspace"))
        .args(args)
        .output()
        .expect("run cli")
}

/// R7：WSP4 码长 32，修复前 u32 移位溢出 panic / release 绕过 Kraft。
#[test]
fn wsp4_len32_code_table_is_handled_without_shift_panic() {
    let mut lens = vec![0u8; 256];
    lens[0] = 32;
    let decoded =
        trit_wspace::wsp4::huffman_decode(&lens, 0).expect("单个 32-bit 码字应能建表并解码空流");
    assert!(decoded.is_empty());

    let invalid = vec![1u8; 256];
    assert!(
        trit_wspace::wsp4::huffman_decode(&invalid, 1).is_err(),
        "Kraft 超界的码表仍必须被拒绝"
    );
    let mut bytes = b"WSP4".to_vec();
    bytes.push(1);
    bytes.push(1);
    bytes.extend_from_slice(&0u64.to_le_bytes());
    bytes.extend_from_slice(&lens);
    append_checksum(&mut bytes);
    assert!(trit_wspace::wsp4::from_wsp4(&bytes).is_err());
}

/// R8：WSP2 索引 JSON 的 `trits_offset + first` 溢出。
#[test]
fn wsp2_index_json_offset_overflow_is_graceful() {
    let max = u64::MAX;
    let value = serde_json::json!({
        "magic": "WSP2-IDX",
        "version": 1,
        "source_bytes": max,
        "source_checksum": 0,
        "block_rows": 64,
        "layers": [{
            "index": 0,
            "rows": 8,
            "cols": 4,
            "has_bias_f32": false,
            "layer_offset": 0,
            "scales_offset": 1,
            "bias_f32_offset": null,
            "trits_offset": max - 2,
            "bias_offset": max - 1,
            "end_offset": max,
            "row_blocks": [
                {"row_start": 0, "row_end": 4, "trits_offset": max - 2, "trits_len": 4},
                {"row_start": 4, "row_end": 8, "trits_offset": 0, "trits_len": 4}
            ]
        }]
    });
    let error = match trit_wspace::wsp2::BlockIndex::from_json(&value) {
        Err(error) => error,
        Ok(_) => panic!("越界索引必须被拒绝"),
    };
    assert!(
        error.to_string().contains("溢出") || error.to_string().contains("长度"),
        "应优雅拒绝：{error}"
    );
}

/// R9：分片 header `count=usize::MAX` 的分配炸弹。
#[test]
fn shard_huge_declared_count_does_not_allocate() {
    let header = format!(
        "{{\"v\":2,\"kind\":\"wspace-shard\",\"shard\":0,\"first_seq\":0,\"count\":{},\"prev\":\"0000000000000000\",\"head\":\"0000000000000000\",\"oracle_parent\":null,\"oracles\":[],\"oracles_digest\":\"cbf29ce484222325\"}}",
        u64::MAX
    );
    let mut cursor = trit_wspace::ShardCursor::new();
    let error = match cursor.push(&header) {
        Err(error) => error,
        Ok(_) => panic!("count 与行数不符必须被拒绝"),
    };
    assert!(error.to_string().contains("count"), "{error}");
}

/// R10：分片 header `oracle_parent + 1` 溢出。
#[test]
fn shard_oracle_parent_overflow_is_graceful() {
    let header = format!(
        "{{\"v\":2,\"kind\":\"wspace-shard\",\"shard\":0,\"first_seq\":0,\"count\":0,\"prev\":\"0000000000000000\",\"head\":\"0000000000000000\",\"oracle_parent\":{},\"oracles\":[],\"oracles_digest\":\"cbf29ce484222325\"}}",
        u64::MAX
    );
    let mut cursor = trit_wspace::ShardCursor::new();
    let error = match cursor.push(&header) {
        Err(error) => error,
        Ok(_) => panic!("非法父分片号必须被拒绝"),
    };
    assert!(
        error.to_string().contains("oracle_parent") || error.to_string().contains("usize"),
        "{error}"
    );
}

/// R11：CLI `task-scale --block-size 0` 除零。
#[test]
fn cli_task_scale_zero_block_size_is_rejected() {
    let dir = temp_dir("task-scale-zero");
    let net = trit_wspace::Net::new(vec![
        trit_wspace::Layer::new(1, 1, &[0], &[0]).expect("layer"),
    ])
    .expect("net");
    let text = trit_wspace::to_wsp(&net);
    let base = dir.join("base.wsp1");
    fs::write(&base, &text).expect("write base");
    let out = run(&[
        "task-scale",
        base.to_str().expect("base"),
        base.to_str().expect("tuned"),
        "--block-lambdas",
        "1",
        "--block-size",
        "0",
    ]);
    assert!(!out.status.success(), "block-size=0 必须返回错误");
    let stderr = String::from_utf8_lossy(&out.stderr);
    assert!(
        stderr.contains("块大小") || stderr.contains("block-size"),
        "{stderr}"
    );
    assert!(!stderr.contains("panicked"), "{stderr}");
}

/// R12：JSON 三值数字 `as i8` 截断（257 被当成 +1）。
#[test]
fn wire_json_trit_number_must_be_in_range() {
    let value = serde_json::json!({"inputs": [[257]], "outputs": [["0"]]});
    let error = match trit_wspace::wire::oracle_from_value(&value) {
        Err(error) => error,
        Ok(_) => panic!("越界数字三值必须被拒绝"),
    };
    assert!(error.to_string().contains("三值"), "{error}");

    let ok = serde_json::json!({"inputs": [[1, -1, 0]], "outputs": [["0"]]});
    assert!(trit_wspace::wire::oracle_from_value(&ok).is_ok());
}
