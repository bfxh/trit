//! 第二十八轮红队回归 R119–R122：验证集构造入口在样本上限前先分配、
//! WSPM `vector` 标志非规范字节、`ShardReplay::push` 失败非事务。

use trit_wspace::shard::ShardReplay;
use trit_wspace::wire;
use trit_wspace::wspm::{self, ModelItem};
use trit_wspace::{AuditLog, Edit, Layer, Net, Oracle, Patch, Trit};

fn fnv(bytes: &[u8]) -> u64 {
    let mut hash = 0xcbf2_9ce4_8422_2325_u64;
    for &byte in bytes {
        hash ^= u64::from(byte);
        hash = hash.wrapping_mul(0x0000_0100_0000_01b3);
    }
    hash
}

fn resign(bytes: &mut [u8]) {
    let checksum = bytes.len() - 8;
    let sum = fnv(&bytes[..checksum]);
    bytes[checksum..].copy_from_slice(&sum.to_le_bytes());
}

#[test]
fn r119_boolean_builders_reject_sample_count_before_allocating() {
    let error = Oracle::boolean(20, |_| false).expect_err("2^20 行超过 MAX_SAMPLES");
    assert!(error.to_string().contains("boolean 域"), "{error}");
    assert!(error.to_string().contains("65536"), "{error}");
    let error =
        Oracle::boolean_trit(17, |_| Trit::Zero).expect_err("boolean_trit 也必须预检样本数");
    assert!(error.to_string().contains("boolean_trit 域"), "{error}");
    assert!(error.to_string().contains("65536"), "{error}");
    let oracle = Oracle::boolean(16, |bits| bits[0]).expect("上限内应接受");
    assert_eq!(oracle.len(), 65_536);
}

#[test]
fn r120_oracle_from_value_prechecks_samples_before_parsing() {
    // 显式行：长度超限先于逐行三值解析报错。
    let inputs = vec![serde_json::json!("?"); 65_537];
    let explicit = serde_json::json!({"inputs": inputs, "outputs": ["0"]});
    let error = wire::oracle_from_value(&explicit).expect_err("超限显式行应预检拒绝");
    assert!(error.to_string().contains("oracle 输入行数"), "{error}");
    assert!(error.to_string().contains("65536"), "{error}");

    // domain 表：长度匹配 2^20 后、收集字符/展开行前拒绝。
    let table = "?".repeat(1usize << 20);
    let domain = serde_json::json!({"domain": "boolean", "vars": 20, "table": table});
    let error = wire::oracle_from_value(&domain).expect_err("超限 domain 应预检拒绝");
    assert!(error.to_string().contains("oracle domain 样本数"), "{error}");
    assert!(error.to_string().contains("65536"), "{error}");
    let ok = wire::oracle_from_value(&serde_json::json!({
        "domain": "boolean", "vars": 1, "table": "01"
    }))
    .expect("合法小域仍可解析");
    assert_eq!(ok.len(), 2);
}

#[test]
fn r121_wspm_vector_flag_rejects_noncanonical_bytes() {
    let net = Net::zeros(&[1, 1]).expect("1×1");
    let items = [ModelItem {
        name: "v",
        vector: true,
        bias: None,
        net: &net,
    }];
    let packed = wspm::pack(&items, "wsp2").expect("合法容器");
    assert!(wspm::unpack(&packed.bytes).is_ok(), "基准容器应可解包");
    let mut forged = packed.bytes;
    // header(10) | name_len(2) | name(1) | method(1) | vector(1)
    assert_eq!(forged[14], 1);
    forged[14] = 2;
    resign(&mut forged);
    let error = match wspm::unpack(&forged) {
        Ok(_) => panic!("vector=2 非规范字节必须拒绝"),
        Err(error) => error,
    };
    assert!(error.to_string().contains("vector"), "{error}");
    assert!(error.to_string().contains("非规范"), "{error}");
}

#[test]
fn r122_shard_replay_push_is_transactional_on_entry_error() {
    let base = Net::new(vec![Layer::new(1, 1, &[0], &[0]).expect("layer")]).expect("base");
    let patch = Patch::new(vec![Edit::SetTrit {
        layer: 0,
        row: 0,
        col: 0,
        to: Trit::Pos,
    }]);
    let mut first = base.clone();
    patch.apply(&mut first).expect("apply first");
    let mut log = AuditLog::new();
    log.record("ok", &base, &first, patch, true, false)
        .expect("record first");
    let bad_patch = Patch::new(vec![Edit::SetScale {
        layer: 0,
        row: 0,
        to: 2.0,
    }]);
    log.record("bad-after", &first, &first, bad_patch, true, false)
        .expect("chain 仍合法");
    let texts = log.into_shards(10).expect("shard").to_texts();
    assert_eq!(texts.len(), 1);

    let mut replay = ShardReplay::new(&base);
    let head = replay.head();
    let error = replay.push(&texts[0]).expect_err("第二条 after 不符应拒绝");
    assert!(error.to_string().contains("after"), "{error}");
    assert_eq!(replay.shard_count(), 0, "失败分片不能推进分片计数");
    assert_eq!(replay.entries(), 0, "失败分片不能泄漏条目计数");
    assert_eq!(replay.head(), head, "失败分片不能推进链头");
    assert_eq!(replay.net(), &base, "首条成功应用不能留在失败分片里");

    let mut ok_log = AuditLog::new();
    let ok_patch = Patch::new(vec![Edit::SetTrit {
        layer: 0,
        row: 0,
        col: 0,
        to: Trit::Pos,
    }]);
    ok_log
        .record("recover", &base, &first, ok_patch, true, false)
        .expect("record recover");
    let ok_texts = ok_log.into_shards(10).expect("shard").to_texts();
    replay
        .push(&ok_texts[0])
        .expect("失败后仍能接收原合法分片");
    assert_eq!(replay.entries(), 1);
    assert_eq!(replay.net(), &first);
}